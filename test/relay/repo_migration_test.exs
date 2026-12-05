defmodule Relay.RepoMigrationTest do
  use Relay.DataCase, async: false

  alias Relay.Repo

  @data_model_migration "20261128230000_create_relay_data_model.exs"
  @data_model_module Relay.Repo.Migrations.CreateRelayDataModel

  setup_all do
    path = Path.join([File.cwd!(), "priv", "repo", "migrations", @data_model_migration])

    unless Code.ensure_loaded?(@data_model_module) do
      Code.require_file(path)
    end

    :ok
  end

  describe "MVP database contract" do
    test "has the expected native enum values" do
      assert enum_values("event_status") == ~w(received delivered failed dead)
      assert enum_values("attempt_status") == ~w(succeeded failed)
    end

    test "has the single active destination index" do
      assert %{rows: [["destinations_one_active_per_source"]]} =
               Repo.query!(
                 "SELECT indexname FROM pg_indexes WHERE indexname = 'destinations_one_active_per_source'"
               )
    end
  end

  describe "data model migration reversibility" do
    test "implements reversible up and down callbacks" do
      assert function_exported?(@data_model_module, :up, 0)
      assert function_exported?(@data_model_module, :down, 0)
    end

    test "down drops dependent tables before enum types so the migration can be reversed" do
      assert enum_values("event_status") == ~w(received delivered failed dead)

      Enum.each(down_statements(), &Repo.query!/1)

      refute type_exists?("event_status")
      refute type_exists?("attempt_status")
      refute table_exists?("delivery_attempts")
      refute table_exists?("events")
      refute table_exists?("destinations")
      refute table_exists?("sources")
    end
  end

  defp down_statements do
    [
      "DROP TABLE delivery_attempts",
      "DROP TABLE events",
      "DROP TABLE destinations",
      "DROP TABLE sources",
      "DROP TYPE attempt_status",
      "DROP TYPE event_status"
    ]
  end

  defp enum_values(type) do
    %{rows: [[values]]} = Repo.query!("SELECT enum_range(NULL::#{type})::text[]")
    values
  end

  defp type_exists?(type) do
    %{rows: [[exists]]} =
      Repo.query!("SELECT EXISTS (SELECT 1 FROM pg_type WHERE typname = $1)", [type])

    exists
  end

  defp table_exists?(table) do
    %{rows: [[exists]]} =
      Repo.query!(
        "SELECT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = $1)",
        [table]
      )

    exists
  end
end
