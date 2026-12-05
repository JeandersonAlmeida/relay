defmodule Relay.Events.Event do
  use Ecto.Schema

  import Ecto.Changeset

  @max_body_size 1_048_576
  @header_allowlist ~w(content-type x-relay-event-id x-relay-timestamp)

  @event_statuses [:received, :delivered, :failed, :dead]

  schema "events" do
    field :external_id, :string
    field :event_type, :string
    field :body, :binary
    field :headers, :map, default: %{}
    field :status, Ecto.Enum, values: @event_statuses
    field :received_at, :utc_datetime
    field :delivered_at, :utc_datetime
    field :last_error, :string

    belongs_to :source, Relay.Sources.Source
    has_many :delivery_attempts, Relay.Events.DeliveryAttempt

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @event_statuses
  def header_allowlist, do: @header_allowlist

  def changeset(event, attrs) do
    event
    |> cast(attrs, [:source_id, :external_id, :event_type, :body, :headers])
    |> validate_required([:source_id, :external_id, :body])
    |> validate_body_size()
    |> validate_headers()
    |> foreign_key_constraint(:source_id)
    |> unique_constraint([:source_id, :external_id])
  end

  defp validate_body_size(changeset) do
    validate_change(changeset, :body, fn :body, body ->
      if byte_size(body) <= @max_body_size do
        []
      else
        [body: "must be at most 1 MiB"]
      end
    end)
  end

  defp validate_headers(changeset) do
    validate_change(changeset, :headers, fn :headers, headers ->
      unknown_headers = Map.keys(headers) -- @header_allowlist

      if unknown_headers == [] do
        []
      else
        [headers: "contains unsupported headers"]
      end
    end)
  end
end
