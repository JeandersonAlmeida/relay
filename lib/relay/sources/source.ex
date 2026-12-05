defmodule Relay.Sources.Source do
  use Ecto.Schema

  import Ecto.Changeset

  schema "sources" do
    field :name, :string
    field :token, :string
    field :signing_secret, :string, redact: true
    field :active, :boolean, default: true

    has_many :destinations, Relay.Destinations.Destination
    has_many :events, Relay.Events.Event

    timestamps(type: :utc_datetime)
  end

  def changeset(source, attrs) do
    source
    |> cast(attrs, [:name, :token, :signing_secret, :active])
    |> validate_required([:name, :token, :signing_secret])
    |> unique_constraint(:token)
  end
end
