# Test guidelines

## Test module structure and naming

Every test module must organize its cases under one or more `describe` blocks.
The `describe` text must identify the public contract being exercised:

```elixir
describe "create_event/2" do
describe "changeset/2" do
describe "POST /webhooks/:source_token" do
describe "delivery worker" do
```

Use the public function, route, event, worker, or user-visible behavior in the
description. Do not use generic group names such as `"tests"`, `"validations"`,
or `"behavior"` when a more precise contract is available.

Every test message must state the expected observable behavior and the relevant
condition. Use lower-case sentence fragments without a final period:

```elixir
test "returns a valid changeset when all required data are present" do
test "rejects a duplicate event for the same source and external ID" do
test "returns 404 when the event does not exist" do
test "retries a delivery after a timeout" do
```

Prefer these verbs when they fit the behavior: `returns`, `accepts`, `rejects`,
`persists`, `does not`, `enqueues`, `retries`, `marks`, and `broadcasts`.

Avoid vague or implementation-only names:

```elixir
test "works" do
test "valid" do
test "invalid type" do
test "calls Repo.insert" do
```

The test name should describe what a user or caller can observe, not which
private function or library call happened internally. Keep each test focused on
one behavior; combine boundary examples only when they prove the same rule.

## Required coverage for new schemas and changesets

Every new Ecto schema with a `changeset/2` function must have a matching test
file in the corresponding `test/` domain path. At minimum, cover:

- valid data with all required fields;
- missing required fields with exact `errors_on/1` assertions;
- every custom validation;
- lower and upper boundary values;
- invalid enum, URL, format, and size values when applicable;
- defaults when fields are omitted;
- simple and scoped uniqueness;
- conditional rules such as active versus archived records;
- database constraints through persistence when applicable.

Use this baseline structure:

```elixir
describe "changeset/2" do
  test "returns a valid changeset when all required data are present" do
    changeset = Schema.changeset(%Schema{}, valid_data)

    assert changeset.valid?
    assert changeset.errors == []
  end

  test "returns an invalid changeset when required fields are missing" do
    changeset = Schema.changeset(%Schema{}, %{})

    refute changeset.valid?
    assert errors_on(changeset) == %{required_field: ["can't be blank"]}
  end
end
```

Fixtures for a focused validation must include all other required fields. Do not
omit an unrelated required field, because its error can hide or invalidate the
assertion for the rule under test.

Use `errors_on(changeset)` for normalized changeset messages. Assert the full
error map when the test covers all expected errors; assert a specific field when
the test focuses on one rule.

For uniqueness and database constraints, persist the record and assert the
returned changeset:

```elixir
{:error, changeset} =
  %Schema{}
  |> Schema.changeset(duplicated_data)
  |> Repo.insert()

refute changeset.valid?
assert errors_on(changeset) == %{name: ["has already been taken"]}
```

Keep the public changeset call visible in the test. Do not hide the behavior
under broad helpers or replace an exact assertion with a weaker assertion just
to ignore unrelated fixture errors.

## General

- Always use `start_supervised!/1` to start processes in tests.
- Avoid `Process.sleep/1` and `Process.alive?/1`.
  - Monitor process completion with `Process.monitor/1` and assert the `:DOWN` message.
  - Synchronize handled messages with `_ = :sys.get_state/1`.

## LiveView tests

- Use `Phoenix.LiveViewTest` and the included `LazyHTML` for assertions.
- Drive form tests with `render_submit/2` and `render_change/2`.
- Split major cases into small, isolated files; build from content-presence checks to interaction tests.
- Reference the unique element IDs added in templates through `element/2`, `has_element?/2`, and related selectors.
- Do not assert against raw HTML. Use `element/2`, `has_element?/2`, and similar helpers.
- Prefer stable key-element assertions over text content.
- Test outcomes, not implementation details.
- Test the rendered HTML structure produced by components, rather than assumed HTML.
- When selectors fail, inspect a limited `LazyHTML` selection rather than dumping the entire response.
