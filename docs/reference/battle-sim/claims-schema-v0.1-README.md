# Brain Claims Schema — v0.1 design note

Drafted 2026-11-04, at Ian's direction, growing directly out of the SnatchMasters
element-anatomy work done the same day. Companion files: `claims-schema-v0.1.sql`
(the battlefield), `case-schema-v0.2.sql` (everything else Ross stores about a
case — parties, documents/evidence, narratives, summaries, dissection, drafts,
checkpoints), `workspace-schema-v0.3.sql` (task workspaces + the arguments model
for motions, both recovered from the War Room v1 protocols),
`discovery-schema-v0.4.sql` (the discovery supply chain: sets, matched
responses, objections, productions with the Bates map, privilege log,
follow-ups — modeled on the SnatchMasters hand-workflow), and `schema-map.md`
(the whole model on one page: Mermaid diagram, every table and column, and the
storage/retrieval mechanisms). All design drafts — not migrations, not run
anywhere.

## Naming (decided by Ian, 2026-11-04)

The stack, top to bottom: **Vision Law** (the product) → **the Brain** (the agent
layer, Spec 012) → **Battle-Sim** (the claim-disposition simulation capability that
runs on the Battlefield Model — the moat) — operated by **Ross**, the orchestrator
persona (the War Room v1 name, revived). These tables are Battle-Sim's memory:
`characterizations` are its runs, `assessments` are the judgments Ross's specialists
record, and `brain_cases.position` is the compass Ross loads before touching a case.
In procurement-facing writing, Battle-Sim is introduced with its descriptive
subtitle — *claim-disposition simulation* — so an evaluator gets the function
with the name.

## Decisions locked (Ian, evening of 2026-11-04 — applied in v0.5)

- **Traceability governs.** Every design tie breaks toward being able to reason
  backwards: how a conclusion was reached, why a draft says what it says.
- **D1** Drafts link directly to the claims/arguments they answer or advance
  (`draft_targets`).
