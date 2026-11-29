# ADR 0002: Limit v0.1 to one active destination per source

- Status: accepted
- Date: 2026-11-28

## Context

Fan-out introduces per-destination delivery state, retry aggregation, and status semantics that are not required for the first usable version.

## Decision

Relay v0.1 permits many destination records per source but enforces zero or one active destination with the partial unique index `destinations_one_active_per_source` on `destinations (source_id) WHERE active`. Replacing a destination deactivates the old record before activating the new record in one transaction. No `deliveries` table is created.

## Alternatives considered

- Allow multiple active destinations now: rejected because event status and retry state would be ambiguous.
- Delete the old destination during replacement: rejected because historical delivery attempts must retain their destination reference.

## Consequences

- Events have one delivery path in v0.1.
- Events without an active destination are stored without a job and marked with `no_active_destination`.
- Future fan-out should introduce an explicit event-to-destination state model before allowing multiple active destinations.
