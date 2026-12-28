# Spec 015: Vision Systems dashboard chat grid, Plan

**Status:** DRAFT (drafted alongside the brief for review; takes effect only after the brief and `05-ui-mockup.html` are both approved)
**Author:** Justice
**Date:** 2026-11-22
**Base branch:** `spec/012-chat-live` at c8befbc (per 014-D06)

**Tickets:**
| # | Title | Claims | Status |
|---|---|---|---|
| 1 | Reorder `/home`: chat grid first | G-01, G-05, G-06 | not started |
| 2 | Real conversation thread | G-02, G-03, G-04, G-05 | not started |
| 3 | Runner switch decision and procedure | G-07 | not started |
| 4 | Verification and evidence | G-08 | not started |

---

## Ticket 1 - Reorder `/home`: chat grid first

**Claims:** G-01, G-05, G-06
**Files:** `resources/views/home.blade.php`, `resources/css/workspace.css`

- Move the chat section (`data-dash-panel="chat"`) to be the FIRST
  child of `.ga-dash-grid`, ahead of the drag handle and
  `.ga-dash-content`. Update the Blade comment at the top of the file
  to describe the new order.
- Add explicit grid placement so the desktop layout is unchanged:
  the content takes column 1, the drag handle column 2, the chat
  column 3. Do this in `workspace.css` with the existing `.ga`
  token layer; no new color values, no new component family.
