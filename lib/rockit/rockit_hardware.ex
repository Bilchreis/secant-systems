defmodule HZB.Systems.RockitHardware do
  @moduledoc """
  ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
  node declares them over its proxies: the gas dosing, the reactor cell and
  the gas analysis.

  One page for the whole setup: the parts' panels, without the plots of the
  single devices (the reactor cell and the analyzers keep theirs), so the
  page stays usable. Each part also has its own view.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.{ReactorCell, RockitGasAnalysis, RockitGasDosing, View}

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
    <div class="flex flex-col gap-6">
      <ReactorCell.panel sys={@sys} at="reactor_cell" />
      <RockitGasDosing.panel sys={@sys} at="gas_dosing" plot={false} />
      <RockitGasAnalysis.panel sys={@sys} at="gas_analysis" />
    </div>
    """
  end
end
