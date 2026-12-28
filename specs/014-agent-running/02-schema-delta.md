# 014 - Vision Systems: get an agent running - Schema delta

**Status:** DRAFT
**Author:** Justice
**Date:** 2026-11-21

## Verdict: NO schema change in this spec

Nothing in A-01 through A-09 requires a new table, a new column, or
a migration. The landing, the tools, and the session durability all
read structures that already exist. This file records why, and names
the two schema questions that are deliberately left open for later
decisions.

## What already exists (verified 2026-11-21)

| Need | Existing structure | Notes |
|---|---|---|
| Front-desk session persistence | `chat_conversations` (user, org, matter nullable, scope) + `chat_messages` (role, content, sequence) | One conversation per user at `SCOPE_FRONT_DESK`; assistant reply persists only on `done`. A-09 verifies this survives a service restart. No change. |
| Day / calendar data | `calendar_items` (due_date, occurrence_date, starts_at, status, matter, assignee) + `reminder_deliveries` + `reminder_policies` / `reminder_preferences` | Read through the scoped `AgendaQuery`. No change. |
| Document data | `documents` (+ folders, versions, `document_text_pages`) | Read through `DocumentQueryService` (permission-scoped). No change. |
| Matter scoping | `matters` + `Matter::accessibleBy` | Every tool endpoint reuses the same scoping rule. No change. |
| Audit trail | `audit_events` (+ `AuditLogger`) | Turns are chat messages, not audit events. No new event type in this spec. No change. |

## Open schema questions (NOT decided here)

### Q1. Agentic memory store (Battle-Sim design)

The standing direction is agentic memory built in-house on the
Battle-Sim design: persistent case model, per-job workspace,
traceability governs. What that means as tables is NOT decided in
this spec. Candidates, to be settled by the memory design ticket
(Ticket 8):

- (a) New tables (for example `agent_memory_entries` scoped by user/org/matter, and `agent_jobs` for per-job workspaces), with audit linkage to `audit_events`.
- (b) Reuse: memory as structured rows over `chat_messages` + `audit_events`, with no new tables.

Either way, the memory store is a separate decision with its own
brief if it needs schema. This spec's agent does not depend on it:
the front desk answers from tool results and the persisted
conversation, and memory arrives as a later capability, not a
prerequisite for "running".

### Q2. ADK session service store (spike S-04)

The spike requires a database-backed ADK session service. Which
store (SQLite in the service directory, Postgres, or other) is the
spike's choice, recorded in the findings note as a spike choice, not
a decision. If the spike's store is SQLite, "survives restart" is a
weak bar and the findings note must say so. No Laravel schema
follows from it in this spec.

## Rollback

No migration ships, so there is no down-migration risk. Rollback is
code-only (see `00-brief.md`).
