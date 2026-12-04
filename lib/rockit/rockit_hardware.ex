defmodule HZB.Systems.RockitHardware do
  @moduledoc """
  ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
  node declares them over its proxies: the gas dosing, the reactor cell and
  the gas analysis.

  The view is the setup's piping as one drawing
  (`HZB.Systems.RockitHardware.Synoptic`, after the user interface mockup),
  then the analyzers' panels for their settings. The panels of the gas dosing
  and the reactor cell follow, folded. Each part also has its own view.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  alias HZB.Systems.{ReactorCell, RockitGasAnalysis, RockitGasDosing, View}
  alias HZB.Systems.RockitHardware.Synoptic

  def system, do: "RockitHardware"
  def versions, do: [0]
  def roles(0), do: %{}

  def view(0) do
    View.view(
      View.merge([
        RockitGasDosing.declarations("gas_dosing"),
        ReactorCell.declarations("reactor_cell"),
        RockitGasAnalysis.declarations("gas_analysis")
      ]),
      &body/1
    )
  end

  def body(assigns) do
    ~H"""
    <View.root>
      <div class="flex flex-col gap-6">
        <Synoptic.drawing sys={@sys} />
        <RockitGasAnalysis.panel sys={@sys} at="gas_analysis" plot={false} />
        <details phx-mounted={JS.ignore_attributes(["open"])}>
          <summary class="text-sm font-semibold uppercase tracking-wide">
            Reactor cell and gas dosing in detail
          </summary>
          <div class="flex flex-col gap-6 mt-2">
            <ReactorCell.panel sys={@sys} at="reactor_cell" />
            <RockitGasDosing.panel sys={@sys} at="gas_dosing" plot={false} />
          </div>
        </details>
      </div>
    </View.root>
    """
  end
end
