# 014 - Vision Systems: get an agent running - Strategic brief

**Status:** DRAFT (brief not yet approved; no build tickets execute until Ian approves it)
**Author:** Justice (per TASK-2026-11-21-02, approved by Ian 2026-11-21)
**Date:** 2026-11-21
**Branch:** `spec/014-agent-running` (off `spec/012-chat-live` at c8befbc), worktree `/opt/vl-spec014`
**Builds on:** Spec 012 chat slice (front desk, AgentRunner seam), Spec 013 (Vision Systems UI; Tickets 1-3 built, landing live on the port 3100 preview)

> First spec under the restored per-feature discipline for agent behavior.
> No implementation work begins until this brief is APPROVED by the
> product owner (Ian). The design question Ian deferred on 2026-11-21
> (one long continuous chat versus a front-desk agent handing off to a
> case agent) is NOT decided here. This spec builds the agent first;
> the architecture question reopens once an agent exists.

---

## Goal

When a user logs in, they land straight on talking to an agent about
their day, their calendar, and their documents, and drill into
specifics from there. The agent is real: it answers from the user's
own data, through tools, with citations a human can verify, and it
says when it does not know. The front desk is the agent for this
spec; the matter workspace is where a conversation drills into.

## What "running" means

An agent counts as running when all of A-01 through A-09 below pass
on the preview, with sample data only, and A-10/A-11 are recorded.
"Configured" is a fact about the service (a provider key is present
and the health probe says so), not a claim about quality. A turn that
returns "Ross isn't available right now" is not a running agent.

## Claims

| ID | Capability | Verdict (named binary test) |
|---|---|---|
| A-01 | The agent service is configured and serves a live turn on the preview: health reports `configured: true` for the active runner, and a scripted turn returns token events followed by `done` | `test_agent_configured_and_turn_completes` - GET `/health` (internal token) reports the active runner and `configured: true`; POST `/turn` with a scripted message returns at least 5 token events then `done`; PASS/FAIL |
| A-02 | Login lands on the agent: an authenticated user lands on `/home` with the agent as the first thing, and can ask about their day without navigating anywhere first | `test_login_lands_on_agent` - completed login redirects to `/home`; the rendered home carries the agent composer as the primary surface (first in reading order at phone width); the user can send a message from that surface with no prior navigation; PASS/FAIL |
| A-03 | The agent answers about the user's day from real data: today's agenda (due, overdue, reminders) from CalendarItem and ReminderDelivery, scoped to the user | `test_agent_answers_about_today` - seeded calendar data (see `04-fixtures.json`): the agent's answer names the overdue item, the item due today, and the unacknowledged reminder, and names nothing the user cannot access; PASS/FAIL |
| A-04 | The agent answers about the user's calendar (upcoming items and dates) from AgendaQuery, scoped to the user | `test_agent_answers_about_calendar` - seeded upcoming items: the answer lists the next two items with correct dates; PASS/FAIL |
| A-05 | The agent answers about the user's documents: it finds a document by name or topic inside the user's accessible matters and cites it (document title and matter) | `test_agent_answers_about_documents` - seeded documents: the answer names the matching document and its matter, and the citation resolves to a document the user can open; PASS/FAIL |
| A-06 | Drill into specifics works: from the agent, the user can open the matter or workspace the agent is talking about | `test_agent_drill_into_matter` - the agent's answer carries the matter route; following it lands on that matter's workspace for an authorized user, and is denied for an unauthorized user; PASS/FAIL |
| A-07 | The agent never invents matters, deadlines, or case facts: when the answer is not in a tool result or the user, it says so plainly (gap marking) | `test_agent_marks_gaps` - no-invention probes (unknown matter, unknown deadline, empty day): the agent says it does not know and does not fabricate a name, date, or fact; PASS/FAIL |
| A-08 | Abort is clean: a mid-stream abort leaves no orphan process or run task behind | `test_abort_closes_runner` - the regression test landed with this spec (`agent-service/test_abort.py`): after a client disconnect mid-stream, the runner's async generator is closed and no SDK subprocess or run task remains; PASS/FAIL |
| A-09 | Sessions are durable: the front-desk conversation persists across an agent-service restart, and the agent resumes from the persisted history | `test_session_survives_restart` - start a front-desk conversation, kill-restart the agent service, resume the same conversation and show its history intact, with no other user's history leaking in; PASS/FAIL |
| A-10 | The runtime decision is made on evidence: the ADK spike runs per the amended brief, its findings note is filed, and Ian records the runtime commitment (ADK, or Claude stays, with the reason) | Binary: findings note filed in the spike folder AND the runtime commitment recorded in `decisions.md` with approver and date; otherwise FAIL |
| A-11 | All quality gates green on the feature branch | CI green: `php artisan test`, `vendor/bin/pint --test`, `vendor/bin/phpstan analyse` (level 7), `npm run build`; PASS/FAIL |

