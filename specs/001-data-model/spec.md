---
title: "MVP data model"
status: approved
version: "0.1"
date_created: 2026-11-28
last_updated: 2026-11-28
owner: "Relay"
tags: ["data-model", "webhooks", "delivery"]
---

# MVP data model

## 1. Purpose and scope

Define the persistent model and database invariants for Relay v0.1. Relay accepts authenticated webhook events from configured sources and delivers each accepted event to one active destination with retry support.

### In scope

- Sources identified by a URL token and authenticated with HMAC-SHA256.
- One active destination per source.
- Idempotent event persistence.
- Event delivery status and delivery-attempt history.
- Native PostgreSQL enums for event and attempt statuses.
- Transactional event ingestion and conditional Oban enqueueing.

### Out of scope

- Destination fan-out.
- A `deliveries` table or per-destination event state.
- Oban migration and workers; these are scheduled for Day 3.
- Dashboard, source/destination management UI, and operator authentication.
- Migration implementation in this documentation phase.

## 2. Definitions

| Term | Definition |
| --- | --- |
| Source | An external system authorized to send webhook events. |
| Destination | The single active HTTP endpoint configured for a source in v0.1. |
| Event | One accepted webhook, identified within a source by `external_id`. |
| Delivery attempt | One HTTP delivery attempt for an event. |
| Active destination | A destination whose `active` field is `true`. |

## 3. Requirements and constraints

- **REQ-001**: The webhook endpoint identifies a source using `/webhooks/:source_token`.
- **REQ-002**: The source token is never logged. Authentication uses the source signing secret and HMAC-SHA256 over the raw request body.
- **REQ-003**: A source has at most one active destination. The database enforces this with the partial unique index `destinations_one_active_per_source`.
- **REQ-004**: Replacing a destination deactivates the old destination before activating the new one in one transaction.
- **REQ-005**: Events are unique by `(source_id, external_id)` and inserted with `ON CONFLICT DO NOTHING`; duplicate detection must not use a preceding `SELECT`.
- **REQ-006**: `events.status` uses the native PostgreSQL enum `event_status` with `received`, `delivered`, `failed`, and `dead`.
- **REQ-007**: `delivery_attempts.status` uses the native PostgreSQL enum `attempt_status` with `succeeded` and `failed`.
- **REQ-008**: An event without an active destination is stored as `received`, without an Oban job, with `last_error = "no_active_destination"`.
- **REQ-009**: If the destination becomes inactive before delivery, the event becomes `dead` with `last_error = "destination_inactive"`.
- **REQ-010**: Delivery allows at most eight attempts, uses a five-second timeout, and uses exponential backoff with jitter.
- **REQ-011**: Retryable outcomes are network errors, timeouts, HTTP 408, HTTP 429, and HTTP 5xx. Other 4xx responses transition directly to `dead`.
- **REQ-012**: The raw request body is stored as bytes up to 1 MiB. Headers are stored as JSONB from the allowlist `content-type`, `x-relay-event-id`, and `x-relay-timestamp`; received authorization, signature, cookie, and set-cookie headers are not persisted.
- **REQ-013**: Delivery response bodies are truncated to 1 KiB before persistence.

### Data contract

#### `sources`

`id` primary key; required `name`; required unique `token`; required redacted `signing_secret`; `active` boolean defaulting to `true`; timestamps.

#### `destinations`

`id` primary key; required `source_id`; required `name`; required HTTP/HTTPS `url`; optional redacted `secret`; `active` boolean defaulting to `true`; timestamps; index on `source_id`; partial unique index on `source_id WHERE active` named `destinations_one_active_per_source`.

#### `events`

`id` primary key; required `source_id` and `external_id`; optional `event_type`; bounded raw `body` as `bytea`; allowlisted `headers` as JSONB; `status` as `event_status` defaulting to `received`; context-assigned `received_at`; optional `delivered_at` and `last_error`; timestamps; unique index on `(source_id, external_id)`; index on `(status, received_at)`.

