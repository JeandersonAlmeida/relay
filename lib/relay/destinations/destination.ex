defmodule Relay.Destinations.Destination do
  use Ecto.Schema

  import Ecto.Changeset

  schema "destinations" do
    field :name, :string
    field :url, :string
    field :secret, :string, redact: true
    field :active, :boolean, default: true

    belongs_to :source, Relay.Sources.Source
    has_many :delivery_attempts, Relay.Events.DeliveryAttempt

    timestamps(type: :utc_datetime)
  end

  def changeset(destination, attrs) do
    destination
    |> cast(attrs, [:source_id, :name, :url, :secret, :active])
    |> validate_required([:source_id, :name, :url])
    |> validate_url()
    |> foreign_key_constraint(:source_id)
    |> unique_constraint(:source_id,
      name: :destinations_one_active_per_source,
      message: "source already has an active destination"
    )
  end

  defp validate_url(changeset) do
    validate_change(changeset, :url, fn :url, url ->
      case URI.parse(url) do
        %URI{scheme: scheme, host: host} when scheme in ["http", "https"] and is_binary(host) ->
          []

        _ ->
          [url: "must be a valid http or https URL"]
      end
    end)
  end
end
