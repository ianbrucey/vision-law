# 014 - Vision Systems: get an agent running - Repository archaeology

**Status:** DRAFT (→ APPROVED with the brief)
**Author:** Justice
**Date:** 2026-11-21
**Brief:** `00-brief.md` (must be APPROVED before build work starts)

> Verified against the code on `spec/012-chat-live` (c8befbc) and the
> Spec 013 worktree `/opt/vl-spec013` (5312328) on 2026-11-21 - read,
> not remembered. Live service state was verified the same day by
> direct health probe and env inspection (key names only, never
> values). Where the repo's actual state differs from the assumptions
> this spec was commissioned under, the difference is stated plainly.

---

## Findings

| Thing | Location | Verdict | Constraint / note |
|---|---|---|---|
| AgentRunner contract (ABC, `run_turn(session_id, message, context)` yielding token/tool/done/error events) | `agent-service/runners.py:57` | REUSE | The swap seam stands. `make_runner` switches on `AGENT_RUNNER`. No contract change is proposed by this spec; if ADK needs one, it is reported as a spike finding with the exact change needed, never edited in place. |
| ClaudeAgentRunner (claude-agent-sdk, MCP server with `list_my_matters`, `resume=session_id`) | `agent-service/runners.py:91` | REUSE | Baseline and fallback. Provider/model are env only (`ANTHROPIC_BASE_URL`, `ANTHROPIC_AUTH_TOKEN`, `ANTHROPIC_MODEL`, default opus/sonnet/haiku + subagent vars). |
| GoogleAdkRunner | `agent-service/runners.py:208` | EXTEND | STUB yielding `runner_not_implemented`. Writing this class is the ADK swap (spike branch `spike/adk-runner`, then this spec's Ticket 3/4). Laravel never changes. |
| Agent service HTTP layer (stdlib ThreadingHTTPServer, loopback only, token-gated) | `agent-service/app.py` | EXTEND | `GET /health`, `POST /turn` (NDJSON). **Correction to the commissioning assumption: the abort path leaks.** On client disconnect `_write_line` returns True and the handler returns without closing the async generator (`aclose()` is never called) and never cancels the runner. The Claude leg can leave its SDK subprocess alive; the ADK leg would leave a run task. Fixed in this spec's Ticket 2 (`agent-service/test_abort.py` proves the close). |
| Agent service config (env only) | `agent-service/config.py` | EXTEND | No Gemini/ADK vars exist yet. The spike adds `GOOGLE_API_KEY` (or `GEMINI_API_KEY`) handling as env only; the variable name is fixed by the spike, not guessed here. |
| Agent service env on the server | `/opt/vision-law/agent-service/agent.env` | EXTEND | **Verified 2026-11-21: contains only the five plumbing vars** (`AGENT_HOST`, `AGENT_PORT`, `AGENT_RUNNER=claude`, `AGENT_INTERNAL_TOKEN`, `LARAVEL_INTERNAL_URL`). No provider key of any kind is present. Health probe the same day: `{"ok": true, "runner": "claude", "configured": false}`. The front desk is live-flagged but unconfigured: every turn today returns the labeled `agent_not_configured` error. |
| Laravel AgentClient (health probe, buffered `streamTurn`, live-forwarding `forwardTurn` with `$shouldStop`) | `app/Services/AgentClient.php` | REUSE | The SSE contract lives here. Abort on the Laravel side is the client closing the stream (`connection_aborted()`), which aborts the upstream transfer. No change needed for this spec. |
| FrontDeskChatController (status, conversation, storeMessage SSE, abort) | `app/Http/Controllers/FrontDeskChatController.php` | EXTEND | Status reports `mode: live/sample` honestly from `chat.live_enabled` + health. Assistant reply persists only on `done`, so a stopped turn never leaves a partial reply. The `abort` endpoint is an acknowledgment only (turns are stateless on the Laravel side); the real abort is the stream close. The single user-facing failure line is "Ross isn't available right now - please try again later." (product copy only, per Ian 2026-11-05). |
| Front-desk chat persistence (one conversation per user, sequenced messages) | `app/Models/ChatConversation.php`, `app/Models/ChatMessage.php` | REUSE | `SCOPE_FRONT_DESK = 'front_desk'` is the only scope. Roles user/assistant/system. This is the session store A-09 verifies; the ADK database-backed session service (spike S-04) is a separate store behind the runner, not a replacement for this persistence. |
| Front-desk panel on `/home` | `resources/views/home.blade.php:190`, `resources/views/home/_frontdesk.blade.php` | EXTEND | The panel is the grid's right-most column on the dashboard today. Ticket 6 reorders `/home` agent-first on the Vision Systems system; it does not invent a new route. |
| Login landing | `config/fortify.php:67,150` | REUSE | Fortify `home` is `/home`; completed logins land on `/home`. A-02 is a layout change on `/home`, not a redirect change. |
| Matter workspace chat | `resources/views/matters/workspace/_chat.blade.php`, `routes/web.php:875` | REUSE (hands off) | **Correction to a likely assumption: the workspace chat is NOT wired.** It renders a server-side sample transcript (`$demo`) with Alpine-only local appends; nothing leaves the page. The route comment states "Matter workspace chat is NOT wired in this slice." Wiring it is a later spec; this spec's drill-in (A-06) is the route from the front desk into the workspace, not a second live chat. |
| Day data (deadlines module) | `app/Http/Controllers/HomeController.php`, `app/Services/Calendaring/AgendaQuery.php` | REUSE | `/home` already assembles upcoming/overdue/due-today counts from `CalendarItem` via the scoped `AgendaQuery`, plus unacknowledged `ReminderDelivery` rows. These are the data sources for the day tools (Ticket 5); no new query layer is needed, only tool endpoints over them. |
| Calendar (internal only) | `app/Models/CalendarItem.php`, `CalendarFeed.php`, `app/Services/Calendaring/*` | REUSE | **No external calendar sync exists.** No Google Calendar or CalDAV references in `app/` or `config/`. Calendar items are internal (matters, deadlines, tasks); `CalendarFeed` is a per-user ICS subscription export. "Their calendar" for the agent means the internal calendar; an external calendar provider is a separate decision, not this spec. |
| Document retrieval today | `app/Services/DocumentQueryService.php`, `app/Models/DocumentTextPage.php` | EXTEND | Faceted list with trigram similarity over title+tags and ILIKE fallback on description; 50/page, permission-scoped. **No embeddings, no vector search, no page-level semantic retrieval.** The grounded-retrieval design (which store, which chunking, which citations) is part of Ticket 5 and the spike's untested gap; it is not assumed to exist. |
| Voice transcription (Mistral Voxtral) | `app/Http/Controllers/VoiceTranscribeController.php`, `config/services.php:25` | REUSE (note) | Endpoint exists (`POST /voice/transcribe`, throttle 30,1); key is `MISTRAL_API_KEY`. **Verified 2026-11-21: no `MISTRAL_API_KEY` in the live `.env`** (`/opt/vl-spec013/.env`), so voice transcription is also unconfigured on the preview. Not this spec's work, but the same key-landing pattern applies if Ian wants it on. |
| Spec 013 state | worktree `/opt/vl-spec013`, branch `spec/013-vision-systems-ui` at 5312328 | REUSE (hands off) | Tickets 1-3 built and verified (tokens, `<x-vs.*>` components, landing). The live preview on port 3100 is served from this worktree via the systemd drop-in `10-vision-systems.conf`. **Worktree has two uncommitted modifications** (`specs/007-document-management/10-mobile-activity.png`, `10-mobile-editor.png`); they are image fixtures, not code, and are not this spec's to resolve, but Ticket 5's freeze should note them. **No Ticket 4 evidence file exists** in `07-evidence/` (only baseline, ticket-1, ticket-2, ticket-3); the C-06 browser gate has no recorded evidence. Ticket 5's freeze should record it or carry it open. |
| Spec 013 decisions D13-D16 | `specs/013-vision-systems-ui-landing/decisions.md` | REUSE | D13 ruled the three missing contract tokens (`--radius-sm: 8px`; `--dur-1: .18s`, `--dur-2: .45s`, `--dur-3: .65s`; `--reading-lh` base 1.6, 1.72 overrides). D14(a)/D15 fixed the landing fixtures so agent lines are roadmap-framed until agent work merges. D16 (Ian, 2026-11-18) retired the two conflicting 003 landing verdicts; the suite pass rule is now "no failures beyond the named calendaring three." |
| ADK spike brief state | Drive `adk-spike-brief.md` (1CQdayzExA_bVUyVtJ1K4yYqVPooH3xip) | CORRECTION | **The brief on file is still the 2026-11-14 DRAFT.** Justice's review (TASK-2026-11-14-03) returned 10 required changes; they have NOT been folded into the filed brief, and the brief still says "No spike code is written before Ian approves this brief." The Nov 15 key task states Ian approved the spike on Nov 14; whether that approval covered the amended brief is not recorded in the document. This spec sequences the amendment first (Ticket 1, owner Zuri as brief author): fold the 10 changes, record Ian's approval on the amended brief, then run the spike. The spike does not start on the unamended draft. |
| Spike branch | - (absent) | NEW | No `spike/adk-runner` branch exists. It is created by Ticket 3, off `spec/012-chat-live`, and never merges. |
| Suite baseline | `/opt/vl-spec013`, `php artisan test` (serial; `--parallel` fails: ParaTest 7.x is not installed) | VERIFYING | Stated baseline at commissioning: 290 passed with 3 known calendaring failures (D12, outside Spec 013). A fresh serial run was started 2026-11-21 during this archaeology; the count at filing is recorded in `07-evidence/` under this spec when it lands. If the count differs from 290/3, the difference is reported, not smoothed over. |
| Tokens authority | `specs/013-vision-systems-ui-landing/tokens.md` | REUSE | Governs over the mockup. Ocean Deep (`ocean`) is the default; its values are transcribed verbatim in the mockup. The mockup's own embedded values do not match tokens.md and are illustrative only. |

## Architectural doors this feature must use

- Tokens only: no raw hex in views (door 1), extended to the new agent surfaces by this spec's contract.
- Buttons, form controls, page titles, dialogs through their component doors (doors 2-5), with the recorded `.ga` exemptions left exactly as they are.
- Statuses render through the status component and the style guide's state language, never raw enum text, never renamed.
- The agent requests only what `03-contract.md` exposes: tools defined in the contract, data from the named Laravel endpoints, content from the single fixtures definition.
- Audit: this feature adds no events and writes none beyond the existing chat-message persistence; nothing here routes around `AuditLogger` because nothing here mutates data.

## Files to touch

| File | Action (create/edit) | Owner | Reason |
|---|---|---|---|
| `specs/014-agent-running/*` | create | orchestrator/builder | This spec package |
| `agent-service/app.py` | edit | builder - **Ticket 2 only** | Abort-leak fix: close the async generator on client disconnect |
| `agent-service/test_abort.py` | create | builder - **Ticket 2 only** | A-08 regression test (stdlib only) |
| `agent-service/runners.py` | edit | builder - **Ticket 3/4 only** | `GoogleAdkRunner` implementation (spike first, then production form under this spec) |
| `agent-service/config.py`, `agent-service/requirements.txt` | edit | builder - **Ticket 3 only** | ADK env vars, ADK + LiteLLM dependencies (spike branch first) |
| `app/Http/Controllers/Internal/*ToolController.php` | create | builder - **Ticket 5 only** | New internal tool endpoints (day, calendar, documents), token-gated, scoped |
| `agent-service/tools.py` | edit | builder - **Ticket 5 only** | New tools calling the Laravel endpoints |
| `resources/views/home.blade.php`, `resources/views/home/_frontdesk.blade.php` | edit | builder - **Ticket 6 only** | Agent-first `/home` on the Vision Systems system (depends on 013 Ticket 6) |
| `resources/views/public/landing.blade.php` + fixtures | edit | builder - **Ticket 9 only** | Agent lines move from roadmap-framed to shipped, once A-01..A-09 pass |
| `docs/UI_Standards.md`, `design/STYLE_GUIDE.md` | edit - **Freeze only, per decision** | orchestrator | Only if this spec's decisions require it; none expected |

## Protected files

- `resources/css/workspace.css` and all `.ga` views - live 012 surfaces; this spec never touches them (the agent-first `/home` restyles the shell/home surfaces, not the workspace).
- The live preview worktree (`/opt/vl-spec013`) and the running agent service (`/opt/vision-law/agent-service`) - no edits, no restarts, until Ian's merge word and the key landing.
- Branch `spec/012-chat-live` and branch `spec/013-vision-systems-ui` - bases only, never edited in place.
- All migrations and everything under `database/` - this spec has no schema change (`02-schema-delta.md`).
- `agent-service/agent.env` and any env file - keys are added by Ian through secure entry only; no agent writes a key value anywhere.

## Baseline

- **Suite:** serial `php artisan test` in `/opt/vl-spec013`, started 2026-11-21 during this archaeology (parallel run fails: ParaTest 7.x not installed). Final count recorded in this spec's evidence when it lands. Stated baseline at commissioning: 290 passed / 3 known calendaring failures (D12).
- **Agent service:** `visionlaw-agent.service` active and running; health `{"ok": true, "runner": "claude", "configured": false}` (verified 2026-11-21). The unconfigured path is itself tested (`agent-service/smoke_test.py` passes by design until a key lands).
- **Framework/package versions (from the actual lockfiles, 2026-11-21):** `laravel/framework` v13.35.0 (`composer.lock`, 2026-11-14). Python agent service: stdlib HTTP layer; `claude-agent-sdk` is the only third-party dependency (`requirements.txt`). ADK/LiteLLM versions are fixed by the spike, not guessed here.
