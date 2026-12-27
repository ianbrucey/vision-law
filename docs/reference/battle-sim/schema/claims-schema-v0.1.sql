-- =====================================================================
-- Vision Law / Brain — CLAIMS SCHEMA v0.1 (DRAFT, 2026-11-04)
-- =====================================================================
-- Purpose: store a case the way the Battlefield Model thinks about it —
-- claims decomposed into elements, elements carrying burdens, facts as
-- atoms with provenance and truth states, Layer 1 assessments recorded
-- as judgments, Layer 2 computations as reproducible snapshots.
--
-- Design lineage (do not re-decide silently):
--   * PostgreSQL is the sole system of record; NO graph database —
--     relationships are link tables.            (brain-walkthrough.md)
--   * Working artifacts are JSONB payloads in typed tables, never
--     file-based case state.                    (brain-walkthrough.md)
--   * Every proposition carries a source with a byte-identical
--     operative quotation (v1 .sources.json rule, as a constraint).
--   * Fact states: ESTABLISHED / ASSERTED / DISPUTED / UNKNOWN /
--     REFUTED, each with a credence 0.00-1.00.   (battlefield-model.md)
--   * Burden rule: at decision time an element still UNKNOWN resolves
--     AGAINST its burden holder. Layer 2 (code) applies it; Layer 1
--     (agents/humans) only records judgments.   (battlefield-model.md §3.0)
--   * Gates evaluate BEFORE the merits; a FALSE gate ends the claim.
--   * Append-only event log; supersede, never rewrite. (the-process.md §16)
--
-- Conventions:
--   * Tables hang off the existing Vision Law `matters` table (spec 006);
--     Brain tables are prefixed brain_ EXCEPT the names the walkthrough
--     already fixed (claims, elements, authorities, facts, gaps,
--     characterizations), which are kept verbatim.
--   * `side` is always relative to OUR client: 'ours' | 'opponents'.
--   * Thresholds (0.50 / 0.75 / 0.90) are MODELING CONVENTIONS recorded
--     on the element row, not legal facts.
--   * Status: DRAFT for design review. Not a migration. Nothing here has
--     been run against any database.
--
-- Naming (Ian, 2026-11-04): this schema is the memory of Battle-Sim —
-- Vision Law's claim-disposition simulation capability, running on the
-- Battlefield Model inside the Brain (Spec 012), operated by the
-- orchestrator persona Ross.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------

CREATE TYPE brain_stage AS ENUM (
  'intake','summary','strategy','claims','law','elements',
  'research','fact_cartography','mapping','assessment',
  'computation','simulation','outline','drafting','dissection'
);

CREATE TYPE brain_posture AS ENUM ('pleading','summary_judgment','trial');

CREATE TYPE claim_kind AS ENUM (
  'claim','counterclaim','affirmative_defense','gate'
  -- A "gate" (limitations, standing, pre-suit demand, exhaustion) is a
  -- component evaluated before the merits, with its own elements.
);

CREATE TYPE claim_side AS ENUM ('ours','opponents');

CREATE TYPE claim_status AS ENUM (
  'expected',     -- opponent component we anticipate but they have not raised
  'proposed',     -- agent-proposed, awaiting user enrollment
  'enrolled',     -- user confirmed: this component is in the case
  'dismissed','withdrawn','resolved'
);

CREATE TYPE burden_party AS ENUM ('ours','opponents','shared');

CREATE TYPE proof_standard AS ENUM (
  'preponderance',          -- threshold convention: credence > 0.50
  'clear_and_convincing',   -- threshold convention: credence > 0.75
  'beyond_reasonable_doubt' -- threshold convention: credence > 0.90
);

CREATE TYPE authority_kind AS ENUM (
  'constitution','statute','regulation','rule','case','secondary'
);

CREATE TYPE authority_weight AS ENUM (
  'binding','persuasive'    -- relative to THIS case's forum; stored, never assumed
);

CREATE TYPE fact_state AS ENUM (
  'established','asserted','disputed','unknown','refuted'
);

CREATE TYPE fact_provenance AS ENUM (
  'document','narrative','admission','testimony','public_record','opponent_document'
);

CREATE TYPE map_effect AS ENUM ('supports','undermines','context');

CREATE TYPE element_status AS ENUM (
  'satisfied','failed','open','not_applicable'
  -- Materialized result of the latest computation for the CURRENT posture.
);

CREATE TYPE assessment_subject AS ENUM ('element','fact','gate_question');

CREATE TYPE assessment_call AS ENUM (
  'satisfied','not_satisfied','indeterminate'   -- for element/gate questions
  -- Fact assessments use credence + state on the fact row instead.
);

