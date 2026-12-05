defmodule Relay.Workers.DeliverEventTest do
  use Relay.DataCase, async: true
  use Oban.Testing, repo: Relay.Repo

  alias Relay.Destinations.Destination
  alias Relay.Events.DeliveryAttempt
  alias Relay.Events.Event
  alias Relay.Repo
  alias Relay.Workers.DeliverEvent

  describe "perform/1" do
    setup do
      Process.put(:relay_http_test_pid, self())

      on_exit(fn ->
        Process.delete(:relay_http_test_pid)
        Process.delete(:relay_http_test_response)
      end)

      :ok
    end

    test "marks the event delivered after a successful response" do
      {event, destination} = insert_delivery_context()
      Process.put(:relay_http_test_response, {:ok, %Req.Response{status: 202, body: "accepted"}})

      assert :ok = perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 1)
      assert_receive {:http_request, "https://example.com", <<"{}">>, _headers, timeout: 5_000}

      assert Repo.get!(Event, event.id).status == :delivered

      assert %DeliveryAttempt{status: :succeeded, response_status: 202} =
               Repo.get_by!(DeliveryAttempt, event_id: event.id, destination_id: destination.id)
    end

    test "marks the event dead after a non-retryable response" do
      {event, destination} = insert_delivery_context()

      Process.put(
        :relay_http_test_response,
        {:ok, %Req.Response{status: 400, body: "bad request"}}
      )

      assert :ok = perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 1)

      assert %Event{status: :dead, last_error: "http_400"} = Repo.get!(Event, event.id)

      assert %DeliveryAttempt{status: :failed, response_status: 400} =
               Repo.get_by!(DeliveryAttempt, event_id: event.id, destination_id: destination.id)
    end

    test "returns an error and keeps the event failed after a retryable response" do
      {event, destination} = insert_delivery_context()

      Process.put(
        :relay_http_test_response,
        {:ok, %Req.Response{status: 503, body: "unavailable"}}
      )

      assert {:error, "http_503"} =
               perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 1)

      assert %Event{status: :failed, last_error: "http_503"} = Repo.get!(Event, event.id)

      assert %DeliveryAttempt{status: :failed, response_status: 503} =
               Repo.get_by!(DeliveryAttempt, event_id: event.id, destination_id: destination.id)
    end

    test "keeps the event failed when a retryable response occurs before the eighth attempt" do
      {event, _destination} = insert_delivery_context()

      Process.put(
        :relay_http_test_response,
        {:ok, %Req.Response{status: 503, body: "unavailable"}}
      )

      assert {:error, "http_503"} =
               perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 7)

      assert %Event{status: :failed, last_error: "http_503"} = Repo.get!(Event, event.id)
    end

    test "marks the event dead when a retryable response occurs on the eighth attempt" do
      {event, destination} = insert_delivery_context()

      Process.put(
        :relay_http_test_response,
        {:ok, %Req.Response{status: 503, body: "unavailable"}}
      )

      assert :ok = perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 8)

      assert %Event{status: :dead, last_error: "http_503"} = Repo.get!(Event, event.id)

      assert %DeliveryAttempt{status: :failed, response_status: 503, attempt_number: 8} =
               Repo.get_by!(DeliveryAttempt, event_id: event.id, destination_id: destination.id)
    end

    test "marks the event dead when the destination is inactive before delivery" do
      {event, _destination} = insert_delivery_context()

      Repo.update_all(
        from(destination in Destination, where: destination.source_id == ^event.source_id),
        set: [active: false]
      )

      assert :ok = perform_job(DeliverEvent, %{"event_id" => event.id}, attempt: 1)

      assert %Event{status: :dead, last_error: "destination_inactive"} =
               Repo.get!(Event, event.id)

      assert Repo.aggregate(DeliveryAttempt, :count) == 0
    end
  end

  describe "backoff/1" do
    test "uses full jitter with an exponential delay capped at 60 seconds" do
      assert DeliverEvent.backoff(%Oban.Job{attempt: 1}) in 0..1
      assert DeliverEvent.backoff(%Oban.Job{attempt: 7}) in 0..60
    end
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
