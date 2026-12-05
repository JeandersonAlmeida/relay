defmodule Relay.Sources.SourceTest do
  use Relay.DataCase, async: true

  alias Relay.Repo
  alias Relay.Sources.Source

  describe "changeset/2" do
    test "returns a valid changeset when all required data are present" do
      changeset = Source.changeset(%Source{}, valid_source_attrs())

      assert changeset.valid?
      assert changeset.errors == []
    end

    test "returns an invalid changeset when required fields are missing" do
      changeset = Source.changeset(%Source{}, %{})

      refute changeset.valid?

      assert errors_on(changeset) == %{
               name: ["can't be blank"],
               signing_secret: ["can't be blank"],
               token: ["can't be blank"]
             }
    end

    test "rejects a duplicate token" do
      source = insert_source()

      {:error, changeset} =
        %Source{}
        |> Source.changeset(%{valid_source_attrs() | token: source.token})
        |> Repo.insert()

      assert errors_on(changeset) == %{token: ["has already been taken"]}
    end
  end

  defp valid_source_attrs do
    %{name: "Billing", token: "billing-source", signing_secret: "secret"}
  end

  defp insert_source do
    {:ok, source} = %Source{} |> Source.changeset(valid_source_attrs()) |> Repo.insert()
    source
  end
end
