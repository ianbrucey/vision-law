-- =====================================================================
-- Vision Law / Brain (Battle-Sim) — DECISIONS APPLIED v0.5
-- (DRAFT, 2026-11-04) — extends v0.1..v0.4 (apply in order).
-- =====================================================================
-- This file applies the decisions Ian made on the evening of
-- 2026-11-04. Two principles run through all of them, in his words:
--   * TRACEABILITY — "we want to be able to reason backwards and trace
--     how we came to a particular conclusion, or why a draft says what
--     it says." When a design choice supports tracing, it wins.
--   * EACH DOCUMENT IS ITS OWN BATTLE — a pleading is one battle, a
--     motion to dismiss is another, and the components being fought
--     over live in the battle (workspace) that fights them.
--
-- Decisions applied here:
--   D1 (Q1) Drafts trace to the components they answer/advance.
--   D2 (Q2) Consolidated outputs are STORED SNAPSHOTS, not generated
--           views (derived from the traceability principle: a view
--           recomputes and changes as the case changes; a snapshot is
--           the fixed record of what the analysis said, when it said
--           it — quotable, auditable, citable in a conferral letter).
--   D3 (Q3) Claims and arguments are WORKSPACE-LEVEL items (v1's
--           arrangement, restored over v0.3's deviation). The case
--           level holds the shared record: facts, documents, law,
--           parties, narrative. Cross-battle continuity is a lineage
--           link, not a shared row.
--   D4 (Q5 / O-M2) The judge layer gets REAL STRUCTURE — decision
--           points and branches as tables — because branches are how
--           discretion enters the computation, and every branch's
--           effects must be traceable. Branches NEVER carry a
--           probability (doctrine unchanged); a run is computed per
--           branch and reported per branch.
-- Documentation-only decisions (no DDL; recorded in README + map):
--   D5 (Q4 / O-M1) Credence is stored numerically but DISPLAYED as
--           plain-language bands — the users are legal professionals
--           and pro se litigants, not engineers; no raw numbers in UI.
--   D6 (Q13 / O-12-5) Battle-Sim is JURISDICTION-AGNOSTIC from day
--           one. Nothing in any schema file is Georgia-shaped; forum
--           lives in brain_cases.forum and authority weight is
--           forum-relative (already the design).
--
-- DRAFT for design review. Not a migration. Nothing has been run.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- D3. Components live in their battle.
-- claims gain the workspace that owns them + a lineage link; the
-- v0.3 link table is retired — ownership replaces engagement.
-- ---------------------------------------------------------------------

ALTER TABLE claims
  ADD COLUMN workspace_id    bigint REFERENCES workspaces(id),
  ADD COLUMN same_as_claim_id bigint REFERENCES claims(id);
      -- same_as_claim_id: this battle's instance of a claim first
      -- fought in an earlier workspace (pleading -> MSJ opposition).
      -- The chain IS the claim's history across the case: traceable,
      -- without pretending two battles' postures are one row.
CREATE INDEX claims_workspace_idx ON claims (workspace_id);

-- arguments.workspace_id already exists (v0.3) and is now read the
-- same way: the argument's home battle. (Both stay nullable in DDL —
-- a component proposed before its workspace opens is legitimate —
-- but the convention is: enrolled components have a workspace.)

DROP TABLE workspace_components;
-- Superseded by direct ownership above. A workspace's components are
-- now queried by workspace_id on claims/arguments themselves.

-- ---------------------------------------------------------------------
-- D1. Draft traceability: what a draft answers, and what it advances.
-- ---------------------------------------------------------------------

ALTER TABLE outlines
  ADD COLUMN argument_id bigint REFERENCES arguments(id);
      -- an outline's primary subject may be an argument (a response
      -- brief) as well as a claim (v0.2 already had claim_id)

CREATE TABLE draft_targets (
  id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  draft_id    bigint NOT NULL REFERENCES drafts(id),
  claim_id    bigint REFERENCES claims(id),
  argument_id bigint REFERENCES arguments(id),
  role        text NOT NULL DEFAULT 'answers'
              CHECK (role IN ('answers','advances','supports')),
  CHECK ((claim_id IS NOT NULL) <> (argument_id IS NOT NULL))
);
-- Surrogate PK for the same reason as workspace_components (v0.3 fix):
-- a composite PK over nullable component columns would forbid the
-- very rows the table exists for. Uniqueness via partial indexes:
CREATE UNIQUE INDEX draft_targets_claim_uq
  ON draft_targets (draft_id, claim_id, role) WHERE claim_id IS NOT NULL;
