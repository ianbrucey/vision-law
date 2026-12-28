# Spec 015: verification evidence, re-base round

**Branch:** `spec/015-dashboard-chat-grid` (off `spec/012-chat-live` at c8befbc), worktree `/opt/vl-spec015`
**Date:** 2026-11-22
**Round:** re-base onto the Spec 013 shell components, under Ian's exemplar mockup approval (2026-11-21). First-round evidence is `verification.md`; this file records the re-base round only.

## What changed in this round

- Exemplar adopted: `05-ui-mockup.html` and `05-ui.md` are Zuri's exemplar (Ian approved 2026-11-21). The superseded first-round files are kept at `07-evidence/superseded-first-round/`.
- Brief amended (015-D07, 015-D08): sequencing re-pointed at the Spec 013 shell (Ticket 6); the visual contract cites the 013 UI mockup and component list.
- Foundation ported verbatim from `/opt/vl-spec013` at 5312328 (015-D10): `resources/css/app.css` (25-theme token layer plus the `.vs-*` component styles) and `resources/views/components/vs/*.blade.php` (13 components).
- Dashboard layout wired: `app.css` loads ahead of `workspace.css`, `data-vs-theme="ocean-deep"` on `<html>` with the stored-theme pre-paint script, `<x-vs.theme-switcher>` mounted once in the sidebar with the 20 non-light sets.
- Surfaces re-composed from `<x-vs.*>`: count tiles, deadline state chips, matter stage pills, buttons, route card as checkpoint, header pills plus the Vision Law pack pill. The composer, shell chrome and brand, matter card surfaces, activity and security modules, drag handle, and phone tabs stay `.ga` (015-O01, 015-O02).
- Door tests merged (015-D11): `tests/Architecture/VisionUiTest.php` recognizes the vs family as a second component door, merged with this branch's 012 home exemption.

## Claims

| ID | Verdict | Result |
|---|---|---|
| G-01 | `test_dashboard_chat_grid_is_first` | PASS |
| G-02 | `test_dashboard_thread_renders_persisted_conversation`, `test_dashboard_empty_thread_shows_greeting_and_hint` | PASS |
| G-03 | `FrontDeskChatTest::test_unconfigured_agent_error_persists_no_fake_reply` (existing, cited) | PASS |
| G-04 | `test_dashboard_drill_in_links_land_in_workspace` | PASS |
| G-05 | `test_dashboard_no_dev_or_meta_text` | PASS |
| G-06 | `test_dashboard_rebased_onto_vs_components_and_theme_layer` (new) plus the token and port checks below | PASS |
| G-07 | Decision record check (015-D01 recorded; runner files unchanged) | PASS |
| G-08 | Suite, pint, phpstan, build (recorded below) | PASS, with the noted baseline |

## New verdict test

`tests/Feature/DashboardChatGridTest.php`: 6 passed, 65 assertions (was 5 passed, 46 assertions in the first round).
Command: `php artisan test --filter=DashboardChatGridTest`
- dashboard chat grid is first
- dashboard thread renders persisted conversation
- dashboard empty thread shows greeting and hint
- dashboard drill in links land in workspace
- dashboard no dev or meta text
- dashboard rebased onto vs components and theme layer (new: Ocean Deep default on the root, switcher mounted once with Ocean Deep selected, vs-count / vs-state / vs-pill / vs-checkpoint / vs-btn present, the 20 non-light sets listed, the 5 light sets absent, the Vision Law pack named in the panel). The test seeds one confirmed calendar item because the home fixture graph carries none, so the deadline row that renders `<x-vs.state>` exists; it asserts the seeded row and the canonical SATISFIED word.

## Affected suites (unmodified, still green)

`php artisan test --filter="AppHomeTest|AppHomeMobileTest|FrontDeskChatTest|MatterWorkspaceTest"`: 21 passed, 1 skipped (AppHomeMobileTest skips under the default TMPDIR because the snap Chromium cannot read /tmp; see the mobile gate note below), 251 assertions. Same counts as the first round.

`tests/Feature/FrontDeskTest.php` (updated in the first round to the new contract): 3 passed, 39 assertions.

## Full suite

`php artisan test` (serial), clean re-run 2026-11-22: **301 passed, 3 failed, 1 skipped, 7845 assertions, 183.53s.**

The 3 failures are the known calendaring baseline (Spec 013 D12), verified identical on the clean base by stashing this spec's changes and re-running the same filter: spec branch 3 failed, 4 passed, 156 assertions; clean base 3 failed, 4 passed, 156 assertions, the same three tests:
- `CalendaringAgendaTest: home deadlines module shows only authorized upcoming items` (fails on the overdue count, a date-drift count assertion, not on the re-based markup)
- `CalendaringRemindersTest: reminder delivery resolves recipients and ledgers attempts`
- `CalendaringRemindersTest: reminder pipeline is idempotent under failure`

