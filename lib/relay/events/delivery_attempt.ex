defmodule Relay.Events.DeliveryAttempt do
  use Ecto.Schema

  import Ecto.Changeset

  @attempt_statuses [:succeeded, :failed]

  schema "delivery_attempts" do
    field :attempt_number, :integer
    field :status, Ecto.Enum, values: @attempt_statuses
    field :response_status, :integer
    field :response_body, :string
    field :error, :string
    field :started_at, :utc_datetime
    field :finished_at, :utc_datetime

    belongs_to :event, Relay.Events.Event
    belongs_to :destination, Relay.Destinations.Destination

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @attempt_statuses

  def changeset(attempt, attrs) do
    attempt
    |> cast(attrs, [
      :event_id,
      :destination_id,
      :attempt_number,
      :response_status,
      :response_body,
      :error,
      :started_at,
      :finished_at
    ])
    |> validate_required([:event_id, :destination_id, :attempt_number, :started_at])
    |> validate_number(:attempt_number, greater_than: 0, less_than_or_equal_to: 8)
    |> validate_length(:response_body, max: 1_024)
    |> foreign_key_constraint(:event_id)
    |> foreign_key_constraint(:destination_id)
    |> unique_constraint([:event_id, :attempt_number])
  end
end
