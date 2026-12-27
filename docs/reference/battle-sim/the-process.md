# THE PROCESS — from intake to draft, defined end to end

**Spec 012 canonical process definition. Written 2026-10-30.**

This document defines how a legal matter is worked inside Vision Law, from the moment it arrives to a draft ready for a human signature. It consolidates the constitution (`brain/INSTRUCTIONS.md`), the design walkthrough (`brain-walkthrough.md`), and the Battlefield Model (`battlefield-model.md`) into one process. Where those documents and this one disagree, **this one governs**; the others are its rationale and its worked examples.

Conventions: **Actor** = who does the work (User / Orchestrator / named skill-agent / Computation layer / Adversarial agent). **Stored** = what enters the database at that stage (files are never case state). **Gate** = what must be true before the process may advance. Every stage also obeys the cross-cutting rules in §16, whether or not it repeats them.

The through-line, in one sentence: *the record is atomized, the law is fetched, the claims are decomposed, judgment is recorded as assessments, mechanics are computed, the position is attacked before the opponent can attack it, and only then — in the order the simulation dictates — is anything drafted.*

---

## Stage 0 — Case opening

- **Purpose.** Create the arena everything else lives in.
- **Actor.** User creates the matter (existing Vision Law matter model); the system attaches the Brain workspace.
- **Actions.** Bind a `brain_case` to the matter; initialize the **case position** (stage, posture unset, all counts zero, `next_action: "Intake"`); open the **event log** with the case's first entry.
- **Stored.** `brain_cases` row; position JSON; event-log genesis entry.
- **Gate.** None. A case with no documents is a valid, empty arena.
- **Nuances.** The position is the agent's compass from this moment forward: no agent touches the case without loading it first, and the position is recomputed by the service at every stage transition — never hand-edited, never stale by design.

## Stage 1 — Intake

- **Purpose.** Get everything the case knows into storage, honestly — documents *and* the human context documents cannot supply.
- **Actors.** User (uploads, narrates); `intake` agent (verification, classification); document pipeline (storage, OCR, extraction — already built).
- **Actions, in order-flexible sequence.** Ian's practice allows either order — narrative first, then documents; or documents first, then narrative. The stage is complete only when both exist.
  1. **Documents in.** Every uploaded item is stored, OCR'd/extracted, and given a `brain_parse_status`. Failures are flagged to the user by name — an illegible page is an intake finding, not a silent skip.
  2. **Classification & evidence registration.** Each document is classified (pleading / motion / letter / contract / message thread / financial record / photo / other), tagged (parties, dates, subject, claims it touches), and registered as **evidence** with metadata, so the agent can later answer "the letter" or "the March motion" by querying the evidence base — and retrieve full text on demand when a stage needs it.
  3. **Per-document first pass.** Each document receives an individual analysis record: what it is, what it asserts or proves on its face, what it references that we do not have. (The whole-corpus analysis comes at Stage 2; confusing the two passes was a v1 failure — individual analysis is about the document, corpus analysis is about the case.)
  4. **The narrative.** A structured interview captures the user's account in their own words: what happened, what the documents don't explain, who the people are, what they want. Stored **verbatim**. The narrative is a fact source with its own provenance tier — it never silently upgrades, and conflicts with documents are flagged at this stage, resolved at none.
- **Stored.** Document records + classifications + tags + analysis records; `narratives` row(s); intake flags (failed extractions, missing referenced documents, narrative↔document conflicts).
- **Gate.** Every document extracted or explicitly flagged failed; narrative present (or the user has explicitly deferred it, recorded, with intake marked provisional).
- **Stop conditions.** A document the user says is load-bearing failed extraction → halt and report before anything downstream consumes a partial record.

## Stage 2 — Case summary

