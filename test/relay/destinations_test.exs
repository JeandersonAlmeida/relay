defmodule Relay.DestinationsTest do
  use Relay.DataCase, async: true

  alias Relay.Destinations
  alias Relay.Destinations.Destination
  alias Relay.Repo

  describe "replace_active_destination/2" do
    test "deactivates the previous destination before activating the replacement" do
      source = insert_source()

      {:ok, previous} =
        Destinations.create_destination(valid_attrs(source.id, "https://old.example.com"))

      assert {:ok, replacement} =
               Destinations.replace_active_destination(
                 source.id,
                 valid_attrs(source.id, "https://new.example.com")
               )

      assert replacement.active
      refute Repo.get!(Destination, previous.id).active
      assert Repo.aggregate(Destination, :count) == 2
    end

    test "rolls back deactivation when the replacement is invalid" do
      source = insert_source()

      {:ok, previous} =
        Destinations.create_destination(valid_attrs(source.id, "https://old.example.com"))

      assert {:error, changeset} =
               Destinations.replace_active_destination(
                 source.id,
                 valid_attrs(source.id, "ftp://invalid.example.com")
               )

      assert errors_on(changeset) == %{url: ["must be a valid http or https URL"]}
      assert Repo.get!(Destination, previous.id).active
      assert Repo.aggregate(Destination, :count) == 1
    end
  end

  defp valid_attrs(source_id, url) do
    %{source_id: source_id, name: "Billing API", url: url}
  end

  defp insert_source do
    {:ok, source} =
      %Relay.Sources.Source{}
      |> Relay.Sources.Source.changeset(%{
        name: "Billing",
        token: "source-#{System.unique_integer([:positive])}",
        signing_secret: "secret"
      })
      |> Repo.insert()

    source
  end
end
