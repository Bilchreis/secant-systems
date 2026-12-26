defmodule HZB.Systems.PotentiostatChannel.ItemSchemaTest do
  @moduledoc """
  The reading of the queue's item schema, against the schemas nodebook's
  queue publishes (`test/fixtures/schemas/`).
  """
  use ExUnit.Case, async: true

  alias HZB.Systems.PotentiostatChannel.ItemSchema

  @schema File.read!("test/fixtures/schemas/potentiostat_item_schema.json")
  @single File.read!("test/fixtures/schemas/potentiostat_item_schema_single.json")
  # gamry-py's queue: its potentials are objects (`value`, `versus`)
  @gamry File.read!("test/fixtures/schemas/gamry_item_schema.json")

  defp technique(name, schema \\ @schema) do
    {:ok, techniques} = ItemSchema.parse(schema)
    Enum.find(techniques, &(&1.name == name))
  end

  defp field(technique, name), do: Enum.find(technique.fields, &(&1.name == name))

  defp schema_of(properties) do
    Jason.encode!(%{
      "properties" => %{
        "technique" => %{"const" => "X"},
        "parameters" => %{"properties" => properties}
      }
    })
  end

  describe "parse/1" do
    test "lists the techniques in the schema's order" do
      {:ok, techniques} = ItemSchema.parse(@schema)
      assert Enum.map(techniques, & &1.name) == ~w(OCV CV CA CP EIS)
    end

    test "reads a schema of one technique" do
      {:ok, [technique]} = ItemSchema.parse(@single)
      assert technique.name == "CV"
      assert field(technique, "cycles").kind == :integer
    end

    test "keeps the fields in the schema's order" do
      names = Enum.map(technique("CA").fields, & &1.name)
      assert Enum.take(names, 4) == ~w(cycles potential_reference current_range current_autorange)
      assert length(names) == 14
    end

    test "reads the kind, default and range of a field" do
      ca = technique("CA")

      assert %{kind: :integer, default: 1, minimum: 1, maximum: 100_000, title: "Cycles"} =
               field(ca, "cycles")

      assert %{kind: :enum, options: ["reference_electrode", "open_circuit"]} =
               field(ca, "potential_reference")

      assert %{kind: :number, minimum: 0, maximum: nil} = field(ca, "current_range")
      assert %{kind: :boolean, default: true} = field(ca, "current_autorange")
      assert field(ca, "cycles").description =~ "Number of times"
    end

    test "gives a plain string a text field and anything else a JSON field" do
      schema =
        schema_of(%{
          "label" => %{"type" => "string", "default" => ""},
          "steps" => %{"type" => "array", "items" => %{"type" => "number"}},
          "either" => %{"anyOf" => [%{"type" => "number"}, %{"type" => "null"}]},
          "level" => %{"enum" => [1, 2]}
        })

      x = technique("X", schema)
      assert field(x, "label").kind == :string
      assert field(x, "steps").kind == :json
      assert field(x, "either").kind == :json
      assert field(x, "level").kind == :json
      # a field without a title is titled by its name
      assert field(x, "steps").title == "Steps"
    end

    test "skips a variant of another shape" do
      schema =
        Jason.encode!(%{
          "oneOf" => [%{"$ref" => "#/$defs/A"}, %{"$ref" => "#/$defs/Gone"}, %{"type" => "null"}],
          "$defs" => %{
            "A" => %{
              "properties" => %{
                "technique" => %{"const" => "A"},
                "parameters" => %{"$ref" => "#/$defs/P"}
              }
            },
            "P" => %{"properties" => %{"n" => %{"type" => "integer"}}}
          }
        })

      assert {:ok, [%{name: "A", fields: [%{name: "n"}]}]} = ItemSchema.parse(schema)
    end

    test "takes the unit a description ends with out of it" do
      ca = technique("CA")
      assert %{unit: "V", description: "Potential of step 1"} = field(ca, "step1_potential")
      assert %{unit: "V/s", description: "Sweep rate"} = field(technique("CV"), "scan_rate")
      assert %{unit: nil, description: "Number of times" <> _} = field(ca, "cycles")

      {:ok, [technique]} =
        ItemSchema.parse(
          schema_of(%{
            "a" => %{"type" => "number", "description" => "[mA]"},
            "b" => %{"type" => "number", "description" => "One of [1, 2] or more"},
            "c" => %{"type" => "number"}
          })
        )

      assert %{unit: nil, description: "[mA]"} = field(technique, "a")
      assert %{unit: nil, description: "One of [1, 2] or more"} = field(technique, "b")
      assert %{unit: nil, description: nil} = field(technique, "c")
    end

    test "a field knows the switch that enables it, which comes before it" do
      ca = technique("CA")
      assert field(ca, "current_limit").enabled_by == "current_limit_enable"
      assert field(ca, "current_limit_enable").enabled_by == nil
      assert field(ca, "current_range").enabled_by == nil

      assert ca.fields |> Enum.map(& &1.name) |> Enum.take(-2) ==
               ~w(current_limit_enable current_limit)

      cp = technique("CP")

      assert cp.fields |> Enum.map(& &1.name) |> Enum.take(-3) ==
               ~w(potential_limit_enable potential_limit_low potential_limit_high)

      assert field(cp, "potential_limit_high").enabled_by == "potential_limit_enable"
      assert field(technique("OCV"), "stability_threshold").enabled_by == "stability_enable"
    end

    test "enabled?/2 follows the switch's entry" do
      limit = field(technique("CA"), "current_limit")
      assert ItemSchema.enabled?(limit, %{"current_limit_enable" => "true"})
      refute ItemSchema.enabled?(limit, %{"current_limit_enable" => "false"})
      assert ItemSchema.enabled?(limit, %{})
      assert ItemSchema.enabled?(field(technique("CA"), "cycles"), %{})
    end

    test "refuses what is not a schema of items" do
      assert ItemSchema.parse("{") == :error
      assert ItemSchema.parse("{}") == :error
      assert ItemSchema.parse("[]") == :error
      assert ItemSchema.parse(~s({"oneOf": []})) == :error
      assert ItemSchema.parse(nil) == :error
    end
  end

  describe "cast/2" do
    test "takes numbers, also in exponent notation, and keeps whole ones whole" do
      range = field(technique("CA"), "current_range")
      assert ItemSchema.cast(range, "0.5") == {:ok, 0.5}
      assert ItemSchema.cast(range, " 1e-6 ") == {:ok, 1.0e-6}
      assert ItemSchema.cast(range, "2") == {:ok, 2}
      assert ItemSchema.cast(range, "abc") == {:error, "a number is needed"}
      assert ItemSchema.cast(range, "1,5") == {:error, "a number is needed"}
      assert ItemSchema.cast(range, "-1") == {:error, "at least 0"}
    end

    test "checks integers and their range" do
      cycles = field(technique("CA"), "cycles")
      assert ItemSchema.cast(cycles, "3") == {:ok, 3}
      assert ItemSchema.cast(cycles, "3.5") == {:error, "a whole number is needed"}
      assert ItemSchema.cast(cycles, "0") == {:error, "at least 1"}
      assert ItemSchema.cast(cycles, "100001") == {:error, "at most 100000"}
    end

    test "takes booleans, choices and JSON" do
      ca = technique("CA")
      assert ItemSchema.cast(field(ca, "current_autorange"), "false") == {:ok, false}

      assert ItemSchema.cast(field(ca, "potential_reference"), "open_circuit") ==
               {:ok, "open_circuit"}

      assert {:error, "one of " <> _} = ItemSchema.cast(field(ca, "potential_reference"), "other")

      steps = field(technique("X", schema_of(%{"steps" => %{"type" => "array"}})), "steps")
      assert ItemSchema.cast(steps, "[1, 2]") == {:ok, [1, 2]}
      assert ItemSchema.cast(steps, "[1,") == {:error, "valid JSON is needed"}
    end

    test "an empty field is no value" do
      assert ItemSchema.cast(field(technique("CA"), "cycles"), "  ") == :empty
    end
  end

  describe "item/2" do
    test "builds the item from the defaults" do
      ocv = technique("OCV")
      assert {:ok, item} = ItemSchema.item(ocv, ItemSchema.defaults(ocv))
      assert item["technique"] == "OCV"
      assert item["parameters"]["duration"] == 60
      assert map_size(item["parameters"]) == length(ocv.fields)
    end

    test "takes the entries, leaving out an empty field" do
      ocv = technique("OCV")
      entries = Map.merge(ItemSchema.defaults(ocv), %{"duration" => "120", "sample_period" => ""})
      assert {:ok, %{"parameters" => parameters}} = ItemSchema.item(ocv, entries)
      assert parameters["duration"] == 120
      refute is_map_key(parameters, "sample_period")
    end

    test "reports the errors of the entries" do
      ca = technique("CA")
      entries = Map.merge(ItemSchema.defaults(ca), %{"cycles" => "0", "current_range" => "x"})

      assert ItemSchema.item(ca, entries) ==
               {:error, %{"cycles" => "at least 1", "current_range" => "a number is needed"}}

      assert ItemSchema.errors(ca, ItemSchema.defaults(ca)) == %{}
    end
  end

  describe "changes/3" do
    setup do
      ca = technique("CA")
      {:ok, %{"parameters" => parameters}} = ItemSchema.item(ca, ItemSchema.defaults(ca))
      %{ca: ca, parameters: parameters}
    end

    test "nothing when nothing changed", %{ca: ca, parameters: parameters} do
      assert ItemSchema.changes(ca, ItemSchema.entries(ca, parameters), parameters) == {:ok, %{}}
    end

    test "only the changed parameters", %{ca: ca, parameters: parameters} do
      entries = Map.put(ItemSchema.entries(ca, parameters), "cycles", "3")
      assert ItemSchema.changes(ca, entries, parameters) == {:ok, %{"cycles" => 3}}
    end

    test "1 and 1.0 are the same setting", %{ca: ca, parameters: parameters} do
      entries = Map.put(ItemSchema.entries(ca, parameters), "current_range", "1")
      assert ItemSchema.changes(ca, entries, parameters) == {:ok, %{}}
    end

    test "a parameter the item lacks counts as at its default", %{ca: ca} do
      entries = ItemSchema.entries(ca, %{"cycles" => 2})
      assert entries["cycles"] == "2"
      assert entries["step1_duration"] == "10"
      assert ItemSchema.changes(ca, entries, %{"cycles" => 2}) == {:ok, %{}}

      entries = Map.put(entries, "step1_duration", "20")
      assert ItemSchema.changes(ca, entries, %{"cycles" => 2}) == {:ok, %{"step1_duration" => 20}}
    end

    test "the errors of the entries", %{ca: ca, parameters: parameters} do
      entries = Map.put(ItemSchema.entries(ca, parameters), "cycles", "many")

      assert ItemSchema.changes(ca, entries, parameters) ==
               {:error, %{"cycles" => "a whole number is needed"}}
    end
  end

  describe "a field that is an object" do
    defp cv, do: technique("cyclic_voltammetry", @gamry)

    defp with_default(default) do
      technique(
        "X",
        Jason.encode!(%{
          "$defs" => %{
            "Potential" => %{
              "type" => "object",
              "properties" => %{
                "value" => %{
                  "type" => "number",
                  "default" => 0.0,
                  "description" => "Potential [V]"
                },
                "versus" => %{"enum" => ["eref", "eoc"], "default" => "eref"}
              }
            }
          },
          "properties" => %{
            "technique" => %{"const" => "X"},
            "parameters" => %{
              "properties" => %{
                "e" => %{"$ref" => "#/$defs/Potential", "default" => default}
              }
            }
          }
        })
      )
    end

    test "has a member per value, named under the field" do
      e = field(cv(), "initial_e")
      assert e.kind == :object
      assert e.title == "Initial E"
      assert e.description == "Initial potential"

      assert [
               %{name: "initial_e.value", member: "value", kind: :number, unit: "V"},
               %{name: "initial_e.versus", member: "versus", kind: :enum, options: ~w(eref eoc)}
             ] = e.members

      assert "initial_e.value" in Enum.map(ItemSchema.inputs(cv()), & &1.name)
      refute "initial_e" in Enum.map(ItemSchema.inputs(cv()), & &1.name)
    end

    test "every technique of gamry's queue has a control for each of its fields" do
      {:ok, techniques} = ItemSchema.parse(@gamry)
      assert length(techniques) == 11

      for technique <- techniques, field <- ItemSchema.inputs(technique) do
        assert field.kind != :json, "#{technique.name}: #{field.name}"
      end
    end

    test "starts empty where the schema gives the object no default, and is then not sent" do
      entries = ItemSchema.defaults(cv())
      assert entries["initial_e.value"] == ""
      assert entries["initial_e.versus"] == ""
      refute Enum.any?(ItemSchema.inputs(cv()), &(&1.member && &1.has_default))

      assert {:ok, %{"parameters" => parameters}} = ItemSchema.item(cv(), entries)
      refute is_map_key(parameters, "initial_e")
    end

    test "is sent as an object of what was filled in" do
      entries =
        Map.merge(ItemSchema.defaults(cv()), %{
          "initial_e.value" => "0",
          "scan_limit_1.value" => "0.5",
          "scan_limit_1.versus" => "eoc"
        })

      assert {:ok, %{"technique" => "cyclic_voltammetry", "parameters" => parameters}} =
               ItemSchema.item(cv(), entries)

      assert parameters["initial_e"] == %{"value" => 0}
      assert parameters["scan_limit_1"] == %{"value" => 0.5, "versus" => "eoc"}
      refute is_map_key(parameters, "final_e")
    end

    test "starts at the object's default where the schema gives one" do
      x = with_default(%{"value" => 0.5, "versus" => "eoc"})
      assert ItemSchema.defaults(x) == %{"e.value" => "0.5", "e.versus" => "eoc"}

      assert ItemSchema.item(x, ItemSchema.defaults(x)) ==
               {:ok,
                %{
                  "technique" => "X",
                  "parameters" => %{"e" => %{"value" => 0.5, "versus" => "eoc"}}
                }}

      assert ItemSchema.changes(x, ItemSchema.defaults(x), %{}) == {:ok, %{}}
    end

    test "checks each member" do
      entries = Map.put(ItemSchema.defaults(cv()), "initial_e.value", "x")
      assert ItemSchema.errors(cv(), entries) == %{"initial_e.value" => "a number is needed"}
      assert {:error, %{"initial_e.value" => _}} = ItemSchema.item(cv(), entries)
    end

    test "shows the members of an item, and changes the object whole" do
      parameters = %{"initial_e" => %{"value" => 0.2, "versus" => "eoc"}, "cycles" => 3}
      entries = ItemSchema.entries(cv(), parameters)
      assert entries["initial_e.value"] == "0.2"
      assert entries["initial_e.versus"] == "eoc"
      assert entries["final_e.value"] == ""

      assert ItemSchema.changes(cv(), entries, parameters) == {:ok, %{}}

      # one member typed: the other stays as the item has it
      assert ItemSchema.changes(cv(), %{entries | "initial_e.value" => "0.3"}, parameters) ==
               {:ok, %{"initial_e" => %{"value" => 0.3, "versus" => "eoc"}}}

      # a member emptied changes nothing
      assert ItemSchema.changes(cv(), %{entries | "initial_e.versus" => ""}, parameters) ==
               {:ok, %{}}

      # an object the item does not list yet
      assert ItemSchema.changes(cv(), %{entries | "final_e.value" => "1"}, parameters) ==
               {:ok, %{"final_e" => %{"value" => 1}}}
    end

    test "a boolean set to false is a change" do
      x =
        technique(
          "X",
          schema_of(%{"on" => %{"type" => "boolean", "default" => true}})
        )

      assert ItemSchema.changes(x, %{"on" => "false"}, %{"on" => true}) ==
               {:ok, %{"on" => false}}
    end
  end
end
