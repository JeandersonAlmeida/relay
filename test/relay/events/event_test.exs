defmodule Relay.Events.EventTest do
  use Relay.DataCase, async: true

  alias Relay.Events.Event

  describe "changeset/2" do
    test "returns a valid changeset when the body and allowlisted headers are valid" do
      source = insert_source()

      changeset = Event.changeset(%Event{}, valid_event_attrs(source.id))

      assert changeset.valid?
      assert changeset.errors == []
    end

    test "returns an invalid changeset when required fields are missing" do
      changeset = Event.changeset(%Event{}, %{})

      refute changeset.valid?

      assert errors_on(changeset) == %{
               body: ["can't be blank"],
               external_id: ["can't be blank"],
               source_id: ["can't be blank"]
             }
    end

    test "rejects a body larger than 1 MiB" do
      source = insert_source()
      body = :binary.copy(<<"a">>, 1_048_577)

      changeset = Event.changeset(%Event{}, valid_event_attrs(source.id, body))

      refute changeset.valid?
      assert errors_on(changeset) == %{body: ["must be at most 1 MiB"]}
    end

    test "rejects headers outside the persistence allowlist" do
      source = insert_source()
      attrs = %{valid_event_attrs(source.id) | headers: %{"authorization" => "secret"}}

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert errors_on(changeset) == %{headers: ["contains unsupported headers"]}
    end
  end

  defp valid_event_attrs(source_id, body \\ <<"{}">>) do
    %{
      source_id: source_id,
      external_id: "event-#{System.unique_integer([:positive])}",
      body: body,
      headers: %{
        "content-type" => "application/json",
        "x-relay-event-id" => "event-id",
        "x-relay-timestamp" => "1730000000"
      }
    }
  end

  defp insert_source do
    {:ok, source} =
      %Relay.Sources.Source{}
      |> Relay.Sources.Source.changeset(%{
        name: "Billing",
        token: "source-#{System.unique_integer([:positive])}",
        signing_secret: "secret"
      })
      |> Relay.Repo.insert()

    source
  end
end
