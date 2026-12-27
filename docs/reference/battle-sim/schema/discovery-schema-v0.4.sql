-- =====================================================================
-- Vision Law / Brain (Battle-Sim) — DISCOVERY SCHEMA v0.4
-- (DRAFT, 2026-11-04) — extends v0.1 + v0.2 + v0.3 (apply in order).
-- =====================================================================
-- Discovery is the evidence supply chain, and this file models it the
-- way it was actually worked by hand on 2026-11-04 (SnatchMasters):
-- start from the claim, decompose to elements, ask what each element
-- needs, turn the needs into questions, log what came back, match the
-- answers to the questions, and let what is still missing price the
-- next fight. The chain, as tables:
--
--   element <- fact <- response <- request <- gap
--     (what      (what an   (what they  (what we   (what we knew
--      must be    admission  actually    asked,     was missing
--      proven)    or doc     said/did)   verbatim)  and why)
--      proves)
--
-- v0.1 already had the ends of that chain: discovery_requests (verbatim
-- text, status, gap/element links) and facts with 'admission'
-- provenance. What it did NOT have — and what real discovery practice
-- runs on — is everything in the middle:
--   * SETS as objects (who propounded, who must answer, when due)
--   * RESPONSES as first-class objects matched 1:1 to requests —
--     the verbatim answer, its KIND, and whether it was sworn
--   * OBJECTIONS, general and specific, incl. privilege, with a status
--     that motion practice can change
--   * PRODUCTIONS as events, and the BATES MAP: which produced
--     documents answer which request (the thing whose absence made
--     "we have produced" unanswerable in SnatchMasters)
--   * the PRIVILEGE LOG as rows, not a PDF afterthought
--   * FOLLOW-UPS: deficiency notices, conferral, motions to compel,
--     orders — the dispute lifecycle that turns a bad response into
--     a court problem for the other side
--   * EVALUATION: a response is data; whether it is COMPLETE is a
--     judgment — so evaluations are assessments (Layer 1), not statuses
--
-- Direction is symmetric: sets we serve and sets served on us run on
-- the same tables. `side` on the SET carries direction; requests and
-- responses inherit it.
--
-- DRAFT for design review. Not a migration. Nothing has been run.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. discovery_sets — the served unit. Requests belong to a set;
--    the set carries direction, parties, service, and the deadline.
-- ---------------------------------------------------------------------

CREATE TYPE discovery_direction AS ENUM ('served_by_us','served_on_us');

