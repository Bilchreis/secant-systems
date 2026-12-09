defmodule SecantSystems.Samples.Potentiostat do
  @moduledoc """
  Sample modules of a `PotentiostatChannel` as nodebook's queue declares
  them, the item schema it publishes (`test/fixtures/schemas/`) and queue
  values, for the tests of the view and of its queue editor.
  """
  import SecantSystems.ViewCase

  @schema File.read!("test/fixtures/schemas/potentiostat_item_schema.json")
  @external_resource "test/fixtures/schemas/potentiostat_item_schema.json"

  @doc "The schema of an item of the five BioLogic techniques, as `_item_schema` holds it."
  def schema, do: @schema

  @doc """
  The modules by role. `without: [names]` leaves these parameters and commands
  out of the queue module; `only: [roles]` keeps only these roles.
  """
  def modules(opts \\ []) do
    without = Keyword.get(opts, :without, [])

    all = %{
      "queue" =>
        module("queue",
          parameters:
            Map.drop(
              %{
                "status" => status(),
                "_queue" => string(),
                "_history" => string(),
                "_item_schema" => string(),
                "_queue_length" => int(),
                "_current_item" => string(),
                "_current_technique" => string(),
                "_current_sequence" => int()
              },
              without
            ),
          commands:
            Map.drop(
              %{
                "go" => nil,
                "hold" => nil,
                "stop" => nil,
                "_clear" => nil,
                "_submit" =>
                  struct_of(%{"items" => string(), "position" => int()}, optional: ["position"]),
                "_remove" => array_of(string()),
                "_move" => struct_of(%{"ids" => array_of(string()), "position" => int()}),
                "_edit" => struct_of(%{"id" => string(), "parameters" => string()})
              },
              without
            )
        ),
      "t" => channel(double(unit: "s")),
      "potential" => channel(double(unit: "V")),
      "current" => channel(double(unit: "A")),
      "cycle" => channel(int()),
      "sequence" => channel(int()),
      "potential_monitor" => module("pm", parameters: %{"value" => double(unit: "V")}),
      "current_monitor" => module("cm", parameters: %{"value" => double(unit: "A")})
    }

    case Keyword.get(opts, :only) do
      nil -> all
      roles -> Map.take(all, roles)
    end
  end

  defp channel(value), do: module("ch", parameters: %{"value" => value, "status" => status()})

  @doc "A `_queue` value of `items`, each `{id, technique, state}` or `{id, technique, state, parameters}`."
  def queue(items) do
    items
    |> Enum.map(fn
      {id, technique, state} -> item(id, technique, state, %{})
      {id, technique, state, parameters} -> item(id, technique, state, parameters)
    end)
    |> Jason.encode!()
  end

  @doc "A `_history` value of `runs`, each `{sequence, technique, state, parameters}`, oldest first."
  def history(runs) do
    runs
    |> Enum.map(fn {sequence, technique, state, parameters} ->
      %{
        "sequence" => sequence,
        "id" => "run#{sequence}",
        "technique" => technique,
        "parameters" => parameters,
        "state" => state,
        "started" => 1_765_000_000.0 + sequence,
        "ended" => 1_765_000_000.5 + sequence
      }
    end)
    |> Jason.encode!()
  end

  defp item(id, technique, state, parameters),
    do: %{"id" => id, "technique" => technique, "parameters" => parameters, "state" => state}
end
