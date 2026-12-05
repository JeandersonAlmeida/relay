defmodule Relay.EventsTest do
  use Relay.DataCase, async: true

  alias Oban.Job
  alias Relay.Events
  alias Relay.Events.Event
  alias Relay.Repo

  describe "create_event/1" do
    test "persists a new event and enqueues one delivery job when a destination is active" do
      source = insert_source()
      destination = insert_destination(source.id)

      assert {:ok, %{event: event, job: job}} = Events.create_event(valid_event_attrs(source.id))
      assert event.status == :received
      persisted_job = Repo.get!(Job, job.id)
      assert persisted_job.worker == "Relay.Workers.DeliverEvent"
      assert persisted_job.args == %{"event_id" => event.id, "destination_id" => destination.id}
    end

    test "does not create a second event or job for a duplicate external ID" do
      source = insert_source()
      insert_destination(source.id)
      attrs = valid_event_attrs(source.id)

      assert {:ok, %{event: first_event, job: first_job}} = Events.create_event(attrs)
      assert {:ok, %{event: duplicate, job: nil}} = Events.create_event(attrs)

      assert is_nil(duplicate.id)
      assert Repo.aggregate(Event, :count) == 1
      assert Repo.aggregate(Job, :count) == 1
      assert Repo.get!(Job, first_job.id).args["event_id"] == first_event.id
    end

    test "stores an event without a job when no destination is active" do
      source = insert_source()

      assert {:ok, %{event: event, destination: nil, job: nil}} =
               Events.create_event(valid_event_attrs(source.id))

      assert event.status == :received
      assert event.last_error == "no_active_destination"
      assert Repo.aggregate(Job, :count) == 0
    end
  end

  defp valid_event_attrs(source_id) do
    %{
      source_id: source_id,
      external_id: "event-#{System.unique_integer([:positive])}",
      body: <<"{}">>,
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
      |> Repo.insert()

    source
  end

  defp insert_destination(source_id) do
    {:ok, destination} =
      %Relay.Destinations.Destination{}
      |> Relay.Destinations.Destination.changeset(%{
        source_id: source_id,
        name: "Billing API",
        url: "https://example.com"
      })
      |> Repo.insert()

    destination
  end
end
