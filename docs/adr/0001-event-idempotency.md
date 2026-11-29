# ADR 0001: Enforce event idempotency in the database

- Status: accepted
- Date: 2026-11-28

## Context

Relay can receive the same webhook more than once. Duplicate detection must remain correct under concurrent requests and must not depend on an application-level read-before-write race.

## Decision

Enforce a unique constraint on `events (source_id, external_id)` and insert events with `ON CONFLICT DO NOTHING`. The ingestion transaction treats the conflict as an existing event and must not enqueue a second delivery job.

## Alternatives considered

- A preceding `SELECT`: rejected because concurrent requests can both observe no row.
- An application-only cache: rejected because it is not durable and cannot provide the database invariant.

## Consequences

- The database is the source of truth for duplicate detection.
- The ingestion API must distinguish a newly inserted event from a conflict.
- The unique index is part of the compatibility contract and must not be removed without a replacement invariant.
