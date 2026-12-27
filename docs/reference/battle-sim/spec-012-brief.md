# Spec 012 — The Brain: a constitution for solving legal problems

**Naming (Ian, 2026-11-04):** Vision Law (product) → the Brain (agent layer) → **Battle-Sim** (the claim-disposition simulation capability on the Battlefield Model), operated by the orchestrator persona **Ross** (War Room v1 name, revived).

**Status:** BRIEF DRAFT v0.3 — v0.1 from Ian's stated philosophy; v0.2 folded in the War Room archaeology corrections; v0.3 records Ian's 2026-10-30 direction: **start fresh** — no War Room refactoring. The design now lives in two companions to this brief: `brain-walkthrough.md` (a user story through one case, stage by stage: storage, schemas, MCP tools) and the fresh `brain/` folder (`INSTRUCTIONS.md` — the agent constitution and position protocol; `SKILLS.md` — the skill-set contract). Awaiting Ian's review before council on the [O] decisions.
**Numbering note:** 011 is the parked retention pre-draft. This spec pulls the agentic layer forward ahead of retention/sharing/integrations by Ian's direction (2026-10-30): the Brain is "the most important feature of the entire app." Drafting (the output engine) remains a separate, later spec that sits on top of the Brain.

---

## 1. What this is

Not a feature. A **constitution and instruction manual** that any agent operating inside Vision Law must follow to work a legal problem — from intake to the threshold of drafting — the same way, every time, with every step inspectable.

The product idea it serves: a legal personal assistant with a structured, superior legal brain. A new case arrives; the documents are dumped in; the attorney or pro se litigant adds narrative context; the system stores everything in a structured case workspace; and when a pleading, motion, or letter must be answered, the system **dissects it systematically** — controlling law, elements, facts, gaps — before a word is drafted.

**The central question the Brain exists to answer, per claim and per defense:**

> **Can the disposition of a claim be computed?**

The Brain treats law like a math problem wherever it honestly can: elements are the terms, proven facts are the values, controlling law supplies the rules of the operation. Where it cannot — interpretation, discretion, the judge drawn — the Brain must *label* the judgment call as judgment, never dress it as computation.

## 2. The constitutional articles (non-negotiable, agent-facing)

These are written as instructions to the agent, because that is what they are.

- **Article I — Law is retrieved, never recalled.** No statement of law, and no case citation, may come from model memory. Every legal proposition must be fetched from a reputable source at working time (CourtListener; vLex where available; licensed sources if acquired) and stored with its source and retrieval date. A proposition without a stored source does not exist.
- **Article II — Facts come only from the record.** Facts enter the workspace from exactly two doors: the case documents, and the user's narrative. The narrative supplies context the documents cannot explain themselves; it does not override documents, and conflicts between narrative and documents are flagged, never silently resolved. The agent invents no facts.
- **Article III — Every element is accounted for.** Each element of each claim or defense carries an explicit status: *supported* (mapped to facts), *contested* (facts cut both ways or the other side disputes them), *missing* (no fact yet — e.g., awaiting discovery), or *not applicable* (with the reason). A missing element is notated as a gap. Gaps are never papered over, in analysis or in anything drafted from it.
- **Article IV — Posture before analysis.** Before law is gathered, the workspace records the user's intention: offense or defense; the claims, defenses, and counterclaims in play. Research without a recorded posture is wasted motion.
- **Article V — Decomposition before drafting.** No drafting begins until the workspace holds: the case summary, the recorded posture, the documented controlling law, the element sets, and the fact↔element map. An agent asked to draft early must say which pieces are missing.
- **Article VI — Everything is verified by an adversary.** Draft analysis passes adversarial review: an agent whose job is to attack the map — wrong law, stale law, element unproven, citation that does not say what it is claimed to say. Citation verification is its own gate: every cited authority is re-read at the source.
- **Article VII — Subjectivity is labeled, not hidden.** Where an outcome turns on interpretation or discretion, the workspace records it as a judgment call with the competing readings stated. The computation shows its work and marks where the math ends.
- **Article VIII — The workspace is the memory.** Nothing lives only in a conversation or a context window. Every artifact of thought — summary, law, elements, mappings, gaps, outlines — is stored structured in the case workspace, retrievable by random access (database, not document piles), so any agent can pick up any case cold and know exactly where it stands.

## 3. The pipeline (stages, inputs, outputs)

