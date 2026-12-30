defmodule HZB.Systems.RockitValveManifold do
  @moduledoc """
  ROCK-IT's `RockitValveManifold:0`: nodebook's `ValveManifold` with the
  valves of the ROCK-IT piping fixed: `V0_1` … `V10_2` and the switches
  `Switch1` … `Switch6`, each `closed` or `open`.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.{ValveManifold, View}
  alias HZB.Systems.RockitHardware.Piping

  @valves ~w(V0_1 V0_2 V0_3 V0_4 V1_1 V2_1 V3_1 V3_2 V4_1 V4_2 V5_1 V6_1 V7_1 V7_2
             V8_1 V8_2 V9_1 V9_2 V9_3 V10_1 V10_2)
  @switches ~w(Switch1 Switch2 Switch3 Switch4 Switch5 Switch6)

  def system, do: "RockitValveManifold"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.rockit_valve_manifold/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "The valves and switches, in the order shown."
  def names, do: @valves ++ @switches

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at), do: ValveManifold.declarations(at)

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The valve terminal at `at`: valves, then switches."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn _assigns ->
        %{
          groups: [
            {"Valves", @valves},
            {"Switches: their routes", @switches, &switch_route/2}
          ]
        }
      end)

    ~H"""
    <ValveManifold.panel sys={@sys} at={@at} title="Valve terminal" groups={@groups} />
    """
  end

  defp switch_route(name, reading) do
    case Piping.position(reading) do
      nil -> "position unknown"
      position -> "#{position}: #{Piping.route(name, position)}"
    end
  end
end
