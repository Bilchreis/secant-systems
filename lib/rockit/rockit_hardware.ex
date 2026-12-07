defmodule HZB.Systems.RockitHardware do
  @moduledoc """
  ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
  node declares them over its proxies: the gas dosing, the reactor cell, the
  gas analysis and, where the setup has one, the sample changer
  (`sample_changer`).

  The view is the setup's piping as one drawing
  (`HZB.Systems.RockitHardware.Synoptic`, after the user interface mockup),
  with the sample changer in it when there is one, then the analyzers'
  panels for their settings. The panels of the reactor cell, the sample
  changer and the gas dosing follow, folded. Each part also has its own
  view.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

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
            Reactor cell, {if(present?(@sys, "sample_changer.position"), do: "sample changer, ")}gas dosing in detail
          </summary>
          <div class="flex flex-col gap-6 mt-2">
            <ReactorCell.panel sys={@sys} at="reactor_cell" />
            <SampleChanger.panel
              :if={present?(@sys, "sample_changer.position")}
              sys={@sys}
              at="sample_changer"
            />
            <RockitGasDosing.panel sys={@sys} at="gas_dosing" plot={false} />
          </div>
        </details>
      </div>
    </View.root>
    """
  end
end