CREATE TYPE assessor_kind AS ENUM ('agent','adversary_agent','human','code');

CREATE TYPE gap_kind AS ENUM (
  'missing_fact','missing_authority','missing_document','unanswered_question'
);

CREATE TYPE gap_status AS ENUM ('open','resolved','accepted_risk','waived');

CREATE TYPE discovery_status AS ENUM (
  'draft','served','answered','answered_deficient','objected_only',
  'produced','produced_partial','not_produced','withdrawn_from_dispute'
);

-- ---------------------------------------------------------------------
-- brain_cases — one Brain workspace per matter; the agent's compass
-- ---------------------------------------------------------------------

CREATE TABLE brain_cases (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  matter_id     bigint NOT NULL REFERENCES matters(id),   -- spec 006 table
  stage         brain_stage NOT NULL DEFAULT 'intake',
  posture       brain_posture NOT NULL DEFAULT 'pleading',
  forum         jsonb NOT NULL DEFAULT '{}',  -- {court, jurisdiction, judge, case_no}
  position      jsonb NOT NULL DEFAULT '{}',  -- compact current state; loaded first, always
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),
  UNIQUE (matter_id)
);

-- ---------------------------------------------------------------------
-- legal_corpus — cross-case authority cache (walkthrough: an authority
-- verified once is reusable by every case, with its source)
-- ---------------------------------------------------------------------

CREATE TABLE legal_corpus (
  id                  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  kind                authority_kind NOT NULL,
  citation            text NOT NULL,
  title               text,
  jurisdiction        text,
  source              text NOT NULL,        -- e.g. 'CourtListener', with id/url
  source_ref          jsonb NOT NULL DEFAULT '{}',
  operative_quotation text NOT NULL,        -- byte-identical words relied on
  proposition         text NOT NULL,        -- what it stands for, in our words
  retrieved_at        timestamptz NOT NULL DEFAULT now(),
  verified_at         timestamptz,          -- set by the citation-verification pass
  UNIQUE (kind, citation, jurisdiction)
);

-- ---------------------------------------------------------------------
-- authorities — the case-local working set (may promote a corpus row)
-- ---------------------------------------------------------------------

