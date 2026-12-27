-- =====================================================================
-- Vision Law / Brain (Battle-Sim) — DISCOVERY REQUEST POSITION LINKS
-- v0.5 ADDENDUM (DRAFT, 2026-11-05) — extends v0.1 + v0.2 + v0.3 + v0.4.
-- Directed by Ian, 2026-11-05, out of reading the SnatchMasters Count I
-- discovery reference and conferral draft by hand.
-- =====================================================================
-- THE PRINCIPLE: every discovery request carries an explicit link to
-- the claim or defense it serves, the element it bears on, the role it
-- plays, and a free-text RATIONALE — why this question was asked.
--
-- WHY THIS EXISTS (the paralegal workflow): discovery does not arrive
-- with its meaning attached. A set lands as 50+ numbered questions, and
-- the strategic value of most of them is invisible until someone
-- reconstructs the case theory around them — a reconstruction that
-- usually lives in one person's head, or in a memo nobody re-reads.
-- When these tables are the app, an attorney or paralegal reading
-- discovery sees the context IN PLACE, on the request itself:
-- "Rog 22 -> Count I, element I-3 (justification); rationale: the
-- credentials request — the assignment page came back blank." The
-- request explains itself; the case theory is a property of the
-- record, not of whoever happens to remember it.
--
-- THE UNKNOWN STATE IS THE POINT: incoming discovery routinely
-- arrives BEFORE its strategic value is understood — sometimes before
-- the claims and defenses are even fully mapped. So the link is a
-- first-class tracking property that exists FROM INTAKE, whether or
-- not the purpose is known yet:
--
--   * At load, every request gets link row(s). Purpose not yet
--     understood -> link_status 'unknown', claim/argument NULL,
--     rationale NULL. The row exists; the gap is VISIBLE.
--   * 'unknown' rows are a WORK QUEUE, not a data failure: the count
--     of unknown-purpose requests in a set is a triage number.
--   * Status upgrades require a SOURCED basis (structure-first rule):
--       inferred    — the purpose is read off the request's own text;
--                     provenance must say so.
--       established — a document, a drafting decision, or a recorded
--                     Layer 1 assessment states the purpose;
--                     source_ref is REQUIRED (CHECK-enforced).
--   * A rationale is NEVER invented to fill the column. A blank
--     rationale with status 'unknown' is honest data; a fluent
--     rationale with no source is contamination. (Same rule as
--     authorities without operative quotations, facts without
--     source_ref: the schema refuses, so the agent can't drift.)
--
-- WHO FILLS THEM IN, WHEN:
--   * OUTGOING discovery (we draft it): the drafter knows the purpose
--     in the same pass that writes the request — links are born
--     'established', rationale citing the gap/element that motivated
--     the request.
--   * INCOMING discovery (served on us): intake creates 'unknown'
--     rows; the first-review / claims-anatomy pass works the queue
--     and upgrades them. Supplements and new productions re-open the
--     queue for the affected requests only.
--
-- WHO CONSUMES THEM:
--   * GAP PRICING reads the rationale: a missing answer costs in
--     proportion to what the question was FOR.
--   * Battle-Sim center-of-gravity rollups aggregate ESTABLISHED
--     links only. Inferred links display to humans with their status
--     shown; unknown links display as the open queue. Neither is ever
--     silently counted as structure.
--   * Conferral and motion drafting quote rationale + link_status the
--     way they quote response_kind today.
--
-- RELATION TO v0.4: discovery_requests already carries element_id,
-- gap_id, fact_id and a purpose ENUM (prove_element, damages, ...) —
-- the single-target ancestors of this table. They stay (the primary
-- target, cheap to slice). This table generalizes: a request can
-- serve SEVERAL positions at once (prove our element AND test their
-- defense), carries the free-text rationale the enum cannot, and
-- tracks how well the link itself is known. Where they disagree, the
-- current established link rows are authoritative for position
-- context; element_id remains the primary element pointer.
--
-- Direction is symmetric, as in v0.4: links describe requests in sets
-- we served and sets served on us alike. For incoming sets the linked
-- positions are usually THEIR claims/defenses (claims side field) —
-- the anatomy pass maps what each question is fishing for.
--
-- PROOF AT SMALL SCALE (same day): the SnatchMasters analysis DB
-- (~/workspace/documents/snatchmasters-eval-20261021/discovery-db/)
-- implements this construct in SQLite as `positions` +
-- `request_position_links`, backfilled for all 57 requests from the
-- claims map, anatomy matrix, and Count I reference: 82 link rows —
-- 55 established, 26 inferred, 1 unknown. The unknown row (a training
-- interrogatory no source document ever explained) is the design
-- working as intended, not a backfill failure.
--
-- DRAFT for design review. Not a migration. Nothing has been run.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. The link status vocabulary.
-- ---------------------------------------------------------------------

CREATE TYPE link_status AS ENUM ('established','inferred','unknown');

-- ---------------------------------------------------------------------
-- 2. discovery_request_positions — request <-> claim/defense links.
--    A "position" is a claims row (kind claim / counterclaim /
--    affirmative_defense / gate) or, in a motion battle, an arguments
--    row — the two component kinds the Brain already has. There is
--    deliberately NO separate positions table: links point at the
--    real components, so a rollup over links IS a rollup over the
--    battlefield.
--
--    Rows are versioned like responses (is_current / supersedes_id):
--    a status upgrade supersedes the row it upgrades; the history —
--    including that a purpose was once unknown — stays on the record.
-- ---------------------------------------------------------------------

CREATE TABLE discovery_request_positions (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  request_id    bigint NOT NULL REFERENCES discovery_requests(id),
  claim_id      bigint REFERENCES claims(id),      -- the position served,
  argument_id   bigint REFERENCES arguments(id),   -- exactly one of these
                                                   -- — or neither (unknown)
  element_id    bigint REFERENCES elements(id),    -- the element it bears on
                                                   -- (a premise, for arguments);
                                                   -- NULL where no element
                                                   -- mapping is grounded
  link_role     text CHECK (link_role IN
                  ('proves','negates','tests','context')),
      -- proves: builds the position · negates: undercuts the opposing
      -- fact the position needs · tests: probes an opposing position
      -- (most defense links) · context: background/foundation
  rationale     text,          -- why this request was asked, in words.
                               -- NULL only when link_status='unknown'.
  link_status   link_status NOT NULL DEFAULT 'unknown',
  source_ref    jsonb,         -- the sourced basis for an upgrade:
                               -- {document_id, page} | {assessment_id} |
                               -- {decision: 'user-confirmed <date>'} |
                               -- {request_text: true} for inferred.
                               -- REQUIRED when status='established'.
  created_by    text NOT NULL, -- agent/skill or user id (brain_events actor rules)
  is_current    boolean NOT NULL DEFAULT true,
  supersedes_id bigint REFERENCES discovery_request_positions(id),
  created_at    timestamptz NOT NULL DEFAULT now(),

  -- The unknown-state rule, enforced — the property exists even when
  -- the purpose doesn't, and it cannot half-exist:
  CHECK (link_status <> 'unknown'
         OR (claim_id IS NULL AND argument_id IS NULL
             AND element_id IS NULL AND link_role IS NULL
             AND rationale IS NULL)),
  CHECK (link_status = 'unknown'
         OR ((claim_id IS NOT NULL) <> (argument_id IS NOT NULL))),
  CHECK (link_status <> 'established' OR source_ref IS NOT NULL)
);
CREATE INDEX drp_request_idx ON discovery_request_positions (request_id, is_current);
CREATE INDEX drp_claim_idx   ON discovery_request_positions (claim_id, link_status)
  WHERE is_current;
CREATE INDEX drp_case_queue_idx ON discovery_request_positions (brain_case_id, link_status)
  WHERE is_current;  -- the triage queue is one indexed scan

-- At most one CURRENT link per (request, position) pair; a request may
-- still carry several current links (several positions) plus its
-- unknown row is superseded the moment any real link is established.
CREATE UNIQUE INDEX drp_current_pair_uq ON discovery_request_positions
  (request_id, claim_id) WHERE is_current AND claim_id IS NOT NULL;
CREATE UNIQUE INDEX drp_current_arg_uq ON discovery_request_positions
  (request_id, argument_id) WHERE is_current AND argument_id IS NOT NULL;

COMMIT;

-- =====================================================================
-- Intake rule (tool-layer law, stated here so builders implement it):
--   1. Loading a discovery set creates, for each request with no
--      current link rows, exactly one link row: status 'unknown',
--      all target fields NULL, rationale NULL.
--   2. No tool writes a rationale without setting link_status and
--      source_ref in the same write. 'established' without source_ref
--      is rejected by CHECK; 'inferred' requires source_ref
--      {request_text: true} or a named note — provenance by shape.
--   3. Upgrades supersede (is_current=false on the old row,
--      supersedes_id set on the new), and every upgrade lands in
--      brain_events (event_type 'request_link_status_changed').
--   4. A request counts as "purpose known" when it has >= 1 current
--      non-unknown link; the unknown row is then superseded, not
--      deleted — the record keeps that it was once unknown, and when
--      it stopped being unknown.
--
-- Worked example (SnatchMasters, matching the SQLite backfill):
--   Rog 22 -> claims(Count I), element I-3, role 'proves',
--     rationale 'The credentials request: every document Westlake
--     gave to establish its authority — if none, state that fact.
--     The produced contract''s assignment page is blank.',
--     status 'established',
--     source_ref {document: 'count1-discovery-reference-2026-11-04',
--                 section: 'A1'}.
--   Rog 22 -> claims(Defendant's justification defense), role 'tests',
--     rationale 'GO 9 asserts the contract was assigned to Westlake;
--     this request makes Defendant produce the assignment it asserts.',
--     status 'established'.
--   Rog 7 (training) -> one row, status 'unknown', everything else
--     NULL. No source document ever said what it was for; the queue
--     shows it until a human who knows fills it in.
--
-- Deliberately NOT here: auto-inference of links by an agent at load
-- (intake rows are 'unknown' even when the purpose looks obvious —
-- obviousness is how invented rationales get in; an agent MAY propose
-- an upgrade as a Layer 1 assessment, which a human confirms into
-- 'established', or which stands as 'inferred' with its provenance),
-- and any confidence score on links (three states are the vocabulary;
-- bands-not-numbers applies to credence, and vagueness-by-score would
-- be worse here).
-- =====================================================================