The 1 skipped is `AppHomeMobileTest` under the default TMPDIR (snap confinement, see below).

Note on the first full-suite run this round: it showed 7 failures, the 3 above plus 4 in `Tests\Architecture\VisionUiTest` (doors 2 and 3). The re-base port tripped the doors on the ported components' own views, because this branch's door test predates the 013 Ticket 2 recognition of the vs family. The fix is 015-D11 (the door-test merge, not a weakening: the negative fixtures still trip). The clean re-run after the fix returned to the 3-failure baseline. Nothing else was changed between the two runs.

## Mobile gate (390px)

`TMPDIR=/root/vl015-mobile php artisan test --filter=AppHomeMobileTest`: **1 passed, 44 assertions**. The gate ran for real (not skipped). Screenshots in this folder: `390px-home-rebase.png` and `390px-home-empty-rebase.png` (copied from the gate's `specs/010-app-home/10-mobile-home.png` and `10-mobile-home-empty.png`; the gate's regenerated screenshots in the 007, 008, 009, and 010 spec folders were restored to their committed state after the run).

The 390px home screenshot shows the front-desk chat panel first (greeting, empty hint, the LIKELY MATTER checkpoint card with the Open in workspace primary button, composer with 44px mic and send), followed by the Today count tiles and the deadlines module, with Chat as the active bottom-nav tab. The empty screenshot shows the welcome state with the Create a matter button as a vs primary button.

## Other gates

- `vendor/bin/pint --test` on the six touched PHP/Blade files (home.blade.php, _frontdesk.blade.php, dashboard.blade.php, DashboardChatGridTest.php, FrontDeskTest.php, VisionUiTest.php): PASS, 6 files. (Pint reports 0 files for the `resources/views/components/vs/` directory path; the ported components are byte-identical to the 013 worktree, where they passed Pint in Ticket 2.)
- `vendor/bin/phpstan analyse` (level 7): no errors.
- `npm run build`: built in 1.15s, all entries present including app.css (96.39 kB, now carrying the token layer), dashboard.js, voice.js, and frontdesk.js.
- Token check: the exemplar mockup's four theme sets match `specs/013-vision-systems-ui-landing/tokens.md` by property comparison (Ocean Deep 26 of 26, Aurora 26 of 26, Daylight 26 of 26, Calm Deep Ocean 26 of 26 plus the 013-D13 `--reading-lh: 1.72` family override; shared `:root` plus structural tokens 12 of 12). The ported `app.css` and the 13 `components/vs/` files are byte-identical to `/opt/vl-spec013` at 5312328 (`diff -q` and `diff -rq` clean).
- `git diff` outside the ported files adds no raw hex color. Em dashes: none in the new prose, none in the added lines of the code diff, except the one moved pre-existing line (the `<section>` tag's `aria-label="Front desk — agent chat"`, existing product markup from the first round) and one pre-existing comment line in the test file (line 24, from the first round).
- `git diff --stat -- agent-service/`: empty. No runner code changed; no env file written; the agent service was not touched or restarted.
- Diff: 8 tracked files changed, 2018 insertions, 189 deletions, plus the untracked ported components, the spec package, and the new test file.

## Open decisions and blockers (this round)

- **015-O01 (open, blocker): Spec 013 Ticket 6 shell does not exist yet.** Verified 2026-11-22: the 013 worktree is at Ticket 3 (5312328); there is no Ticket 6 branch, no C-08 test, and `layouts/app` plus `home` there are still the 010/002 chrome with no `<x-vs.*>` use. The full shell restyle (layouts/app chrome, Vision Systems brand in the shell, shell-level component swaps, phone switcher reachability) waits on Ticket 6; this slice invents no shell code. Interim state: converted surfaces render on the Ocean Deep token layer; the shell chrome, composer, matter card surfaces, activity and security modules, drag handle, and phone tabs stay `.ga`.
- **015-O02 (open): the front-desk composer is not yet on `<x-vs.composer>`.** The approved composer carries no data hooks for the front-desk wiring (`data-fd-input`, `data-fd-file`, `data-ga-mic`, the voice recording bar strip). Adopting it needs a component amendment plus a recording-bar slot, as follow-up work.

## Environment notes

- Dependencies for this worktree were copied from `/opt/vl-spec013` (vendor, node_modules, public/build, .env) in the first round; a fresh `npm run build` was run in this worktree in both rounds.
- Tests use the Postgres test database on 127.0.0.1:5435 (`vision_law_test`), per phpunit.xml.
- The live preview worktree (`/opt/vl-spec013`), the Spec 014 worktree (`/opt/vl-spec014`), and the running agent service (`/opt/vision-law/agent-service`) were not touched.
