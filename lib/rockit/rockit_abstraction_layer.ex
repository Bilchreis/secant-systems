defmodule HZB.Systems.RockitAbstractionLayer do
  @moduledoc """
  ROCK-IT's `RockitAbstractionLayer:0`: the abstraction layer over the gas
  dosing, a system of systems: the gas operation modes (`gas_operation`, a
  `RockitGasRouting`), and for each of the three MFC groups its gas mixture
  (`mfc_group_<n>`) and its automated flow calibration
  (`mfc_group_<n>_calibration`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import HZB.Systems.View, only: [grid: 1]

  alias HZB.Systems.{FlowCalibration, GasMixture, RockitGasRouting, View}

  @groups 1..3

  def system, do: "RockitAbstractionLayer"
  def versions, do: [0]
  def roles(0), do: %{}

  def view(0) do
    View.view(
      View.merge(
        [RockitGasRouting.declarations("gas_operation")] ++
          Enum.flat_map(@groups, fn n ->
            [
              GasMixture.declarations("mfc_group_#{n}"),
              FlowCalibration.declarations("mfc_group_#{n}_calibration")
            ]
          end)
      ),
      &body/1
    )
  end

  def body(assigns) do
    assigns = View.derive(assigns, fn _assigns -> %{groups: Enum.to_list(@groups)} end)

    ~H"""
    <View.root>
      <div class="flex flex-col gap-6">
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
            :for={n <- @groups}
            sys={@sys}
            at={"mfc_group_#{n}_calibration"}
            title={"Calibration, group #{n}"}
          />
        </.grid>
      </div>
    </View.root>
    """
  end
end
