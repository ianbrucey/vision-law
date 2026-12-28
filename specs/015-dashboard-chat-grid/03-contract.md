# Spec 015: Vision Systems dashboard chat grid, Contract

**Status:** DRAFT
**Author:** Justice
**Date:** 2026-11-22

## 1. The layout contract (Ticket 1)

- **Route:** `/home` (Fortify `home`; completed logins already land
  here). No redirect change. The guided empty state (`!$orgHasMatters`)
  is unchanged: an org with no matters sees the welcome panel and no
  front desk.
- **DOM order:** inside `.ga-dash-grid`, the chat section
  (`<section class="ga-dash-chat" data-dash-panel="chat">`) comes
  FIRST, then the drag handle, then `.ga-dash-content`. The chat grid
  is first in reading order, first in the no-JS stack, and first in
  the single-column phone stack.
- **Desktop visual order:** unchanged. Explicit grid placement puts
  the content in column 1, the drag handle in column 2, and the chat
  in column 3, so the wide layout still reads content left, chat
  right, with the chat as the primary (sticky, full-height) column.
  The drag-resize behavior is unchanged: it sets `--ga-dash-chatw`
  on the grid and is order-independent.
- **Phone (820px and below):** the grid becomes block layout and
  stacks in DOM order: chat, then today, then matters, then
  activity, then security. The bottom-nav tab system is unchanged
  (Chat is the default tab, set by `dashboard.js`); the tab CSS
  hides non-active panels exactly as today.
