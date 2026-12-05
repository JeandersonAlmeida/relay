defmodule Relay.Sources do
  @moduledoc "Source persistence and lookup operations."

  import Ecto.Query

  alias Relay.Repo
  alias Relay.Sources.Source

  def list_sources, do: Repo.all(Source)

  def get_source!(id), do: Repo.get!(Source, id)

  def get_active_source_by_token(token) do
    Repo.one(from source in Source, where: source.token == ^token and source.active)
  end

  def create_source(attrs) do
    %Source{}
    |> Source.changeset(attrs)
    |> Repo.insert()
  end

  def update_source(%Source{} = source, attrs) do
    source
    |> Source.changeset(attrs)
    |> Repo.update()
  end
end
