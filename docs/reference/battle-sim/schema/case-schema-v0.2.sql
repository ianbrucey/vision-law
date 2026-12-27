-- =====================================================================
-- Vision Law / Brain (Battle-Sim) — CASE SCHEMA v0.2 (DRAFT, 2026-11-04)
-- =====================================================================
-- EXTENDS claims-schema-v0.1.sql (apply that first). v0.1 modeled the
-- battlefield itself: claims, elements, authorities, facts, assessments,
-- characterizations, gaps, discovery. This file models everything else
-- Ross stores about a case:
--
--   A. Enrichments to v0.1 tables (case stance; claim parties/decisions)
--   B. parties            — who everyone in the case is
--   C. documents & evidence — the record itself: classification, tags,
--        per-document analysis, searchable chunks, admissibility
--   D. narratives         — the client's own words, verbatim, forever
--   E. case_summaries     — the versioned orientation brief
--   F. opponent_assertions — the dissection track (their filings, atomized)
--   G. outlines, drafts, verification_passes — what Battle-Sim produces
--   H. checkpoints        — every human decision, recorded under a name
--
-- Same rules as v0.1: PostgreSQL is the only store; JSONB payloads in
-- typed tables; provenance or it doesn't exist; supersede, never edit;
-- the append-only brain_events log (v0.1) records every change here too.
-- DRAFT for design review. Not a migration. Nothing has been run.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- A. Enrichments to v0.1
-- ---------------------------------------------------------------------

CREATE TYPE case_stance AS ENUM ('unset','offensive','defensive','mixed');

ALTER TABLE brain_cases
  ADD COLUMN stance           case_stance NOT NULL DEFAULT 'unset',
  ADD COLUMN position_summary text;   -- <= ~150 words, regenerated at stage changes;
                                      -- the human-readable face of `position`

-- ---------------------------------------------------------------------
-- B. parties — every person/org in the case, once, with a role.
-- Claims and documents point here instead of repeating names as text.
-- ---------------------------------------------------------------------

CREATE TYPE party_type AS ENUM ('person','organization','court','agency');
CREATE TYPE party_role AS ENUM (
  'client','co_counsel','opposing_party','opposing_counsel',
  'witness','judge','expert','insurer','other'
);
CREATE TYPE party_side AS ENUM ('ours','opponents','neutral','unknown');

CREATE TABLE parties (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  name          text NOT NULL,
  party_type    party_type NOT NULL DEFAULT 'person',
  role          party_role NOT NULL DEFAULT 'other',
  side          party_side NOT NULL DEFAULT 'unknown',
  contact       jsonb NOT NULL DEFAULT '{}',  -- email/phone/address, as the case needs
  notes         text,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX parties_case_idx ON parties (brain_case_id, role);

ALTER TABLE claims
  ADD COLUMN party_from_id    bigint REFERENCES parties(id),
  ADD COLUMN party_against_id bigint REFERENCES parties(id),
  ADD COLUMN decision_note    text,   -- why held/dropped/enrolled, in the user's words
  ADD COLUMN created_from     text NOT NULL DEFAULT 'agent_proposed_user_confirmed'
             CHECK (created_from IN ('user','agent_proposed_user_confirmed'));

-- ---------------------------------------------------------------------
-- C. Documents & evidence
-- The FILES themselves live in Vision Law's document store (spec 007:
-- the `documents` table + object storage + OCR/extraction pipeline).
-- brain_documents is the Brain's layer over each file: what it is,
-- what it says, what it touches. This is the row Ross actually reads.
-- ---------------------------------------------------------------------

CREATE TYPE brain_doc_type AS ENUM (
  'pleading','motion','brief','letter','email','message_thread',
  'contract','financial_record','photo','report','court_order',
  'discovery_request','discovery_response','production','transcript','other'
);
CREATE TYPE parse_status AS ENUM ('pending','extracted','failed');

