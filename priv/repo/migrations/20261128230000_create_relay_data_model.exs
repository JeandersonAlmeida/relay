defmodule Relay.Repo.Migrations.CreateRelayDataModel do
  use Ecto.Migration

  def up do
    execute("CREATE TYPE event_status AS ENUM ('received', 'delivered', 'failed', 'dead')")
    execute("CREATE TYPE attempt_status AS ENUM ('succeeded', 'failed')")

    create table(:sources) do
      add :name, :string, null: false
      add :token, :string, null: false
      add :signing_secret, :string, null: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:sources, [:token])

    create table(:destinations) do
      add :source_id, references(:sources, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :url, :string, null: false
      add :secret, :string
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:destinations, [:source_id])

    create unique_index(:destinations, [:source_id],
             where: "active",
             name: :destinations_one_active_per_source
           )

    create table(:events) do
      add :source_id, references(:sources, on_delete: :restrict), null: false
      add :external_id, :string, null: false
      add :event_type, :string
      add :body, :bytea, null: false
      add :headers, :map, null: false, default: %{}
      add :status, :event_status, null: false, default: "received"
      add :received_at, :utc_datetime, null: false
      add :delivered_at, :utc_datetime
      add :last_error, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:events, [:source_id, :external_id])
    create index(:events, [:status, :received_at])

    create constraint(:events, :events_body_max_size, check: "octet_length(body) <= 1048576")

    create table(:delivery_attempts) do
      add :event_id, references(:events, on_delete: :restrict), null: false
      add :destination_id, references(:destinations, on_delete: :restrict), null: false
      add :attempt_number, :integer, null: false
      add :status, :attempt_status, null: false
      add :response_status, :integer
      add :response_body, :text
      add :error, :text
      add :started_at, :utc_datetime, null: false
      add :finished_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:delivery_attempts, [:event_id, :attempt_number])
    create index(:delivery_attempts, [:event_id])

    create constraint(:delivery_attempts, :delivery_attempts_response_body_max_size,
             check: "response_body IS NULL OR octet_length(response_body) <= 1024"
           )
  end

  def down do
    drop table(:delivery_attempts)
    drop table(:events)
    drop table(:destinations)
    drop table(:sources)

    execute("DROP TYPE attempt_status")
    execute("DROP TYPE event_status")
  end
end
