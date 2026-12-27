# Run logistics — how a simulation run actually works (DRAFT, parked)

**Status: DRAFT, not locked, not a spec.** Prepared 2026-10-30 (evening PT) as the
next piece after The Process (`the-process.md`, stages 0–16). It answers the
question Ian asked 2026-10-30 before the UX pivot: once intake is done and
intention is set, how does a run actually execute — what is sequential, what
fans out in parallel, and what does it look like message by message?

**Provisional on The Process.** If The Process is revised at lock, this draft
follows it. Nothing here changes The Process, the constitution
(`brain/INSTRUCTIONS.md`), or the Battlefield Model (`battlefield-model.md`).

## The one-sentence answer

One orchestrator owns the sequential spine; specialists fan out in parallel
inside each stage; deterministic code — never an agent — does the combining.
Agents judge the pieces, in the open, with reasons; code combines the
judgments without mercy or drift. (That two-layer split is Ian's correction
from 2026-10-30: code cannot compare sentences, e.g. whether a text message
is "sexual in nature" — an agent judges that, and the judgment is recorded
as an assessment with reasoning, evidence spans, and authorities.)

## What is sequential, and why

The spine cannot be reordered, because each stage's inputs are the previous
stage's outputs:

1. **Position first, always.** The orchestrator loads the case position
   (stage, posture, counts, open gaps, next action) before touching the case.
   No agent works a case without it. Position is recomputed by the service
   at stage transitions, never hand-edited.
2. **Intake → summary → intention → claims → law → elements → research →
   fact cartography → mapping → Layer 1 assessment → Layer 2 computation →
   simulation → outline → draft.** You cannot map facts to elements that do
   not exist, assess elements with no law, or draft from an unexamined
   battlefield (Process stages 1–14, gates at each stage).
3. **Human checkpoints are waiting states, not speed bumps.** Posture (stage
   3), claim enrollment (4), gray-zone / split assessments (10–11), strategy
   confirmation (12), outline approval (13), finding waivers (14). At a
   checkpoint the system presents and waits; improvising past one is a
   defect.
4. **Computation is last in its chain, and cheap.** Layer 2 runs only after
   assessments are recorded. It is milliseconds per evaluation, exact, and
   re-runnable: same assessments in → same disposition out. Sensitivity
   analysis is thousands of those cheap recomputations, not thousands of
   agent calls.

## What fans out in parallel, stage by stage

Parallelism lives *inside* stages, never across the spine:

| Stage (Process) | Fans out as | Why it is safe to parallelize |
|---|---|---|
| 1 Intake, per-document analysis | One worker per document | Documents are independent until the corpus pass (stage 2) |
| 5–7 Law + research | One researcher per claim, then per element | Each claim's authorities do not depend on another claim's |
| 8 Fact cartography | One extractor per document | One assertion per fact; conflicts are flagged, never silently resolved |
| 9 Mapping | One mapper per element | Elements are independent slots; gaps are per-element |
| 10 Layer 1 assessment | One assessor per element, plus a mandatory adversarial agent per contested/high-stakes call | Each assessment is recorded with its own reasoning and evidence; the adversary argues the other side |
| 12 Attack simulation | One attacker per element | Each attacker tries to kill its assigned element; the cheapest lethal attack per element is the output |
| 12 Sensitivity | Recompute, not agents | Every UNKNOWN/DISPUTED fact flipped both ways through Layer 2 code |
| 14 Drafting | One drafter per outline section, then the four verification passes in order | Sections are typed JSON blocks; code assembles and renders — no agent round-trips a 60-page draft to change a paragraph |
| 15 Dissection | Standing parallel track, at any time | An opponent document enters, is decomposed, its citations re-verified, its facts mapped against our base — without pausing our own track |

The swarm is therefore bounded, not open-ended: specialists are dispatched
by the orchestrator, read and write only through the `brain` tools, and
produce one coherent record instead of many contexts bleeding into each
other. A single agent doing everything is the wrong shape — it would hold
the whole case in one context, which is exactly the v1 context-bleed failure
the sliced-retrieval rule (Process §16.4) was written to prevent.

