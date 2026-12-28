# 014 - Vision Systems: get an agent running - Decisions

**Status:** DRAFT
**Author:** Justice
**Date:** 2026-11-21

> [D] = decided, [P] = proposed, [O] = open question with a stop
> condition. Builders stop on [O] items rather than inventing
> answers.

## Decided

| Date | ID | Decision | Why | Alternatives considered | Recorded in |
|---|---|---|---|---|---|
| 2026-11-21 | 014-D05 | **The one-long-chat versus front-desk-handoff design question is DEFERRED until an agent exists.** This spec builds the front desk as the agent and the matter workspace route as the drill-in; the architecture question reopens after the agent exists. | Ian's Nov 21 voice-note direction, relayed in TASK-2026-11-21-02: "Build the agent first." | Decide the architecture now (rejected: there is no agent behavior to judge the shape against yet) | 00-brief.md |
| 2026-11-21 | 014-D06 | **Base branch is `spec/012-chat-live`** (worktree `/opt/vl-spec014`, HEAD c8befbc). The agent code lives there; the spec package is created on that branch. The UI slice waits on Spec 013 Ticket 6. | The AgentRunner seam, the front-desk controller, and the chat persistence all live on the 012 branch, which is unmerged. Branching from `main` would lose them. | Base on `main` (rejected: the agent seam is not on `main`); wait for 013 to merge (rejected: backend and tool work does not need the UI) | 01-archaeology.md |
| 2026-11-21 | 014-D07 | **Sample data only through any hosted model** until the tenancy (014-D02) and audit decisions land. | The spike brief's constraint, carried forward: no client or case material runs through a hosted model before those decisions exist. | Real data once the key lands (rejected: the key is a runtime prerequisite, not a data decision) | 00-brief.md |
| 2026-11-21 | 014-D08 | **Abort cleanup is an absolute bar, not parity.** After a mid-stream abort, no orphan process or run task may remain. The fix is landed in this spec (Ticket 2) and proven by `agent-service/test_abort.py`. | Spike review finding 5 (TASK-2026-11-14-03): the current `app.py` never closes the async generator on disconnect, and the Claude baseline itself may leak its SDK subprocess. Parity with a leaky baseline would bless the leak. | Parity bar (rejected: see the review) | 01-archaeology.md, 06-plan.md Ticket 2 |

## Proposed

| Date | ID | Proposal | Why | Alternatives considered | Status |
|---|---|---|---|---|---|
| 2026-11-21 | 014-D09 | **The spike brief amendment (10 changes) is folded in by Zuri as brief author before the spike runs**, and Ian's approval is recorded on the amended brief. | The brief on file is still the Nov 14 DRAFT; Justice's review returned 10 required changes that are not in it. The spike must not run on the unamended draft. | Run the spike on the draft as filed (rejected: the review's changes are the difference between a spike that proves something and one that passes without proving it) | [P] - owner Zuri |

## Open

| Date | ID | Question | Stop condition | Notes |
|---|---|---|---|---|
| 2026-11-14 | 014-D01 | **Runtime commitment: ADK or Claude stays?** | The spike's findings note is filed AND Ian records the commitment with the reason (A-10). No production ADK implementation starts before then. | ADK is presumptive (Ian, Nov 14); Claude is the built, runnable fallback. |
| 2026-11-14 | 014-D02 | **Tenancy: single-tenant vs multi-tenant with managed sessions?** | Ian decides after the spike reports. The findings note describes observed behavior and lists options; it makes no tenancy recommendation. | The one-org-per-user model stands until decided. |
| 2026-11-21 | 014-D03 | **Agentic memory store shape (Battle-Sim): new tables vs reuse?** | The memory design ticket (Ticket 8) settles it; if schema is needed, it gets its own brief. This spec's agent does not depend on it. | Direction is set (in-house, Battle-Sim: persistent case model, per-job workspace, traceability governs); the tables are not. |
| 2026-11-21 | 014-D04 | **First live model provider: Claude via LiteLLM inside ADK, Gemini native, or Anthropic direct?** | The spike's S-03 informs it (three runs per model, tool event + exact seed each time). Decided with 014-D01. | The Gemini leg cannot run until the key lands; if it does not arrive, S-03 is reported unsettled. |

## Corrections recorded in this spec

- **Spike brief state (2026-11-21):** the brief on file in Drive is still the Nov 14 DRAFT; the 10 required changes from TASK-2026-11-14-03 have not been folded in. The Nov 15 key task states Ian approved the spike on Nov 14; whether that approval covered the amended brief is not recorded in the document. This spec sequences the amendment first (Ticket 1) and does not start the spike on the unamended draft.
- **Workspace chat is not wired (2026-11-21):** the matter workspace chat renders a sample transcript with local-only appends; nothing leaves the page. Any plan that assumes a live workspace agent is wrong until a later spec wires it.
- **Agent is unconfigured today (2026-11-21):** health reports `configured: false`; no provider key exists in the agent-service env. The front desk is live-flagged (`CHAT_LIVE_ENABLED=true`) but every turn returns "Ross isn't available right now." Getting an agent running starts by closing that gap, not by assuming it is already closed.
- **Spec 013 Ticket 4 has no evidence file (2026-11-21):** `07-evidence/` holds baseline, ticket-1, ticket-2, and ticket-3 only. The C-06 browser gate is unrecorded; Ticket 5's freeze should record it or carry it open.
