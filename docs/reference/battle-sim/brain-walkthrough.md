# The Brain at Work — a user-story walkthrough

**What this is:** a design walkthrough for Vision Law's agentic layer (Spec 012), written 2026-10-30. It follows **one fictional case from intake to a filed-ready response** and, at every step, answers four questions: *what is the agent doing, what information is stored, where and in what schema, and which tools/MCP servers does it use?*

**Standing decisions baked in (all [P] proposed, for Ian to confirm or change):**

- **[P] Fresh build.** Nothing is refactored out of the War Room code. V1 contributes *lessons and proven data shapes* only — its JSON schemas (doctrine, fact-inventory, element-map, burden) reappear as database payloads, because the shapes were good and the files were the problem.
- **[P] One database.** PostgreSQL (already Vision Law's store, with pgvector) is the system of record for the entire Brain. No Neo4j: v1's graph relationships become ordinary link tables, and semantic retrieval uses pgvector. One store to back up, secure, and reason about.
- **[P] No file-based case state.** Files caused context bleed in v1 — every stage re-read piles of JSON. In v2, an agent never "reads the case." It asks the database precise questions and gets precise slices. Working artifacts are JSONB payloads in rows, not files in folders.
- **[P] The verdict is computed by code, never by the agent.** The characterization step that decides where a claim stands is a deterministic service (the direct descendant of v1's `kg_characterize_element`). The agent supplies inputs and explains outputs; it does not grade its own work. Scores in the gray zone go to a human.
- **[P] The agent always knows where it is.** Every case carries a **case position** — a small, always-current state record the agent loads before doing anything. This is the answer to "where are we in this case?" and it costs a few hundred tokens, not a folder.

---

## The story

**Dana Whitfield** runs a four-person plaintiff's firm in Atlanta. A new client, **Marcus Bell**, walks in: his former business partner dissolved their logistics company, moved its contracts to a new entity he solely owns, and stopped paying Marcus his share. Dana suspects breach of the operating agreement, breach of fiduciary duty, and fraud. She has a shoebox: the operating agreement, two years of bank statements, a string of emails, the dissolution filing, and Marcus's own account of what happened.

Dana opens Vision Law, creates a matter, and starts the Brain.

---

## Step 0 — The workspace opens

**What happens.** Dana creates the matter (Vision Law already does this — spec 006). The Brain attaches a **brain case** to the matter and generates its **case position**:

```
brain_cases
  id                uuid pk
  matter_id         uuid fk → matters        -- the existing Vision Law matter
  stage             enum: intake | summary | posture | law | elements |
                          research | mapping | characterization |
                          outline | drafting | review | complete
  posture           enum: unset | offensive | defensive | mixed
  jurisdiction      jsonb   -- { court, state, ... } once known
  position_summary  text    -- ≤ ~150 words, regenerated at every stage change
  position          jsonb   -- the compact state (see below)
  updated_at        timestamptz
```

`position` is the agent's compass. At birth it is nearly empty:

```json
{ "stage": "intake",
  "counts": { "documents": 0, "facts": 0, "claims": 0, "elements": 0,
              "elements_supported": 0, "elements_contested": 0,
              "elements_missing": 0, "open_gaps": 0 },
  "next_action": "Collect documents and the client narrative.",
  "blocked_on": null }
```

**Agent's responsibility.** None yet — this is the app. **Tools:** none. **Rule established:** no agent touches this case without loading `case_position` first (via `brain_get_position`, below). That single habit is what replaces v1's context bleed.

---

## Step 1 — Intake: documents in, narrative in

**What happens.** Dana uploads the shoebox (spec 007 ingestion: storage, OCR, text extraction — already built). Then the Brain asks for the piece documents can't provide: **Marcus's narrative**, taken through a short structured interview in the app — *what happened, in your own words; what did the partner say when you confronted him; what do you want out of this?*

**What is stored.**

```
case_documents            -- already exists via spec 007; Brain adds:
  brain_parse_status      enum: pending | extracted | failed
  extracted_text_ref      text  -- pointer to extracted text store

narratives
  id, brain_case_id fk, author, kind (client | attorney | witness),
  body text, created_at
```

**Agent's responsibility (skill: `intake`).** Verify every document extracted cleanly; flag the illegible bank statement page instead of silently skipping it; record the narrative **verbatim** — the narrative is evidence of what the client says, not a summary to be improved. Conflicts noticed between narrative and documents are logged, not resolved.

**Tools/MCP.** App document pipeline (existing). No external MCP.

**Position after Step 1:** `stage: summary`, counts show 14 documents, 1 narrative; `next_action: "Build the case summary."`

---

## Step 2 — Case summary: the case as the system will reason about it

**What happens.** The summary agent reads extracted document text and the narrative in *slices* (per document, then a synthesis pass) and writes a structured summary: parties, chronology, the deal, what went wrong, what's at stake, what Dana is being asked to do.

**What is stored.**

```
case_summaries
  id, brain_case_id fk, version int,
  parties jsonb, chronology jsonb, background text,
  dispute text, relief_sought text,
  source_refs jsonb   -- every section cites the documents/narrative it came from
```

Versioned, because the summary will be wrong in places and Dana's corrections matter — a corrected summary supersedes, never edits in place (same supersede-don't-rewrite discipline as calendaring).

**Agent's responsibility (skill: `case-summary`).** Every assertion carries a source reference. If the chronology has a hole (what happened between the dissolution filing and the new entity's first contract?), the hole is written into the summary as a hole.

