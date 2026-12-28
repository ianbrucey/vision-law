# Spec 015: verification evidence

**Branch:** `spec/015-dashboard-chat-grid` (off `spec/012-chat-live` at c8befbc), worktree `/opt/vl-spec015`
**Date:** 2026-11-22
**Status:** all claims verified except the noted baseline items.

## Claims

| ID | Verdict | Result |
|---|---|---|
| G-01 | `test_dashboard_chat_grid_is_first` | PASS (5-test file, see below) |
| G-02 | `test_dashboard_thread_renders_persisted_conversation`, `test_dashboard_empty_thread_shows_greeting_and_hint` | PASS |
| G-03 | `FrontDeskChatTest::test_unconfigured_agent_error_persists_no_fake_reply` (existing, cited) | PASS |
| G-04 | `test_dashboard_drill_in_links_land_in_workspace` | PASS |
| G-05 | `test_dashboard_no_dev_or_meta_text` | PASS |
| G-06 | Token check (recorded below) | PASS |
| G-07 | Decision record check (recorded below) | PASS |
| G-08 | Suite, pint, phpstan, build (recorded below) | PASS, with the noted baseline |

## New verdict tests

`tests/Feature/DashboardChatGridTest.php`: 5 passed, 46 assertions.
Command: `php artisan test --filter=DashboardChatGridTest`
- dashboard chat grid is first
- dashboard thread renders persisted conversation
- dashboard empty thread shows greeting and hint
- dashboard drill in links land in workspace
- dashboard no dev or meta text

## Affected suites (unmodified, still green)

`php artisan test --filter="AppHomeTest|AppHomeMobileTest|FrontDeskChatTest|MatterWorkspaceTest"`: 21 passed, 1 skipped (AppHomeMobileTest skips under the default TMPDIR because the snap Chromium cannot read /tmp; see the mobile gate note below), 251 assertions.

`tests/Feature/FrontDeskTest.php` was updated to the new contract (it pinned the removed sample thread) and passes: 3 passed, 39 assertions.

## Full suite

`php artisan test` (serial), 2026-11-22: **300 passed, 3 failed, 1 skipped, 7837 assertions, 190s.**

The 3 failures are the known calendaring baseline (Spec 013 D12), verified identical on the clean base by stashing this spec's changes and re-running:
- `CalendaringAgendaTest: home deadlines module shows only authorized upcoming items`
- `CalendaringRemindersTest: reminder delivery resolves recipients and ledgers attempts`
- `CalendaringRemindersTest: reminder pipeline is idempotent under failure`

Base run (same filter, clean 012): 3 failed, 23 passed, 3502 assertions, the same three tests. This spec's run: 3 failed, 23 passed, 3502 assertions, the same three tests.

The 1 skipped is `AppHomeMobileTest` under the default TMPDIR (snap confinement, see below).

## Mobile gate (390px)

`AppHomeMobileTest` skips by design under the default TMPDIR because the only Chromium on the dev server is a confined snap build that cannot read files staged in /tmp. With `TMPDIR=/root/vl015-mobile` (a snap-readable path), the gate runs and **passes: 1 passed, 44 assertions**, covering the home, home-empty, and matters screens at 390px: no horizontal overflow, all touch targets 44px or larger, tables scrolling inside their cards, and the module stacking order matters, then activity, then security.

Two findings from running the gate for real (it had never run on this server; it always skipped):

1. **Pre-existing failure, fixed in this slice.** On the clean base the gate failed on the front-desk mic button at 32x32 (verified by stashing this spec's changes and re-running: same failure, same screen). The existing comment claimed the desk mic was disabled and gate-exempt; that was wrong, the mic is a live button wired by voice.js. The fix is in `workspace.css`: the mic meets the 44px floor in the same phone media rule as the send button. The gate passes with the fix.
2. **Screenshots.** The gate tests regenerate the mobile screenshots in the 007, 008, 009, and 010 spec folders on each run. Those files were restored to their committed state after each run in this worktree; this spec's own 390px evidence is `390px-home.png` and `390px-home-empty.png` in this folder.

The 390px home screenshot shows the front-desk chat panel first (greeting, empty hint, route card, composer), followed by the today tiles and the deadlines module, with Chat as the active bottom-nav tab.

## Other gates

- `vendor/bin/pint --test` on the three touched PHP files (home.blade.php, _frontdesk.blade.php, DashboardChatGridTest.php): PASS, 3 files.
- `vendor/bin/phpstan analyse` (level 7): no errors.
- `npm run build`: built in under 1s, all entries present including dashboard.js and voice.js. Note: the `public/build` copied from the 013 worktree was stale (its manifest lacked dashboard.js and voice.js even though vite.config.js lists them); a fresh build in this worktree fixed it. The built output is not committed; it is a local worktree artifact.
- `git diff` for `resources/css/workspace.css`: no raw hex color added (checked the added lines). The mockup's Ocean Deep token block (25 tokens) matches `specs/013-vision-systems-ui-landing/tokens.md` line for line, verified by a block-to-block comparison script.
- `git diff --stat -- agent-service/`: empty. No runner code changed; no env file written; the agent service was not touched or restarted.
- Em dashes: none in the spec package, none in the new test file, none in the added lines of the code diff, except one moved pre-existing line (the `<section>` tag's `aria-label="Front desk — agent chat"`, existing product markup that changed position when the grid was reordered, not new prose).

## Test bugs caught by the verdicts

1. The first version of `frontdesk.js` read the messages from `data.conversation.messages`. The endpoint returns messages at the top level (`data.messages`), not under `conversation`. The G-02 verdict test failed, the shape was read from `FrontDeskChatController::conversation()`, and both the JS and the test were corrected. The thread now renders from `data.messages`.

## Environment notes

- Dependencies for this worktree were copied from `/opt/vl-spec013` (vendor, node_modules, public/build, .env) because the composer.lock and package-lock.json files are byte-identical between the two worktrees. A fresh `npm run build` was run in this worktree.
- Tests use the Postgres test database on 127.0.0.1:5435 (`vision_law_test`), per phpunit.xml.
- The live preview worktree (`/opt/vl-spec013`), the Spec 014 worktree (`/opt/vl-spec014`), and the running agent service (`/opt/vision-law/agent-service`) were not touched.
