defmodule Relay.Destinations.DestinationTest do
  use Relay.DataCase, async: true

  alias Relay.Destinations.Destination
  alias Relay.Repo

  describe "changeset/2" do
    test "returns a valid changeset for an http URL" do
      source = insert_source()

      changeset = Destination.changeset(%Destination{}, valid_destination_attrs(source.id))

      assert changeset.valid?
      assert changeset.errors == []
    end

    test "returns an invalid changeset when required fields are missing" do
      changeset = Destination.changeset(%Destination{}, %{})

      refute changeset.valid?

      assert errors_on(changeset) == %{
               name: ["can't be blank"],
               source_id: ["can't be blank"],
               url: ["can't be blank"]
             }
    end

    test "accepts https URLs" do
      source = insert_source()

      changeset =
        Destination.changeset(
          %Destination{},
          valid_destination_attrs(source.id, "https://example.com")
        )

      assert changeset.valid?
    end

    test "rejects URLs without an http or https scheme" do
      source = insert_source()

      changeset =
        Destination.changeset(
          %Destination{},
          valid_destination_attrs(source.id, "ftp://example.com")
        )

      refute changeset.valid?
      assert errors_on(changeset) == %{url: ["must be a valid http or https URL"]}
    end

    test "rejects a second active destination for the same source" do
      source = insert_source()
      insert_destination(source.id)

      {:error, changeset} =
        %Destination{}
        |> Destination.changeset(valid_destination_attrs(source.id, "https://second.example.com"))
        |> Repo.insert()

      assert errors_on(changeset) == %{
               source_id: ["source already has an active destination"]
             }
    end

    test "allows an inactive destination alongside an active destination" do
      source = insert_source()
      insert_destination(source.id)

      {:ok, destination} =
        %Destination{}
        |> Destination.changeset(Map.put(valid_destination_attrs(source.id), :active, false))
        |> Repo.insert()

      refute destination.active
    end
  end

  defp valid_destination_attrs(source_id, url \\ "https://example.com") do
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

  defp insert_destination(source_id) do
    {:ok, destination} =
      %Destination{}
      |> Destination.changeset(valid_destination_attrs(source_id))
      |> Repo.insert()

    destination
  end
end