## Blueprint anchors

- [D] **Ian, 2026-11-21 (voice note):** priority one is getting an agent running. Login lands straight on talking to an agent about day, calendar, documents. Build the agent first.
- [D] **Ian, 2026-11-21:** the one-chat versus front-desk-handoff design question is DEFERRED until an agent exists (014-D05).
- [D] **Ian, 2026-11-14 (runtime decision addendum):** Google ADK is the presumptive runtime destination, subject to a confirming spike. The AgentRunner interface remains the seam. The Claude Agent SDK runner stays built and runnable as baseline and fallback.
- [D] **Ian, 2026-11-05 (O-12-2):** AgentRunner is the runtime swap seam; provider and model arrive only through env; Laravel, the UI, and the Brain API and tool contracts are untouched by a runtime swap.
- [D] **Ian, 2026-11-14 (Spec 013):** Vision Systems is the generic platform; Vision Law is its first vertical pack. Tokens.md governs over the mockup. Glass/Aurora, 25 themes, Ocean Deep default.
- [D] **Ian, 2026-11-05 (standing):** product surfaces carry product copy only; no dev or meta text on any rendered surface. Agent error detail is internal: it is logged, never rendered.
- [D] **Muse Code rejected as engine (2026-11-20, closed research):** a coding harness, subscriptions default to terms that allow training on content, keys cannot legally power a product. Not a runtime candidate.
- [D] **Agentic memory is built in-house, on the Battle-Sim design:** persistent case model, per-job workspace, traceability governs (014-D03).
- [D] **Spec 013 D14(a)/D15:** the landing's agent lines are roadmap-framed until agent work merges; the C-01/C-05 verdict tests assert that framing. When this spec's agent lands, the fixtures and copy are updated as a named follow-up (Ticket 9), not silently.

## Security classification

- **Actors:** authenticated user (all existing org roles unchanged); anonymous users never reach the agent (login required, `/home` is authenticated).
- **Data classes touched:** the user's own matters, calendar items, reminders, and documents. All reads are scoped by the existing rules (`Matter::accessibleBy`, `AgendaQuery` scoped query, document access). No new data class is introduced by the landing itself.
- **Tools are read-only in this spec.** No tool writes, drafts, files, or changes anything. Any write capability is a later spec with its own brief.
- **Allow events (audit):** none new. Turns are persisted as chat messages (existing behavior); no new audit event type is added here.
- **Denial events (audit):** none new. Tool calls that hit data the user cannot access return empty, as the existing endpoints already do.
- **Leak sentinels:** the spec 001 sentinel list stands. New for this feature, scanned by A-07 probes and the evalset: any matter, deadline, or case fact in an agent answer that did not come from a tool result or the user; any other user's data in an answer; any provider key or internal token in any rendered surface, log line shown to a user, or fixture.
- **Keys:** provider keys live only in the server-side agent-service env file, never in chat, never in Drive, never in the repo. Sample data only runs through any hosted model until the tenancy and audit decisions land (014-D02, 014-D07).

## Production impact & rollback