CREATE TABLE authorities (
  id                  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id       bigint NOT NULL REFERENCES brain_cases(id),
  corpus_id           bigint REFERENCES legal_corpus(id),
  kind                authority_kind NOT NULL,
  citation            text NOT NULL,
  title               text,
  jurisdiction        text,
  weight              authority_weight NOT NULL DEFAULT 'persuasive',
  source              text NOT NULL,
  source_ref          jsonb NOT NULL DEFAULT '{}',
  operative_quotation text NOT NULL,
  proposition         text NOT NULL,
  retrieved_at        timestamptz NOT NULL DEFAULT now(),
  verified_at         timestamptz,
  created_at          timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX authorities_case_idx ON authorities (brain_case_id);

-- Article I enforcement point: an authority row CANNOT exist without a
-- source and an operative quotation (both NOT NULL above). "No authority
-- found" is recorded as a gap (kind='missing_authority'), never as a
-- sourceless authority row.

-- ---------------------------------------------------------------------
-- claims — claims, counterclaims, affirmative defenses, and gates,
-- ours and (expected) theirs. A claim is an AND of its elements,
-- grouped into OR-groups where the law allows alternatives.
-- ---------------------------------------------------------------------

CREATE TABLE claims (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  kind            claim_kind NOT NULL DEFAULT 'claim',
  side            claim_side NOT NULL DEFAULT 'ours',
  status          claim_status NOT NULL DEFAULT 'proposed',
  seq             int NOT NULL DEFAULT 1,        -- pleading order (Count I, II, ...)
  title           text NOT NULL,                 -- 'Wrongful Repossession'
  legal_basis     text,                          -- 'O.C.G.A. §§ 11-9-609, 11-9-610'
  theory          text,                          -- one-paragraph statement of the claim
  burden_profile  jsonb NOT NULL DEFAULT '{}',   -- v1 burden.json payload:
                          -- {elements:[{element_id, weight, sub_factors[], negating_factors[]}]}
  remedy_model    jsonb NOT NULL DEFAULT '{}',   -- arithmetic over facts:
                          -- {components:[{label, formula, fact_refs[]}], caps[], fee_shifting}
  notes           text,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX claims_case_idx ON claims (brain_case_id, side, seq);

-- ---------------------------------------------------------------------
-- elements — the predicates a component stands or falls on.
-- Every element MUST trace to a defining authority, or the pipeline
-- stops at that component (element-mapping rule).
-- ---------------------------------------------------------------------

CREATE TABLE elements (
  id               bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  claim_id         bigint NOT NULL REFERENCES claims(id),
  seq              int NOT NULL,
  name             text NOT NULL,
  definition       text,                       -- the test, as the authority states it
  authority_id     bigint REFERENCES authorities(id),  -- defining authority;
                                   -- NULL = unsourced = pipeline stop (see gaps)
  burden_party     burden_party NOT NULL DEFAULT 'ours',
  burden_standard  proof_standard NOT NULL DEFAULT 'preponderance',
  threshold        numeric(3,2) NOT NULL DEFAULT 0.50, -- modeling convention
  or_group         text,          -- elements sharing a non-null label are
                                  -- alternatives (OR); default is AND across groups
  is_gate_element  boolean NOT NULL DEFAULT false, -- part of a gate component's test
  status           element_status NOT NULL DEFAULT 'open',  -- materialized by Layer 2
  status_reason    text,
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (claim_id, seq)
);
CREATE INDEX elements_claim_idx ON elements (claim_id);

-- ---------------------------------------------------------------------
-- element_authorities — research linkage: which authorities speak to
-- this element, and from which side (adverse authority is recorded
-- with the same care as favorable).
-- ---------------------------------------------------------------------

CREATE TABLE element_authorities (
  element_id   bigint NOT NULL REFERENCES elements(id),
  authority_id bigint NOT NULL REFERENCES authorities(id),
  stance       text NOT NULL CHECK (stance IN ('supports','adverse','distinguishes','background')),
  note         text,
  PRIMARY KEY (element_id, authority_id, stance)
);

-- ---------------------------------------------------------------------
-- facts — atomic factual propositions with provenance and truth state.
-- A fact never silently graduates: state changes are events (below).
-- ---------------------------------------------------------------------

CREATE TABLE facts (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  statement     text NOT NULL,               -- ONE atomic assertion
  fact_date     date,                        -- when the fact occurred, if datable
  state         fact_state NOT NULL DEFAULT 'unknown',
  credence      numeric(3,2) NOT NULL DEFAULT 0.00
                CHECK (credence >= 0 AND credence <= 1),
  provenance    fact_provenance NOT NULL,
  source_ref    jsonb NOT NULL DEFAULT '{}', -- {document_id, page, paragraph} |
                                             -- {narrative_id} | {response: 'RFA 14'}
  reliability_note text,
  created_by    assessor_kind NOT NULL DEFAULT 'agent',
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX facts_case_idx ON facts (brain_case_id, state);

-- ---------------------------------------------------------------------
-- element_facts — the fact<->element map itself.
-- ---------------------------------------------------------------------

CREATE TABLE element_facts (
  element_id bigint NOT NULL REFERENCES elements(id),
  fact_id    bigint NOT NULL REFERENCES facts(id),
  effect     map_effect NOT NULL,
  note       text,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (element_id, fact_id)
);

-- ---------------------------------------------------------------------
-- assessments — LAYER 1. Recorded judgments, never conclusions of law
-- by code: the question, the call, the credence, the reasoning, the
-- evidence spans, the authorities, and WHO made the call. Adversary
-- assessments link to the assessment they argue against.
-- ---------------------------------------------------------------------

CREATE TABLE assessments (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  subject_type    assessment_subject NOT NULL,
  element_id      bigint REFERENCES elements(id),
  fact_id         bigint REFERENCES facts(id),
  question        text NOT NULL,          -- the semantic question, verbatim
  call            assessment_call,        -- null for pure fact-credence assessments
  credence        numeric(3,2) CHECK (credence >= 0 AND credence <= 1),
  reasoning       text NOT NULL,
  evidence_spans  jsonb NOT NULL DEFAULT '[]',  -- [{fact_id | document_id, span}]
  authority_refs  jsonb NOT NULL DEFAULT '[]',  -- [{authority_id, role: defining|analogy|counter_analogy}]
  assessor        assessor_kind NOT NULL,
  assessor_ref    text,                   -- agent/skill name, model, or user id
  argues_against  bigint REFERENCES assessments(id),  -- adversary linkage
  supersedes_id   bigint REFERENCES assessments(id),  -- supersede, never edit
  created_at      timestamptz NOT NULL DEFAULT now(),
  CHECK (element_id IS NOT NULL OR fact_id IS NOT NULL)
);
CREATE INDEX assessments_case_idx ON assessments (brain_case_id, subject_type);

-- ---------------------------------------------------------------------
-- characterizations — LAYER 2. Deterministic computation snapshots:
-- gates first, then the AND of elements, the burden rule at decision
-- time, remedy arithmetic. Same inputs => same output, forever;
-- inputs are stored hashed + in full so any run is reproducible.
-- ---------------------------------------------------------------------

CREATE TABLE characterizations (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  claim_id      bigint NOT NULL REFERENCES claims(id),
  version       int NOT NULL,
  posture       brain_posture NOT NULL,
  score         numeric(4,3),             -- 0.000-1.000; null for gate-killed claims
  band          text CHECK (band IN ('strong','viable','gray_zone','weak','not_viable','gate_failed')),
                -- gray_zone (0.40-0.65) routes to the human. Constitutional, not cosmetic.
  inputs        jsonb NOT NULL,           -- exact map state scored (elements, facts, assessments)
  inputs_hash   text NOT NULL,
  explanation   jsonb NOT NULL DEFAULT '{}', -- per-element contribution + burden-rule applications
  remedy_result jsonb NOT NULL DEFAULT '{}', -- computed value/range from claims.remedy_model
  computed_at   timestamptz NOT NULL DEFAULT now(),
  computed_by   text NOT NULL,            -- service name/version (CODE, never an agent)
  UNIQUE (claim_id, version)
);

-- ---------------------------------------------------------------------
-- gaps — what is missing, priced by what it would move. A gap with a
-- resolution path in discovery links to the request that pursues it.
-- ---------------------------------------------------------------------

CREATE TABLE gaps (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  element_id      bigint REFERENCES elements(id),
  kind            gap_kind NOT NULL,
  description     text NOT NULL,
  resolution_path text,        -- 'Ask the user for X' | 'Discovery: Rog 22' | ...
  leverage        numeric(4,3),  -- sensitivity output: outcome swing if resolved
  status          gap_status NOT NULL DEFAULT 'open',
  due_context     text,          -- 'needed before filing', 'discovery', 'before SJ'
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX gaps_case_idx ON gaps (brain_case_id, status);

-- ---------------------------------------------------------------------
-- discovery_requests — the bridge from gaps to the real world: what
-- was actually asked, verbatim, and what came back. (This table is
-- what today's SnatchMasters work runs on.)
-- ---------------------------------------------------------------------

CREATE TABLE discovery_requests (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  gap_id          bigint REFERENCES gaps(id),
  element_id      bigint REFERENCES elements(id),
  instrument      text NOT NULL CHECK (instrument IN ('RFA','ROG','RFP','RPD','deposition','subpoena')),
  set_label       text,                       -- 'Plaintiff''s First Set'
  request_no      int NOT NULL,
  verbatim_text   text NOT NULL,              -- the request as served, word for word
  served_on       date,
  status          discovery_status NOT NULL DEFAULT 'draft',
  response_summary text,                      -- what the response actually did
  response_ref    jsonb NOT NULL DEFAULT '{}', -- {document_id, pages} | {bates: '000087-000102'}
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX discovery_case_idx ON discovery_requests (brain_case_id, instrument, request_no);

-- ---------------------------------------------------------------------
-- brain_events — append-only log. Every state change, checkpoint
-- decision, supersession, and computation lands here. Transcripts of
-- a case are record; nothing is rewritten, only superseded.
-- ---------------------------------------------------------------------

CREATE TABLE brain_events (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  event_type    text NOT NULL,   -- 'fact_state_changed','element_status_changed',
                                 -- 'checkpoint_decided','assessment_recorded',
                                 -- 'characterization_computed','gap_opened', ...
  subject       jsonb NOT NULL DEFAULT '{}',  -- {table, id} + before/after values
  actor         text NOT NULL,   -- user id | agent/skill | service
  note          text,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX brain_events_case_idx ON brain_events (brain_case_id, created_at);

COMMIT;

-- =====================================================================
-- OPEN DECISIONS carried, not resolved, by this draft:
--   O-M1  Credence display: numeric stored (done here); bands for UI?
--   O-M2  Judge/discretion layer: branching nodes have NO table yet —
--         deliberately, until the model's v1 scope is locked.
--   O-M3  Posture modes in v1: pleading + SJ proposed; 'trial' enum
--         exists so the schema never needs a breaking change.
--   O-M4  Attack simulation depth (one-ply proposed): simulation runs
--         are characterizations with adversarial inputs; a dedicated
--         simulations table is deferred until run logistics lock.
--   O-M5  Confidentiality inheritance from matters + gray-zone human
--         review as a hard gate — enforcement lives in the tool layer,
--         not the schema; the schema's job is to make both auditable
--         (brain_events) rather than assumed.
-- NOT in v0.1 on purpose: outlines/drafts (drafting spec), opponent
-- dissection tables (walkthrough sketches opponent_documents /
-- opponent_assertions — same shapes as facts/authorities with
-- side='opponents'; fold in when dissection is built), conversations
-- and UI events (chat schema, build step 2/3 — separate concern).
-- =====================================================================
