# Spec 015: Vision Systems dashboard chat grid, Strategic brief

**Status:** DRAFT (brief not yet approved; no build tickets execute until Ian approves it)
**Author:** Justice (per Ian's direct assignment in chat, 2026-11-21)
**Date:** 2026-11-21
**Branch:** `spec/015-dashboard-chat-grid` (off `spec/012-chat-live` at c8befbc), worktree `/opt/vl-spec015`
**Builds on:** Spec 012 chat slice (front desk, AgentRunner seam), Spec 013 (Vision Systems UI; Tickets 1-3 built; the Ticket 6 shell is the sequencing base for this slice, 015-D07), Spec 014 (agent running; DRAFT, nine tickets, eleven claims A-01 to A-11)

> First slice of the agent-first dashboard, kept basic on purpose.
> Login lands on the dashboard (/home) and the chat grid is the primary
> surface: the agent composer, the conversation, and drill-in links to
> specifics. This slice does not build the live agent (Spec 014), the
> day/calendar/document tools (Spec 014 Ticket 5), or the ADK runner
> (the spike, owner Zuri). It makes the page agent-first on the
> plumbing that already exists, and it records the no-Claude runtime
> decision Ian made on 2026-11-21.

---

## Goal

When a user logs in, the dashboard puts the agent chat grid first: the composer, the real conversation, and drill-in links to the specifics, with nothing faked.

## What "first" means

First in reading order, not first by styling alone. The chat grid is
the first surface in the document order of `/home`, so it is first
for a screen reader, first when styles or scripts fail, and first in
the single-column phone stack. On a wide screen the grid still shows
the chat as the primary column and the rest of the dashboard beside
it; nothing is removed, only reordered. The conversation shown is the
user's persisted front-desk thread, or an honest empty state when
there is none. No hard-coded sample exchange ever renders as if it
were history.

## Claims

| ID | Capability | Verdict (named binary test) |
|---|---|---|
| G-01 | Login lands on the chat grid first: an authenticated user lands on `/home` with the chat grid (composer + conversation) first in reading order at phone width (390px) and the primary surface on desktop | `test_dashboard_chat_grid_is_first` - GET `/home` as an authenticated user with matters: the chat section (`data-dash-panel="chat"`) appears before the content section in the rendered HTML; the composer (`data-fd-form`) is present; at 390px the chat panel's top sits above the content's top (mobile gate technique, AppHomeMobileTest); PASS/FAIL |
| G-02 | The conversation is real: the thread renders the persisted front-desk conversation, or an honest empty state when there is none, and no hard-coded sample exchange renders as history | `test_dashboard_thread_renders_persisted_conversation` - seed a front-desk conversation with a user message and an assistant message; GET `/front-desk/conversation` returns them in sequence; the rendered `/home` contains none of the removed sample strings ("Sunset Skate", "opposing counsel check-in", "gray-zone claim call", "Two things on the calendar and one flag"); with no messages the thread shows the greeting and the empty state; PASS/FAIL |
| G-03 | A failed or unconfigured turn renders only the single product line, and persists no fake reply | `FrontDeskChatTest::test_unconfigured_agent_error_persists_no_fake_reply` (existing, cited, not duplicated) - a turn against the unconfigured service yields the error event carrying the single product line and persists no assistant reply; PASS/FAIL |
| G-04 | Drill-in links work: from the chat grid the user reaches the matter workspace the conversation is about | `test_dashboard_drill_in_links_land_in_workspace` - the rendered `/home` carries the route card link to `matters.workspace` for the user's first accessible matter and matter cards link to `matters.show`; following a drill-in as an authorized user lands on the workspace; an unauthorized user is denied; PASS/FAIL |
| G-05 | No dev or meta text on any rendered surface of the new page | `test_dashboard_no_dev_or_meta_text` - the rendered `/home` contains none of the forbidden strings (SYNTHETIC, PLACEHOLDER, mockup, lorem, TODO, "Glass / Aurora", "not wired"); PASS/FAIL |
| G-06 | Tokens and components only: the re-based page composes from the approved `<x-vs.*>` components on the Spec 013 token layer (25 sets, Ocean Deep default), and the mockup transcribes its four theme sets verbatim from `tokens.md` | Evidence check (recorded in `07-evidence/`, not a PHPUnit test) - the ported token layer and `<x-vs.*>` components are byte-identical to the 013 worktree; `git diff` outside the ported files adds no raw hex color; the mockup's Ocean Deep token block matches `specs/013-vision-systems-ui-landing/tokens.md` line for line; PASS/FAIL |
| G-07 | The runtime decision is decided and recorded: ADK only, no Claude, with the switch procedure written and the Claude runner code left in place unused | Evidence check (recorded in `07-evidence/`) - `decisions.md` records 015-D01 (ADK, Ian, 2026-11-21) with the switch procedure in `06-plan.md`; `git diff --stat` shows no change to `agent-service/runners.py`, `agent-service/config.py`, or `agent-service/app.py`; no Anthropic key is requested or wired anywhere in this spec; PASS/FAIL |
| G-08 | All quality gates green on the feature branch | CI green: `php artisan test` (serial), `vendor/bin/pint --test`, `vendor/bin/phpstan analyse` (level 7), `npm run build`; PASS/FAIL |

## Blueprint anchors

- [D] **Ian, 2026-11-21 (in chat):** Vision Systems is NOT using Claude. ADK/Gemini only. This decides Spec 014 decision D01 (runtime commitment) as ADK, and supersedes the Spec 014 language that kept the Claude Agent SDK runner as baseline and fallback.
- [D] **Ian, 2026-11-21 (voice note, via TASK-2026-11-21-02):** priority one is getting an agent running. Login lands straight on talking to an agent about day, calendar, documents. Build the agent first.
- [D] **Ian, 2026-11-21:** the one-chat versus front-desk-handoff design question is DEFERRED until an agent exists (014-D05). This slice builds the front desk as the agent surface and the matter workspace route as the drill-in; the architecture question stays deferred.
- [D] **Ian, 2026-11-14 (runtime decision addendum):** Google ADK is the presumptive runtime destination, subject to a confirming spike. The AgentRunner interface remains the seam. Superseded in part by the Nov 21 no-Claude decision: ADK is now the commitment, not the presumption, and there is no Claude fallback to keep.
- [D] **Ian, 2026-11-05 (O-12-2):** AgentRunner is the runtime swap seam; provider and model arrive only through env; Laravel, the UI, and the tool contracts are untouched by a runtime swap.
- [D] **Ian, 2026-11-14 (Spec 013):** Vision Systems is the generic platform; Vision Law is its first vertical pack. Tokens.md governs over the mockup. Glass/Aurora, 25 themes, Ocean Deep default.
- [D] **Ian, 2026-11-05 (standing):** product surfaces carry product copy only; no dev or meta text on any rendered surface. Agent error detail is internal: it is logged, never rendered.
- [D] **Gemini key landed (2026-11-21):** the Gemini API key is installed in the server env file (`/opt/vision-law/agent-service/agent.env`) as `GOOGLE_API_KEY`, free tier, Default Gemini Project. The live service still reports `configured: false` because it runs the Claude runner, which only counts an Anthropic key. That flag flips when the runner switches to ADK, not before.
- [D] **Muse Code rejected as engine (2026-11-20, closed research):** a coding harness, subscriptions default to terms that allow training on content, keys cannot legally power a product. Not a runtime candidate.
- [D] **Agentic memory is built in-house, on the Battle-Sim design:** persistent case model, per-job workspace, traceability governs (014-D03). This slice adds no memory store.
- [D] **Spec 013 D14(a)/D15:** the landing's agent lines are roadmap-framed until agent work merges. This slice does not touch the landing.

## Security classification

- **Actors:** authenticated user (all existing org roles unchanged); anonymous users never reach the chat grid (login required, `/home` is authenticated).
- **Data classes touched:** the user's own front-desk conversation and messages (already persisted by Spec 012), and the same matters, calendar items, and activity the dashboard already shows. All reads are scoped by the existing rules (`Matter::accessibleBy`, `AgendaQuery`, conversation owned by the acting user). No new data class is introduced.
- **Tools are read-only in this spec.** No tool writes, drafts, files, or changes anything. The composer sends through the existing front-desk endpoints; the send path itself is unchanged.
- **Allow events (audit):** none new. Turns are persisted as chat messages (existing behavior); no new audit event type is added here.
- **Denial events (audit):** none new. A drill-in to a matter the user cannot access is denied by the existing workspace authorization, as today.
- **Leak sentinels:** the spec 001 sentinel list stands. New for this feature: any fabricated conversation content on the page (a sample exchange, a rollup, or a claim rendered as if it were the user's history or a tool result). The G-02 and G-05 verdicts scan for exactly this.
- **Keys:** provider keys live only in the server-side agent-service env file, never in chat, never in Drive, never in the repo. This slice adds no key, requests no key, and writes no env file. No Anthropic key is wanted; do not wire one in.

## Production impact & rollback

- **Impact:** none until merge. All work happens on branch `spec/015-dashboard-chat-grid` (based on `spec/012-chat-live`); the main checkout, the live preview worktree (`/opt/vl-spec013`), the Spec 014 worktree (`/opt/vl-spec014`), and the running agent service (`/opt/vision-law/agent-service`) are untouched. The live preview does not change until Ian approves the merge, and the agent service does not change in this slice at all: no code change, no env change, no restart.
- **Rollback:** revert the merge commit(s) and redeploy the prior branch. This feature's schema delta is none (see `02-schema-delta.md`), so rollback is code-only.
- **Sequencing with Spec 013 and Spec 014 (amended 2026-11-22, 015-D07):** this slice is re-based onto the Spec 013 shell (Ticket 6). The code base remains `spec/012-chat-live` at c8befbc, but the slice composes from the approved `<x-vs.*>` components and the 013 token layer, ported verbatim onto this branch until Ticket 6 lands; the full shell restyle (layouts/app and home chrome, Vision Systems brand in the shell) is Ticket 6's work and is recorded as open blocker 015-O01. The slice does not wait on Spec 014's merge. The Spec 014 abort fix (Ticket 2) is NOT on this branch; it arrives via Spec 014's merge, and this slice does not re-do it. The ADK runner implementation is NOT in this slice; it arrives via the spike (owner Zuri) and a later production ticket.

## Evidence and fixtures

- `04-fixtures.json` - the canonical sample user, matters, day, and conversation for the verdict scripts and the mockup. One definition only: the verdict scripts seed from this file. Sample data only; no real client or matter material. Matter names and numbers reuse the Spec 014 fixtures so the two specs agree.
- `05-ui-mockup.html` - the visual contract for the chat-first `/home`, adopted from Zuri's exemplar (approved by Ian 2026-11-21). Its source is the Spec 013 UI mockup and component list (013 `05-ui-mockup.html`, `03-contract.md` component contract, `tokens.md`), not a fresh page (015-D08). Its four theme sets are transcribed verbatim from `tokens.md`.
- `tests/Feature/DashboardChatGridTest.php` - the G-01, G-02, G-04, and G-05 verdict tests.

## Pre-mortem

- **Likely failure:** *The reorder breaks the phone tab system.* The 820px layout hides panels by tab and defaults to chat; moving the chat first in the DOM changes what "first" means when scripts are stripped. **Mitigation:** the G-01 verdict asserts order in the raw HTML and in the 390px render with scripts stripped, and the existing AppHomeMobileTest still runs unmodified.
- **Likely failure:** *Removing the sample thread leaves the panel bare for a new user.* An empty thread with no greeting reads as broken. **Mitigation:** the empty state keeps the agent greeting as the opening line plus a plain hint about what to ask; it is marked as the greeting in the markup, never as history.
- **Likely failure:** *Someone flips AGENT_RUNNER to adk before the production runner exists, because the no-Claude decision sounds like "switch now".* Health would then report `configured: true` (the Gemini key is present) while every turn fails with `runner_not_implemented`. **Mitigation:** the switch procedure (06-plan.md, Ticket 3) names the stop condition explicitly: the flip happens only after the production GoogleAdkRunner lands and passes its smoke test. Until then the runner stays `claude` and the page shows the honest unconfigured state.
- **Likely failure:** *The Claude runner code is deleted in a cleanup pass, removing the only working runner before ADK is proven.* **Mitigation:** 015-D03 keeps it in place, unused; deletion is a separate decision recorded after ADK is live and proven.
- **Assumption:** the front-desk conversation endpoint (`GET /front-desk/conversation`) is the thread source for the grid, as it already exists in Spec 012. No new endpoint is needed.
- **Unknown (updated 2026-11-22):** the Spec 013 shell (Ticket 6) does not exist yet. Verified 2026-11-22: the 013 worktree is at Ticket 3 (branch `spec/013-vision-systems-ui` at 5312328); `layouts/app` and `home` there are still the 010/002 chrome with no `<x-vs.*>` use, and there is no Ticket 6 branch. Until Ticket 6 lands, this slice carries the 013 token layer and components verbatim on this branch and re-bases the 015 surfaces onto them; the shell restyle itself is Ticket 6's, recorded as open blocker 015-O01. When Ticket 6 lands, this slice's grid placement is revisited in that merge, not silently overwritten.

## Non-goals

- The live agent itself (Spec 014): day, calendar, and document tools; the ADK runner implementation; the spike.
- The one-long-chat versus front-desk-handoff architecture decision (deferred by Ian until an agent exists).
- Tenancy/membership changes (the one-org-per-user model stands until Ian decides).
- Write tools: no drafting, filing, or mutation of any kind from the agent in this spec.
- The day strip inside the chat panel (Spec 014 Ticket 6 territory): the day counts stay on the page in the existing deadlines module, reordered below the chat, not duplicated into the panel.
- Voice UI changes (the existing recording bar is untouched).
- The Spec 013 Ticket 6 shell restyle itself (layouts/app chrome, shell brand, phone switcher reachability): this slice wires the token layer and mounts the switcher in the dashboard sidebar, but the shell restyle is Ticket 6's (015-O01).
- Any change on branch `spec/012-chat-live`, in the live preview worktree, in the Spec 014 worktree, or to the running agent service, except through this spec's own branch and Ian's merge word.

## Approval gate

- [ ] Orchestrator verdicts written (claims table complete)
- [ ] Builder has reviewed and added risks to the pre-mortem
- [ ] Governing [D]/[P]/[O] items linked; [O] stop conditions stated
- [ ] Security classification complete (actors, data classes, audit events, leak sentinels)
- [ ] Product owner approved - **approver:** <name> · **date:** <YYYY-MM-DD>

<No code, no schema changes, no tickets executed until every box is checked.
`06-plan.md` is drafted alongside for review; it takes effect only after
this brief and the `05-ui-mockup.html` mockup are both approved.>