CREATE TABLE discovery_sets (
  id               bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id    bigint NOT NULL REFERENCES brain_cases(id),
  workspace_id     bigint REFERENCES workspaces(id),
      -- offensive/defensive discovery usually runs as its own task
      -- workspace (v0.3 kinds: discovery_offensive / response_to_discovery)
  direction        discovery_direction NOT NULL,
  propounding_party_id bigint REFERENCES parties(id),
  responding_party_id  bigint REFERENCES parties(id),
  label            text NOT NULL,   -- 'Plaintiff''s First Set of Written Discovery'
  instruments      text NOT NULL DEFAULT 'RFA,ROG,RFP',  -- what the set contains
  served_on        date,
  served_via       text,            -- email | mail | e-file | hand
  response_due     date,            -- the operative deadline as served/extended;
                                    -- calendaring (spec 009) owns the docketed
                                    -- reminder; this is the discovery record
  status           text NOT NULL DEFAULT 'draft'
                   CHECK (status IN ('draft','served','responses_due','responded',
                                     'responded_deficient','supplemented','closed')),
  created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX discovery_sets_case_idx ON discovery_sets (brain_case_id, direction);

-- Requests join their set, and gain the two targeting fields the
-- first-principles workflow needs: the FACT a request hunts (not just
-- the element it serves) and its PURPOSE.
ALTER TABLE discovery_requests
  ADD COLUMN set_id    bigint REFERENCES discovery_sets(id),
  ADD COLUMN fact_id   bigint REFERENCES facts(id),
  ADD COLUMN purpose   text CHECK (purpose IN
    ('prove_element','negate_element','identify_witness','identify_document',
     'authenticate','impeach','damages','foundation','other')),
  ADD COLUMN direction discovery_direction;  -- denormalized from the set for
                                             -- cheap slicing; set is authoritative

-- ---------------------------------------------------------------------
-- 2. discovery_responses — what came back, matched 1:1 to the request.
--    A request can be re-answered (supplements), so responses are
--    versioned rows; exactly one is current.
-- ---------------------------------------------------------------------

CREATE TYPE response_kind AS ENUM (
  'answer',               -- a substantive answer
  'admission',            -- RFA: admitted
  'denial',               -- RFA: denied
  'cannot_admit_or_deny', -- RFA: lacks information (a claim, not an answer)
  'objection_only',       -- nothing but objections
  'answer_with_objections',
  'production_reference', -- 'see documents' — must resolve via response_documents
  'no_response'           -- the request was simply not addressed
);

CREATE TABLE discovery_responses (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  request_id      bigint NOT NULL REFERENCES discovery_requests(id),
  response_kind   response_kind NOT NULL,
  verbatim_text   text,            -- the response as served, word for word;
                                   -- null only when response_kind='no_response'
  responded_on    date,
  responding_party_id bigint REFERENCES parties(id),
  verified        boolean NOT NULL DEFAULT false,
      -- interrogatory answers under oath (e.g. O.C.G.A. § 9-11-33):
      -- counsel's signature is not verification, and the difference
      -- is a discovery weapon — so it is a column, not a footnote
  verification_document_id bigint REFERENCES brain_documents(id),
  is_current      boolean NOT NULL DEFAULT true,
  supersedes_id   bigint REFERENCES discovery_responses(id),
  fact_id         bigint REFERENCES facts(id),
      -- the fact this response CREATED (an admission) or killed
      -- (a refutation): the link that closes request->fact->element
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX discovery_responses_request_idx ON discovery_responses (request_id, is_current);

-- Evaluation is Layer 1 judgment, so it reuses `assessments`:
-- subject 'discovery_response'; call = satisfied (the response answers
-- the request) / not_satisfied (deficient) / indeterminate; the
-- deficiency specifics (objection-only, evasive, unresolvable
-- production reference) live in reasoning + response_kind, where a
-- reviewing human — or a conferral letter — can quote them.
ALTER TYPE assessment_subject ADD VALUE 'discovery_response';
ALTER TABLE assessments
  ADD COLUMN discovery_response_id bigint REFERENCES discovery_responses(id);

-- ---------------------------------------------------------------------
-- 3. discovery_objections — asserted objections, general and specific.
--    An objection is a claim by the objecting side; it has a status
--    that conferral and motion practice can change.
-- ---------------------------------------------------------------------

CREATE TABLE discovery_objections (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  set_id        bigint REFERENCES discovery_sets(id),     -- general: whole set
  request_id    bigint REFERENCES discovery_requests(id), -- specific: one request
  response_id   bigint REFERENCES discovery_responses(id),
  objection_type text NOT NULL,  -- privilege | work_product | overbroad |
      -- unduly_burdensome | relevance | form | compound | vague |
      -- confidentiality | proportionality | other
  verbatim_text text,
  asserted_by   party_side NOT NULL,  -- no default: we object too
  status        text NOT NULL DEFAULT 'asserted'
                CHECK (status IN ('asserted','withdrawn','waived',
                                  'sustained','overruled','pending_ruling')),
  privilege_log_required boolean NOT NULL DEFAULT false,
  created_at    timestamptz NOT NULL DEFAULT now(),
  CHECK (set_id IS NOT NULL OR request_id IS NOT NULL)
);
CREATE INDEX discovery_objections_idx ON discovery_objections (request_id, status);

-- ---------------------------------------------------------------------
-- 4. productions + the Bates map.
--    A production is an EVENT (a party produced N pages on a date).
--    Its documents are brain_documents (v0.2) with bates ranges.
--    response_documents is the map: this response's production
--    obligation is answered by THESE documents. 'Has produced'
--    without rows here is an unproven assertion — queryable as one.
-- ---------------------------------------------------------------------

CREATE TABLE productions (
  id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id     bigint NOT NULL REFERENCES brain_cases(id),
  producing_party_id bigint REFERENCES parties(id),
  label             text NOT NULL,   -- 'Defendant''s Second Production'
  produced_on       date,
  bates_from        text,
  bates_to          text,
  page_count        int,
  cover_document_id bigint REFERENCES brain_documents(id),  -- cover letter/index, if any
  notes             text,
  created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX productions_case_idx ON productions (brain_case_id, produced_on);

CREATE TABLE production_documents (
  production_id     bigint NOT NULL REFERENCES productions(id),
  brain_document_id bigint NOT NULL REFERENCES brain_documents(id),
  PRIMARY KEY (production_id, brain_document_id)
);

CREATE TABLE response_documents (
  response_id       bigint NOT NULL REFERENCES discovery_responses(id),
  brain_document_id bigint NOT NULL REFERENCES brain_documents(id),
  note              text,   -- e.g. 'the only produced doc responsive to RFP 13'
  PRIMARY KEY (response_id, brain_document_id)
);

-- ---------------------------------------------------------------------
-- 5. privilege_log_entries — the log as data. Every withheld document
--    behind a privilege objection gets a row; an objection with
--    privilege_log_required and no rows is a visible, countable gap.
-- ---------------------------------------------------------------------

CREATE TABLE privilege_log_entries (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  objection_id  bigint REFERENCES discovery_objections(id),
  request_id    bigint REFERENCES discovery_requests(id),
  doc_date      date,
  author        text,
  recipients    text,
  description   text,       -- as described in the log (the doc itself is withheld)
  privilege_asserted text NOT NULL,  -- attorney_client | work_product | other
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX privilege_log_case_idx ON privilege_log_entries (brain_case_id);

-- ---------------------------------------------------------------------
-- 6. discovery_followups — the dispute lifecycle. A deficient response
--    becomes a deficiency notice, a conferral, a motion to compel
--    (its own workspace), an order — each step a row, each artifact a
--    document, each outcome changing statuses upstream.
-- ---------------------------------------------------------------------

CREATE TYPE followup_kind AS ENUM (
  'deficiency_notice','conferral','meet_and_confer_letter',
  'motion_to_compel','order','supplementation','protective_order'
);

CREATE TABLE discovery_followups (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  set_id          bigint REFERENCES discovery_sets(id),
  request_id      bigint REFERENCES discovery_requests(id),  -- null = set-wide
  kind            followup_kind NOT NULL,
  occurred_on     date,
  summary         text,
  document_id     bigint REFERENCES brain_documents(id),  -- the letter/motion/order
  workspace_id    bigint REFERENCES workspaces(id),       -- e.g. the MTC workspace
  outcome         text,   -- 'supplement by Nov 18' | 'motion granted in part' | ...
  new_due_date    date,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX discovery_followups_idx ON discovery_followups (brain_case_id, kind, occurred_on);

COMMIT;

-- =====================================================================
-- Worked example (SnatchMasters, 2026-11-04, as rows):
--   discovery_sets: 'Plaintiff''s First Set', served_by_us, served
--     2026-04-08, instruments RFA,ROG,RFP.
--   discovery_requests: Rog 22 (gap: no default evidence; element I-3;
--     purpose: negate_element/identify_document).
--   discovery_responses: Rog 22 -> kind 'production_reference',
--     verbatim 'see documents', verified=false; First Production rows
--     in response_documents: NONE linkable -> the evaluation
--     assessment records 'deficient — reference resolves to nothing',
--     which is precisely the conferral letter's first demand.
--   discovery_objections: GO 3 (set-wide privilege, no log) ->
--     privilege_log_entries count = 0 -> visible gap.
--   discovery_followups: conferral letter (kind 'conferral',
--     outcome 'supplement by Wed Nov 18, 2026'), document = the draft
--     once sent; if unresolved, a motion_to_compel row + workspace.
--   RFA 14's response -> kind 'admission', fact_id -> the 3-5 a.m.
--     fact (provenance 'admission'), which element_facts already maps
--     to element I-2. Chain closed: gap -> request -> response ->
--     fact -> element, every hop a row.
--
-- Deliberately NOT here: deposition transcripts as documents (they are
-- brain_documents of type 'transcript'; testimony facts cite page/line
-- via source_ref), third-party subpoenas (requests with direction +
-- a non-party responding party cover them), and ESI protocol metadata
-- (belongs on the set as jsonb if a case ever needs it — noted, not
-- modeled).
-- =====================================================================
