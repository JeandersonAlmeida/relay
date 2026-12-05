---
title: "MVP data model implementation plan"
status: active
version: "0.3"
date_created: 2026-11-28
last_updated: 2026-11-28
owner: "Relay"
---

# MVP data model implementation plan

- Specification: `specs/001-data-model/spec.md`
- Status: `active`
- Owner: `Relay`
- Last updated: `2026-11-28`

## Scope checkpoint

- Requirements: `REQ-001` through `REQ-013`
- Acceptance criteria: `AC-001` through `AC-009`
- Non-goals: fan-out, dashboard, migrations, Oban workers, and operator management UI in this documentation phase.
- Blocking open questions: none; body size, header allowlist, and retry timing are resolved by `DEC-003` through `DEC-005`.
- Selected skill: `write-spec`; validation is documentation review and requirement traceability.
- Deferred beyond this plan (no task here): webhook HTTP endpoint and HMAC auth (`REQ-001`, `REQ-002`), and post-commit PubSub broadcast.

## Tasks

| Status | Task | Requirements | Validation |
| --- | --- | --- | --- |
| [x] | Resolve body size, header allowlist, and retry timing constants | DEC-003 to DEC-005 | Decisions recorded in `spec.md` |
| [x] | Add the `sources` schema, changeset, context API, and matching tests | Data contract `sources` | Schema and changeset tests |
| [x] | Add the `destinations` schema, changeset, partial unique index, replacement transaction, and matching tests | REQ-003, REQ-004 | Changeset, constraint, and transaction tests |
| [x] | Add the `events` schema, changeset, idempotent ingestion transaction, and matching tests | REQ-005, REQ-008, REQ-009 | Schema, changeset, and ingestion integration tests |
| [x] | Add the PostgreSQL enum migration, rollback tests, and enum contract test | REQ-006, REQ-007 | Migration reversal and `enum_range` test |
| [x] | Add the `delivery_attempts` schema, changeset, persistence, and matching tests | REQ-010, REQ-013 | Schema, changeset, and persistence tests |
| [x] | Add the Oban migration and enqueue worker with tests | REQ-008, REQ-009 | Transaction and job assertions |
| [x] | Add delivery retry behavior with worker tests | REQ-010 to REQ-012 | Retry, timeout, and HTTP outcome tests |

## Test plan

| Level | Scenario | Criterion | Location / procedure |
| --- | --- | --- | --- |
| Unit | URL, status, secret, and changeset validation | AC-003, AC-008 | Domain schema tests |
| Integration | Duplicate event insert and conditional enqueue | AC-001, AC-002, AC-004 | Ingestion integration tests |
| Integration | Destination deactivation and delivery outcomes | AC-005 to AC-007 | Delivery worker tests with mocked HTTP |
| Database | Native enum values and reversible migration | AC-008, AC-009 | Migration/database contract tests |

## Rollout and rollback

- Rollout: migrations must be applied before enabling webhook ingestion.
- Rollback: stop ingestion, remove dependent columns before enum types, then reverse tables in dependency order.
- Monitoring: event status counts, dead events, retry counts, and enqueue failures.

## Validation record

| Date | Command or procedure | Result | Notes |
| --- | --- | --- | --- |
| 2026-11-28 | Repository and architecture review | passed | No migrations or domain schemas currently exist. |
| 2026-11-28 | Documentation consistency review | pending | Complete after maintainer review. |
| 2026-11-28 | `mix test` | passed | 35 tests, 0 failures. |
| 2026-11-28 | `mix ecto.rollback 20261128225959` then `mix ecto.migrate` | passed | Data model `down` dropped tables before enum types; `up` restored both migrations. |
| 2026-11-28 | `mix precommit` | passed | compile --warnings-as-errors, deps.unlock, format, credo --strict, 39 tests, 0 failures. |

## Handoff

- Delivered requirements: Documentation for `REQ-001` through `REQ-013`; implementation of the data model, ingestion transaction, Oban enqueue, and delivery worker covered by this plan's tasks.
- Deferred work: Webhook HTTP endpoint and HMAC authentication (`REQ-001`, `REQ-002`); post-commit PubSub broadcast; operator UI.
- Known limitations: Oban migration pins `version: 14` per install guide; `Ecto.Migrator` cannot run inside the SQL sandbox (Task connection ownership), so AC-009 is covered by an ordered-SQL reversibility test plus CLI rollback evidence above.
