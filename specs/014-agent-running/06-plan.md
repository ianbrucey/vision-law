# 014 - Vision Systems: get an agent running - Implementation plan

**Status:** DRAFT (→ APPROVED with the brief)
**Author:** Justice
**Date:** 2026-11-21
**Contract:** `03-contract.md` · **Fixtures:** `04-fixtures.json` · **UI:** `05-ui.md`

> **Gate:** this plan is drafted with the spec package for review. It
> takes effect only after `00-brief.md` is APPROVED **and** the mockup
> approval is recorded in `05-ui.md` (Planning Protocol, State 3). No
> ticket executes before both. Slices are separately mergeable: the
> backend and tool slices (Tickets 2-5, 7, 8) do not wait on Spec 013
> slice 2; the UI slice (Ticket 6) does.

---

## Ticket 1 - Spike brief amendment + key landing (gate for Ticket 3)

**Files:** Drive `adk-spike-brief.md` (amendment); `agent-service/agent.env` (key, by Ian through secure entry only)
**Inputs:** TASK-2026-11-14-03 (10 required changes); TASK-2026-11-15-01 (key setup task)
**Dependencies:** none (gate ticket)
**Forbidden edits:** any code; any env file by any agent

### Work
- [ ] Fold Justice's 10 required changes into the spike brief (owner: Zuri, brief author): S-05 thresholds, S-03 definitions and key fallback, S-01 tool event + exact seed + two-user probe, S-02 both layers + absolute abort bar, S-04 store/restart/intactness + negative check, S-06 falsifiable core, findings-note boundary statement, two-day time-box, ADK line pin + versions, tool mechanism (McpToolset vs FunctionTool).
- [ ] Record Ian's approval on the amended brief (approver + date in the brief).
- [ ] Gemini key lands in the server env file through secure entry (Ian supplies it; never in chat, never in Drive, never in the repo). Record only that it landed, the variable name, and the date. If it does not arrive, the spike's Gemini leg is reported unsettled, not silently dropped.

### Acceptance criteria
- [ ] Amended brief approved and filed; A-10's first half is met in writing
- [ ] Key present in `agent-service/agent.env` (verified by key NAME only, never the value)

---

## Ticket 2 - Abort fix + regression test (DONE as first step, 2026-11-21)

**Files:** `agent-service/app.py` (edit); `agent-service/test_abort.py` (create)
**Inputs:** Spike review finding 5 (TASK-2026-11-14-03 §2, S-02; §3 concern 5); `01-archaeology.md`
**Dependencies:** none
**Forbidden edits:** the running service (`/opt/vision-law/agent-service`); the live preview worktree

### Work
- [x] In the `spec/014-agent-running` worktree only: on client disconnect in `do_POST`, close the runner's async generator (`agen.aclose()`) before returning, so no SDK subprocess or run task survives an abort.
- [x] Add `agent-service/test_abort.py` (stdlib only, no model key): boots the service on an ephemeral port with a slow stub runner, reads one token event, closes the socket, and asserts the runner's generator was closed promptly. The test FAILS on the old code and PASSES on the fixed code (verified 2026-11-21).
- [x] Run the existing `smoke_test.py` in the worktree: the unconfigured path still passes.

### Acceptance criteria
- [x] A-08 - `test_abort_closes_runner` (the regression test)
- [ ] Full agent-service test run green in the worktree (`smoke_test.py` + `test_abort.py`)

**Known limitation, recorded:** if the client disconnects while the handler is blocked inside `__anext__` (a slow model call), the disconnect is noticed only on the next write. A watchdog or turn timeout is follow-up work, not this ticket.

---

## Ticket 3 - ADK spike execution

**Files:** branch `spike/adk-runner` (off `spec/012-chat-live`, never merges); spike findings note
**Inputs:** amended `adk-spike-brief.md`; `RUNTIME-DECISION-ADDENDUM-2026-11-14.md`
**Dependencies:** Ticket 1
**Forbidden edits:** Laravel (any file); the live preview worktree; the running agent service (except restarting it for the spike, by hand, on the dev server)

### Work
- [ ] Create `spike/adk-runner` off `spec/012-chat-live`; record the base commit in the findings note.
- [ ] Implement `GoogleAdkRunner` behind the `AgentRunner` contract; tool via McpToolset (per review change 10); Claude via LiteLLM; Gemini native as config-only swap.
- [ ] Run claims S-01 to S-06 per the amended brief (three runs per model for S-03; thresholds set in advance for S-05; kill-style restart for S-04; two-user probes for S-01/S-04).
- [ ] Write the findings note: boundary statement first (what was NOT tested: grounded retrieval, citations, gap marking, generation, multi-agent, durable ingestion, audit logging, deployment on Linode); versions recorded; cost-per-run labeled loop-only; hosting paragraph labeled finding or design note; NO tenancy recommendation.

### Acceptance criteria
- [ ] S-01..S-06 each PASS, FAIL, or UNSETTLED with the reason (no silent reductions)
- [ ] Findings note filed; time-box respected (two working days from spike start)

---

## Ticket 4 - Runtime commitment

**Files:** `decisions.md` (this spec)
**Inputs:** spike findings note
**Dependencies:** Ticket 3
**Forbidden edits:** none (decision only)

### Work
- [ ] Ian records the runtime commitment: ADK, or Claude stays, with the reason. Tenancy stays a separate decision (014-D02).
- [ ] If ADK: the production-form `GoogleAdkRunner` is built under this spec (not the spike code, which never merges). If Claude stays: the reason is recorded and the ADK stub stays a stub.

