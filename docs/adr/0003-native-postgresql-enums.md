# ADR 0003: Use native PostgreSQL enums for persisted statuses

- Status: accepted
- Date: 2026-11-28

## Context

Event and delivery-attempt statuses are finite domain values. The database must reject values outside those contracts, while Elixir schemas should expose the same values through `Ecto.Enum`.

## Decision

Create the `event_status` and `attempt_status` PostgreSQL types with explicit `execute` statements in reversible migrations. Use `Ecto.Enum` with matching values in the schemas. Add a contract test that compares schema values with `enum_range` from PostgreSQL.

Down migrations must remove columns using an enum before dropping its type.

## Alternatives considered

- Plain text columns with changeset validation: rejected because invalid values could still enter through SQL or future code paths.
- Check constraints: rejected because native enums express the shared finite vocabulary directly.

## Consequences

- Adding a status requires `ALTER TYPE ... ADD VALUE` and care around transaction behavior and deployment ordering.
- Removing or renaming a value is costly and may require a replacement type and data migration.
- Schema and database values must remain synchronized; the enum contract test is mandatory.
