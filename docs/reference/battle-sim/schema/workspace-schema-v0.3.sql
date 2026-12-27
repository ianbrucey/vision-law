-- =====================================================================
-- Vision Law / Brain (Battle-Sim) — WORKSPACE + ARGUMENTS SCHEMA v0.3
-- (DRAFT, 2026-11-04) — extends v0.1 + v0.2 (apply in order).
-- =====================================================================
-- Two structural additions, both recovered from Ian's War Room v1 and
-- confirmed with him 2026-11-04:
--
-- 1. TASK WORKSPACES. In v1, drafting work happened in per-task
--    workspaces (workspaces/{ws}/WORKSPACE.json: objective,
--    active_focus, strategies[], outlines[], drafts[]) under the case
--    folder's primary context. The case model is the war; a workspace
--    is one battle. A response to a motion gets its own workspace, its
--    own Battle-Sim runs, its own outline and drafts — a motion three
--    weeks later gets a NEW workspace over the SAME case model.
--    Nothing about a task is smeared across the primary record:
--    task work carries a workspace stamp; the canonical case state is
--    what has no stamp (plus everything in claims/elements/facts/law).
--
-- 2. ARGUMENTS. A pleading decomposes into claims and elements; a
--    MOTION decomposes into ARGUMENTS and premises — a different
--    structure, handled by v1's defensive-strategy protocol
--    ("Responding to motions by systematically analyzing and rebutting
--    attacks"): the motion is split into ATTACKS (ATTACKS.json), each
--    attack analyzed per-attack (EVIDENCE_ANALYSIS, analysis,
--    counter_requirements), then consolidated (analysis summary +
--    gap analysis) before outlining.
--    This schema keeps ONE predicate engine for both shapes:
--      * `arguments` — a contention, its governing standard, its burden.
--      * its PREMISES are `elements` rows parented to the argument
--        instead of a claim (elements generalize; see ALTERs below).
--      * our rebuttal is an argument too, linked by rebuts_argument_id;
--        its premises are v1's "counter-requirements" — what we must
--        establish to defeat the attack.
--    Defeating a motion = defeating ANY argument marked necessary to
--    the relief (OR); winning a claim = satisfying EVERY element
--    (AND). Same machinery, opposite conjunction — that asymmetry is
--    the whole game, and the characterization layer encodes it.
--
-- DRAFT for design review. Not a migration. Nothing has been run.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. workspaces — one container per task/job
-- ---------------------------------------------------------------------

CREATE TYPE workspace_kind AS ENUM (
  'pleading',           -- drafting a complaint/petition (usually the first)
  'response_to_motion', -- opposing a motion (defensive-strategy territory)
  'own_motion',         -- bringing a motion of our own
  'response_to_discovery',
  'discovery_offensive',
  'letter',
  'hearing_prep',
  'appeal',
  'memo',
  'other'
);

CREATE TYPE workspace_status AS ENUM (
  'open','active','blocked','completed','closed','abandoned'
);

CREATE TABLE workspaces (
  id                   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id        bigint NOT NULL REFERENCES brain_cases(id),
  kind                 workspace_kind NOT NULL DEFAULT 'other',
  title                text NOT NULL,     -- 'Opposition to Defendant's Motion to Compel'
  objective            text,              -- what done looks like, in the user's terms
  trigger_document_id  bigint REFERENCES brain_documents(id),
      -- the incoming document that created the job (the motion itself);
      -- null for self-initiated work (our own motion, a letter)
  status               workspace_status NOT NULL DEFAULT 'open',
  active_focus         jsonb NOT NULL DEFAULT '{}',
      -- v1 WORKSPACE.json's active_focus: {type, id, workflow_state}
  position             jsonb NOT NULL DEFAULT '{}',
      -- the TASK compass: where this job stands, what's blocked, next step.
      -- brain_cases.position remains the case compass; Ross loads both.
  due_ref              text,   -- pointer to the calendaring deadline (spec 009
                               -- owns deadlines; the Brain references, never forks)
  created_from         text NOT NULL DEFAULT 'user'
                       CHECK (created_from IN ('user','agent_proposed_user_confirmed','incoming_document')),
  created_at           timestamptz NOT NULL DEFAULT now(),
  closed_at            timestamptz
);
CREATE INDEX workspaces_case_idx ON workspaces (brain_case_id, status);

-- Which components a workspace works on. Claims and arguments stay
-- CANONICAL at case level (the same claim is fought in motion after
-- motion); a workspace LINKS to the ones it engages, with a role.
CREATE TABLE workspace_components (
  id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  workspace_id bigint NOT NULL REFERENCES workspaces(id),
  claim_id     bigint REFERENCES claims(id),
  argument_id  bigint,   -- FK added below, once arguments exists
  role         text NOT NULL DEFAULT 'target'
               CHECK (role IN ('target','support','context','rebuttal')),
  CHECK ((claim_id IS NOT NULL) <> (argument_id IS NOT NULL))
);
-- Surrogate PK on purpose: a composite PK would make claim_id and
-- argument_id implicitly NOT NULL, and then neither a claim-only nor an
-- argument-only link could ever be inserted. Uniqueness lives in these
-- partial indexes instead (role included, so one component can be
-- engaged in two roles but never twice in the same role).
CREATE UNIQUE INDEX workspace_components_claim_uq
  ON workspace_components (workspace_id, claim_id, role) WHERE claim_id IS NOT NULL;
CREATE UNIQUE INDEX workspace_components_argument_uq
  ON workspace_components (workspace_id, argument_id, role) WHERE argument_id IS NOT NULL;

-- ---------------------------------------------------------------------
-- 2. arguments — the motion shape: contentions with governing
--    standards, burdens, and necessity. Premises live in `elements`.
-- ---------------------------------------------------------------------

CREATE TYPE argument_side AS ENUM ('ours','opponents');
CREATE TYPE argument_necessity AS ENUM (
  'necessary_to_relief',  -- movant loses the motion if this falls
  'alternative',          -- independent path to the same relief
  'supporting'            -- bolsters others; not dispositive alone
);
CREATE TYPE argument_status AS ENUM (
  'open','winning','losing','defeated','sustained','moot','withdrawn'
);

CREATE TABLE arguments (
  id                    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id         bigint NOT NULL REFERENCES brain_cases(id),
  workspace_id          bigint REFERENCES workspaces(id),
      -- the workspace the argument arose in (their motion's workspace,
      -- or ours when we make it); null = case-level standing argument
  side                  argument_side NOT NULL,
  parent_argument_id    bigint REFERENCES arguments(id),  -- arguments nest
  rebuts_argument_id    bigint REFERENCES arguments(id),  -- our answer to theirs
  seq                   int NOT NULL DEFAULT 1,
  title                 text NOT NULL,   -- the contention, as a heading:
                                         -- 'The FDCPA claims fail as a matter of law'
  statement             text,            -- the argument in a paragraph
  kind                  text NOT NULL DEFAULT 'merits'
                        CHECK (kind IN ('merits','procedural','evidentiary','standard','jurisdictional')),
  standard_authority_id bigint REFERENCES authorities(id),
      -- the GOVERNING STANDARD (e.g. the summary-judgment standard, the
      -- plausibility standard) — the motion-world analogue of an
      -- element's defining authority; fetched, never recalled
  burden_party          burden_party NOT NULL,
      -- on a motion, the MOVANT carries the burden — and the movant is
      -- the opponent in a response workspace but US in an own-motion
      -- workspace, so there is deliberately NO default: the burden is
      -- entered, never assumed
  necessity             argument_necessity NOT NULL DEFAULT 'necessary_to_relief',
  relief_sought         text,            -- for motions: what the movant asks the court to do
  status                argument_status NOT NULL DEFAULT 'open',
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX arguments_case_idx ON arguments (brain_case_id, side, status);
CREATE INDEX arguments_workspace_idx ON arguments (workspace_id);

ALTER TABLE workspace_components
  ADD CONSTRAINT workspace_components_argument_fk
  FOREIGN KEY (argument_id) REFERENCES arguments(id);

-- ---------------------------------------------------------------------
-- 3. elements generalize: a predicate belongs to a CLAIM (an element)
--    or to an ARGUMENT (a premise) — exactly one parent. Everything
--    downstream (element_facts, element_authorities, assessments,
--    thresholds, burden machinery) now serves motions unchanged.
-- ---------------------------------------------------------------------

ALTER TABLE elements
  ADD COLUMN argument_id bigint REFERENCES arguments(id);
ALTER TABLE elements ALTER COLUMN claim_id DROP NOT NULL;
ALTER TABLE elements
  ADD CONSTRAINT elements_exactly_one_parent
  CHECK ((claim_id IS NOT NULL) <> (argument_id IS NOT NULL));
CREATE INDEX elements_argument_idx ON elements (argument_id);
-- v0.1's UNIQUE (claim_id, seq) cannot police argument premises (NULLs
-- are distinct in a unique index), so argument-parented rows get their
-- own partial unique index:
CREATE UNIQUE INDEX elements_argument_seq_uq
  ON elements (argument_id, seq) WHERE argument_id IS NOT NULL;

-- ---------------------------------------------------------------------
-- 4. Scoping: task work carries its workspace stamp.
--    NULL workspace_id = canonical case-level record.
-- ---------------------------------------------------------------------

ALTER TABLE characterizations
  ADD COLUMN workspace_id bigint REFERENCES workspaces(id),
  ADD COLUMN argument_id  bigint REFERENCES arguments(id);
      -- a Battle-Sim run now scores: a claim (case-level), OR an
      -- argument (motion-level), usually inside a workspace.
ALTER TABLE characterizations ALTER COLUMN claim_id DROP NOT NULL;
ALTER TABLE characterizations
  ADD CONSTRAINT characterizations_exactly_one_subject
  CHECK ((claim_id IS NOT NULL) <> (argument_id IS NOT NULL));
-- Same NULL caveat as elements: v0.1's UNIQUE (claim_id, version) does
-- not constrain argument runs; this partial index does:
CREATE UNIQUE INDEX characterizations_argument_version_uq
  ON characterizations (argument_id, version) WHERE argument_id IS NOT NULL;

ALTER TABLE assessments  ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE gaps         ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE checkpoints  ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE outlines     ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE drafts       ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE discovery_requests
                         ADD COLUMN workspace_id bigint REFERENCES workspaces(id);
ALTER TABLE facts
  ADD COLUMN discovered_in_workspace_id bigint REFERENCES workspaces(id);
      -- facts stay CASE-LEVEL (the primary model), but remember which
      -- job's work surfaced them — provenance for facts, too.
ALTER TABLE opponent_assertions
  ADD COLUMN argument_id bigint REFERENCES arguments(id);
      -- their filing's assertion, tied to the attack it belongs to.
ALTER TABLE brain_events
  ADD COLUMN workspace_id bigint REFERENCES workspaces(id);

COMMIT;

-- =====================================================================
-- The task protocol this schema assumes (v1 lineage, for the workflow
-- docs to formalize): a workspace runs its own loop over the shared
-- case model — read the trigger document -> dissect it into arguments
-- (defensive) or select claims (offensive) -> fetch standards/law ->
-- map facts to premises -> Battle-Sim runs (arguments scored with the
-- OR rule, claims with the AND rule) -> consolidated analysis + gap
-- analysis -> outline -> draft -> four verification passes -> the
-- product leaves the building under the user's hand; durable learning
-- (new facts, new law, resolved gaps) is already in the case model
-- because it was written there, stamped, all along.
--
-- Deliberate deviation from v1, flagged for Ian: v1 scoped CLAIMS to
-- strategies inside workspaces; here claims/arguments are canonical at
-- case level and workspaces link to them — because the same claim is
-- re-fought across many motions, and the primary model must hold it
-- exactly once. If that reads wrong against practice, say so and this
-- changes.
-- =====================================================================
