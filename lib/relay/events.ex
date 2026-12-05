defmodule Relay.Events do
  @moduledoc "Event persistence and transactional delivery enqueueing."

  import Ecto.Query

  alias Ecto.Multi
  alias Relay.Destinations.Destination
  alias Relay.Events.Event
  alias Relay.Repo
  alias Relay.Workers.DeliverEvent

  def get_event!(id), do: Repo.get!(Event, id)

  def create_event(attrs) do
    received_at = DateTime.utc_now() |> DateTime.truncate(:second)

    Multi.new()
    |> Multi.insert(
      :event,
      Event.changeset(%Event{}, attrs)
      |> Ecto.Changeset.change(status: :received, received_at: received_at),
      on_conflict: :nothing,
      conflict_target: [:source_id, :external_id],
      returning: true
    )
    |> Multi.run(:destination, fn repo, %{event: event} ->
      if event.id do
        {:ok,
         repo.one(
           from destination in Destination,
             where: destination.source_id == ^event.source_id and destination.active
         )}
      else
        {:ok, nil}
      end
    end)
    |> Multi.run(:event_without_destination, fn repo, %{event: event, destination: destination} ->
      if event.id && is_nil(destination) do
        event
        |> Ecto.Changeset.change(last_error: "no_active_destination")
        |> repo.update()
      else
        {:ok, event}
      end
    end)
    |> Multi.run(:job, fn repo, %{event: event, destination: destination} ->
      if event.id && destination do
        event.id
        |> then(&DeliverEvent.new(%{event_id: &1, destination_id: destination.id}))
        |> repo.insert()
      else
        {:ok, nil}
      end
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{event_without_destination: event} = result} ->
        {:ok, %{result | event: event}}

      other ->
        other
    end
  end
end
