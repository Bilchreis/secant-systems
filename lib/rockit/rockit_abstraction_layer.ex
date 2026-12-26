defmodule HZB.Systems.RockitAbstractionLayer do
  @moduledoc """
  ROCK-IT's `RockitAbstractionLayer:0`: the abstraction layer over the gas
  dosing, a system of systems: the gas operation modes (`gas_operation`, a
  `RockitGasRouting`), and for each of the MFC groups its gas mixture
  (`mfc_group_<n>`). Groups 1 to 3 are required; group 4, the FTIR
  dilution, is there only in a setup that has its MFC. One `calibration` (a
  `FlowCalibration`) calibrates the MFCs of groups 1 and 2 and the heating;
  the view does without it, for nodes from before it, which had a
  calibration per group. The reactor's
  heating (`heating`, a `TemperatureController`), the temperature at the
  sample (`sample_temperature`, a `TemperatureSensor`), the pressure in the
  reactor (`reactor_pressure`, a `PressureSensor`), the sample changer
  (`sample_changer`) and the gas analysis (`gas_analysis`, a
  `RockitGasAnalysis`, each of its analyzers by itself) are optional: a
  setup may be without them.

  The view has pages. The overview is the gas operation as one drawing
  (`HZB.Systems.RockitAbstractionLayer.Overview`): the groups' mixtures,
  the way the modes lead their gas, the reactor's readings, the sample
  changer and the plots of the gas analyzers, one at a time
  (`HZB.Systems.RockitGasAnalysis.Plots`). The others have the panels: the
  modes set together, the mixtures of the groups the setup has and the
  calibration, the reactor's parts and the sample changer, those the setup
  has.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets, only: [present?: 2]
  import HZB.Systems.View, only: [grid: 1]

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
          Enum.map(@groups, &group_declarations/1) ++
          Enum.map(
            [
              FlowCalibration.declarations("calibration"),
              TemperatureController.declarations("heating"),
              TemperatureSensor.declarations("sample_temperature"),
              PressureSensor.declarations("reactor_pressure"),
              SampleChanger.declarations("sample_changer"),
              RockitGasAnalysis.declarations("gas_analysis")
            ],
            &View.optional/1
          )
      ),
      [
        # the gas analysis is on no other page
        %{key: "overview", title: "Overview", roles: ["gas_analysis"], body: &overview/1},
        %{key: "gas-routing", title: "Gas routing", roles: ["gas_operation"], body: &routing/1},
        %{
          key: "mfc-groups",
          title: "MFC groups",
          roles: Enum.map(@groups, &"mfc_group_#{&1}") ++ ["calibration"],
          body: &groups/1
        },
        %{
          key: "reactor",
          title: "Reactor",
          roles: ~w(heating sample_temperature reactor_pressure),
          body: &reactor/1
        },
        %{
          key: "sample-changer",
          title: "Sample changer",
          roles: ["sample_changer"],
          body: &sample_changer/1
        }
      ]
    )
  end

  defp group_declarations(n) when n in @optional_groups,
    do: View.optional(GasMixture.declarations("mfc_group_#{n}"))

  defp group_declarations(n), do: GasMixture.declarations("mfc_group_#{n}")

  def overview(assigns), do: ~H"<View.root><Overview.drawing sys={@sys} /></View.root>"

  def routing(assigns),
    do: ~H|<View.root><RockitGasRouting.panel sys={@sys} at="gas_operation" /></View.root>|

  def groups(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          groups: Enum.filter(@groups, &present?(assigns.sys, "mfc_group_#{&1}.composition")),
          calibration?: present?(assigns.sys, "calibration.calibration")
        }
      end)

    ~H"""
    <View.root>
      <.grid class="lg:grid-cols-3">
        <GasMixture.panel
          :for={n <- @groups}
          sys={@sys}
          at={"mfc_group_#{n}"}
          title={"MFC group #{n}"}
        />
        <FlowCalibration.panel :if={@calibration?} sys={@sys} at="calibration" />
      </.grid>
    </View.root>
    """
  end

  def reactor(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          heating?: present?(assigns.sys, "heating.temperature"),
          sample_temperature?: present?(assigns.sys, "sample_temperature.temperature"),
          reactor_pressure?: present?(assigns.sys, "reactor_pressure.pressure")
        }
      end)

    ~H"""
    <View.root>
      <.grid>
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
    </View.root>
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
