# Relay MVP data model and transaction invariants

## Tables

- `sources` stores the source name, unique URL token, signing secret, active flag, and timestamps.
- `destinations` stores source-owned HTTP endpoints, an optional secret, active flag, and timestamps. A partial unique index named `destinations_one_active_per_source` permits at most one active destination per source.
- `events` stores the raw request body, allowlisted headers, source external ID, optional event type, delivery status, receive/delivery timestamps, and the last error. Its unique identity is `(source_id, external_id)`.
- `delivery_attempts` stores each attempt for the single v0.1 destination, with attempt number, native attempt status, response details, error, and timing fields.
- `oban_jobs` is infrastructure-owned and is introduced by the Oban migration on Day 3; it is not a domain table in v0.1.

## Status contracts

- `event_status`: `received`, `delivered`, `failed`, `dead`.
- `attempt_status`: `succeeded`, `failed`.
- PostgreSQL native enums are mirrored by `Ecto.Enum`; a database contract test compares both value sets with `enum_range`.

## MVP delivery rules

- There is zero or one active destination per source. Fan-out is deferred; see ADR 0002.
- An event without an active destination is stored as `received`, without a job, with `last_error = "no_active_destination"`.
- A destination inactive before delivery makes the event `dead` with `last_error = "destination_inactive"`.
- Delivery allows eight attempts, a five-second timeout, exponential backoff with jitter, and retries for network errors, timeouts, 408, 429, and 5xx responses. Other 4xx responses are terminal.
- Response bodies are truncated to 1 KiB. Received authorization and signature headers are not persisted.

## Transaction invariants

- Idempotency is enforced by the database with a unique index on `events (source_id, external_id)` and `ON CONFLICT DO NOTHING`.
- Never check for duplicates with a `SELECT` before the event insert.
- `status` and `received_at` are set in the context, never through `cast`.
- Enqueue the delivery job in the same transaction as a new event insert when an active destination exists, using `Ecto.Multi`.
- Broadcast over PubSub only after the transaction commits.
- Migrations must be reversible and generated with `mix ecto.gen.migration`.
