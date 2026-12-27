# Design Note — Distilling Skills from Decision Traces

**Status: [P] PARKED — proposed, not decided.** Captured 2026-11-04 at Ian's
direction so the schema and skills work do not accidentally preclude it.
Nothing here is built, scheduled, or promised. It becomes real only if Ian
pulls it forward when the skills layer (build step 5) is designed.

**Source:** Zachary Blumenfeld (Neo4j), "Make Your AI Agents Predictable
With Graph Engineering," AI Engineer, Nov 3, 2026 — the segment on
distilling skills from memory graphs (~8:08–9:20), assessed against our
own architecture the same evening. Concepts restated in our terms; the
mechanism below is adapted, not copied.

---

## The idea

The 13 skills in `SKILLS.md` are written by hand, in advance. This note
adds a **second source of skills: Ross's own work.**

As cases run, the Brain already stores complete decision traces —
`brain_events` (append-only), `assessments` (every judgment, with
reasoning and evidence), `characterizations` (every computation, with
its inputs hash), `workspace_outputs` (consolidated results per task).
Those traces are the record of *how a kind of job actually got done
well*: which slices were pulled, which assessments mattered, where the
human corrected course, what the verification passes caught.

**Distillation** = compiling a set of successful traces for a recurring
job type into a *draft* procedural skill: the step sequence, the
decision points, the escalation triggers, and the tool patterns the
successful runs actually used — with a provenance link from every step
back to the run(s) it was distilled from.

## Why it fits this system (and only this kind of system)

- **Traceability is the governing principle.** A hand-written skill
  asserts "do it this way." A distilled skill can *show its work*: this
  step exists because runs X, Y, Z succeeded through it; this checkpoint
  exists because run W failed without it. That is the same reason
  backwards from conclusion to source that the rest of the Brain is
  built on.
- **The traces already exist by design.** Distillation consumes rows the
  schema stores anyway; it requires no new surveillance of the work.
- **It compounds.** Hand-written skills encode what we *expected* the
  work to be. Distilled skills encode what the work *turned out to be*
  — including the corrections Ian made at checkpoints, which are the
  highest-value signal in the system and currently evaporate into
  individual cases.

## Hard rules (non-negotiable if this is ever built)

1. **Distilled skills are drafts, never auto-promoted.** A distilled
   skill becomes operative only through the same human ratification as
   a hand-written one. The system may propose; it may not adopt.
2. **Provenance is mandatory.** A step with no trace behind it does not
   ship in a distilled skill. (Article I's rule, applied to procedure:
   retrieved/shown, never recalled/invented.)
3. **Case data does not leak across matters.** Distillation extracts
   *procedure* — step shapes, decision structure, tool patterns — never
   facts, text, or strategy from any case. The extraction boundary is
   the same confidentiality boundary as everything else in the Brain,
   and distilled drafts are reviewed for leakage before ratification.
4. **Versioned, with drift visible.** When later runs diverge from a
   ratified skill, that divergence is itself a reportable signal
   (the skill is stale, or the runs are drifting — a human decides
   which), never a silent auto-update.

## Schema implications (why this note exists now)

Nothing in schema v0.1–v0.5 precludes distillation — traces are stored
and append-only. Two things the future skills registry must include
when it is designed, or this becomes impossible to retrofit honestly:

- A **skills table** (name, version, status: draft / ratified /
  superseded, source_kind: hand_written / distilled).
- A **skill_provenance link** (skill version → brain_events /
  workspace_outputs / characterizations it was distilled from), so
  rule 2 is a constraint, not an intention.

## Open questions (for the step-5 design session, not now)

- What counts as a "successful" trace — outcome only, verification
  passes clean, human checkpoint approvals, or all three?
- Minimum trace count before a job type is distillable.
- Who distills — Ross himself offline, or a separate pass? (Leaning:
  a separate, slower pass whose only output is drafts for review.)
- Does distillation belong in Battle-Sim's story for procurement
  ("the system improves from its own audited work, under human
  ratification") or is it an internal capability only?

*Related candidate from the same source, not part of this note:
branch observability across decision_points/decision_branches
("which branches were taken, which never were") — a governance report
over rows the schema already has; raise again if the tool catalog is
revisited.*