- Fix the front-desk mic to the 44px phone touch floor: the mic was
  32px and failed the mobile gate on the base (verified by running
  the gate against the clean base). The existing comment claiming
  the mic was disabled and gate-exempt was wrong; the mic is a live
  button, so it meets the floor in the same phone media rule as the
  send button. The workspace chat mic is out of scope (not on
  `/home`, not in the gate's screens).
- Keep the guided empty state (`!$orgHasMatters`) unchanged: no
  front desk when the org has no matters.
- Keep the footnote ("Cards are the browse path; the front desk is
  the ask path.") with the content, unchanged.
- Update the comment in `_frontdesk.blade.php` only if it describes
  the grid position; the thread change is Ticket 2.

**Definition of done:** G-01 and G-05 pass (see the verdict tests in
Ticket 2); the existing `AppHomeTest` and `AppHomeMobileTest` suites
pass unmodified; the 390px render shows the chat first with no
horizontal overflow.

**Risks:** the phone tab system hides panels by class and defaults to
Chat; the reorder must not change which panel the default tab shows.
The drag-resize sets only `--ga-dash-chatw` and is order-independent,
so it is unaffected.

## Ticket 2 - Real conversation thread

**Claims:** G-02, G-03, G-04, G-05
**Files:** `resources/views/home/_frontdesk.blade.php`,
`resources/js/frontdesk.js`,
`tests/Feature/DashboardChatGridTest.php`

- In `_frontdesk.blade.php`: remove the hard-coded sample exchange
  (the fabricated user question and agent answer), the "Calendar ·
  today" rollup, and the "Needs attention" rollup. Remove the
  fabricated position from the in-matter session state too: the
  hard-coded stage, claims, facts, and gaps strip, the carried
  excerpt quoting the fabricated question, and the agent message
  claiming a loaded position. Keep the greeting
  as the empty-thread opening line, marked `data-fd-greeting`, and
  add the empty-state hint ("Ask about your day, your calendar, or
  any matter.") under it, marked `data-fd-empty`. Keep the route
  card, the composer, and the voice recording bar exactly as they
  are. Update the file's header comment to describe the real thread.
- In `frontdesk.js`: on init, fetch `GET /front-desk/conversation`
  in BOTH modes and render the persisted messages into
  `[data-fd-thread]` in sequence, using the existing message
  classes and the existing escaping. When messages exist, remove the
  greeting and the empty state. When none exist, leave the greeting
  and the hint. Keep the send path, the abort handling, the
  desk/session handoff, the dismiss action, the composer auto-grow,
  and the voice bar unchanged. Do not render the `mode` or any
  internal status into the panel.
- In `DashboardChatGridTest.php`: the G-01, G-02, G-04, and G-05
  verdict tests (see `00-brief.md` for the exact assertions).
  G-03 is covered by the existing
  `FrontDeskChatTest::test_unconfigured_agent_error_persists_no_fake_reply`,
  cited, not duplicated.
- In `FrontDeskTest.php`: the panel render test pinned the removed
  sample thread (it asserted the fabricated question, the calendar
  rollup, the needs-attention rollup, and the carried excerpt). It
  is updated to the new contract: the greeting and the empty hint
  render, and the removed content must not render.

**Definition of done:** G-02, G-03, G-04, and G-05 pass; the
existing `FrontDeskChatTest` suite passes unmodified.

**Risks:** a stale sample string can hide in a Blade comment or a
JS string; the G-05 verdict scans the rendered page, and the
evidence check scans the diff for the removed strings.

## Ticket 3 - Runner switch decision and procedure

**Claims:** G-07
**Files:** `decisions.md` (this spec), `03-contract.md` section 4
(no code change)

- Record 015-D01 (ADK runtime, Ian, 2026-11-21), 015-D02 (the
  switch is an operations step with a named stop condition), and
  015-D03 (the Claude runner code stays in place, unused; deletion
  is a separate decision after ADK is live and proven).
- Record the open decisions carried from Spec 014 (tenancy,
  memory store, first live model provider) as still open.
- Write the switch procedure into `03-contract.md` section 4:
  set `AGENT_RUNNER=adk` in the server env file, restart
  `visionlaw-agent.service` by hand, and confirm health reports
  `{"runner": "google_adk", "configured": true}`; roll back by
  restoring `AGENT_RUNNER=claude` and restarting again.
- The stop condition: the flip happens ONLY after the production
  `GoogleAdkRunner` lands (after the spike, owner Zuri) and passes
  its smoke test. It does not happen in this slice.
- No Anthropic key is requested, wired, or stored anywhere in this
  spec. No env file is written. No runner code is touched.

**Definition of done:** G-07 passes: the decisions are recorded,
the procedure is written, and `git diff --stat` shows no change to
`agent-service/runners.py`, `agent-service/config.py`, or
`agent-service/app.py`.

**Risks:** the no-Claude decision sounds like "switch now". The
procedure names the stop condition explicitly so nobody flips the
runner before the production class exists, because health would
then report `configured: true` while every turn fails with
`runner_not_implemented`.

## Ticket 4 - Verification and evidence

**Claims:** G-08
**Files:** `specs/015-dashboard-chat-grid/07-evidence/*`

- Run `php artisan test` (serial) in the spec worktree and record
  the output. The stated baseline at commissioning is 290 passed
  / 3 known calendaring failures (D12) / 1 skipped; if the count
  differs, report the difference, not a smoothed-over number.
- Run `vendor/bin/pint --test`, `vendor/bin/phpstan analyse`
  (level 7), and `npm run build`; record each result.
- Run the 390px mobile gate (`AppHomeMobileTest` plus the new
  G-01 ordering assertion) and record the screenshots in
  `07-evidence/`.
- Record the token check (no raw hex added in the CSS diff; the
  mockup's Ocean Deep block matches `tokens.md` line for line)
  and the decision record check (015-D01 recorded; runner files
  unchanged).
- Run the sentinel scan on the rendered `/home` and record the
  result.

**Definition of done:** every gate in `06-plan.md` and the brief is
green or explicitly recorded as a named exception with its owner.

## Re-base round (2026-11-22, under Ian's mockup approval)

| # | Title | Claims | Status |
|---|---|---|---|
| R-01 | Adopt the exemplar; make the two brief amendments | (package) | done |
| R-02 | Port the 013 foundation; wire the token layer into the dashboard layout | G-06 | done |
| R-03 | Re-compose the 015 surfaces from `<x-vs.*>` | G-01, G-02, G-04, G-05, G-06 | done |
| R-04 | Verification and evidence (same discipline as Ticket 4) | G-08 | done (see 07-evidence/verification-rebase.md) |

Tickets 1-4 above stay as the first-round record; the re-base does not rewrite them. 015-D01 to D03 stand unchanged.