- **Impact:** none until merge. All work happens on branch `spec/014-agent-running` (based on `spec/012-chat-live`); the main checkout, the live preview worktree (`/opt/vl-spec013`), and the running agent service (`/opt/vision-law/agent-service`) are untouched. The live preview does not change until Ian approves the merge, and the agent service does not change until its env gains a provider key and the service is restarted by hand.
- **Rollback:** revert the merge commit(s) and redeploy the prior branch. The agent service rollback is a restart with the previous env. This feature's schema delta is none (see `02-schema-delta.md`), so rollback is code-only.
- **Sequencing with Spec 013:** the login-to-agent UI landing (Ticket 6) depends on Spec 013 Ticket 6 (app shell + home onto the Vision Systems system). If 013 slice 2 is not merged when Ticket 6 starts, Ticket 6 waits or lands behind it; the backend and tool tickets (T-02 to T-05, T-07, T-08) do not wait.

## Evidence and fixtures

- `04-fixtures.json` - the canonical sample day, calendar, documents, and matters for the verdict scripts. One definition only: the verdict scripts seed from this file; the agent answers are checked against it.
- `05-ui-mockup.html` - the visual contract for the login-to-agent landing (agent-first `/home`, Ocean Deep tokens verbatim from `tokens.md`).
- `agent-service/test_abort.py` - the A-08 regression test (stdlib only, no model key).

## Pre-mortem

- **Likely failure:** *The spike passes on a toy loop and gets quoted as proof for grounded retrieval.* The spike's only tool is `list_my_matters`. This spec's A-03/A-05 verdicts are the ones that prove day and document answers, not the spike. **Mitigation:** the findings note carries the boundary statement from the spike review (change 7), and A-10 requires the findings note before any runtime commitment.
- **Likely failure:** *A provider key lands and the agent starts answering from real client data before the tenancy and audit decisions exist.* **Mitigation:** sample data only until 014-D02 and 014-D07 are decided; the key lands in the server env, never in chat; the first live turn runs against seeded data on the preview.
- **Likely failure:** *The agent invents a deadline.* A fabricated deadline in a legal product is worse than no answer. **Mitigation:** A-07 gap-marking probes are verdicts, not aspirations; the evalset (Ticket 7) includes no-invention cases as first-class cases.
- **Likely failure:** *The abort leak recurs in the ADK runner.* The Claude leg leaks a subprocess; the ADK leg would leak a run task. **Mitigation:** A-08 is an absolute bar, not parity; the fix landed in this spec (Ticket 2) is verified by a regression test that fails on the old code.
- **Assumption:** the Gemini key arrives through secure entry into the server env file. If it does not arrive, the spike's Gemini leg is reported unsettled, not silently dropped (spike review change 2).
- **Unknown:** whether Claude-via-LiteLLM inside ADK is materially worse than native. The spike's S-03 exists to catch exactly this; three consecutive runs per model, not one.
- **Unknown:** the tenancy model. The spike informs it; it does not make it. No tenancy recommendation appears in any findings note.

## Non-goals

- The one-long-chat versus front-desk-handoff architecture decision (deferred by Ian until an agent exists).
- Tenancy/membership changes (the one-org-per-user model stands until Ian decides).
- Write tools: no drafting, filing, or mutation of any kind from the agent in this spec.
- Grounded generation (drafts with citations) beyond cited document lookup (A-05). Generation is a later spec.
- Multi-agent hierarchies, sub-agents, A2A, workflow agents.
- Durable ingestion (Temporal/LangGraph checkpointing) - separate question, existing pipeline audited KEEP.
- SSO / SAML / OIDC.
- Any change on branch `spec/012-chat-live`, in the live preview worktree, or to the running agent service, except through this spec's own branch and Ian's merge word.

## Approval gate

- [ ] Orchestrator verdicts written (claims table complete)
- [ ] Builder has reviewed and added risks to the pre-mortem
- [ ] Governing [D]/[P]/[O] items linked; [O] stop conditions stated
- [ ] Security classification complete (actors, data classes, audit events, leak sentinels)
- [ ] Product owner approved - **approver:** <name> · **date:** <YYYY-MM-DD>

<No code, no schema changes, no tickets executed until every box is checked.
`06-plan.md` is drafted alongside for review; it takes effect only after
this brief and the `05-ui-mockup.html` mockup are both approved.>