| # | Stage | Input | Stored output |
|---|-------|-------|---------------|
| 0 | Workspace creation | New matter | Case workspace bound to the matter (Vision Law spec 006) |
| 1 | Intake | Documents (via spec 007 ingestion/OCR) + user narrative | Document set; narrative record; intake flags (conflicts, illegibles) |
| 2 | Case summary | Documents + narrative | Case summary — the case as the system will reason about it |
| 3 | Posture | User intention; case summary | Posture record: side, claims / defenses / counterclaims in play |
| 4 | Controlling law | Posture; jurisdiction | Authority records: statutes, rules, controlling cases — each with source + retrieval date (Article I) |
| 5 | Elements & definitions | Controlling law | Element sets per claim/defense; pinned definitions |
| 6 | Research | Elements; open questions | Case-law research records, tied to the elements they bear on |
| 7 | Fact↔element mapping | Fact base (documents + narrative); element sets | The map: every element × status (Article III); gap list incl. discovery-pending items |
| 8 | Disposition computation | The map; authorities; labeled judgment calls | Per-claim/defense computed posture: elements proven / contested / missing; strength statement with its work shown (Article VII) |
| 9 | Outline | Disposition; user direction | Argument outline — the last Brain artifact; drafting (separate spec) consumes it |

**The dissection protocol (the mirror image).** When the task is *responding* to an opponent's pleading, motion, or letter, the same pipeline runs against their document: their assertions are decomposed into claims/defenses and elements; every authority they cite is re-fetched and verified at the source (Article VI); their alleged facts are mapped against *our* fact base; their missing elements and unsupported assertions become our gap list — which becomes the outline of the response.

## 4. The stored case model (shape only — schema is the plan phase's job)

Workspace (per matter) holding: narrative record · case summary · posture record · fact records (each with provenance: document + location, or narrative) · authority records (proposition, source, retrieval date, verification status) · element sets · fact↔element mappings with status · gap list · research records · disposition computations · outlines · review records (adversarial findings and their resolutions).

Standing properties: every record knows which stage produced it and from what inputs; every legal proposition carries its source; every fact carries its provenance; statuses are enumerable, never free-text vibes.

## 5. Relationship to what already exists

- Sits **on** spec 006 (matters = workspaces) and spec 007 (documents = intake shelf). Neither needs redesign; the Brain is the missing layer between them and drafting.
- Drafting decisions O-D1–O-D4 stay deferred: the Brain's outputs are deliberately format-neutral. Archaeology correction to the v1 record: mature v1 drafts were **structured JSON** (a defined `DRAFT.json` block schema) with HTML as the render/export target and the freestyle format — which makes Ian's O-D1 leaning (structured JSON content rendered through HTML templates) not just a preference but what v1 actually converged on.
- Calendaring rule packs (spec 009) are the administrative cousin of this spec's authority records: versioned, sourced, DEMONSTRATION-labeled until a qualified content owner asserts correctness. The same humility applies to law content here.

## 6. Open decisions [O] — for council, not to be guessed

- **O-12-1 — Sources at launch.** CourtListener is reachable today (API/MCP) and is the **only** research backend named anywhere in the v1 files (via the legal-hub MCP); archaeology found no mention of vLex or LexisNexis in the repo, though Ian recalls vLex helping in practice. Is LexisNexis (or an equivalent licensed source) to be acquired, and at what point does its absence block a "reputable source" claim for a given jurisdiction's controlling law?
- **O-12-2 — Where the Brain runs.** Laravel AI SDK agents inside the app (the standing architecture) vs. a Python worker service (the standing OCR pattern) vs. a split: pipeline orchestration in Laravel, heavy research/extraction in the worker.
- **O-12-3 — Enforcement.** How the constitution is enforced on agents: stage gates in code (an agent literally cannot draft without the stored artifacts), review agents only, or both.
- **O-12-4 — Human checkpoints.** Which stage transitions require the user's explicit approval before the pipeline proceeds (posture confirmation is the obvious one; disposition sign-off?).
- **O-12-5 — Jurisdiction scope at v1.** One jurisdiction done properly (which?) vs. jurisdiction-agnostic skeleton with thinner law coverage.
- **O-12-6 — Roadmap displacement.** Retention (011 pre-draft) and the rest of the old order (sharing, integrations) — do they wait until the Brain's v1 ships, or interleave?

## 7. Non-goals for this spec

- No drafting engine (separate later spec; this spec ends at the outline).
- No autonomous anything: no filing, sending, or submitting. The Brain advises and prepares; the user acts.
- No UI beyond the minimum needed to inspect and correct the workspace (the Brain must be *correctable* — a wrong fact or mapping the user can't fix would violate Article II in practice).
- No claim that computed dispositions are predictions of outcomes; they are structured accounts of where a claim stands on the current record, labeled as such (Article VII).

## 8. Path from here

Brief (this document) → archaeology findings folded in → council on the [O] decisions → plan → **Ian's approval** → execution. Nothing in this spec is code yet, by design: the constitution comes first, and it must be right before it is enforced.

**Canonical process definition:** `the-process.md` in this folder (written 2026-10-30 at Ian's direction) — Stages 0–15 plus cross-cutting rules, defining the process from intake through intention/strategy, claims/defenses, law, elements, research, fact cartography, mapping, Layer 1 assessment, Layer 2 computation, simulation, outline, draft, and the standing dissection track. Where this brief and `the-process.md` differ, the process document governs. Build/technology planning follows Ian's review of the process artifact.
