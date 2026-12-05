defmodule Relay.Events.StatusEnumContractTest do
  use Relay.DataCase, async: false

  alias Relay.Events.DeliveryAttempt
  alias Relay.Events.Event
  alias Relay.Repo

  describe "database status enums" do
    test "match the values declared by the schemas" do
      assert database_enum_values("event_status") == Event.statuses()
      assert database_enum_values("attempt_status") == DeliveryAttempt.statuses()
    end
  end

  defp database_enum_values(type) do
    %{rows: [[values]]} =
      Repo.query!("SELECT enum_range(NULL::#{type})::text[]")

    Enum.map(values, &String.to_existing_atom/1)
  end
end
