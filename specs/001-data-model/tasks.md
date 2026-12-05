# MVP data model tasks

## Documentation phase

- [x] Record the final v0.1 domain decisions in `spec.md`.
- [x] Record idempotency, single-destination, and native-enum ADRs.
- [x] Update the data-model architecture document.
- [x] Update the status glossary in `AGENTS.md`.
- [x] Resolve body size, header allowlist, and retry timing constants in `spec.md`.

## Implementation phase

- [x] Add the `sources` schema, changeset, context API, and matching schema/changeset tests.
- [x] Add the `destinations` schema, URL validation, partial unique index, replacement transaction, and matching schema/changeset tests.
- [x] Add the PostgreSQL enum migration with explicit up/down operations and migration tests.
- [x] Add the `events` schema, idempotent ingestion transaction, and matching schema/changeset tests.
- [x] Add the `delivery_attempts` schema, attempt persistence, and matching schema/changeset tests.
- [x] Add the Oban migration on Day 3.
- [x] Add ingestion integration tests for new, duplicate, and no-destination events.
- [x] Add delivery retry behavior with the fixed timeout and retry policy, plus worker tests.
- [x] Add database enum contract tests using `enum_range`.
- [x] Add migration rollback tests and full project quality-gate evidence.
