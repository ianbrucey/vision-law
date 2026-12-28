# Spec 015: Vision Systems dashboard chat grid, Decisions

**Status:** APPROVED by Ian, 2026-11-22
**Author:** Justice
**Date:** 2026-11-22

This file is the canonical decisions ledger for this spec. Any
contradiction between this file and a decision elsewhere is resolved
in favour of this file.

## Approval — re-based package and code, 2026-11-22

- **Decision:** Ian approved the re-based Spec 015 package and code in chat on 2026-11-22 (tapped "Approve the re-based package").
- **Scope of this approval:** the package (brief with amendments 015-D07 and 015-D08, adopted exemplar 05-ui, decisions ledger) and the code on branch `spec/015-dashboard-chat-grid` as verified (6 verdict tests, full suite 301 passed with only the 3 known calendaring failures, mobile gate passed at 390px).
- **What this approval does not do:** it does not merge the branch and it does not deploy anything. The branch stays local, unmerged, and nothing live changes. Merge waits on the Spec 013 Ticket 6 shell (015-O01) unless Ian directs a different merge target. When Ticket 6 lands, the ported foundation copies are dropped in favor of the 013 files per 015-D10.

## 015-D01 - Runtime: ADK only, no Claude

- **Decision:** Vision Systems runs on Google ADK (Gemini) only.
  The Claude Agent SDK is not used, in any runner, baseline, or
  fallback. No Anthropic key is needed or wanted, and none is
  wired in anywhere.
- **Approver:** Ian, in chat, 2026-11-21.
- **Decides:** Spec 014 decision D01 (runtime commitment) as ADK.
  It supersedes the Spec 014 language that kept the Claude Agent
  SDK runner as baseline and fallback.
- **Consequence:** the Gemini key is already installed in the
  server env file (`/opt/vision-law/agent-service/agent.env`) as
  `GOOGLE_API_KEY`. The live service still reports `configured:
  false` because it runs the Claude runner, which only counts an
  Anthropic key. That flag flips when the runner switches to ADK,
  not before (see 015-D02).
- **Consequence:** the ADK spike brief is still the Nov 14 draft;
  the 10 required changes from TASK-2026-11-14-03 were never
  folded in, and that amendment sits with Zuri, not with this
  spec. This spec does not depend on the spike having run.

## 015-D02 - The runner switch is an operations step with a stop condition

- **Decision:** the switch from the Claude runner to the ADK runner
  happens only when the production `GoogleAdkRunner` lands (after
  the spike, owner Zuri) and passes its smoke test. An operator
  then sets `AGENT_RUNNER=adk` in the server env file and restarts
  `visionlaw-agent.service` by hand. Health must then report
  `{"runner": "google_adk", "configured": true}`; if it does not,
  the switch is rolled back by restoring `AGENT_RUNNER=claude`
  and restarting again.
- **Approver:** Ian, in chat, 2026-11-21 (the no-Claude decision),
  as recorded here by Justice.
- **Stop condition:** the flip does not happen in this slice, and
  it does not happen on the spike branch (which never merges).
  Flipping early would make health report `configured: true`
  (the Gemini key is present) while every turn fails with
  `runner_not_implemented`.
- **Consequence:** until the flip, the page shows the honest
  unconfigured state (the single product line) and the service
  keeps running the Claude runner with no Anthropic key.

## 015-D03 - The Claude runner code stays in place, unused

- **Decision:** `ClaudeAgentRunner` stays in the codebase after the
  switch. `make_runner` still returns it for `AGENT_RUNNER=claude`,
  so the rollback path stays intact. It is unconfigured (no
  Anthropic key will ever be supplied) and unused after the flip.
- **Approver:** Justice, recorded here, 2026-11-22; Ian approves
  the brief that carries it.
- **Consequence:** deletion of the Claude runner code is a separate
  decision, recorded only after ADK is live and proven. No cleanup
  pass deletes it before then.
- **Consequence:** the stub's stale error message ("Set
  AGENT_RUNNER=claude to use the Claude Agent SDK") is replaced
  when the production runner lands (the spike rewrites the class);
  it is not edited in this slice.

## 015-D04 - The chat grid is the first surface, not the only one

- **Decision:** the chat grid is first in reading order and the
  primary surface on desktop, but nothing is removed from `/home`.
  The today strip, deadlines, matters, activity, and security
  status stay on the page in their existing form, reordered below
  the chat.
