# Spec 015: Vision Systems dashboard chat grid, Schema delta

**Status:** DRAFT
**Author:** Justice
**Date:** 2026-11-22

## Delta

None. No migration, no new table, no new column, no index change.

## Why none

The chat grid reads only what already exists:

- The front-desk conversation and its messages (`chat_conversations`,
  `chat_messages`) already persist one conversation per user at scope
  `front_desk`, with sequenced user/assistant/system messages. The
  grid renders that record; it does not add a store.
- Matters, calendar items, reminders, and activity are read through
  the existing models and the existing scoped queries
  (`Matter::accessibleBy`, `AgendaQuery`). The grid adds no query
  layer and no new scoping rule.
- The runner switch is an env value (`AGENT_RUNNER`) and a code
  decision, not a stored setting. No settings table is touched.

## Open questions

None for this slice. The agentic memory store question (014-D03,
Battle-Sim design: new tables vs reuse) stays open and belongs to
Spec 014 Ticket 8, not to this spec. If a later slice needs a
schema change, it gets its own brief.
