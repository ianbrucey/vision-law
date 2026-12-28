# 014 - Vision Systems: get an agent running - Contract

**Status:** DRAFT
**Author:** Justice
**Date:** 2026-11-21

## 1. The AgentRunner contract (restated, verified in code)

The seam is `AgentRunner.run_turn(session_id, message, context)`,
yielding an async stream of event dicts. This contract is the
authority; it is restated here from `agent-service/runners.py` as
read on 2026-11-21, not redesigned.

```
run_turn(session_id: str, message: str, context: dict) -> AsyncIterator[event]

event = {"type": "token", "text": str}
      | {"type": "tool", "name": str, ...}
      | {"type": "done", "text": str}
      | {"type": "error", "code": str, "message": str}
```

- `context` carries `user_id`, `org_id`, `history` (the persisted
  conversation as role/content pairs). Runners must not invent a
  user: every tool call is scoped by the `user_id` in context.
- A turn ends with exactly one terminal event: `done` (with the full
  text) or `error` (with a code from the contract's code list).
- `error` codes in use: `agent_not_configured`, `runner_not_implemented`,
  `agent_turn_failed`, `agent_unreachable`, `agent_request_invalid`.
  New codes are added only with their producer and their meaning
  recorded here.
- **Abort rule (A-08):** when the client disconnects mid-stream, the
  service closes the runner's async generator (`aclose()`) before
  returning. No SDK subprocess and no run task may survive an abort.
  This is an absolute bar, not parity with the old behavior.

## 2. Transport contract (restated, verified in code)

- Agent service: stdlib HTTP, binds `127.0.0.1` only, port 8100.
  `GET /health` returns `{ok, runner, configured}`. `POST /turn`
  takes `{session_id, message, user_id, org_id, history, context}`
  and returns an NDJSON event stream. Every endpoint requires the
  shared internal token (`Authorization: Bearer` or
  `X-Internal-Token`), compared in constant time.
- Laravel is the service's only client, through `AgentClient`:
  `health()` (3s timeout, never throws), `streamTurn()` (buffered,
  for tests and fallback), `forwardTurn()` (live SSE forwarding,
  `$shouldStop` polled between chunks).
- Laravel SSE: `FrontDeskChatController::storeMessage` streams the
  turn as `text/event-stream`. The assistant reply persists only on
  `done`. A stopped turn leaves no partial reply. The only failure
  line a user ever sees is "Ross isn't available right now - please
  try again later." Error detail is logged, never rendered.

## 3. New tool contracts (Ticket 5; read-only)

Each tool is a Laravel internal endpoint (token-gated, same pattern
as `GET /api/internal/matters`) plus a runner-side function that
calls it. All tools are read-only. All scoping reuses the existing
rules; no tool invents its own.

### 3.1 `list_today` - the user's day

- **Endpoint:** `GET /api/internal/today?user_id=<uuid>`
- **Returns:** `{ "date": "YYYY-MM-DD", "overdue": [...], "due_today": [...], "due_within_7": [...], "unacked_reminders": [...] }`
- **Source:** `AgendaQuery` scoped query over `calendar_items`
  (status `confirmed` / `at_risk`) + unacknowledged mandatory
  `ReminderDelivery` rows. Same data as the `/home` deadlines module.
- **Item shape:** `{ "id", "title", "matter_number", "matter_title", "date", "status", "route" }`. `route` is the matter workspace
  route, so the agent can offer the drill-in (A-06).
- **Scoping:** `Matter::accessibleBy` via `AgendaQuery`; an item the
  user cannot access never appears. Empty day returns empty lists,
  never invented items.

### 3.2 `list_calendar` - upcoming calendar

- **Endpoint:** `GET /api/internal/calendar?user_id=<uuid>&days=<n>`
- **Returns:** `{ "items": [...] }`, ordered by effective date, each
  `{ "id", "title", "matter_number", "date", "starts_at", "status", "route" }`.
- **Source:** `AgendaQuery` scoped query. Default window 14 days.
- **Scoping:** same as 3.1.

### 3.3 `search_documents` - the user's documents

- **Endpoint:** `GET /api/internal/documents?user_id=<uuid>&q=<text>&matter_id=<uuid, optional>`
- **Returns:** `{ "documents": [...] }`, each `{ "id", "title", "matter_number", "matter_title", "kind", "updated_at", "route" }`, at most 10.
- **Source:** `DocumentQueryService` (trigram over title+tags, ILIKE
  fallback on description), permission-scoped by the caller.
- **Citation rule (A-05):** the agent cites a document only by the
  title and matter the tool returned. A document the tool did not
  return must not be named. The citation resolves to the document's
  route for an authorized user.
- **Gap rule (A-07):** no match returns an empty list, and the agent
  says so. It must not summarize a document it has not retrieved.

### 3.4 `list_my_matters` - existing tool, unchanged

- **Endpoint:** `GET /api/internal/matters?user_id=<uuid>` (limit 50).
- **Returns:** `{ "matters": [{ "id", "number", "title", "status", "type" }] }`.
- No change in this spec. The spike's S-01 uses this tool as its
  loop; this spec's A-03/A-04/A-05 add the three tools above beside
  it.

## 4. The login-to-agent landing contract (Ticket 6)

- **Route:** `/home` (Fortify `home`; completed logins already land
  here). No redirect change.
- **Layout:** the agent is the primary surface on `/home`, first in
  reading order at phone width. The day strip (today's agenda
  counts, from the same data as the deadlines module) sits with the
  agent, not as a separate destination. Matters, activity, and
  deadlines remain reachable on the same page; nothing is removed,
  only reordered.
- **Composer:** the existing front-desk composer, restyled through
  the `<x-vs.*>` components on the token layer (depends on Spec 013
  Ticket 6, shell + home). The sample-mode behavior stays honest:
  when the service is unconfigured, the panel says the agent is not
  available; it never fakes a live answer.
- **Drill-in:** every agent answer that names a matter carries its
  workspace route. Following it lands on that matter's workspace
  for an authorized user (A-06).
- **Style law:** tokens only (door 1); components only (doors 2-5);
  Ocean Deep default; no dev or meta text on any rendered surface;
  mobile-first verified at phone width (390px gate, the 007
  technique).

## 5. Session and memory contract

- **Front-desk session:** one `ChatConversation` per user at scope
  `front_desk`, messages sequenced. The agent receives the persisted
  history in `context.history` on every turn. The Claude runner
  resumes by `session_id` (local JSONL today); the ADK runner's
  session service is the spike's S-04, recorded as a spike choice.
- **Isolation:** a session's history never leaks into another
  session or another user. The A-09 verdict includes the negative
  probe (a second session's history must not appear in the first).
- **Memory:** no memory store ships in this spec (see
  `02-schema-delta.md`, Q1). The agent answers from tool results
  and the persisted conversation only.

## 6. Evalset contract (Ticket 7)

- 10 cases, covering: day answer (A-03), calendar answer (A-04),
  document answer with citation (A-05), drill-in (A-06),
  no-invention probes (A-07: unknown matter, unknown deadline,
  empty day), abort (A-08), and session resume (A-09).
- Tool-trajectory score 1.0 on every case (the agent either called
  the right tool or it did not). Response-match threshold is set in
  advance and recorded in the findings note before the run.
- The evalset runs under `adk eval` once the ADK runner exists, and
  under the equivalent scripted harness on the Claude runner before
  that. Scores are reported per case, never as a single aggregate.