#### `delivery_attempts`

`id` primary key; required `event_id`, `destination_id`, and `attempt_number`; `status` as `attempt_status`; optional response status, 1 KiB response body, and error; required `started_at`; optional `finished_at`; timestamps; unique index on `(event_id, attempt_number)`; index on `event_id`.

## 4. Interfaces and data contracts

| Boundary | Input | Output | Failure behavior |
| --- | --- | --- | --- |
| Webhook ingestion | Source token, timestamp, signature, event ID, raw body, allowlisted headers | Accepted event or authentication/validation error | Token is never logged; duplicates create no second event or job. |
| Event transaction | Source and event attributes | Persisted event and optionally one Oban job | No active destination persists the event without a job. Broadcast occurs only after commit. |
| Delivery worker | Event and destination IDs | Delivery attempt and event status transition | Retry only transient failures; an inactive destination makes the event dead. |
| Enum migration | Explicit up/down SQL | `event_status` and `attempt_status` types | Down removes dependent columns before dropping types. |

## 5. Acceptance criteria

- **AC-001**: A valid new webhook persists exactly one event with status `received`.
- **AC-002**: A duplicate `(source_id, external_id)` creates no second event or delivery job.
- **AC-003**: A second active destination is rejected by the database and reported clearly by the changeset using `destinations_one_active_per_source`.
- **AC-004**: No active destination stores the event as `received`, creates no job, and sets `no_active_destination`.
- **AC-005**: A destination inactive before delivery makes the event `dead` with `destination_inactive`.
- **AC-006**: A retryable failure records an attempt and schedules later retries until eight total attempts.
- **AC-007**: A non-retryable 4xx response makes the event `dead` without another retry.
- **AC-008**: A contract test proves schema enum values equal PostgreSQL `enum_range` values.
- **AC-009**: The enum migration can be reversed after dependent columns are removed.

## 6. Validation strategy

| Criterion | Test level | Evidence |
| --- | --- | --- |
| AC-001 to AC-002 | Integration | Ingestion tests and database constraints |
| AC-003 | Changeset/integration | Destination changeset and partial-index tests |
| AC-004 to AC-007 | Integration | Ingestion and delivery tests with mocked HTTP |
| AC-008 | Database contract | `enum_range` comparison test |
| AC-009 | Migration | Reversible migration test |

## 7. Open questions and decisions

- **DEC-003**: `events.body` is limited to 1 MiB.
- **DEC-004**: Persisted headers are limited to `content-type`, `x-relay-event-id`, and `x-relay-timestamp`; authorization, signature, cookie, and set-cookie headers are excluded.
- **DEC-005**: Retry backoff starts at 1 second, grows exponentially, is capped at 60 seconds, and uses full jitter from zero to the calculated delay.
- **DEC-001**: v0.1 supports one active destination; fan-out is deferred in ADR 0002.
- **DEC-002**: PostgreSQL enums are the persistence source of truth; schemas mirror them with `Ecto.Enum`.

## 8. Dependencies and rollout

- Oban migration and workers are implemented on Day 3 of the plan.
- The ingestion transaction enqueues a job only after a new event insert and an active destination are confirmed.
- Rollback must preserve the existing application because no production tables exist yet.

## 9. Examples and edge cases

- Duplicate `(source_id, external_id)` creates no new event or job.
- A source may have many inactive destinations but zero or one active destination.
- A source with no active destination stores events without scheduling delivery.
- A destination inactive before worker execution makes the event dead.
- Network errors, timeouts, 408, 429, and 5xx are retryable; other 4xx are terminal.
- Authorization, signature, cookie, and set-cookie headers are not persisted.

## 10. Related work

- Implementation plan: `specs/001-data-model/plan.md`
- Tasks: `specs/001-data-model/tasks.md`
- Architecture: `docs/architecture/data-model.md`
- ADRs: `docs/adr/0001-event-idempotency.md`, `docs/adr/0002-single-active-destination.md`, `docs/adr/0003-native-postgresql-enums.md`