## Stage-scoped tools are enforcement, not organization

From Ian's 2026-10-30 protocol framing (S Main St note): the agent always
knows which protocol it is in, what it is supposed to do in that moment,
and **which tools it has in that moment**. If the intake-protocol agent does
not have the drafting tools in its hands, it cannot draft early. Same for
assessment: no authority-write tool outside the law/research protocols.
The position column the agent always has is `brain_get_position`; the
protocol is the skill plus its tool whitelist plus its exit gate.

## A run, message by message (worked example)

Prompt: *"Opposing counsel just moved to dismiss — what are our defenses?"*

1. **Orchestrator (Ross role) loads the position.** Replies with where the
   case stands and what it will do — it does not start drafting.
2. **Dissection fans out (stage 15).** Their motion is ingested as *their*
   evidence, decomposed into assertions → claims/defenses → elements, in
   parallel. Their citations are re-fetched at source in parallel; a
   miscited or out-of-jurisdiction case is found by the verifier before
   the user reads page two.
3. **Mapping.** Their alleged facts are mapped against our fact base and
   labeled honestly: contradicted / unaddressed / true-and-harmful. Their
   missing elements and unsupported assertions become our response's raw
   material.
4. **Assessment (Layer 1).** Per element, in parallel: assessors answer the
   semantic questions. Where an element is indeterminate on its face —
   e.g. breach of the peace on an unlocked or half-closed gate — the
   assessor **fetches fact-pattern law first** (the assessment→law loop),
   places our facts on the decided spectrum with nearest neighbors on both
   sides, and names the deltas (locked? chained? anyone object?). The
   adversary files the counter-analogy. Gray zone (0.40–0.65) or a split
   routes to the user as an explicit question.
5. **Computation (Layer 2).** Code only: gates first, elements ANDed,
   burden rule applied to unknowns at decision time, posture mode applied
   (pleading: alleged facts taken true — a motion-to-dismiss posture, not
   trial). Results stored as evaluation snapshots with hashed inputs and
   model version.
6. **Simulation.** Attack sim finds each claim's center of gravity; the
   sensitivity run prices the unknowns as discovery targets ranked by
   outcome leverage. Discretion branches are reported as branches, never
   as a single fake probability.
7. **Back to the user, in simulation order.** The updated battlefield
   picture, redrawn with their move on it, plus the response outline
   ordered by what the simulation says matters — and the checkpoint: the
   user confirms strategy before any drafting (stage 12 gate). Drafting
   (stages 13–14) only starts after that confirmation, behind the four
   verification passes (citation, fact, adversarial, prose).

## Re-runs, loops, and what changes an answer

- **New evidence / a ruling / a user correction** re-opens the affected
  stages; re-assessment supersedes (never rewrites) the old call, the
  event log keeps the reason, and downstream stages are flagged stale
  until re-run (Process §16.3, Appendix A loops).
- **If an outcome ever changes**, the event log shows exactly which
  assessment changed and why. Judgment stays inspectable; mechanics stay
  exact.
- **Nothing leaves the building.** The run prepares; the user files,
  sends, signs, and serves (Process §16.6).

## Open decisions (parked, not decided here)

- **Runtime:** Laravel AI SDK in-app vs. an external agent runtime
  (e.g. Claude Agent SDK, Augment API if it exposes what is needed) vs.
  hybrid (app orchestrates stages/checkpoints, heavy/live sessions in the
  external runtime). The Brain is runtime-agnostic by design — the `brain`
  MCP boundary is what makes this decision deferrable and reversible.
  (Raised 2026-10-30; Ian's S Main St note also asks how a live session
  persists — that UX question constrains the runtime choice and is not
  settled here.)
- **Live-session / presence UX:** streaming, interruption handling, and
  agent-initiated prompts (e.g. asking for a specific document upload) are
  interface-first work per the 2026-10-30 recap note, starting with the
  workspace and the chat view — mockups first, nothing concrete yet.
- **Orchestrator naming:** v1 called the role Ross; whether that name
  carries into Vision Law is undecided.
