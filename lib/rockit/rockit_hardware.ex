defmodule HZB.Systems.RockitHardware do
  @moduledoc """
  ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
  node declares them over its proxies: the gas dosing, the reactor cell, the
  gas analysis and, where the setup has one, the sample changer
  (`sample_changer`).

  The view has pages. The overview is the setup's piping as one drawing
  (`HZB.Systems.RockitHardware.Synoptic`, after the user interface mockup),
  with the sample changer in it when there is one. The others have the
  panels of the analyzers, the reactor cell, the gas dosing and the sample
  changer. Each part also has its own view.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets, only: [present?: 2]

  alias HZB.Systems.{ReactorCell, RockitGasAnalysis, RockitGasDosing, SampleChanger, View}
  alias HZB.Systems.RockitHardware.Synoptic

  def system, do: "RockitHardware"
  def versions, do: [0]
  def roles(0), do: %{}

  def view(0) do
    View.view(
      View.merge([
        RockitGasDosing.declarations("gas_dosing"),
        ReactorCell.declarations("reactor_cell"),
        RockitGasAnalysis.declarations("gas_analysis"),
        # a setup may be without it
        View.optional(SampleChanger.declarations("sample_changer"))
      ]),
      [
        %{key: "overview", title: "Overview", body: &overview/1},
        %{
          key: "gas-analysis",
          title: "Gas analysis",
          roles: ["gas_analysis"],
          body: &gas_analysis/1
        },
        %{key: "reactor", title: "Reactor", roles: ["reactor_cell"], body: &reactor/1},
        %{key: "gas-dosing", title: "Gas dosing", roles: ["gas_dosing"], body: &gas_dosing/1},
        %{
          key: "sample-changer",
          title: "Sample changer",
          roles: ["sample_changer"],
          body: &sample_changer/1
        }
      ]
    )
  end

  def overview(assigns), do: ~H"<View.root><Synoptic.drawing sys={@sys} /></View.root>"

  def gas_analysis(assigns) do
    ~H"""
    <View.root><RockitGasAnalysis.panel sys={@sys} at="gas_analysis" plot={false} /></View.root>
    """
  end

  def reactor(assigns),
    do: ~H|<View.root><ReactorCell.panel sys={@sys} at="reactor_cell" /></View.root>|

  def gas_dosing(assigns) do
    ~H"""
    <View.root><RockitGasDosing.panel sys={@sys} at="gas_dosing" plot={false} /></View.root>
    """
  end

  def sample_changer(assigns) do
    ~H"""
    <View.root>
      <SampleChanger.panel
        :if={present?(@sys, "sample_changer.position")}
        sys={@sys}
        at="sample_changer"
      />
    </View.root>
    """
  end
end