- **Approver:** Ian, in chat, 2026-11-21 ("the chat grid is the
  primary surface", "keep it basic on purpose").

## 015-D05 - The thread is real or honestly empty

- **Decision:** the thread renders the persisted front-desk
  conversation, or the greeting plus a plain hint when there is
  none. No hard-coded sample exchange renders as history. The
  greeting is the panel's opening line, marked `data-fd-greeting`,
  and is removed when real messages exist.
- **Approver:** Ian, in chat, 2026-11-21 ("never fake a live
  agent").

## 015-D06 - The day strip is not duplicated into the chat panel

- **Decision:** the day counts stay in the existing deadlines
  module on the page, reordered below the chat. No day strip is
  added inside the chat panel in this slice. That belongs to Spec
  014 Ticket 6 territory.
- **Approver:** Justice, recorded here, 2026-11-22; Ian approves
  the brief that carries it.

## 015-D07 - Base and sequencing re-pointed at the Spec 013 shell (Ticket 6)

- **Decision:** this slice no longer sequences off the 012 home. It is re-based onto the Spec 013 shell (Ticket 6): the reorder and real-thread work composes from the approved `<x-vs.*>` components and the 013 token layer, and the exemplar mockup is the visual contract for that re-base.
- **Approver:** Zuri's reply, 2026-11-21 (amendment (a)); Ian approved the exemplar mockup, 2026-11-21, which is the gate Zuri set for the re-base.
- **Supersedes:** the brief's original sequencing paragraph ("built on the 012 base on purpose, so it does not wait on Spec 013 Ticket 6 ... uses the `.ga` component layer ... not the `<x-vs.*>` components"). That paragraph is amended in `00-brief.md`; the first-round result records what was built under it.
- **Consequence:** the code base stays `spec/012-chat-live` at c8befbc; the 013 token layer and `<x-vs.*>` components are ported verbatim onto this branch as the re-base foundation (015-D10) until Ticket 6 lands. The full shell restyle is Ticket 6's work (015-O01).

## 015-D08 - Visual contract cites the 013 UI mockup and component list

- **Decision:** the visual contract section cites the Spec 013 UI mockup (`05-ui-mockup.html`) and component list (`03-contract.md` component contract, `tokens.md`) as its source, not a fresh page.
- **Approver:** Zuri's reply, 2026-11-21 (amendment (b)); Ian approved the exemplar mockup, 2026-11-21.
- **Consequence:** the adopted exemplar (`05-ui.md`, `05-ui-mockup.html`) is the visual contract. Its governing sources are the 013 token layer, mockup, decisions, and contract, plus the Spec 010 app-home chrome and behavior.

## 015-D09 - Exemplar adopted as the package's 05-ui

- **Decision:** Zuri's exemplar mockup and UI spec are adopted: the mockup becomes `05-ui-mockup.html` and the spec becomes `05-ui.md`, with Ian's approval (2026-11-21) recorded in `05-ui.md`.
- **Approver:** Ian, 2026-11-21 (mockup approval); adoption by Justice, 2026-11-22.
- **Consequence:** the superseded first-round `05-ui.md` and `05-ui-mockup.html` are kept, identifiable, at `07-evidence/superseded-first-round/`; they were not deleted. The only changes on adoption were the two em dashes in the exemplar titles, replaced with colons per the standing no-em-dash rule; no content was changed.

## 015-D10 - Re-base foundation ported verbatim from the 013 worktree

- **Decision:** the approved 013 foundation is ported verbatim onto this branch: `resources/css/app.css` (the 25-theme token layer plus the `<x-vs.*>` component styles) and `resources/views/components/vs/*.blade.php` (13 components). No value, class, or prop was changed in the port.
- **Approver:** Justice, recorded here, 2026-11-22; Ian approves the finished package before anything merges.
- **Consequence:** the ported files are byte-identical to `/opt/vl-spec013` at 5312328, verified by diff and recorded in `07-evidence/`. They are a re-base vehicle, not a second shell: when this branch rebases onto the Spec 013 merge (or Ticket 6 lands), the ported copies are dropped in favor of the 013 files, and any merge conflict there is resolved toward 013.

## 015-D11 - Door tests recognize the Vision Systems family as a second component door

- **Decision:** `tests/Architecture/VisionUiTest.php` on this branch recognizes the `<x-vs.*>` family the same way the 013 branch's door test does (Spec 013 Ticket 2): doors 2 and 3 exempt `resources/views/components/vs/` (the family's own views are the doors), and `<x-vs.button>` is a sanctioned button door in consuming views. Merged with this branch's Spec 012 home exemption (`layouts/dashboard.blade.php`, `home.blade.php`), which the 013 branch does not carry; door 7 is untouched.
- **Approver:** Justice, recorded here, 2026-11-22, applying the Ian-approved 013 Ticket 2 rule; Ian approves the finished package before anything merges.
- **Why:** the re-base port (015-D10) tripped doors 2 and 3 on the ported components' own views (raw `<button>` in `vs/button`, `vs/composer`, `vs/tab`; raw form controls in `vs/composer`, `vs/theme-switcher`). A component door is lawful by definition: the raw elements live inside the family's own views, and the negative fixtures still trip on every non-component view.
- **Consequence:** the full suite returns to the known baseline (3 calendaring failures, 013-D12) with no other failures. The 013-D08 door-7 amendment is not folded in here; it lands with 013 Freeze.

## Open decisions (this spec's re-base round)

- **Ticket 6 shell does not exist yet (015-O01):** verified 2026-11-22, the 013 worktree is at Ticket 3; there is no Ticket 6 branch, no C-08 test, and `layouts/app` plus `home` in the 013 worktree are still the 010/002 chrome with no `<x-vs.*>` use. **Stop condition:** the full shell restyle (layouts/app chrome, Vision Systems brand in the shell, shell-level component swaps, phone switcher reachability) waits on Ticket 6; this slice invents no shell code. Interim state on this branch: the converted surfaces render on the Ocean Deep token layer through the ported components; the shell chrome, the composer, the matter card surfaces, the activity and security modules, the drag handle, and the phone tab system stay on the `.ga` layer until Ticket 6.
- **Front-desk composer not yet on `<x-vs.composer>` (015-O02):** the approved composer component carries no data hooks for the front-desk wiring (`data-fd-input`, `data-fd-file`, `data-ga-mic`, the voice recording bar strip), and `frontdesk.js` plus `voice.js` query those hooks. **Stop condition:** the composer stays `.ga` in this slice with behavior unchanged; adopting `<x-vs.composer>` needs a component amendment carrying the front-desk hooks plus a recording-bar slot, as follow-up work (with Ticket 6 or its own decision).

## Open decisions (carried from Spec 014, still open)

- **Tenancy (014-D02):** one org per user versus multi-org
  membership. The one-org model stands until Ian decides.
- **Memory store (014-D03):** new tables versus reuse, for the
  agentic memory in Spec 014 Ticket 8. Not decided here.
- **First live model provider (014-D04):** which Gemini model is
  the first live model. The spike decides; this spec does not.

## Carried decisions (unchanged from Spec 014)

- **Base branch (014-D06):** this spec branches off
  `spec/012-chat-live`.
- **Sample data only (014-D07):** fixtures and mockups use sample
  data only; no real client or matter material.
- **Abort absolute bar (014-D08):** abort ends a streaming turn
  within one second. The abort fix lives on the Spec 014 branch
  (Ticket 2) and arrives via that merge; it is not re-done here.
- **One-chat versus handoff deferred (014-D05):** Ian deferred the
  architecture question until an agent exists. This slice builds
  the front desk as the agent surface and the matter workspace
  route as the drill-in; the architecture question stays deferred.

## 015-D12 - Merge waits for the Spec 013 Ticket 6 shell

- **Decision:** the branch stays parked, local and unmerged, until the Spec 013 Ticket 6 shell lands. It is not merged into `spec/012-chat-live` now.
- **Approver:** Ian, in chat, 2026-11-22, delegated to Justice's discretion ("use discretion").
- **Why:** merging now buys nothing and costs merge friction later. The live preview serves from the 013 worktree, not from 012-chat-live, and the live app worktree would not move, so a merge would change no running surface. It would put verbatim copies of 013 files onto the base branch, which the 013 merge would then have to resolve, and it would leave the base branch in the half-converted interim state (converted surfaces on the Ocean Deep layer, shell chrome and composer still `.ga`). Waiting keeps the merge clean: when Ticket 6 lands, the ported copies are dropped in favor of the 013 files per 015-D10 and the slice merges with the shell.
- **Consequence:** the branch stays local and unpushed until Ticket 6. The approval of the package and code stands; nothing about the approval changes.
