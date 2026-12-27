# The Battlefield Model — computing the disposition of a claim

**Spec 012, core design document. Written 2026-10-30, per Ian's direction in the "Long Beach Blvd" voice note and his confirmation that follows it.**

> *"A person with a billion dollars cannot just put money into computing the disposition of a claim. That's the moat."*

He's right, and it's worth saying precisely why: money buys compute, lawyers, and databases. It does not buy **a disciplined, structured record of a specific case** — facts broken to atoms with provenance, law fetched and pinned to sources, elements mapped, gaps priced — because that record can only be produced by a system that refuses to work any other way. The model below is that system, stated as mathematics wherever the law honestly permits mathematics, and labeled as judgment exactly where it doesn't.

---

## 1. What "compute" means here (and what it doesn't)

The model computes **the state of a claim on a given record, under given law, at a given procedural posture** — and how that state changes when facts resolve, evidence is excluded, defenses land, or a judge rules on a discretionary point.

It does not predict judges. It does something more useful: it makes the *structure* of winning and losing explicit, so that every weakness in a case is a named, priced, attackable object — and every argument is built on the strongest ordering of the truth.

## 2. The atomic units (the zeros and ones)

### 2.1 The fact atom
The smallest unit of the battlefield is the **atomic factual proposition**. Facts are not boolean — litigation runs on the unknown — so every fact carries a **three-valued truth state** plus a **credence**:

- `ESTABLISHED` — provenanced to a document/admission/record the other side cannot credibly deny
- `ASSERTED` — claimed by a party, supported by some evidence, not yet tested
- `DISPUTED` — both sides have evidence or assertions in conflict
- `UNKNOWN` — no evidence yet (awaiting discovery, a witness, a document)
- `REFUTED` — affirmatively disproven: the record establishes the proposition is **false** (added 2026-10-30 at Ian's catch — he was right to poke this)

`UNKNOWN` and `REFUTED` are not neighbors; they do different work. UNKNOWN is an *absence* — the burden rule decides who pays for it, and only at decision time. REFUTED is a *negative proof*, available immediately: a REFUTED fact that an element requires **fails that element outright**, at any posture, and a REFUTED opponent fact deletes their attack rather than merely weakening it. The asymmetry matters in simulation too: resolving an UNKNOWN is worth the swing it creates; proving a REFUTATION is worth that plus the credibility damage it does to everything else its proponent asserted.

Credence (0.00–1.00) sits under the state: how strongly the *evidence*, not the hope, supports the proposition. Provenance and reliability (from the walkthrough's `facts` table) feed credence; a narrative-only fact caps lower than a document-backed one. *(V1 lesson preserved: a fact never silently graduates.)*

### 2.2 The element
An **element** is a predicate that must evaluate **TRUE** for its claim to live. Each element carries:

- its defining authority (fetched, stored, byte-identical quotation — Article I)
- **burden holder** (us / opponent) and **standard of proof**, modeled as a threshold: preponderance ≈ credence > 0.50; clear and convincing ≈ > 0.75; beyond reasonable doubt ≈ > 0.90 [P — thresholds are modeling conventions, recorded as such]
- sub-factors and negating factors (v1's burden profile, kept)

### 2.3 The burden rule — how UNKNOWN becomes an outcome
This is the engine's core trick, and it is genuinely how law works: **at decision time, an element still UNKNOWN resolves AGAINST its burden holder.** Burdens are the law's built-in rule for converting ignorance into outcomes. A model without burdens would stall on every missing fact; a model with them always terminates — and, before decision time, it can price exactly how dangerous each unknown is.

### 2.4 The claim
A claim is a **conjunction (AND)** of its elements: one element FALSE (or UNKNOWN against our burden at decision time) and the claim falls — *unless* the law provides alternative paths, which are modeled as OR-groups of elements. Claims also carry a **remedy model**: arithmetic over facts (damages = unpaid amount + penalty-days × daily rate, capped; fee-shifting flags; interest), so a claim's *value* computes alongside its viability.

### 2.5 The three kinds of defense
1. **Element attack** — drive one of our elements to FALSE, or hold it UNKNOWN against our burden (dispute the fact, exclude the evidence, contest the element's definition in law).
2. **Affirmative defense** — a mini-claim of their own: its own elements, *their* burden, evaluated by the same machinery with the sides flipped.
3. **Gate (bar) defenses & prerequisites** — evaluated **before the merits**: limitations periods, standing, exhaustion, filing prerequisites, contractual preconditions. A gate at FALSE ends the computation regardless of how strong the merits are. Penalty-accrual rules and pre-suit demand requirements live here too — as gates and as remedy arithmetic.

### 2.6 Evidence
Evidence items support facts; each carries an admissibility state (`admitted / challenged / excluded / untested`). Exclusion is a battlefield event: flip a key exhibit to `excluded` and every fact it alone supported drops toward UNKNOWN — and the burden rule does the rest. The simulation (§4) attacks here first, because opposing counsel will.

### 2.7 Authority weight
Authorities are not equal: constitution > statute > regulation > binding precedent (same jurisdiction, higher court) > persuasive authority. Weight decides conflicts between rules and whether an authority *defines* an element or merely *argues* about it. Bindingness is a property of the authority relative to the forum — stored, never assumed.

### 2.8 The judge layer (discretion nodes)
Some battlefield points are not rule-determined: credibility calls, evidentiary close calls, equitable relief, case-management rulings. These are modeled as **decision nodes** with branches, not booleans:

- **Constrained points** — the law leaves one lawful answer; model as fixed.
- **Discretion points** — model as branches with stated bases (e.g., "court credits contemporaneous texts over after-the-fact testimony — branch A; court finds both self-serving — branch B"). The simulation reports outcomes *across* branches, never a single fake-certain answer (Article VII).

## 3. Evaluation: how a battlefield state is computed

### 3.0 Who judges what — the two layers (clarified 2026-10-30, at Ian's challenge)

Ian's objection, and it is correct: *"He sent a text message"* versus *"the text message was sexual"* is not a mathematical comparison. No code can read a sentence and decide whether it is sexual in nature, severe, or pervasive. Any design claiming the whole evaluation is deterministic code is lying about where the judgment lives. The honest architecture has **two layers**:

**Layer 1 — Assessment (agents and humans judge).** Every semantic question is answered by an agent (or the user) and **recorded as a structured assessment with its reasoning**: Does this fact support this element? How strongly? Is this conduct "sexual in nature" under the cases that define it? Each assessment stores: the question, the answer, a credence, the evidence spans relied on, the authorities consulted, and who/what made the call. Adversarial agents argue the other side of high-stakes assessments; unresolved disagreement lowers the credence and can route the question to the human. *This layer is judgment — irreducibly.*

**Layer 2 — Computation (code combines).** Everything that happens *to* those recorded judgments is deterministic code: gates before merits, the AND of elements, the burden rule converting UNKNOWN at decision time, credence vs. threshold, posture-mode rules, remedy arithmetic, and the simulation's recomputations (flip one recorded input, recompute the whole battlefield). Given the same assessment set, the output is identical, every time — and if the output ever changes, the event log shows exactly which assessment changed, who changed it, and why.

The legal analogy is the **special verdict form**: the fact-finder answers written interrogatories (judgment); the court applies the combination rules to the answers (mechanics). Agents answer interrogatories. Code applies the verdict form. That division — not "code understands law" — is what makes the disposition *computable* without pretending sentences are numbers.

*Worked micro-example (Ian's):* Fact atom: "On Mar 3, 21:42, the supervisor texted the plaintiff: [verbatim content]" — provenance: screenshot, ESTABLISHED that it was sent. Assessments (Layer 1): "content is sexual in nature" — agent: yes, credence 0.85, quoting the span, citing the definitional cases; adversary agent: argues context/joke, credence impact recorded. "Severe or pervasive" — agent: a single message, contested; a pattern of messages raises it — which is why the engine (Layer 2) then flags *were there other messages?* as a high-leverage unknown and prices it in discovery. Layer 2 never read the text. It combined recorded answers — and knew exactly which answer the claim hinges on.

### 3.0.1 Where case law lives in Layer 1 (added 2026-10-30, Ian's breach-of-the-peace question)

Case law enters the machine at two depths, and Layer 1 is the deeper one:

1. **Element-defining law (fetched at the Law stage, before assessment).** The authorities that define the elements and their tests — stored, sourced, quoted byte-identically. This is the measuring stick rack.
2. **Fact-pattern law (fetched inside Layer 1, on demand).** When an element cannot be answered on its face — the facts sit near a line the statute doesn't draw — the assessing agent must go and get the cases where courts drew that line on real facts, and reason **by analogy**: our facts against the decided facts, deltas named. The assessment record stores the cases it analogized from, not just its conclusion. If the agent cannot find the standard, it fetches before it judges — a loop back to the Law stage, with Article I binding throughout. Assessing without fetching, when the element is indeterminate, is a constitution violation.

*Ian's example — repossession and breach of the peace (UCC §9-609's self-help limit):* the element is "proceeded without breach of the peace." Facts: a gate; the tow agent opened it. On its face the element is unanswerable — the statute doesn't define the line. The decided spectrum does: entering a **locked/closed structure** has been held a breach; taking from an **open driveway** generally is not; an **unlocked gate that swings open** sits between, with courts reasoning from physical force, enclosure, and objection at the scene; a **half-closed gate** may have no case at all. The assessment therefore reads: our fact placed on that spectrum, the nearest decided neighbors on both sides, the factual deltas that matter (locked? forced? enclosed? objection?), and a credence that honestly reflects where on the spectrum we land — contested and gray if the nearest neighbors split. The adversary's job in Layer 1 is precisely to find the counter-analogy: their best case, closest facts, opposite result. If neither side's analogy dominates, the element is *supposed* to come out contested — that is the machine telling the truth about the law, and it prices the missing facts (was it locked? was there a chain?) as discovery targets accordingly.

## 3.1 Evaluation mechanics

**Element evaluation.** For one element, at one moment, on one record:

```
inputs: mapped facts (truth states + credences), sub-factors,
        negating factors (incl. opponent's mapped facts), posture mode (§3.1)
output: element state ∈ { SATISFIED, FAILED, OPEN }
        + effective credence + the list of facts that decided it
```

An element is SATISFIED when its supporting facts clear the burden threshold and no negating factor defeats them; FAILED when a necessary fact is FALSE or a negating factor is established; otherwise OPEN — with the burden rule recording *who loses if it stays open*.

**Claim evaluation** = the conjunction over elements, evaluated through the gates first:

```
gates all TRUE?  →  elements: any FAILED → claim DEAD (name the element)
                    all SATISFIED     → claim ESTABLISHED on this record
                    else              → claim OPEN, with its OPEN elements
                                        ranked by danger (§4.2)
remedy model computes in parallel → claim value range
```

**Every evaluation is a stored snapshot** — inputs hashed, outputs recorded, reproducible (`characterizations` table in the walkthrough becomes this snapshot store). Re-running after new evidence produces a new snapshot; the case's *history of its own strength* is visible — which is the event log Ian asked for, at the level that matters.

### 3.2 Procedural posture changes the evaluation rules
Same battlefield, different physics per stage — this is computable and it is how lawyers actually think:

| Posture | Fact treatment | What kills a claim |
|---|---|---|
| **Pleading** (motion to dismiss) | Our alleged facts taken as TRUE | An element missing *as pleaded*, or a gate |
| **Summary judgment** | Facts must be evidence-backed; genuine disputes survive | An element with no admissible evidence, or undisputed facts against us |
| **Trial** | Credence vs. the standard-of-proof threshold; burden rule live | Any element below threshold at decision |

A claim can be simultaneously *alive at pleading* and *dead at summary judgment* — the model says both, in those words, and the gap between them *is* the discovery plan.

## 4. The simulation (what makes it warfare, not bookkeeping)

### 4.1 Forward run
Current record → per-element states → per-claim disposition + value range → the case's overall posture, stated claim by claim.

### 4.2 Attack simulation (red team)
For each of our claims, the simulator plays opposing counsel: enumerate the cheapest attacks per element (challenge this exhibit's admissibility; dispute this fact with that declaration; argue this element's definition from that case) and recompute after each. Output: **each claim's center of gravity** — the element whose flip kills it — and the attack most likely to be used against it. Defense preparation is then aimed, not general.

For their claims against us, the same machinery runs in mirror: our attack surface on *their* elements, ranked by cost and lethality. This is the dissection protocol with teeth.

### 4.3 Sensitivity analysis — pricing the unknowns
For every UNKNOWN or DISPUTED fact, recompute the case with it resolved for us, then against us. Facts whose resolution changes a disposition are **high-leverage**; facts that change nothing are noise. Output: the **discovery target list, ranked by outcome leverage** — discovery stops being a fishing trip and becomes a shopping list with prices. This ranking also feeds the gap list: a gap is no longer just "missing," it carries the value of closing it.

### 4.4 Branching over discretion
Simulations branch over the judge layer's discretion nodes (§2.8): outcomes reported as a distribution across branches ("the fiduciary claim survives SJ in the branches where the court treats the texts as contemporaneous — and the record work that makes that branch more likely is X"). The system never reports a single probability for a judge. It reports the branch structure and what record-building moves us between branches.

### 4.5 Output: argument structure
The simulation's final product is the **structure of the document before drafting**: lead with ESTABLISHED elements and their strongest facts; spend pages on contested elements in proportion to their lethality; write discovery-driven sections around high-leverage gaps; pre-answer the predicted attack on the center of gravity inside our own filing. Drafting (separate spec) consumes this ordering — it does not invent its own.

## 5. The worked example — Romine wage claim, computed

*(Ian's own matter, stated in the voice note: caregiver work; quit after being cursed at; ~$300 docked from the final pay over allegedly broken items; ~$200 demanded afterward by text; a laugh-react in reply. Statutory references are as Ian described them — California's 72-hour final-pay rule and the up-to-30-days waiting-time penalty — and are flagged here exactly as the pipeline would: to be fetched and verified from source before any real use. Amounts marked ~ are as stated in the note.)*

**Gates.** Forum choice is a node (court vs. Labor Commissioner) — modeling, not blocking. Limitations clock: running, not near. No contractual pre-suit demand gate known. → Gates pass; merits compute.

**Claim 1 — unpaid wages (the ~$200).**
Elements: (a) employment relationship — facts: job posting, text threads, payment history → **ESTABLISHED**. (b) wages earned and unpaid — the ~$200 balance: she *paid a reduced amount*, which is itself an admission a balance computation existed; the exact earned figure is **ASSERTED/DISPUTED** — she claims breakage offsets. (c) no lawful offset — her deduction rests on alleged breakage: no receipts or photos in *our* record; hers unknown → **OPEN, high leverage**.
Remedy arithmetic: principal = the unpaid balance as proven.

**Claim 2 — waiting-time penalties (the multiplier).**
Elements: (a) Claim 1's wage element unpaid at the 72-hour mark → on the note's timeline, **SATISFIED** (payment, when it came, was short). (b) **Willfulness** — the fight. Her negating factor is written into the statute's logic: a *good-faith dispute* over whether wages were due defeats willfulness. Her breakage claim is therefore not really about $200 — **it is an attack on Claim 2's willfulness element**, and the model flags it as such: the center of gravity of the entire case. Facts bearing on it: the accusation surfaced only at final pay; deductions were unilateral; the laugh-react to a written demand (credibility/discretion flavored); her pattern of non-payment to others (ASSERTED, narrative provenance — capped credence, likely inadmissible as character evidence: the model marks it *context, not load-bearing*).
Remedy arithmetic: penalty = days late × daily wage, capped at 30 days — the arithmetic that turns a $200 claim into a four-figure one, computed exactly, from stored facts.

**Simulation results (illustrative, on the note's record):**
- Forward: Claim 1 viable; Claim 2 lives or dies at willfulness.
- Attack sim: her cheapest, best attack is manufacturing the good-faith dispute (receipts, photos, a repair bill). Our counter-record: demand texts pre-dating any breakage documentation, timing of the accusation, absence of any contemporaneous complaint about breakage during employment.
- Sensitivity: the single highest-leverage unknown is **whether she can document breakage** (flips willfulness). Second: the exact final-pay date arithmetic (drives the penalty day count). Discovery/request list falls out ranked: any breakage documentation; payroll/payment records; the full text thread (already partly in hand).
- Posture note: at pleading, all of this is alleged-fact-true and the claims compute strong; the model's SJ-mode run is the honest one, and it points at the same two unknowns.

That is the whole machine in miniature: gates, elements, a negating factor doing strategic work, remedy arithmetic, a center of gravity, and a discovery list with prices.

## 6. Storage additions (beyond the walkthrough's tables)

- `facts` gains: `truth_state` (established/asserted/disputed/unknown/refuted), `credence` — with a stored reason whenever either changes (event log discipline).
- `element_evaluations` — snapshot store: element, posture mode, inputs (fact ids + states + credences), output state, effective credence, deciding facts, computed_at, model version.
- `gates` — per case/claim: kind, rule (authority-linked), state, evaluated_at.
- `remedy_models` — per claim: formula (structured), inputs (fact-linked), computed range.
- `decision_nodes` — judge-layer points: kind (constrained/discretion), branches, basis notes; simulations reference them.
- `simulation_runs` — kind (forward/attack/sensitivity/branch), scenario definition, results, the ranked outputs (centers of gravity, discovery targets).
- `fact_events` — the append-only event log: every fact/element/gate state change, when, by whom/what, why. (The case's memory of itself; feeds the position's history.)

## 7. What the model refuses to compute

- A witness's live credibility. (Branched, labeled, never scored as fact.)
- A judge's temperament beyond documented, sourced tendencies — and even those enter as branch bases, not numbers.
- Settlement value as a single number. (Ranges from remedy models + branch structure; the negotiation is the user's.)
- Anything from law it has not fetched. (Article I outranks the model itself.)

## 8. Open decisions [O] — for Ian

- **O-M1 — Credence representation.** Numeric 0–1 (as sketched) vs. qualitative bands mapped to numbers internally. Numbers invite false precision; bands lose arithmetic. Proposal: numeric internally, bands displayed.
- **O-M2 — Judge layer scope at v1.** Branch structure only (proposed), vs. adding sourced judge-tendency research later. **Proposal: branches only at v1.**
- **O-M3 — Posture modes.** All three evaluation modes at v1, or pleading + SJ first (trial mode when a case nears trial)? **Proposal: pleading + SJ at v1.**
- **O-M4 — Attack simulation depth.** One-ply attacks at v1 (their best single move per element) vs. deeper trees. **Proposal: one-ply, ranked — depth follows evidence of need.**
- **O-M5 — Who sees scores.** Characterization values are attorney work product in spirit; the model's outputs inherit the case's confidentiality tier, and gray-zone human review is mandatory — confirm this stays a hard rule, not a setting.

## 9. Why this is the moat (stated once, plainly)

Anyone can buy the same models, the same case-law databases, the same compute. What they cannot buy is *your* case already atomized — every fact provenanced, every element mapped, every gap priced, every citation verified — because producing that record requires the discipline this constitution imposes at every step, on every case, whether or not anyone feels like it that day. The model is the spell; the disciplined record is the spellbook; both compound with every case worked. That is what a billion dollars can't shortcut.
