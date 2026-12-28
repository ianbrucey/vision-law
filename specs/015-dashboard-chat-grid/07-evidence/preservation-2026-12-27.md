# Spec 015 preservation note, 2026-12-27

This branch (`spec/015-dashboard-chat-grid`, off `spec/012-chat-live` at
c8befbc) is a reconstruction assembled 2026-12-27 so the Spec 015 dashboard
and Google ADK chat code is visible on GitHub. It is not the original server
branch and does not claim to be byte-exact with the November 22 live preview.

## Why reconstruction was necessary

The original code lived only on the dev server (172.235.37.44):

- Spec 015 committed as ae81809 (39 files) on `spec/015-dashboard-chat-grid`
  in worktree /opt/vl-spec015, never pushed.
- Merged into `spec/013-vision-systems-ui` in /opt/vl-spec013 as e6829c7,
  then copy fix 4cb5f1d; the preview served that worktree clean at 4cb5f1d.
- Production /opt/vision-law/agent-service/runners.py and requirements.txt
  carried the promoted GoogleAdkRunner uncommitted (Nov 22 flip).

Linode suspended the server Dec 17, 2026 and began deleting services
Dec 21, 2026. SSH rechecked 2026-12-27: connection timed out during banner
exchange. Commits ae81809, e6829c7, and 4cb5f1d are inaccessible. If the
server or its disks are ever recovered, those commits supersede this
reconstruction.

## Provenance of each file group on this branch

Already on GitHub in the base (spec/012-chat-live c8befbc), unchanged except
where noted: chat backend `app/Http/Controllers/FrontDeskChatController.php`,
front-desk routes in `routes/web.php`, migrations, `agent-service/app.py`
base, `config.py`, `tools.py`, `smoke_test.py`, and the Spec 012 tests.

From local Spec 015 staging copies dated 2026-11-22
(~/workspace/spec-015-staging/):

- `specs/015-dashboard-chat-grid/` full spec chain and evidence, including
  `05-ui-mockup-EXEMPLAR.html` as staged.
- `resources/views/home.blade.php`: first-round reorder version. The rebase
  version (today tiles and statuses as x-vs components) was not found
  locally; this copy has no x-vs usage. Missing piece, see below.
- `resources/css/workspace.css`: first-round grid placement and 44px mic fix.
- `tests/Feature/DashboardChatGridTest.php`: first-round 5 verdict tests.
  The rebase G-06 test (test_dashboard_rebased_onto_vs_components_and_theme_layer)
  was not found locally. Missing piece, see below.

From local walkthrough-build copies dated 2026-11-29/30
(~/workspace/vision-walkthrough-build/), later than Nov 22 and used because
they carry the rebase/live versions; Nov 29 additions are included as-is,
not stripped:

- `resources/views/home/_frontdesk.blade.php`: rebase version with x-vs
  pills and checkpoint route card.
- `resources/views/layouts/dashboard.blade.php`: rebase layout (app.css
  ahead of workspace.css, data-vs-theme ocean-deep, x-vs.theme-switcher)
  plus Nov 29 walkthrough sign-out hunks.
- `resources/js/frontdesk.js`: includes the Nov 22 copy-fix unavailable
  line ("Ross isn't available right now, please try again later.") plus
  later walkthrough changes.
- `tests/Feature/FrontDeskTest.php`, `tests/Feature/AppHomeTest.php`:
  walkthrough versions, may include Nov 29 assertions.

From origin/spec/013-vision-systems-ui at 5312328, byte-identical port per
015-D10: `resources/css/app.css` and the 13
`resources/views/components/vs/*.blade.php` components. The walkthrough
app.css (2002 lines vs 1953 on 013) was not used; its Nov 29 additions
remain unpushed locally.

Reconstructed from the recorded rule, not copied:
`tests/Architecture/VisionUiTest.php` 015-D11 door merge. Doors 2 and 3
exempt components/vs/ and sanction x-vs.button, merged with the Spec 012
home exemption already in the base; door 7 untouched, per the rebase
result. Comment wording follows the 013 file for the two changed doors.
The exact ae81809 wording may differ.

Copy fix (originally 4cb5f1d), reconstructed as its own commit: the
unavailable line in FrontDeskChatController.php and FrontDeskChatTest.php
changed from the curly-apostrophe em-dash version to "Ross isn't available
right now, please try again later." per the Nov 22 result record.
frontdesk.js already carried the fixed line in the walkthrough copy.

Agent service: `agent-service/runners.py` is the Nov 23, 2026 production
copy (~/workspace/runners-prod-20261123.py) committed as-is. It contains
the Nov 22 live GoogleAdkRunner (dedupe fix, default gemini-3.5-flash)
plus the later GlmAdkRunner added Nov 23. It is labeled Nov 23 prod copy,
not byte-exact Nov 22. `agent-service/requirements.txt` adds
google-adk==2.15.0 per the flip record. No agent.env, keys, or secrets are
included; the runner reads keys from environment only.

Spec 014 context commit: `specs/014-agent-running/` chain from local
staging, `agent-service/app.py` staging version (base plus the Spec 014
abort-cleanup hunk, additive only), and `agent-service/test_abort.py`.

## Known missing pieces

- The exact ae81809 tree (39 files), merge e6829c7, and copy fix 4cb5f1d.
- Rebase version of resources/views/home.blade.php with x-vs count, state,
  pill, and button conversions (only the first-round reorder copy exists
  locally).
- DashboardChatGridTest G-06 rebase verdict test.
- Exact VisionUiTest comment wording from ae81809 (rule reconstructed).
- Byte-exact Nov 22 runners.py without GlmAdkRunner (Nov 23 prod copy used
  instead, unedited).
- Nov 29 walkthrough additions are present in the walkthrough-sourced
  files listed above and are not separated from Nov 22 content.

## Verification records

Original verification (Nov 22): full suite 311 passed, 3 known calendaring
baseline failures, 1 skipped; mobile gate 390px passed; live ADK exchange
persisted 4 messages. See the swarm result records
vision-dashboard-chat-grid-result.md, vision-dashboard-chat-grid-rebase-result.md,
TASK-2026-11-22-01-result.md, and TASK-2026-11-22-01-result-flip.md.
This reconstruction was not re-run as a full application test; it is a
preservation push for reading and recovery, not a merge candidate as-is.