- **Purpose.** Produce the case as the system will reason about it — the shared picture every later stage works from.
- **Actor.** `case-summary` agent, reading in slices (per-document syntheses first, then a corpus pass — never a whole-corpus dump into one context).
- **Actions.** Synthesize: parties and their relationships; chronology; the underlying transaction or events; what went wrong; what is at stake; what the user is asking the system to do. Every section carries source references to the documents/narrative it rests on.
- **Nuances.** Holes are written as holes ("no record of events between the dissolution filing and the new entity's first contract"). Corrections by the user create a new **version**; versions supersede, never edit in place — the history of what we *thought* the case was is itself case knowledge.
- **Stored.** `case_summaries` (versioned) with `source_refs`.
- **Gate.** Summary exists, covers every intake document and the narrative, and the user has had the opportunity to correct it. Material corrections loop back: a corrected summary can invalidate downstream work, and the position records which stages must re-run (see §16.3).

## Stage 3 — Intention & strategy

- **Purpose.** Establish *what the user is trying to do* before any law is gathered — the North Star every later stage orients by. Ian is explicit: strategy and intention come before claims, because claims are chosen in service of an intention, not the other way around.
- **Actors.** User (decides); `posture` agent (elicits, proposes, records).
- **Actions.**
  1. **Posture.** Offense, defense, or mixed. Whose ox is gored; what a win looks like for this user (money? the thing back? the claim gone? precedent? speed?); what a loss costs.
  2. **Objectives & constraints.** Settlement appetite, budget of risk, deadlines already looming, things the user will not do (recorded — strategy that violates a recorded constraint is a defect).
  3. **Theory of the case, first draft.** In plain language: "They took X by doing Y, the law calls that Z, and the proof is P." It will be revised by the simulation (Stage 12); it is written now so later stages have a hypothesis to test rather than a fog to wander in.
- **Stored.** Posture record on `brain_cases` (side, objectives, constraints); theory-of-the-case record (versioned like the summary).
- **Gate.** **Human checkpoint.** The user confirms the posture and objectives. No claim is researched, no law fetched, on an unconfirmed posture.
- **Nuances.** Intention is revisited, not worshipped: Stage 12's simulation may send strategy back for revision, and every revision is versioned with its reason.

## Stage 4 — Claims & defenses

- **Purpose.** Populate the battlefield: every claim we might bring, every defense we might raise, every claim/defense we expect from the other side.
- **Actors.** `posture`/claims agent (proposes from the summary + intention); User (confirms).
- **Actions.**
  1. **Our claims.** Candidate claims the facts suggest, each stated in one sentence with its gist of proof. The user confirms, holds, or rejects each — **holds and rejections are recorded with the user's reason** (a claim held for discovery is a live strategic object, not a deletion).
  2. **Our defenses** (where we are or may be defending): same treatment.
  3. **Their expected claims & defenses.** Modeled before they are filed where the record allows — the battlefield is two-sided from birth, and an expected defense recorded now is an attack pre-registered for the simulation.
  4. **Remedies & prerequisites scan.** For each candidate: what remedy it carries (damages model sketch, fee-shifting, penalties, injunctive) and what must happen before it can be filed (demands, exhaustion, waiting periods) — flagged here, formalized as gates at Stage 6.
- **Stored.** `claims` rows (kind: claim/defense/counterclaim/expected-opponent; status: intended/held/rejected/asserted; decision notes); remedy sketches; prerequisite flags.
- **Gate.** Every candidate claim/defense has a user decision. The agent proposes; the agent never enrolls a claim on its own authority.
- **Nuances.** "Expected opponent" items are labeled as modeled, never confused with asserted ones. When the opponent actually files, Stage 15 (dissection) reconciles the model against reality, and the deltas are findings.

## Stage 5 — Controlling law

