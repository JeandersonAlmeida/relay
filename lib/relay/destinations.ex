defmodule Relay.Destinations do
  @moduledoc "Destination persistence and replacement operations."

  import Ecto.Query

  alias Ecto.Multi
  alias Relay.Destinations.Destination
  alias Relay.Repo

  def list_destinations(source_id),
    do: Repo.all(from destination in Destination, where: destination.source_id == ^source_id)

  def get_active_destination(source_id) do
    Repo.one(
      from destination in Destination,
        where: destination.source_id == ^source_id and destination.active
    )
  end

  def create_destination(attrs) do
    %Destination{}
    |> Destination.changeset(attrs)
    |> Repo.insert()
  end

  def replace_active_destination(source_id, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Multi.new()
    |> Multi.update_all(
      :deactivate_previous,
      from(destination in Destination,
        where: destination.source_id == ^source_id and destination.active
      ),
      set: [active: false, updated_at: now]
    )
    |> Multi.insert(:destination, fn _changes ->
      Destination.changeset(%Destination{}, Map.put(attrs, :source_id, source_id))
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{destination: destination}} -> {:ok, destination}
      {:error, :destination, changeset, _changes} -> {:error, changeset}
      {:error, _operation, reason, _changes} -> {:error, reason}
    end
  end
end