**Position:** `stage: posture`.

---

## Step 3 — Posture: what are we trying to do?

**What happens.** Before any law is gathered, Dana confirms the posture with the agent: **offensive**. Intended claims: breach of operating agreement, breach of fiduciary duty, fraud. One contemplated claim — conversion — Dana decides to hold. That decision is recorded too, with her reason.

**What is stored.**

```
claims
  id, brain_case_id fk,
  kind enum: claim | defense | counterclaim,
  name text,                       -- "Breach of fiduciary duty"
  status enum: intended | held | asserted | dismissed | resolved,
  party_from, party_against,
  decision_note text,              -- why held / dropped, in Dana's words
  created_from enum: user | agent_proposed_user_confirmed
```

**Agent's responsibility (skill: `posture`).** Propose, never decide. The agent may suggest claims the facts hint at ("the emails could support a fraud claim — here's why"), but a claim enters the workspace only on Dana's confirmation. **This is a human checkpoint** [P]: the pipeline does not proceed to law research until posture is confirmed.

**Position:** `stage: law`, counts: 3 claims (1 held).

---

## Step 4 — Controlling law: retrieved, never recalled

**What happens.** For each claim, the law agent goes out and *gets* the controlling law: the Georgia LLC Act provisions on member fiduciary duties, the elements Georgia courts require for each claim, the statute of limitations for each. Every proposition is fetched from a source at working time.

**Tools/MCP.**

- **CourtListener MCP** — case law search and full opinion text (the only research backend v1 ever named; reachable today).
- **Licensed-source MCP (future)** — vLex / LexisNexis slot in here when acquired [O-12-1]; the constitution treats unavailability honestly rather than substituting memory.
- **`brain` MCP (internal, new)** — the agent's hands on the database: `brain_get_position`, `brain_search_facts`, `brain_upsert_authority`, `brain_map_element`, etc. Agents never write SQL; the MCP tools enforce the schemas and the provenance rules.

**What is stored.**

```
authorities
  id, brain_case_id fk (nullable — see corpus note),
  kind enum: statute | rule | case | secondary,
  citation text, title text,
  jurisdiction text,
  source text,              -- "CourtListener", url/id at the source
  retrieved_at timestamptz,
  operative_quotation text, -- the exact words relied on, byte-identical
  proposition text,         -- what this authority stands for, in our words
  verified_at timestamptz null  -- set by the verification gate (Step 9)

legal_corpus                -- cross-case cache: an authority verified once
  ...same shape...          -- is reusable by every case, with its source
```

This is v1's `doctrine.json` and its `.sources.json` sidecar, grown into tables: the sidecar's rule — *every proposition has a numbered source and a byte-identical operative quotation* — survives verbatim as a schema constraint.

**Agent's responsibility (skill: `controlling-law`).** If a search returns nothing on point, the workspace records "no authority found — gap," not a confident paragraph from memory. Article I is enforced by the tool layer: `brain_upsert_authority` rejects a proposition with no source.

**Position:** `stage: elements`.

---

## Step 5 — Elements: the claims become math

**What happens.** From the documented law, the elements agent decomposes each claim into the elements Georgia law actually requires, with the definitions courts use, and the burden on each element (who must prove it, to what standard).

**What is stored.**

```
elements
  id, claim_id fk,
  seq int, name text, definition text,
  authority_id fk → authorities,     -- the source that defines this element
  burden_party enum: us | opponent | shared,
  burden_standard text               -- preponderance, clear & convincing...

burden model (from v1's burden.json, as a payload on the claim)
claims.burden_profile jsonb
  { "elements": [ { "element_id": ..., "weight": 0.0-1.0,
                    "sub_factors": [...], "negating_factors": [...] } ] }
```