- **Purpose.** Fetch the law that governs each claim and defense — from sources, at working time (Article I).
- **Actors.** `controlling-law` agent; CourtListener MCP today, licensed sources (vLex/LexisNexis) when connected [O-12-1].
- **Actions.** For each claim/defense: the governing statute(s)/rule(s); the controlling cases that state the test; jurisdictional confirmation (this law binds *this* forum); effective-date sanity (the law as of the relevant events, not only as of today, where the difference matters). Every proposition is stored with its source, retrieval date, and a **byte-identical operative quotation**.
- **Nuances.** "No authority found" is a stored result, not an embarrassment — it creates an authority gap that prices the claim's risk honestly. Persuasive vs. binding is recorded per authority relative to the forum (weight hierarchy per the Battlefield Model §2.7).
- **Stored.** `authorities` rows (+ `legal_corpus` cross-case cache entries, so verified law is fetched once per firm, not once per case).
- **Gate.** Each claim/defense has its controlling authorities stored, or an explicit authority gap. The tool layer refuses a proposition without a source — enforcement, not etiquette.

## Stage 6 — Elements, burdens & gates

- **Purpose.** Decompose every claim and defense into the exact predicates that decide it, and erect the gates that precede the merits.
- **Actor.** `element-mapping` agent, working only from Stage 5's stored authorities.
- **Actions.**
  1. **Elements.** Per claim/defense: the element list, each with its definition (quoted from its authority), sub-factors, and negating factors (v1's burden profile, reborn as data).
  2. **Burdens.** Per element: who bears it, and the standard (preponderance / clear & convincing / beyond reasonable doubt), recorded as the model's threshold convention.
  3. **Gates.** Prerequisites and bars formalized as gate objects: limitations clocks (with computed deadlines feeding the case calendar), standing, exhaustion, pre-suit demands, contractual preconditions, immunity claims. Each gate gets a state and an evaluation basis.
  4. **Remedy model.** The claim's damages/relief arithmetic defined as a formula over facts (amounts, per-day accruals, caps, fee-shifting) — ready for Stage 11 to compute.
- **Stored.** `elements` (+ burden profiles), `gates`, `remedy_models`.
- **Gate.** Every element is tied to a stored authority; an element that cannot be sourced stops its claim here and reports. Every Stage 4 prerequisite flag is resolved into a gate or consciously dismissed with a reason.

## Stage 7 — Research

- **Purpose.** Cover each element with case law: the favorable, the adverse, and the fact-pattern law that draws lines the statutes don't.
- **Actor.** `legal-research` agent (per-element fan-out — this stage parallelizes by element).
- **Actions.** Per element: cases applying the test; cases on near-facts (the analogical bank Layer 1 will draw on); adverse authority hunted with the same energy as favorable — adverse law found now is intelligence, found by the opponent later is damage. Dead ends are documented ("no Georgia case on a half-closed gate" is a finding).
- **Stored.** Case authorities linked per element with stance (supports / adverse / distinguishes / background) and the factual pattern each case decided, in structured form (what were the facts, what was held) so analogy at Stage 10 is retrieval, not re-reading.
- **Gate.** Each element covered, or its research gap documented. Cherry-picking is detectable — the stance column must contain adverse entries where they exist; the adversary (Stage 10/13) audits for their absence.

## Stage 8 — Fact cartography

- **Purpose.** Build the case's atomic fact inventory — the zeros and ones.
- **Actor.** `fact-cartography` agent (per-document fan-out).
- **Actions.** Extract atomic assertions from documents and narrative: one assertion per fact; dated where datable; located (document + page/paragraph, or narrative); provenance tier assigned (document / narrative / admission / public record); reliability labeled. Initial truth states assigned conservatively: document-backed assertions start ASSERTED (ESTABLISHED is earned — by admission, by uncontested record, or by the user's confirmation); narrative-only facts are capped accordingly and wear their provenance forever.
- **Nuances.** Every state change from here on is an **event-log entry with a reason**. A fact REFUTED later is not edited — its history (asserted → disputed → refuted, when, by what) is part of the case's memory of itself and part of the credibility mathematics at Stage 10.
- **Stored.** `facts` rows (+ `fact_events` log).
- **Gate.** Every material assertion in the record exists as a fact row, or is consciously excluded with a note.

## Stage 9 — Fact↔element mapping

- **Purpose.** Line the facts up against the elements; expose what is missing, priced.
- **Actor.** `fact-element-mapping` agent (per-element fan-out).
- **Actions.** For each element: link supporting facts (supports), opposing facts (undermines — including *their* facts, from the modeled opponent battlefield and any dissected documents), and context. Assign each element a working status (supported / contested / missing / not-applicable + reason). For every missing or thin element, open a **gap**: what is needed, where it likely lives (a witness, the opponent's records, a public source), whether discovery can reach it, and when it is needed by (before filing / before summary judgment / trial).
- **Stored.** `element_facts` links; element statuses; `gaps` rows with resolution paths.
- **Gate.** No element without a status; no status without mapped facts or a gap explaining their absence.

## Stage 10 — Layer 1 assessment

- **Purpose.** Answer the semantic questions — with judgment, in the open, armed with case law (Battlefield Model §3.0–3.0.1).
- **Actors.** Assessing agents (per element); **Adversarial agent** (mandatory counter-assessment on contested/high-stakes calls); User (routed questions).
- **Actions.**
  1. For each element: the assessment questions are stated explicitly ("Is the text sexual in nature?" "Did opening the unlocked gate breach the peace?").
  2. Where the element is indeterminate on its face, the assessor **fetches fact-pattern law first** (loop to Stage 7's bank, or new retrieval under Article I) and reasons by analogy: our facts placed on the decided spectrum, nearest neighbors both sides, deltas named.
  3. Each answer is stored as a **recorded assessment**: the call, a credence, the reasoning, the evidence spans, the authorities/analogies relied on, the assessor's identity.
  4. The adversary files counter-assessments on the calls that matter (selection rule: any assessment an element's status depends on, any credence above the gray zone that rests on a single source, anything the user flags).
  5. Unresolved disagreement lowers credence; assessments that land in the **gray zone (0.40–0.65)** or that the adversaries split on route to the user as explicit questions — the user's answers are stored as assessments with the highest authority in the system.
- **Stored.** `assessments` (+ counter-assessments) linked to elements and facts; updated element credences.
- **Gate.** Every element has a current assessment set; every assessment an element's status depends on has survived adversarial review or carries its unresolved split on its face.
- **Nuances.** Assessment is a *loop*, not a visit: new evidence (Stage 15 events, discovery returns) reopens assessments, and re-assessment supersedes — the log keeps the old call and the reason it changed.

## Stage 11 — Layer 2 computation

- **Purpose.** Combine the recorded judgments — mechanically, reproducibly (Battlefield Model §3).
- **Actor.** The computation layer (application code + its versioned model definition). No agent computes; no agent adjusts outputs.
- **Actions.** Gates evaluated first (any gate FAIL halts the merits for that claim and names itself). Elements combined per claim under the current **posture mode** (pleading / summary judgment / trial — the mode is a stated input, and evaluations at multiple modes may coexist). Burden rule applied to open elements as-of decision-in-that-mode. Remedy models computed to value ranges. Results stored as **evaluation snapshots**: inputs hashed, model version recorded, per-element contributions explained.
- **Stored.** `element_evaluations`, `characterizations` (per claim: score, band — strong/viable/gray-zone/weak/not-viable), `simulation`-ready state; position recomputed.
- **Gate.** Every live claim has a current characterization at the current posture mode, or an explicit "uncharacterizable because ___" record. Gray-zone characterizations route to the user (human checkpoint) with the explanation attached.

## Stage 12 — Simulation & strategy refinement

- **Purpose.** Fight the case before the opponent does; convert computation into decisions.
- **Actors.** Orchestrator (runs), attack agents (per element), the computation layer (recomputes), User (decisions).
- **Actions.**
  1. **Attack simulation.** For each of our claims: the cheapest lethal attacks per element (fact dispute, evidence exclusion, definitional challenge, the best counter-analogy), each recomputed through Layer 2. Output: every claim's **center of gravity** and the attack most likely to be used on it. Mirror-run against the opponent's modeled claims/defenses: our cheapest kills.
  2. **Sensitivity analysis.** Every UNKNOWN/DISPUTED fact flipped both ways and recomputed: facts whose resolution changes a disposition are high-leverage. Output: the **discovery target list ranked by outcome leverage**, which prices and re-prioritizes Stage 9's gaps.
  3. **Discretion branching.** Judge-layer decision nodes branch the simulation; results reported per branch, with the record-building moves that shift us between branches stated explicitly.
  4. **Strategy refinement.** The theory of the case (Stage 3) is revised against the simulation: claims re-ranked (lead / support / hold / drop recommendations — the *user* decides), settlement posture informed by computed value ranges and branch structure, filing timing informed by gate clocks and gap-closure costs.
- **Stored.** `simulation_runs` (kind, scenario, results); ranked target lists; revised theory-of-the-case version; user decisions on recommendations.
- **Gate.** Strategy is either confirmed as-is or revised-and-confirmed by the user after seeing the simulation. No drafting begins on an unexamined battlefield.
- **Nuances.** This stage is the loop's hub: its outputs routinely send work backward — more research (Stage 7), more facts (Stage 8, via discovery requests the system drafts as task lists for the user), re-assessment (Stage 10). Backward flow is normal operation, recorded in the position, never treated as failure.

## Stage 13 — Outline

- **Purpose.** Convert the evaluated, simulated battlefield into the structure of the document to be drafted.
- **Actors.** `outline-generation` agent; Adversarial agent (structure review); User (approves structure).
- **Actions.** Argument order taken from the simulation, not from habit: lead with established elements and their strongest facts; allocate space to contested elements in proportion to lethality; answer the predicted center-of-gravity attack inside our own document; sequence sections per the forum's conventions (which are fetched as authorities like everything else). Every outline node traces to elements, facts, assessments, and authorities — a paragraph without a traceable basis does not enter the outline.
- **Stored.** `outlines` (structured: sections → points → supporting element/fact/authority ids).
- **Gate.** Outline covers every element that has something to say; user approves the structure (checkpoint — cheap to change here, expensive later).

## Stage 14 — Draft

- **Purpose.** Produce the document: complaint, motion, response, or letter — in the order the outline dictates, from the record the stages built.
- **Actors.** Drafting agents (section-by-section against the outline); verification agents (below); the render pipeline.
- **Actions.**
  1. **Section drafting** from outline nodes: every factual assertion pulls its fact rows (with provenance respected — a narrative-only fact is pleaded as allegation, never dressed as established record); every legal proposition pulls its authority rows. Assertions that cannot be traced are refused by the drafting tools (enforcement, Article V/II/I).
  2. **Format.** Draft content is produced as **structured JSON** (the v1-converged format: typed blocks — caption, heading, paragraph, quote, prayer…) and **rendered to HTML** for review and to the forum's required output (PDF/print) for filing. Content and presentation never mix: re-rendering never re-drafts.
  3. **Verification passes, in order:** *citation verification* — every cited authority re-fetched at its source, quotations compared byte-for-byte; *fact check* — every assertion traced to its fact rows and provenance tier; *adversarial review* — the full draft attacked as opposing counsel would (findings stored, severe findings block); *prose review* — clarity, tone, forum conventions, typos. (The trust Ian demanded — "a draft I'm not worried about" — is manufactured here, by these four gates, not by hoping the drafter was careful.)
- **Stored.** Draft JSON (versioned), renders, `reviews` rows for each pass with findings and dispositions.
- **Gate.** All four passes complete; severe findings resolved or **waived by the user on the record** (a waiver names the finding and the user's decision — the system never waives its own findings).

## Stage 15 — The opponent moves: dissection (a standing parallel track)

- **Purpose.** Everything above built *our* side. This track processes *theirs* — and it can begin at any moment in a case's life, including before Stage 3 (a case that arrives as a served complaint starts here and at intake simultaneously).
- **Trigger.** Any opponent (or court) document enters the matter: motion, pleading, letter, order.
- **Actions.** The document is ingested (Stage 1 machinery: classification, registration as evidence — *their* evidence, labeled). The `dissection` agent decomposes it: their assertions → claims/defenses → elements; their cited authorities → **re-fetched and verified** (a miscited or out-of-jurisdiction case is found here, by the verifier, before the user reads page two); their alleged facts → mapped against our fact base (contradicted / unaddressed / true-and-harmful, honestly labeled); their missing elements and unsupported assertions → our gap list *for them*, which is the response's raw material. Their battlefield is then assessed (Stage 10 machinery) and computed (Stage 11), and the response runs Stages 12–14 with the simulation pointed at their document.
- **Stored.** `opponent_documents`, `opponent_assertions`, verification results, response outlines/drafts in the same tables as our own.
- **Nuances.** Court orders and rulings are dissected differently: a ruling is not argued with — it is *applied*: which decision nodes resolved, which branches died, what the position now is. The position updates; the strategy stage reopens if the ruling moves the battlefield.

## Stage 16 — Cross-cutting rules (all stages, always)

1. **The event log is the case's memory.** Every creation, state change, assessment, computation, waiver, and decision appends an entry: when, by whom/what, what changed, why. The log is append-only. An agent (or the user) can reconstruct the case's entire intellectual history from it — and the position's `next_action` always reflects the log's latest state.
2. **The position protocol.** Load position before working; work the current stage or an explicitly-instructed revisit; write outputs before advancing; advancement recomputes the position. A mismatch between position and storage stops work until reconciled.
3. **Supersede, never rewrite.** Summaries, theories, assessments, evaluations, drafts: new versions supersede old ones. The old version remains, with the reason it was replaced. Downstream invalidation is explicit: when an upstream artifact is superseded, the position flags every stage built on it for re-run, and stale outputs are marked stale — never silently trusted.
4. **Sliced retrieval only.** Agents query precisely (facts for one element, authorities for one claim) through the `brain` tools. Whole-case reads are the v1 context-bleed failure and are structurally prevented.
5. **Human checkpoints are load-bearing.** Posture confirmation (3), claim enrollment (4), gray-zone and split-assessment routing (10/11), strategy confirmation (12), outline approval (13), finding waivers (14). At a checkpoint the system's job is to *present and wait* — waiting is a valid state; improvising past one is a defect.
6. **Nothing leaves the building.** The process prepares; the user files, sends, signs, and serves. There is no stage in which the system acts externally on its own.
7. **Confidentiality inherits the matter.** Every artifact of the process — above all assessments, characterizations, and simulation results — is attorney work product in character and inherits the matter's access controls and the platform's audit discipline.

---

## Appendix A — The loops, collected

- **Assessment → Law loop** (10 → 5/7): indeterminate element forces a fetch before a judgment.
- **Simulation → Strategy loop** (12 → 3/4): computed reality revises intention and claim selection.
- **Simulation → Evidence loop** (12 → 8/9): priced gaps generate discovery tasks; returns re-enter at cartography and re-flow forward (10 → 11 → 12) as re-runs, all versioned.
- **Opponent loop** (15 → 10/11/12/13/14): their document re-opens assessment and computation and produces a response by the same road our own filings took.
- **Correction loop** (any stage → position): a user correction anywhere flags downstream stages stale and schedules their re-run — correctness propagates or the system says why it can't.

## Appendix B — What this process deliberately is not

- Not a drafting shortcut: drafting is Stage 14 of 16 because everything before it is what makes the draft trustworthy.
- Not autonomous lawyering: checkpoints and the no-external-action rule are constitutional, not settings.
- Not a prediction market on judges: discretion branches; it does not get a number (§3.0, Battlefield Model §2.8).