CREATE UNIQUE INDEX draft_targets_argument_uq
  ON draft_targets (draft_id, argument_id, role) WHERE argument_id IS NOT NULL;
-- Every section of a filed document can now be walked backwards:
-- draft -> target argument -> its premises -> the facts and
-- assessments under them -> the characterization run that priced
-- them. That chain is the answer to 'why does it say that?'

-- ---------------------------------------------------------------------
-- D2. Consolidated outputs: stored snapshots.
-- A workspace can freeze its consolidated analysis / gap analysis
-- (v1's CONSOLIDATED_ANALYSIS_SUMMARY + GAP_ANALYSIS) as a row:
-- generated from the live model at a moment, then IMMUTABLE — the
-- record of what Ross's analysis said on that date, citable as-is.
-- ---------------------------------------------------------------------

CREATE TYPE workspace_output_kind AS ENUM (
  'consolidated_analysis','gap_analysis','battle_summary','custom'
);

CREATE TABLE workspace_outputs (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  workspace_id  bigint NOT NULL REFERENCES workspaces(id),
  kind          workspace_output_kind NOT NULL,
  title         text,
  payload       jsonb NOT NULL DEFAULT '{}',  -- the frozen content
  inputs_hash   text NOT NULL,   -- the model state it was frozen from
  generated_by  text NOT NULL,   -- agent/skill or service + version
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX workspace_outputs_idx ON workspace_outputs (workspace_id, kind);

-- ---------------------------------------------------------------------
-- D4. The judge layer: decision points and branches.
-- A decision point is a place where a human with discretion (usually
-- the judge) chooses, and the choice moves the battlefield. Each
-- branch states its EFFECTS on named components as structured data,
-- and the record-building moves that argue for a branch are gaps
-- (priced, assigned, tracked like every other gap).
-- ---------------------------------------------------------------------

CREATE TYPE decision_point_status AS ENUM ('open','decided','moot');

CREATE TABLE decision_points (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  workspace_id    bigint REFERENCES workspaces(id),
  title           text NOT NULL,   -- 'Whether the court finds a genuine dispute on default'
  question        text NOT NULL,   -- the discretionary question, stated plainly
  deciding_actor  text,            -- judge name / 'the court' / agency
  context         text,            -- the motion or hearing where it will be decided
  status          decision_point_status NOT NULL DEFAULT 'open',
  decided_branch_id bigint,        -- FK added below
  decided_on      date,
  decision_ref    jsonb NOT NULL DEFAULT '{}',  -- {document_id, order date} once ruled
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX decision_points_case_idx ON decision_points (brain_case_id, status);

CREATE TABLE decision_branches (
  id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  decision_point_id bigint NOT NULL REFERENCES decision_points(id),
  label             text NOT NULL,   -- 'Granted' / 'Denied' / 'Granted in part'
  description       text,
  effects           jsonb NOT NULL DEFAULT '[]',
      -- [{component_type: 'element'|'claim'|'argument', component_id,
      --   effect: 'satisfied'|'failed'|'moot'|'opened'}] — what this
      -- ruling DOES to the battlefield, as data, not prose
  created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX decision_branches_point_idx ON decision_branches (decision_point_id);

ALTER TABLE decision_points
  ADD CONSTRAINT decision_points_decided_branch_fk
  FOREIGN KEY (decided_branch_id) REFERENCES decision_branches(id);

-- Record-building moves are gaps aimed at a branch:
ALTER TABLE gaps
  ADD COLUMN decision_branch_id bigint REFERENCES decision_branches(id);

-- Simulation reports per branch: a characterization run may assume
-- one branch of one decision point. (Runs that assume several branch
-- combinations chain via inputs referencing the parent run.)
ALTER TABLE characterizations
  ADD COLUMN decision_branch_id bigint REFERENCES decision_branches(id);

COMMIT;

-- =====================================================================
-- Still open after v0.5 (Ian's, unanswered 2026-11-04 — not defaults,
-- just not yet decided): O-12-1 research sources at launch; O-12-2
-- runtime; O-M3 posture modes in v1; O-M4 dedicated simulations table
-- vs characterization reuse (practice currently reuses); O-M5
-- confidentiality inheritance + gray-zone hard rule confirmations;
-- O-12-3 gate enforcement locus; O-12-4 which checkpoints hard-block.
-- =====================================================================