**Agent's responsibility (skill: `element-mapping`).** Elements come from the authorities in the workspace — if an element can't be tied to a stored authority, it is flagged as un sourced and the pipeline stops at that claim until it is. This is where v1's tombstoned `element-schema-builder` skill gets rewritten properly, informed by its surviving worker agents.

**Position:** `stage: research`, counts: 11 elements across 3 claims.

---

## Step 6 — Research: case law against the elements

**What happens.** The research agent hunts case law *per element and per expected fight*: Georgia cases on whether an LLC member's duty survives dissolution; fraud pleading standards; what damages proof Georgia requires for lost distributions. Favorable and adverse cases both — adverse authority found now is a gift; found by the other side later, it's a wound.

**What is stored.** Research findings land as `authorities` (kind: case) plus linkage:

```
element_authorities
  element_id fk, authority_id fk,
  stance enum: supports | adverse | distinguishes | background,
  note text
```

**Agent's responsibility (skill: `legal-research`).** Search until the element is covered or the gap is documented; record adverse authority with the same care as favorable. No cherry-picking — Article VI's adversary will check the adverse column anyway.

**Position:** `stage: mapping`.

---

## Step 7 — Fact cartography and the fact↔element map

**What happens.** Two passes. First, the fact agent extracts the case's factual assertions from documents and narrative into a **fact inventory** — each fact atomic, dated where datable, and carrying its provenance. Second, the mapping agent lines every element up against the facts.

**What is stored.**

```
facts
  id, brain_case_id fk,
  statement text,                 -- one atomic assertion
  fact_date date null,
  provenance enum: document | narrative | admission | public_record,
  source_ref jsonb,               -- document id + page/paragraph, or narrative id
  reliability enum: established | asserted | hearsay_flagged,
  created_by enum: agent | user

element_facts                     -- the map itself
  element_id fk, fact_id fk,
  effect enum: supports | undermines | context,
  note text

element_status (materialized on elements)
  status enum: supported | contested | missing | not_applicable,
  status_reason text
```

In the story: the fiduciary-duty element *"member refrained from competing with the company"* maps to the new entity's contracts and the dissolution timeline — **supported**. The fraud element *"reliance"* maps to Marcus's narrative but no document — **contested/weak, provenance: narrative only**, and the map says so. One element — written demand before suit, if the operating agreement requires it — has *no fact at all*: **missing**, and it becomes a gap:

```
gaps
  id, brain_case_id fk, element_id fk null,
  kind enum: missing_fact | missing_authority | missing_document |
             unanswered_question,
  description text,
  resolution_path text,     -- "Ask Marcus for the March email thread" /
                            -- "Obtainable in discovery from NewCo's bank"
  status enum: open | resolved | accepted_risk,
  due_context text null     -- e.g. "needed before filing", "discovery"
```

**Agent's responsibility (skills: `fact-cartography`, `fact-element-mapping`).** Atomic facts only; provenance or it doesn't exist; a fact that appears only in the narrative is labeled as such forever — it never quietly graduates to "established."

**Position:** `stage: characterization`, counts now carry the payload: 34 facts; elements 7 supported / 2 contested / 2 missing; 3 open gaps.

---

## Step 8 — Characterization: can the disposition be computed?

**What happens.** The deterministic characterization service — code, not an agent — scores each claim from the map: element statuses, burden profile weights, sub-factors and negating factors. (V1's example payload carried `burden: 0.51`; the mechanics are v1's, the implementation is new.)

**What is stored.**

```
characterizations
  id, claim_id fk, version int,
  score numeric,                -- 0.00–1.00
  band enum: strong | viable | gray_zone | weak | not_viable,
  inputs jsonb,                 -- the exact map state scored (reproducible)
  explanation jsonb,            -- per-element contribution to the score
  computed_at timestamptz, computed_by text  -- service name/version
```

**The gray zone is constitutional:** scores **0.40–0.65** are *gray_zone* and route to Dana as a human-review item — the system shows its work (which elements drag the score, which gaps, if closed, would move it) and does not pretend to a verdict. In the story: breach of the operating agreement scores **0.78 — strong**. Fiduciary duty: **0.66 — viable**, dragged by the reliance-adjacent facts. Fraud: **0.52 — gray zone**. Dana reads the explanation, sees fraud rises or falls on documents currently in the other side's hands, and elects to file the two contract-side claims now and hold fraud pending discovery — a judgment call, recorded as hers (Article VII), with the characterization that informed it preserved.

