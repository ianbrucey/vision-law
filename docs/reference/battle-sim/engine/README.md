# Battle-Sim core — Layer 2 reference implementation

v0.1 · 2026-11-04 · `~/workspace/vl012-spec/battle-sim-core/`

The deterministic half of Battle-Sim. **The verdict form, not the jury.**

## The doctrine in one paragraph

Sentences never become booleans, and this code never tries. Every semantic
judgment — does this evidence support this element, how strongly, does this
conduct fall within the standard — is made by Layer 1 (agents and humans) and
recorded as an *assessment*: a call, a credence, the reasoning, the evidence.
This engine receives only those recorded judgments, shaped like the schema's
rows, and does the part that must be mechanical to be auditable: gates first,
then the AND of a claim's elements (with OR-groups for alternative theories),
the OR-of-necessity across a motion's arguments, the burden rule for whatever
was never proved, threshold comparison, remedy arithmetic, and sensitivity —
pricing each unknown by how much the outcome swings on it. Same inputs, same
output, forever; every result carries a hash of its inputs.

## Layout

- `engine.py` — the whole engine (~330 lines, stdlib only). The module
  docstring carries the five conventions (C1–C5) explicitly, because they are
  modeling choices, not laws of nature.
- `fixtures/count1.json` — SnatchMasters Count I on the real record of
  2026-11-04. Assessments transcribed from the claims-anatomy matrix.
- `fixtures/count1_after_supplement.json` — the same file with one change:
  a hypothetical defense supplement (assignment + payment ledger) and the
  Layer 1 judgment it would produce on I-3.
- `fixtures/romine.json` — the Battlefield Model's worked example
  (battlefield-model.md §5). Penalty figures are Ian-described; the daily
  wage and days-late are illustrative placeholders.
- `run_tests.py` — 25 known-answer checks. Every expectation was derived
  by hand from the case records *before* the engine ran; the engine is
  graded against the hand analysis, never the reverse.

## Run it

```
python3 run_tests.py        # 25 checks
```

## What the first runs showed

- **Count I, today's record → GRAY ZONE (0.50)**, center of gravity =
  justification (I-3), which stands *only* by the burden rule — the defense
  has proved nothing. Remedy: $1,948.47 proven / $15,257.47 as claimed.
- **Sensitivity ranks the missing justification evidence first** (swing
  0.425, gap refs attached: Rog 3/22, Rog 2/RFP 2) — the engine independently
  reproduces the conferral letter's ask list. And it surfaces the next
  constraint the hand analysis underweighted: even resolving I-3 *for* us
  leaves the run gray, because damages proof (I-6, 0.55) becomes the weakest
  link.
- **Run B (their supplement lands) → WEAK**: I-3 fails on proof; the count
  survives only on the unproven breach-of-the-peace strand, while I-5's
  no-notice strand stands untouched on admissions.
- **Romine** reproduces the model document: Claim 1 weak on the unproved
  offset; Claim 2 gray with willfulness as center of gravity and the
  breakage documentation as the highest-leverage unknown in the case.
- **The FBPA gate test** uses the case's own open question: with no pre-suit
  demand in the record, Count IV is `gate_failed` at SJ posture and proceeds
  at pleading posture — posture is an input, not an assumption.

## Conventions awaiting ratification (Ian's calls, flagged not smuggled)

- **C1** — an adversary disagreement discounts the primary credence by
  0.5× the adversary's credence. Arbitrary constant; tunable.
- **C4** — a by-default satisfaction is worth exactly the threshold (0.50).
- **C5** — band edges (gray 0.40–0.65; weak below 0.40 for a surviving
  group). Display stays plain-language bands only, per the locked decision.

## Deliberate limits of v0.1

- No persistence: inputs are JSON documents shaped like schema rows. The
  production port is a Laravel service behind `POST /characterizations/
  evaluate` (api-contract.md) calling this same logic — the fixtures become
  its integration tests.
- Assessment aggregation is one convention (C1), not a learned model.
- Remedy formulas: sums and a capped per-day accrual only. Interest,
  trebling switches, and fee-shifting are remedy-model rows the schema
  already anticipates; the evaluator grows as real cases demand them.
- Judge layer: branch effects are inputs (`branch_effects`); choosing
  *which* decision points exist remains Layer 1 / human work.
