defmodule HZB.Systems.RockitGasDosing do
  @moduledoc """
  ROCK-IT's `RockitGasDosing:0`: the gas dosing hardware, a system of
  systems: the mass flow controllers (`mfc_1` … `mfc_10`), two back pressure
  controllers, the valve terminal (`valves`, a `RockitValveManifold`) and the
  reference flow meter (`flow_calibrator`). Every part is required but
  `mfc_10`, the MFC of the FTIR dilution, which a setup may be without: its
  row is left out then.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets, only: [present?: 2]
  import HZB.Systems.View, only: [section: 1, grid: 1, stack: 1]

  alias HZB.Systems.{
    GasFlowCalibrator,
    MassFlowController,
    PressureController,
    RockitValveManifold,
    View
  }

  @mfcs Enum.map(1..10, &"mfc_#{&1}")
  # the MFC of the FTIR dilution
  @optional_mfcs ~w(mfc_10)
  @back_pressure ~w(back_pressure_1 back_pressure_2)

  def system, do: "RockitGasDosing"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.rockit_gas_dosing/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.merge(
      Enum.map(@mfcs, &mfc_declarations(at, &1)) ++
        Enum.map(@back_pressure, &PressureController.declarations(View.role(at, &1))) ++
        [
          RockitValveManifold.declarations(View.role(at, "valves")),
          GasFlowCalibrator.declarations(View.role(at, "flow_calibrator"))
        ]
    )
  end

  defp mfc_declarations(at, mfc) when mfc in @optional_mfcs,
    do: View.optional(MassFlowController.declarations(View.role(at, mfc)))

  defp mfc_declarations(at, mfc), do: MassFlowController.declarations(View.role(at, mfc))

  @doc "Whether the gas dosing at `at` has the MFC `n` (1 to 10)."
  def mfc?(sys, at, n), do: present?(sys, View.role(View.role(at, "mfc_#{n}"), "flow"))

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :plot, :boolean, default: true

  @doc "The gas dosing at `at`: the MFC table, back pressure, valves and flow meter."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          mfcs:
            for mfc <- @mfcs,
                role = View.role(assigns.at, mfc),
                present?(assigns.sys, View.role(role, "flow")) do
              {role, "MFC " <> String.trim_leading(mfc, "mfc_")}
            end,
          back_pressure: Enum.map(@back_pressure, &View.role(assigns.at, &1)),
          valves: View.role(assigns.at, "valves"),
          calibrator: View.role(assigns.at, "flow_calibrator")
        }
      end)

    ~H"""
    <.grid min="48rem">
      <.stack>
        <.section title="Mass flow controllers">
          <div class="overflow-x-auto">
            <table class="table table-sm w-full text-sm">
              <thead>
                <tr>
                  <th></th>
                  <th>Gas</th>
                  <th class="text-right">Flow</th>
                  <th class="text-right">Setpoint</th>
                  <th>Target</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                <MassFlowController.row :for={{at, label} <- @mfcs} sys={@sys} at={at} label={label} />
              </tbody>
            </table>
          </div>
        </.section>
        <GasFlowCalibrator.panel sys={@sys} at={@calibrator} plot={@plot} />
      </.stack>
      <.stack>
        <.grid>
          <PressureController.panel
            :for={{at, n} <- Enum.with_index(@back_pressure, 1)}
            sys={@sys}
            at={at}
            title={"Back pressure #{n}"}
            plot={@plot}
          />
        </.grid>
        <RockitValveManifold.panel sys={@sys} at={@valves} />
      </.stack>
    </.grid>
    """
  end
end