CREATE TABLE brain_documents (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  document_id     bigint NOT NULL REFERENCES documents(id),  -- spec 007 table
  title           text NOT NULL,
  description     text,
  doc_type        brain_doc_type NOT NULL DEFAULT 'other',
  doc_date        date,                       -- the date ON the document
  author_party_id bigint REFERENCES parties(id),
  recipient_party_id bigint REFERENCES parties(id),
  obtained_via    text,        -- 'client upload' | 'opponent production' | 'court filing' | ...
  bates_range     text,        -- e.g. 'SM-000087–000102' when produced by an opponent
  page_count      int,
  parse_status    parse_status NOT NULL DEFAULT 'pending',
  analysis        jsonb NOT NULL DEFAULT '{}',
      -- per-document analysis, written at arrival (the-process Stage 1):
      -- { summary, key_points[], claims_touched[], people_mentioned[],
      --   dates_mentioned[], conflicts_flagged[] }
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX brain_documents_case_idx ON brain_documents (brain_case_id, doc_type);

-- Tags: the finding system. A tag always says what KIND of tag it is,
-- so "the March motion" and "everything about the Tacoma" are queries,
-- not memories.
CREATE TABLE document_tags (
  brain_document_id bigint NOT NULL REFERENCES brain_documents(id),
  tag               text NOT NULL,
  tag_kind          text NOT NULL DEFAULT 'subject'
                    CHECK (tag_kind IN ('party','subject','claim','element','date','custom')),
  created_by        text NOT NULL DEFAULT 'agent',  -- agent | user id
  created_at        timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (brain_document_id, tag, tag_kind)
);

-- Chunks: the retrieval unit. Extracted text is split into page-anchored
-- chunks; each chunk carries BOTH a full-text vector (exact words,
-- names, citations) and an embedding (meaning). Retrieval is hybrid —
-- see schema-map.md § Storage & retrieval.
CREATE EXTENSION IF NOT EXISTS vector;   -- pgvector; already in visionlaw-pg

CREATE TABLE document_chunks (
  id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_document_id bigint NOT NULL REFERENCES brain_documents(id),
  seq               int NOT NULL,
  page_from         int,
  page_to           int,
  text              text NOT NULL,
  search_vector     tsvector GENERATED ALWAYS AS (to_tsvector('english', text)) STORED,
  embedding         vector(1536),   -- dimension follows the embedding model in use
  created_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (brain_document_id, seq)
);
CREATE INDEX document_chunks_fts_idx  ON document_chunks USING gin (search_vector);
CREATE INDEX document_chunks_emb_idx  ON document_chunks USING hnsw (embedding vector_cosine_ops);

-- Evidence: a document (or testimony, or a thing) OFFERED as proof.
-- Admissibility is a state, not an assumption — and when an item is
-- excluded, the facts it supported cascade toward UNKNOWN (battlefield
-- model § evidence). Evidence is what facts cite as their ground.
CREATE TYPE admissibility_state AS ENUM ('untested','admitted','challenged','excluded');

CREATE TABLE evidence_items (
  id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id     bigint NOT NULL REFERENCES brain_cases(id),
  brain_document_id bigint REFERENCES brain_documents(id),  -- null for testimony/physical
  label             text NOT NULL,        -- 'Ex. C — Order To Repossess'
  description       text,
  kind              text NOT NULL DEFAULT 'document'
                    CHECK (kind IN ('document','testimony','physical','public_record')),
  offered_by        party_side NOT NULL DEFAULT 'ours',
  admissibility     admissibility_state NOT NULL DEFAULT 'untested',
  admissibility_note text,
  created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX evidence_case_idx ON evidence_items (brain_case_id, admissibility);

CREATE TABLE evidence_facts (
  evidence_id bigint NOT NULL REFERENCES evidence_items(id),
  fact_id     bigint NOT NULL REFERENCES facts(id),       -- v0.1 table
  note        text,
  PRIMARY KEY (evidence_id, fact_id)
);

-- ---------------------------------------------------------------------
-- D. narratives — the human's own telling. Stored VERBATIM; the
-- narrative is evidence of what the client says, never a draft to be
-- improved. (Intake rule, the-process Stage 1.)
-- ---------------------------------------------------------------------

CREATE TABLE narratives (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id   bigint NOT NULL REFERENCES brain_cases(id),
  author_party_id bigint REFERENCES parties(id),
  author_name     text,
  kind            text NOT NULL DEFAULT 'client'
                  CHECK (kind IN ('client','attorney','witness','user')),
  body            text NOT NULL,
  recorded_via    text NOT NULL DEFAULT 'typed'
                  CHECK (recorded_via IN ('typed','voice_transcript','interview')),
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX narratives_case_idx ON narratives (brain_case_id);

-- ---------------------------------------------------------------------
-- E. case_summaries — the orientation brief. Versioned; a corrected
-- summary SUPERSEDES, never edits. Holes are written as holes.
-- ---------------------------------------------------------------------

CREATE TABLE case_summaries (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  version       int NOT NULL,
  parties       jsonb NOT NULL DEFAULT '{}',
  chronology    jsonb NOT NULL DEFAULT '[]',
  background    text,
  dispute       text,
  relief_sought text,
  source_refs   jsonb NOT NULL DEFAULT '{}',  -- every section cites its sources
  is_current    boolean NOT NULL DEFAULT true,
  created_by    text NOT NULL DEFAULT 'agent',
  created_at    timestamptz NOT NULL DEFAULT now(),
  UNIQUE (brain_case_id, version)
);

-- ---------------------------------------------------------------------
-- F. opponent_assertions — the dissection track (the-process Stage 15,
-- standing parallel to everything else). Their filings are atomized
-- the same way ours are: assertion, source span, and what it attacks.
-- Their CLAIMS live in `claims` with side='opponents'; this table is
-- the sentence-level record underneath them.
-- ---------------------------------------------------------------------

CREATE TABLE opponent_assertions (
  id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id     bigint NOT NULL REFERENCES brain_cases(id),
  source_document_id bigint NOT NULL REFERENCES brain_documents(id),
  assertion         text NOT NULL,
  span              jsonb NOT NULL DEFAULT '{}',  -- {page, paragraph, quote}
  target_element_id bigint REFERENCES elements(id),  -- the element (ours or theirs) it bears on
  fact_id           bigint REFERENCES facts(id),     -- the fact it creates or contests
  created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX opponent_assertions_case_idx ON opponent_assertions (brain_case_id);

-- ---------------------------------------------------------------------
-- G. Outlines, drafts, verification — Battle-Sim's output side.
-- Drafts are structured JSON blocks rendered to HTML (v1's converged
-- format; drafting spec proper comes later — the storage shape is set
-- now so nothing built before it has to be re-homed).
-- ---------------------------------------------------------------------

CREATE TABLE outlines (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  claim_id      bigint REFERENCES claims(id),
  version       int NOT NULL DEFAULT 1,
  structure     jsonb NOT NULL DEFAULT '{}',  -- sections -> elements/facts/authorities refs
  status        text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','approved','superseded')),
  created_by    text NOT NULL DEFAULT 'agent',
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TYPE draft_kind AS ENUM ('letter','pleading','motion','response','memo','other');

CREATE TABLE drafts (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  outline_id    bigint REFERENCES outlines(id),
  kind          draft_kind NOT NULL DEFAULT 'other',
  title         text NOT NULL,
  blocks        jsonb NOT NULL DEFAULT '[]',  -- the document as typed JSON blocks
  render_ref    text,                          -- pointer to the rendered HTML
  status        text NOT NULL DEFAULT 'drafting'
                CHECK (status IN ('drafting','in_review','verified','final','superseded')),
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);

-- The four verification passes, IN ORDER (the-process Stage 14):
-- citation -> fact -> adversarial -> prose. A severe finding blocks
-- the draft until it is resolved or the user waives it ON THE RECORD.
CREATE TYPE verification_pass_kind AS ENUM ('citation','fact','adversarial','prose');

CREATE TABLE verification_passes (
  id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  draft_id   bigint NOT NULL REFERENCES drafts(id),
  pass       verification_pass_kind NOT NULL,
  status     text NOT NULL DEFAULT 'pending'
             CHECK (status IN ('pending','passed','failed','waived')),
  findings   jsonb NOT NULL DEFAULT '[]',  -- [{severity, location, issue, resolution}]
  run_by     text NOT NULL,                -- agent/skill or service
  run_at     timestamptz NOT NULL DEFAULT now(),
  UNIQUE (draft_id, pass)
);

-- ---------------------------------------------------------------------
-- H. checkpoints — the human's decisions. Every time Ross stops and
-- asks (posture confirmation, gray-zone review, a signature call),
-- the question AND the answer are stored under the decider's name.
-- This is the persistence behind the UI-event standard's cards:
-- an answered card collapses into one of these rows, forever.
-- ---------------------------------------------------------------------

CREATE TABLE checkpoints (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  brain_case_id bigint NOT NULL REFERENCES brain_cases(id),
  stage         brain_stage NOT NULL,
  kind          text NOT NULL DEFAULT 'checkpoint'
                CHECK (kind IN ('checkpoint','choice','confirm_write','value_input','gray_zone_review')),
  prompt        text NOT NULL,
  payload       jsonb NOT NULL DEFAULT '{}',   -- options/context shown to the user
  decision      jsonb,                          -- the answer, once given
  decided_by    text,                           -- user id/name
  status        text NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending','decided','superseded')),
  ui_event_ref  text,                           -- the typed UI event that asked (e.g. checkpoint.v1 id)
  created_at    timestamptz NOT NULL DEFAULT now(),
  decided_at    timestamptz
);
CREATE INDEX checkpoints_case_idx ON checkpoints (brain_case_id, status);

COMMIT;

-- =====================================================================
-- Deliberately still open after v0.2:
--   * O-M4 simulation runs: attack simulations are stored as
--     characterizations (v0.1) computed over adversarial input sets.
--     A dedicated simulations table waits on the run-logistics lock.
--   * Conversations/messages/UI events: the CHAT schema (build step 2)
--     is a separate file — the case record must not depend on any one
--     conversation, and Ross's memory is these tables, not a thread.
--   * Deadlines/dates: calendaring (spec 009) already owns them; the
--     Brain reads them, it does not fork them.
-- =====================================================================
