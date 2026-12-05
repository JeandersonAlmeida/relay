defmodule Relay.Events.DeliveryAttemptTest do
  use Relay.DataCase, async: true

  alias Relay.Destinations.Destination
  alias Relay.Events.DeliveryAttempt
  alias Relay.Events.Event
  alias Relay.Repo

  describe "changeset/2" do
    test "returns a valid changeset when required data are present" do
      {event, destination} = insert_delivery_context()

      changeset =
        DeliveryAttempt.changeset(
          %DeliveryAttempt{},
          valid_attempt_attrs(event.id, destination.id)
        )

      assert changeset.valid?
      assert changeset.errors == []
    end

    test "returns an invalid changeset when required fields are missing" do
      changeset = DeliveryAttempt.changeset(%DeliveryAttempt{}, %{})

      refute changeset.valid?

      assert errors_on(changeset) == %{
               attempt_number: ["can't be blank"],
               destination_id: ["can't be blank"],
               event_id: ["can't be blank"],
               started_at: ["can't be blank"]
             }
    end

    test "rejects an attempt number outside the supported range" do
      {event, destination} = insert_delivery_context()

      changeset =
        DeliveryAttempt.changeset(
          %DeliveryAttempt{},
          %{valid_attempt_attrs(event.id, destination.id) | attempt_number: 9}
        )

      refute changeset.valid?
      assert errors_on(changeset) == %{attempt_number: ["must be less than or equal to 8"]}
    end

    test "rejects a response body larger than 1 KiB" do
      {event, destination} = insert_delivery_context()

      changeset =
        DeliveryAttempt.changeset(
          %DeliveryAttempt{},
          Map.put(
            valid_attempt_attrs(event.id, destination.id),
            :response_body,
            String.duplicate("x", 1_025)
          )
        )

      refute changeset.valid?
      assert errors_on(changeset) == %{response_body: ["should be at most 1024 character(s)"]}
    end
  end

  defp valid_attempt_attrs(event_id, destination_id) do
    %{
      event_id: event_id,
      destination_id: destination_id,
      attempt_number: 1,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp insert_delivery_context do
    {:ok, source} =
      %Relay.Sources.Source{}
      |> Relay.Sources.Source.changeset(%{
        name: "Billing",
        token: "source-#{System.unique_integer([:positive])}",
        signing_secret: "secret"
      })
      |> Repo.insert()

    {:ok, destination} =
      %Destination{}
      |> Destination.changeset(%{
        source_id: source.id,
        name: "Billing API",
        url: "https://example.com"
      })
      |> Repo.insert()

    {:ok, event} =
      %Event{}
      |> Event.changeset(%{
        source_id: source.id,
        external_id: "event-#{System.unique_integer([:positive])}",
        body: <<"{}">>,
        headers: %{}
      })
      |> Ecto.Changeset.change(
        status: :received,
        received_at: DateTime.utc_now() |> DateTime.truncate(:second)
      )
      |> Repo.insert()

    {event, destination}
  end
end