### Acceptance criteria
- [ ] A-10 - findings note filed AND commitment recorded with approver and date

---

## Ticket 5 - Day, calendar, and document tools

**Files:** `app/Http/Controllers/Internal/*ToolController.php` (create); `agent-service/tools.py` (edit); verdict scripts seeding from `04-fixtures.json`
**Inputs:** `03-contract.md` §3; `AgendaQuery`; `DocumentQueryService`
**Dependencies:** Ticket 4 (runner choice fixes which runner the tools are exercised under; the endpoints themselves are runner-independent)
**Forbidden edits:** any existing endpoint's scoping rule; any write path (tools are read-only)

### Work
- [ ] `GET /api/internal/today`, `GET /api/internal/calendar`, `GET /api/internal/documents` - token-gated, scoped by `Matter::accessibleBy` / `AgendaQuery`, at most 10 documents, empty results return empty (never invented).
- [ ] Runner-side tool functions calling them; citations carry the document title + matter + route.
- [ ] Verdict scripts for A-03, A-04, A-05, A-06, A-07 against the fixtures (seeded data only).

### Acceptance criteria
- [ ] A-03, A-04, A-05, A-06, A-07 verdicts green
- [ ] Full suite green; Pint + PHPStan green

---

## Ticket 6 - Login-to-agent landing

**Files:** `resources/views/home.blade.php`, `resources/views/home/_frontdesk.blade.php`; shell-level component swaps
**Inputs:** `00-brief.md` A-02; `05-ui-mockup.html`; Spec 013 Ticket 6
**Dependencies:** Ticket 5 (the agent must answer before the landing can show it); Spec 013 Ticket 6 (shell + home on the Vision Systems system)
**Forbidden edits:** `resources/css/workspace.css` and `.ga` views; the login redirect (Fortify `home` stays `/home`); spec 010 tests (unmodified - they are the verdict)

### Work
- [ ] Reorder `/home` agent-first per the mockup: greeting + day strip, agent panel as the primary surface, matters and activity below.
- [ ] Restyle the composer and panels through `<x-vs.*>` components on the token layer.
- [ ] Run the full spec 010 verdict suite + the 390px mobile gate on the shell.

### Acceptance criteria
- [ ] A-02 - `test_login_lands_on_agent`
- [ ] Spec 010 suite green unmodified; C-07 sentinel scan extended to the home output
- [ ] Architecture suite + Pint green

---

## Ticket 7 - No-invention probes + evalset

**Files:** evalset (10 cases per `03-contract.md` §6); verdict scripts
**Inputs:** `04-fixtures.json` expected answers; spike S-05 thresholds
**Dependencies:** Ticket 5
**Forbidden edits:** verdict thresholds after the run starts (thresholds are set in advance and recorded)

### Work
- [ ] Write the 10-case evalset (day, calendar, document + citation, drill-in, three no-invention probes, abort, session resume).
- [ ] Set the response-match threshold in advance; record it before running.
- [ ] Run under `adk eval` (ADK runner) and the scripted harness (Claude runner); report per-case scores.

### Acceptance criteria
- [ ] Tool-trajectory 1.0 on every case; response-match at or above the pre-recorded threshold
- [ ] The findings note states plainly that trajectory is the meaningful metric and response-match is weak evidence on this loop

---

## Ticket 8 - Session durability + memory design

**Files:** `02-schema-delta.md` (Q1 decision); memory design note
**Inputs:** spike S-04 findings; Battle-Sim design (persistent case model, per-job workspace, traceability governs)
**Dependencies:** Ticket 3 (S-04)
**Forbidden edits:** any schema until the memory decision is made and briefed

### Work
- [ ] A-09 verdict: kill-restart the agent service, resume the front-desk conversation, history intact, no cross-session leak.
- [ ] Memory design decision: new tables vs reuse (`agent_memory_entries` / `agent_jobs` vs `chat_messages` + `audit_events`). If schema is needed, it gets its own brief; it does not ride inside this spec.
- [ ] Traceability rule written down: every agent answer that names a case fact traces to a tool result or a user message, and the trace is inspectable.

### Acceptance criteria
- [ ] A-09 verdict green
- [ ] Memory decision recorded in `decisions.md` (014-D03) with the schema consequence stated

---

## Ticket 9 - Landing copy follow-up + freeze

**Files:** `resources/views/public/landing.blade.php`, `04-fixtures.json` (013); `07-evidence/`; `decisions.md`
**Inputs:** A-01..A-09 verdicts; Spec 013 D14(a)/D15
**Dependencies:** Tickets 5, 6, 7, 8
**Forbidden edits:** any claim the verdicts do not support (D-12: capability lines map to shipped modules or are framed as roadmap)

### Work
- [ ] Move the landing's agent lines from roadmap-framed to shipped, exactly as far as the verdicts support and no further.
- [ ] Verdict output for every claim in `00-brief.md` saved under `07-evidence/`.
- [ ] Full suite green: `php artisan test`, `vendor/bin/pint --test`, `vendor/bin/phpstan analyse`, `npm run build`.
- [ ] Slice marked mergeable for Ian's approval - **merge is Ian's act**.

### Acceptance criteria
- [ ] A-11 - all quality gates green
- [ ] All brief verdicts green with evidence linked

---

<RULES (from the template, standing):>
- A ticket is complete only when its own verdict AND the standing architecture/style gates are green.
- A failing test is fixed at the cause - assertions are never weakened to get green; if a governing decision changed, update the decision first, then the test.
- A claim that cannot be settled inside its ticket is reported unsettled with what blocked it - never silently reduced.
