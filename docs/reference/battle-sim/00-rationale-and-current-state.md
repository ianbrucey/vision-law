# Battle-Sim: rationale and current state

Written 2026-12-27 for Ian Bruce and the local coding agent taking over
Vision Systems. This file is the entry point. It explains why Battle-Sim
exists, what in this folder still governs, what later decisions changed,
and what is still open. The original design documents are preserved
unchanged beside it; where they conflict with the later decisions recorded
here, this file and the dated addenda govern.

## The idea in one paragraph

Vision Systems is not only a document-processing platform. Document
processing is the supply chain. The product it feeds is **Battle-Sim**:
a system that computes the disposition of a claim or defense on a given
record, under given controlling law, at a given procedural posture, and
shows exactly how that state changes when a fact resolves, evidence is
excluded, a defense lands, or a judge rules on a discretionary point.
Ian's framing, 2026-10-30: a person with a billion dollars cannot simply
buy the computation of a claim's disposition. Money buys compute, lawyers,
and databases. It does not buy a disciplined, structured record of a
specific case. That record, produced by a system that refuses to work any
other way, is the moat.

## Why compute dispositions at all

Most legal software stores documents and deadlines. Battle-Sim treats a
case as a computable structure:

- **Fact atoms** with truth states (established, asserted, disputed,
  unknown, refuted) and credence, each provenanced to a document, an
  admission, or the user's narrative.
- **Elements** pinned to defining authority that is fetched and stored,
  never recalled from model memory, each with a burden holder and a proof
  threshold.
- **The burden rule** as the engine's core: at decision time, an element
  still unknown resolves against its burden holder. Burdens convert
  ignorance into outcomes, so the model always terminates, and before
  decision time it can price how dangerous each unknown is.
- **Gates, defenses, and attacks** as first-class objects, so the other
  side's case is modeled, not just ours.
- **Sensitivity analysis**: which single fact, if resolved, swings the
  outcome most. That answer drives discovery. Every discovery request
  links to the claim, defense, and element it serves, with a rationale
  recorded at intake and never invented.
- **Judgment labeled as judgment.** Credence is stored numeric and shown
  in plain-language bands, never as raw numbers to the user. The judge
  layer gets real structure, never probability. Where the math ends, the
  system says so.

The output is not a prediction of a judge. It is a structured account of
where a claim stands on the current record, with every weakness named,
priced, and attackable, and every argument built on the strongest
ordering of the truth. That is what makes drafting, settlement posture,
and discovery strategy downstream of computation instead of vibes.

## How the pieces fit

Vision Systems (generic, white-labelable document platform) supplies the
spine: ingestion, OCR, page-anchored storage, retrieval with enforced
citations, audit. Vision Law is the first vertical pack on that spine.
Inside Vision Law, the **Brain** is the agent layer and **Ross** is the
orchestrator persona. Battle-Sim is the Brain's disposition-computation
capability, built on the Battlefield Model in this folder.

Sequence matters, per Ian, 2026-12-02: organize the information before
the agent interacts with it. Garbage in, garbage out. The
disposition-computation moat comes after document processing, because
nothing computes on slop. See
`vision-document-parsing-history-brief.md` in this folder for the
granularity, provenance, confidence-gated review, and discovery-first
decisions that govern the supply chain.

## What is still current

- The Battlefield Model (`battlefield-model.md`) is the core design and
  the rationale document. It is not out of date in its reasoning.
- `the-process.md` remains the canonical process definition, stages 0-15.
  Where the Spec 012 brief and the process document differ, the process
  document governs.
- Locked principles, 2026-11-04/05: traceability governs; controlling law
  retrieved, never recalled; missing facts notated, never papered over;
  claims and arguments are workspace-level; drafts link to the components
  they answer or advance; consolidated outputs are stored snapshots;
  credence numeric in storage, plain bands in display; judge layer gets
  structure, not probability; Battle-Sim jurisdiction-agnostic from day
  one; discovery-link principle with nullable fields and link_status.
- The deterministic engine in `engine/` is a working proof of the model,
  not production code. Its 25 checks passed again on 2026-12-27. Treat
  it as a reference implementation and fixture source.
- The schema drafts in `schema/` (v0.1 through v0.5) and `schema-map.md`
  are design artifacts. No Brain schema has been migrated into the live
  application. Do not treat any SQL file here as applied.

## What later decisions changed

- **Runtime.** The November 5 design assumed Claude Agent SDK first.
  On 2026-11-14 Google ADK became the presumptive runtime destination,
  subject to a confirming spike, behind an AgentRunner interface, with
  the Claude Agent SDK runner kept as baseline and fallback. See
  `RUNTIME-DECISION-ADDENDUM-2026-11-14.md`. Any document here naming a
  runtime is subordinate to that addendum.
- **Platform framing.** Work after 2026-11-14 reframed the build as
  Vision Systems, a generic modular document platform, with Vision Law
  as first vertical, developed in this repository on branches rather
  than in a new repo. Battle-Sim is a Vision Law capability on that
  platform, not the whole product.
- **Document granularity.** The December 2 and December 22 discussions
  sharpened the supply chain: thin generic spine (document, section,
  paragraph/item) with page and span provenance, type-specific overlays
  only where computation needs them, discovery responses first,
  confidence and geometry both kept, confidence-gated human review.
  Schema-per-document-type up front was rejected as a tar pit.
- **Priority.** As of 2026-12-23, Spark and the Westside Club work run
  ahead of Vision. Vision can take its time. That is a sequencing
  decision, not a change to the design.
- **Ownership.** Justice owns Vision Systems development in the swarm.
  Ian is now also handing work to a local coding agent, which is why
  this reference set lives in the repo.

## What is still open

Do not guess these. They are Ian's calls, recorded here so the next
agent does not silently resolve them:

- Research sources at launch: CourtListener is reachable; whether a
  licensed source is acquired, and when its absence blocks a
  reputable-source claim, is open (O-12-1).
- Stage-gate enforcement placement: the API contract proposes enforcement
  in the API layer; formally still Ian's to lock (O-12-3).
- Human checkpoints: which stage transitions require explicit user
  approval (O-12-4).
- Tenancy model for Vision Systems, and the ADK spike verdict that feeds
  it.
- The four pre-code document decisions from 2026-12-02: schema types,
  processing granularity, granular processing strategy, and the human
  post-processing experience. Justice's strategy brief on these was
  still outstanding at last record.
- Schema open decisions O-M1 through O-M5 carried in the schema drafts.

## Reading order for a new agent

1. This file.
2. `battlefield-model.md` for the model and the moat rationale.
3. `spec-012-brief.md` for the constitution, articles, and pipeline.
4. `the-process.md` for the canonical stages.
5. `vision-document-parsing-history-brief.md` for the supply chain.
6. `brain-walkthrough.md` for one case end to end.
7. `schema-map.md`, then `schema/` for the data model drafts.
8. `api-contract.md` and `tool-catalog.md` for the agent surface.
9. `engine/` to run the proof: `python3 run_tests.py`.
10. `archaeology-war-room-brain.md` only for history: what War Room v1
    taught, and why the rebuild starts fresh instead of refactoring it.

## Provenance

Originals came from the Drive folder "Vision Law — Battle-Sim"
(created 2026-11-04, last modified 2026-11-05, 22 files), copied into
this repository on 2026-12-27 at Ian's direction so a local coding agent
can read them in-repo. The Spec 012 brief, the runtime addendum, and the
document-parsing brief were added from Ian's working files because they
govern how the folder should be read today. Nothing in this folder is
production code or an applied migration.