- **D2** Consolidated outputs (v1's consolidated analysis + gap analysis) are
  **stored snapshots** (`workspace_outputs`) — frozen, hashed, citable — not
  views that recompute and drift.
- **D3** Claims and arguments are **workspace-level items**. Each document is
  its own battle; the pleading workspace holds its claims, the motion-response
  workspace holds its arguments. The case level holds the shared record.
  Cross-battle continuity is a lineage link (`same_as_claim_id`). This reverses
  the v0.3 deviation (case-level components) — v1's arrangement was right.
- **D4 / O-M2** The judge layer gets **real structure**: `decision_points` +
  `decision_branches` with structured effects; runs computed and reported per
  branch; branches never carry a probability.
- **D5 / O-M1** Credence is stored numerically, **displayed as plain-language
  bands only** — the users are legal professionals and pro se litigants, not
  engineers.
- **D6 / O-12-5** Battle-Sim is **jurisdiction-agnostic from day one**; no
  jurisdiction's law shapes the schema.

Still open (Ian's, deliberately unanswered 2026-11-04): O-12-1 research sources
at launch · O-12-2 runtime · O-M3 posture modes in v1 · O-M4 simulations table
vs reuse · O-M5 confirmations · O-12-3 enforcement locus · O-12-4 hard-block
checkpoints.

## Why this exists

The SnatchMasters session proved the workflow by hand: take a claim, decompose it
into elements, pin each element to its burden, score the record against it, and let
the gaps price the discovery. This schema is that workflow as database structure —
so when the Brain is built, a case *is* these rows, and an agent never has to
re-derive the anatomy from prose.

## The shape, in one paragraph

A `brain_cases` row hangs off the existing `matters` table and carries the agent's
compass (`position` JSONB + stage + posture). Inside it: `claims` (ours and theirs,
including affirmative defenses and **gates** as first-class components), decomposed
into `elements` — each with a defining `authorities` row (source + byte-identical
operative quotation, or the pipeline stops), a **burden holder**, and a **proof
threshold**. `facts` are atoms with provenance, a truth state, and a credence;
`element_facts` is the map between them. **Layer 1** judgments are `assessments` —
recorded, reasoned, attributable, supersede-never-edit, with adversary assessments
linked against the ones they attack. **Layer 2** runs are `characterizations` —
deterministic snapshots (inputs stored + hashed) that apply gates → AND of elements
→ the burden rule → remedy arithmetic, and land a score + band, where the
**0.40–0.65 gray zone routes to the human**. What is missing lives in `gaps`, priced
by leverage; `discovery_requests` ties a gap to the actual request served, verbatim,
and what came back. `brain_events` logs every change, append-only.

## The SnatchMasters Count I worked example (from the 2026-11-04 anatomy)

**claims** — one row:
`{kind: claim, side: ours, seq: 1, title: "Wrongful Repossession", legal_basis: "O.C.G.A. §§ 11-9-609, 11-9-610", remedy_model: {components: [FMV or return, loss of use/rental, replacement-vehicle costs incl. financing delta (§ 11-9-625(b))], statutory_floor: "§ 11-9-625(c)(2) consumer-goods minimum"}}`

**elements** — six rows (burden Party shown as decided in the anatomy):

| seq | element | burden | status today | deciding facts |
|---|---|---|---|---|
| I-1 | Plaintiff's ownership/possessory interest | ours | satisfied | retail contract (document) |
| I-2 | Defendant took possession | ours | satisfied | RFA 14 admission; condition report; invoices |
| I-3 | Taking was unauthorized — no valid interest, no actual default, or no authority in the chain (justification is the defense's to establish) | opponents (justification) | open — leaning ours | order shows "Amount Past Due: 0"; assignment page blank |
| I-4 | No breach of the peace (contingent — matters only if I-3 justification is made out) | ours | open — weak | night taking admitted; no protest/force facts |
| I-5 | Statutory compliance in disposition (notice §§ 11-9-611/614; commercial reasonableness) | ours (noncompliance) | open | RFA 10/16 admissions: no notice given, ever |
| I-6 | Causation and loss | ours | open | rental $1,948.47 documented; FMV contested |

**facts** — examples of atoms and their states:
- "The repossession order states Amount Past Due: 0 and Delinquent Since: blank." — `document`, **established**, credence 1.00 (their document, produced twice).
- "The vehicle was repossessed between 3:00–5:00 a.m. on Oct 15, 2024." — `admission` (RFA 14), **disputed** (their own condition report says Oct 14, 11:05 p.m.), credence 0.50 pending resolution — *the state machine holds the conflict instead of papering over it.*
- "Westlake held a valid assignment of the retail contract." — **unknown**, credence 0.00; the produced contract's assignment page is blank.
- "Plaintiff received written notice of disposition before sale." — **refuted** (RFA 10/16 admissions) — which is why I-5's notice strand is priced as it is.

**gaps → discovery_requests** — the loop that ran today, as rows:

| gap | element | leverage driver | request (verbatim stored) | status |
|---|---|---|---|---|
| No default evidence produced | I-3 | kills or saves the justification | Rog 3, Rog 22 | answered_deficient ("see documents") |
| Westlake communications never produced | I-3 | authority chain lives here | Rog 2, RFP 2 | not_produced (claimed produced) |
| Vehicle disposition unknown | I-5/I-6 | remedy can't compute without it | Rog 14, Rog 24, RFP 13, RFP 15 | answered_deficient |

**characterizations** — a Layer 2 run today would record: posture `summary_judgment`
(hypothetical), inputs = the rows above (hashed), explanation naming I-3 as the
center of gravity and I-4 as the predicted attack surface, band honestly in the
**gray zone** until I-3 resolves — because the justification evidence sits in the
opponent's hands, exactly the situation the gray zone exists to say out loud.

## What this draft deliberately does not do

- **No judge/discretion table** (O-M2) — branching nodes are modeled later; the
  schema avoids baking in a fake single probability now.
- **No drafting, outline, or dissection tables** — later specs; dissection reuses
  these shapes with `side='opponents'`.
- **No conversation/UI-event tables** — that's the chat schema (build step 2/3),
  a separate concern from the case record.
- **Enforcement is not in the DDL** — stage gates, checkpoint blocks, and the
  gray-zone human rule are tool-layer law (the-process §16); the schema's job is
  to make them *auditable* (`brain_events`, `assessments.assessor`), not assumed.

## Open decisions it carries forward

O-M1 (credence display bands), O-M2 (judge layer), O-M3 (posture scope for v1),
O-M4 (simulation table vs. characterization reuse), O-M5 (confidentiality
inheritance + gray-zone as hard rule) — all still Ian's to lock, unchanged by
this draft. Where the walkthrough and the battlefield model differed in emphasis
(materialized element status enums vs. five fact states), this schema keeps both:
fact states on `facts`, element outcomes on `elements.status`, and the bridge is
the `assessments`/`characterizations` pair — Layer 1 judges, Layer 2 combines.