- **Nothing removed:** the today strip, deadlines module, matters,
  activity, and security status stay on the page in their existing
  form, reordered below the chat. The footnote ("Cards are the
  browse path; the front desk is the ask path.") stays with the
  content, unchanged.

## 2. The thread contract (Ticket 2)

- **Source:** the persisted front-desk conversation, loaded from the
  existing endpoint `GET /front-desk/conversation` (authenticated,
  returns the conversation plus its messages in sequence). No new
  endpoint is added. HomeController is unchanged; it does not pass
  the conversation to the view.
- **Rendering:** `frontdesk.js` fetches the conversation on init in
  BOTH modes (live and sample) and renders the messages into the
  thread (`[data-fd-thread]`), in sequence, with the existing
  message classes (`ga-msg ga-user`, `ga-msg ga-agent`,
  `ga-sysmsg`). Message content is escaped before insertion, as
  today. A message the user cannot access never appears, because
  the endpoint returns only the caller's own conversation.
- **Empty state:** when the conversation has no messages, the thread
  shows the agent greeting as the opening line (marked
  `data-fd-greeting`, the existing greeting copy) plus a plain hint
  ("Ask about your day, your calendar, or any matter."). The
  greeting is the panel's opening line, not history: when messages
  exist, the greeting is removed and the real messages render.
- **What is removed:** the hard-coded sample exchange (the fabricated
  user question, the fabricated agent answer), the "Calendar · today"
  rollup with invented items, and the "Needs attention" rollup with
  the invented claim. None of it renders again. The route card
  (real data from `$routeMatter`) stays. The in-matter session state
  loses its fabricated position too: the hard-coded stage, claims,
  facts, and gaps strip, the carried excerpt quoting the fabricated
  question, and the agent message claiming a loaded position are
  removed. What remains there is the matter header, the "You entered
  the workspace session" line, and the "Open the full workspace"
  link to the real route.
- **Sends:** unchanged. In live mode, sends go to
  `POST /front-desk/messages` and stream back as SSE; a failed or
  unconfigured turn renders only the single product line and persists
  no assistant reply. In sample mode, a send appends the user
  message locally, as today. The desk/session handoff, the dismiss
  action, the composer auto-grow, and the voice recording bar are
  unchanged.
- **Drill-in:** the route card keeps both affordances: "Open in
  workspace" (the in-place handoff, no navigation) and "Open the
  full workspace" (the real route to `matters.workspace`). Matter
  cards keep linking to `matters.show`. An agent answer that names a
  matter will carry its workspace route once the agent is live
  (Spec 014 A-06); this slice does not invent agent-carried links.

## 3. The reused contracts (restated, not redesigned)

- **AgentRunner events:** `run_turn(session_id, message, context)`
  yields `{type: token|tool|done|error}`. Error codes in use:
  `agent_not_configured`, `runner_not_implemented`,
  `agent_turn_failed`, `agent_unreachable`,
  `agent_request_invalid`. No new codes in this slice.
- **Transport:** agent service on `127.0.0.1:8100`, loopback only,
  token-gated on every endpoint. Laravel is its only client, through
  `AgentClient`. `GET /health` returns `{ok, runner, configured}`
  from the active runner's own `configured` property.
- **Front-desk endpoints:** `GET /front-desk/status` (mode
  live/sample, `live_enabled`, `agent_reachable`,
  `agent_configured`, `runner`), `GET /front-desk/conversation`,
  `POST /front-desk/messages` (SSE), `POST /front-desk/abort`.
  All authenticated. All unchanged in this slice.
- **Unconfigured state:** when the service is unconfigured, the
  page shows the honest state: sends fail with the single product
  line, and nothing is faked as a live answer. The `configured`
  flag flips only when the active runner counts a key: for the
  Claude runner that is an Anthropic key (never to be supplied); for
  the ADK runner that is `GOOGLE_API_KEY` (already in the server
  env file). The flag flips when the runner switches, not before.

## 4. The runner-switch contract (Ticket 3, procedure only)

- **The switch is an operations step, not a code change in this
  slice.** When the production `GoogleAdkRunner` lands (after the
  spike, owner Zuri) and passes its smoke test, an operator sets
  `AGENT_RUNNER=adk` in the server env file
  (`/opt/vision-law/agent-service/agent.env`) and restarts
  `visionlaw-agent.service` by hand. Health must then report
  `{"runner": "google_adk", "configured": true}`. If it does not,
  the switch is rolled back by restoring `AGENT_RUNNER=claude` and
  restarting again.
- **Stop condition:** the flip happens ONLY after the production
  runner exists and passes its smoke test. It does not happen in
  this slice, and it does not happen on the spike branch (which
  never merges).
- **Claude code:** `ClaudeAgentRunner` stays in the codebase,
  unused after the switch. `make_runner` still returns it for
  `AGENT_RUNNER=claude`, so the rollback path stays intact. No
  Anthropic key is ever supplied, so it stays unconfigured. Deletion
  is a separate decision, recorded after ADK is live and proven
  (015-D03).
- **The stub message:** `GoogleAdkRunner`'s error text still says
  "Set AGENT_RUNNER=claude to use the Claude Agent SDK". That line
  is stale after the no-Claude decision. It is replaced when the
  production runner lands (the spike rewrites the class); it is not
  edited in this slice, because the stub is unreachable until a
  flip, and the flip is forbidden until the production runner
  exists.

## 5. Style contract

- **Tokens only (door 1):** the changed CSS rules use the existing
  `.ga` token layer (`--ga-*` custom properties) already defined in
  `workspace.css`. No raw hex is added anywhere in this slice. The
  mockup transcribes the Ocean Deep tokens verbatim from
  `tokens.md`.
- **Components only (doors 2-5):** no new component family is
  introduced. The composer, the route card, the matter cards, and
  the pills reuse the existing `.ga` classes, with the recorded
  `.ga` exemptions left exactly as they are.
- **Re-base amendment (2026-11-22):** see section 6. Converted
  surfaces now use the 013 token layer and `<x-vs.*>` components;
  the `.ga` layer remains only where section 6 lists it.
- **No dev or meta text:** no "sample", "placeholder", "mockup",
  "TODO", or internal codename copy on any rendered surface. The
  forbidden-strings list from the Spec 014 fixtures is scanned by
  the G-05 verdict.
- **Mobile-first:** the page renders at 390px with the chat first
  and no horizontal overflow; the day strip scrolls horizontally
  as today; the composer and the route-card buttons meet the 44px
  touch target floor (existing mobile gate).
- **Motion:** Apple-soft; shared ease/duration tokens drive
  entrances; `prefers-reduced-motion` neutralizes the motion layer.
  No new motion is introduced in this slice.

## 6. Re-base onto the Spec 013 components (2026-11-22 amendment, 015-D07/D08/D10)

- **Foundation (ported verbatim from the 013 worktree at 5312328):** `resources/css/app.css` (25-theme token layer, `[data-vs-theme]`, Ocean Deep default, plus the `.vs-*` component styles) and `resources/views/components/vs/*.blade.php` (13 components: band, button, card, checkpoint, composer, count, evidence-row, pill, protocol, stage-rail, state, tab, theme-switcher). Byte-identical; verified by diff in `07-evidence/`.
- **Layout wiring:** `layouts/dashboard` loads `resources/css/app.css` ahead of `workspace.css`, carries `data-vs-theme="ocean-deep"` on `<html>` with the stored-theme pre-paint script (same pattern as `layouts/public`), and mounts `<x-vs.theme-switcher>` once in the sidebar with the 20 non-light sets from the 013 fixtures (light sets held out per 013-O02). The switcher handler is the public layout's handler (change swaps the root attribute, persists client-side, no reload, no request).
- **Converted surfaces (home.blade.php):** today tiles and deadline stats render as `<x-vs.count>`; deadline item statuses render as `<x-vs.state>` (draft to open, confirmed to satisfied, at risk to disputed, completed to established, superseded and canceled to excluded; the canonical state words render, per the style guide's state language); matter stage tags and the Restricted tag render as `<x-vs.pill>` (stage label text unchanged; tones: intake and discovery acc, active ok, pre-trial and trial/settlement warn, closed ghost, retention hold warn, disposition bad); New matter, Invite your team, and Security settings render as `<x-vs.button>` (primary for New matter, secondary otherwise). The chat section wrapper, grid placement, matter card anchors with their `data-dash-*` filter hooks, activity and security modules, drag handle, and phone tab system are unchanged.
- **Converted surfaces (_frontdesk.blade.php):** the header pills render as `<x-vs.pill>` (General chat ghost, In session ok) plus a Vision Law pack pill (ghost), naming the pack inside the panel per the exemplar; the route card renders as `<x-vs.checkpoint>` (title "Likely matter", awaiting state, actions Open in workspace primary and Not this one ghost), keeping `data-fd-routecard`, `data-fd-open`, and `data-fd-dismiss` so the handoff and dismiss wiring is unchanged. The thread, greeting, empty hint, session state, and composer are unchanged.
- **Not converted (recorded gaps):** the composer stays `.ga` (015-O02); the shell chrome and brand stay Vision Law until Ticket 6 (015-O01); the matter card surfaces, activity and security modules, drag handle, and phone tabs stay `.ga`; the thread's JS-rendered messages keep the `ga-msg` classes (no vs message component exists). The `.ga-routecard` rules in `workspace.css` are now unused by the route card and are left in place; removing them is Ticket 6 cleanup, not this slice.
- **G-06 (amended):** the ported files are byte-identical to 013; no raw hex is added outside the ported token layer; the mockup's Ocean Deep block matches `tokens.md` line for line.
