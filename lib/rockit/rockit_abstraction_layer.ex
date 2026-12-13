defmodule HZB.Systems.RockitAbstractionLayer do
  @moduledoc """
  ROCK-IT's `RockitAbstractionLayer:0`: the abstraction layer over the gas
  dosing, a system of systems: the gas operation modes (`gas_operation`, a
  `RockitGasRouting`), and for each of the MFC groups its gas mixture
  (`mfc_group_<n>`) and its automated flow calibration
  (`mfc_group_<n>_calibration`). Groups 1 to 3 are required; group 4, the
  FTIR dilution, is there only in a setup that has its MFC. The reactor's
  heating (`heating`, a `TemperatureController`), the temperature at the
  sample (`sample_temperature`, a `TemperatureSensor`), the pressure in the
  reactor (`reactor_pressure`, a `PressureSensor`), the sample changer
  (`sample_changer`) and the gas analysis (`gas_analysis`, a
  `RockitGasAnalysis`, each of its analyzers by itself) are optional: a
  setup may be without them.

  The view is the gas operation as one drawing
  (`HZB.Systems.RockitAbstractionLayer.Overview`): the groups' mixtures,
  the way the modes lead their gas, the reactor's readings, the sample
  changer and the plots of the gas analyzers, one at a time
  (`HZB.Systems.RockitGasAnalysis.Plots`). The panels follow: the modes set
  together, the mixtures and the calibrations of the groups the setup has,
  then, folded, the reactor's parts and the sample changer, those the
  setup has.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets, only: [present?: 2]
  import HZB.Systems.View, only: [grid: 1]

  alias Phoenix.LiveView.JS

  alias HZB.Systems.{
    FlowCalibration,
    GasMixture,
    PressureSensor,
    RockitGasAnalysis,
    RockitGasRouting,
    SampleChanger,
    TemperatureController,
    TemperatureSensor,
    View
  }

  alias HZB.Systems.RockitAbstractionLayer.Overview

  @groups 1..4
  # the FTIR dilution
  @optional_groups [4]

  def system, do: "RockitAbstractionLayer"
  def versions, do: [0]
  def roles(0), do: %{}

  def view(0) do
    View.view(
      View.merge(
        [RockitGasRouting.declarations("gas_operation")] ++
          Enum.flat_map(@groups, &group_declarations/1) ++
          Enum.map(
            [
              TemperatureController.declarations("heating"),
              TemperatureSensor.declarations("sample_temperature"),
              PressureSensor.declarations("reactor_pressure"),
              SampleChanger.declarations("sample_changer"),
              RockitGasAnalysis.declarations("gas_analysis")
            ],
            &View.optional/1
          )
      ),
      &body/1
    )
  end

  defp group_declarations(n) when n in @optional_groups,
    do: Enum.map(group_declarations(), &View.optional(&1.(n)))

  defp group_declarations(n), do: Enum.map(group_declarations(), & &1.(n))

  defp group_declarations do
    [
      &GasMixture.declarations("mfc_group_#{&1}"),
      &FlowCalibration.declarations("mfc_group_#{&1}_calibration")
    ]
  end

  def body(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          groups: Enum.filter(@groups, &present?(assigns.sys, "mfc_group_#{&1}.composition")),
          calibrations:
            Enum.filter(
              @groups,
              &present?(assigns.sys, "mfc_group_#{&1}_calibration.calibration")
            ),
          heating?: present?(assigns.sys, "heating.temperature"),
          sample_temperature?: present?(assigns.sys, "sample_temperature.temperature"),
          reactor_pressure?: present?(assigns.sys, "reactor_pressure.pressure"),
          sample_changer?: present?(assigns.sys, "sample_changer.position")
        }
      end)

    ~H"""
    <View.root>
      <div class="flex flex-col gap-6">
        <Overview.drawing sys={@sys} />
        <RockitGasRouting.panel sys={@sys} at="gas_operation" />
        <.grid class="lg:grid-cols-3">
          <GasMixture.panel
            :for={n <- @groups}
            sys={@sys}
            at={"mfc_group_#{n}"}
            title={"MFC group #{n}"}
          />
        </.grid>
        <.grid class="lg:grid-cols-3">
          <FlowCalibration.panel
            :for={n <- @calibrations}
            sys={@sys}
            at={"mfc_group_#{n}_calibration"}
            title={"Calibration, group #{n}"}
          />
        </.grid>
        <details
          :if={@heating? or @sample_temperature? or @reactor_pressure? or @sample_changer?}
          phx-mounted={JS.ignore_attributes(["open"])}
        >
          <summary class="text-sm font-semibold uppercase tracking-wide">
            {details_title(@heating? or @sample_temperature? or @reactor_pressure?, @sample_changer?)}
          </summary>
          <div class="flex flex-col gap-6 mt-2">
            <.grid :if={@heating? or @sample_temperature? or @reactor_pressure?}>
              <TemperatureController.panel :if={@heating?} sys={@sys} at="heating" title="Heating" />
              <TemperatureSensor.panel
                :if={@sample_temperature?}
                sys={@sys}
                at="sample_temperature"
                title="Sample temperature"
              />
              <PressureSensor.panel
                :if={@reactor_pressure?}
                sys={@sys}
                at="reactor_pressure"
                title="Reactor pressure"
              />
            </.grid>
            <SampleChanger.panel :if={@sample_changer?} sys={@sys} at="sample_changer" />
          </div>
        </details>
      </div>
    </View.root>
    """
  end

  defp details_title(true, true), do: "Reactor, sample changer in detail"
  defp details_title(true, false), do: "Reactor in detail"
  defp details_title(false, true), do: "Sample changer in detail"
end