**Agent's responsibility (skill: `characterization`).** Present, explain, recommend — never decide, and never restate the score as a prediction of what a court will do. It is a structured account of where the claim stands *on this record*.

**Position:** `stage: outline`.

---

## Step 9 — Outline, drafting hand-off, and the adversary

**What happens.** The outline agent produces the complaint's argument outline from the map — every paragraph traceable to elements and facts. The drafting spec (separate, later) will consume the outline to produce a structured-JSON draft rendered to HTML — v1's converged format. Before anything is drafted, and again after, the **adversarial gate** runs:

```
reviews
  id, brain_case_id fk, target_type, target_id,
  kind enum: adversarial | citation_verification | fact_check | prose,
  findings jsonb,     -- each: severity, location, problem, evidence
  status enum: open | resolved | waived_by_user,
  created_by text     -- reviewer agent id
```

**Agent's responsibilities (skills: `outline-generation`, `adversarial-review`, `citation-verification`).** The adversary's job is attack: wrong law, stale law, element asserted without a mapped fact, a citation whose operative quotation doesn't say what the draft claims. Citation verification re-fetches every authority at its source and compares quotations byte-for-byte. Findings block progression until resolved or explicitly waived by Dana — a waiver is recorded with her name on it.

**Position:** `stage: drafting` → (drafting spec) → the complaint is filed.

---

## Step 10 — The other side moves: the dissection protocol

**What happens three months later.** The defendants answer and move to dismiss the fiduciary-duty claim, arguing the operating agreement's exculpation clause eliminates the duty. Dana drops the motion into the matter. The Brain runs the pipeline **in mirror**:

1. The motion is ingested as a document; the dissection agent decomposes it into *their* claims about the law and the record — each argument becomes a row in a parallel structure, `opponent_assertions`, with the same element discipline applied to *their* burden.
2. Every authority they cite is re-fetched at the source and verified. Their lead case, it turns out, construes a *Delaware* LLC statute — flagged by citation verification before Dana reads page two.
3. Their alleged facts are mapped against our fact base: assertions our documents contradict are marked; assertions that are true and hurt are marked too, honestly.
4. Their motion's own missing elements — the exculpation clause, on inspection of the stored operating-agreement facts, covers negligence, and the complaint pleads intentional conduct — become our response outline, generated by the same outline machinery, pointed the other way.

**What is stored.** `opponent_documents`, `opponent_assertions` (statement, their cited authority, verification status, our rebuttal mapping), and a response outline in the same `outlines` table the complaint used. Nothing about the opponent's document lives in chat or context — it is dissected into rows, where it can be checked.

**Position:** the case position now shows both postures — our claims' characterizations *and* the motion's dissection status — because a case is a two-sided object and the compass must show both.

---

## The technology map, in one place

| Layer | Choice | Why |
|---|---|---|
| System of record | **PostgreSQL** (Vision Law's existing DB) + **pgvector** | One store; relational links replace the Neo4j graph; embeddings give semantic retrieval over facts/authorities without a second database |
| Case state | `brain_cases.position` (JSONB) + stage enum | The agent's compass — small, current, always loaded first |
| Working artifacts | JSONB payloads in typed tables | V1's proven schemas (doctrine, fact-inventory, element-map, burden) without file-based context bleed |
| Documents | Existing spec 007 pipeline (storage + OCR) | Already built; Brain consumes extracted text by reference |
| Agent hands | **Internal `brain` MCP server** — typed tools over the tables | Agents never write SQL; tools enforce provenance, sourcing, and schema rules |
| Law retrieval | **CourtListener MCP** now; licensed source (vLex/LexisNexis) slot later | Article I: retrieved, never recalled [O-12-1] |
| Characterization | **Deterministic service** (app code), versioned | The verdict is computed, not vibes; reproducible from stored inputs |
| Orchestration | Laravel AI SDK agents + skills (per the standing architecture) [O-12-2] | Skills are the fresh instruction files in the new `brain/` folder |
| Human checkpoints | Posture confirmation; gray-zone review; finding waivers; anything leaving the building | The user decides; the system shows its work |

## What this walkthrough deliberately leaves open

- [O-12-1] Licensed research source: when, and which.
- [O-12-2] Orchestration split: how much lives in Laravel agents vs. a Python worker for heavy extraction/research.
- [O-12-3] Enforcement depth: stage gates hard-coded in the tool layer (proposed) vs. review agents only.
- [O-12-5] First jurisdiction to do properly — the story used Georgia because our matters are Georgia matters; the constitution itself is jurisdiction-neutral.
- The drafting engine itself (structured JSON → HTML) — a separate spec, consuming Step 9's outline.
