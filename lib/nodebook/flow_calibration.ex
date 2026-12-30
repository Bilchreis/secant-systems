defmodule HZB.Systems.FlowCalibration do
  @moduledoc """
  nodebook's `FlowCalibration:0`: an automated calibration of flow
  controllers, and of others such as a heating, against a reference that
  measures the same quantity (`calibration`). `go` calibrates the `_device`
  at its `_targets`; the device decides which reference is used. `value`
  holds the result: the reference's measurement at each target and the
  coefficients fitted to them.

  The device gets its previous coefficients back after a run: `_apply`
  writes the new ones to it, so its button stands with the result. During a
  run and after a failed one there is no result: `value` then holds the
  device and coefficients that change nothing, which the panel leaves out.

  The status has a line of its own, uncut: it tells how far a run is, and
  what went wrong.

  Beside the panel, the system's own view has a plot of the deviations and
  the fit (`HZB.Systems.FlowCalibration.Deviation`).

  `_gas_path`, the way of the gas to the flow calibrator, is a setting of
  ROCK-IT's calibrator only (`HZB.Systems.RockitFlowCalibration`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [drawing_box: 1, section: 1, field: 1, grid: 1, readout: 1, reads?: 3, runs?: 3]

  alias HZB.Systems.FlowCalibration.Deviation
  alias HZB.Systems.View

  def system, do: "FlowCalibration"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.flow_calibration/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"calibration" => ~w(value status _device _targets)},
      optional: %{"calibration" => ~w(_gas_path _average_number _polynomial_order)},
      commands: %{"calibration" => ~w(go stop _apply)}
    })
  end

  def body(assigns) do
    ~H"""
    <View.root>
      <.grid>
        <.panel sys={@sys} />
        <Deviation.panel sys={@sys} role="calibration" />
      </.grid>
    </View.root>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Calibration"

  @doc "The calibration at `at` as a section: the settings of the next run above the latest result."
  def panel(assigns) do
    role = View.role(assigns.at, "calibration")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          role: role,
          targets: targets(assigns.sys, role),
          points: View.length_of(assigns.sys, role, "value", "measurement")
        }
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.sv_command
          :for={command <- ~w(go stop)}
          :if={runs?(@sys, @role, command)}
          sys={@sys}
          role={@role}
          command={command}
        />
      </:actions>
      <.sv_status sys={@sys} role={@role} class="text-sm" />
      <details phx-mounted={JS.ignore_attributes(["open"])} class="text-sm" open>
        <summary class="opacity-70">Settings of the next run</summary>
        <div class="flex flex-col gap-2 mt-2">
          <.field label="Device">
            <.sv_choice sys={@sys} role={@role} param="_device" label="Device" />
          </.field>
          <.field label="Targets">
            <span>{@targets}</span>
            <.sv_input sys={@sys} role={@role} param="_targets" field_label="Targets" />
          </.field>
          <.field :if={reads?(@sys, @role, "_gas_path")} label="Gas path">
            <.sv_choice sys={@sys} role={@role} param="_gas_path" label="Gas path" />
          </.field>
          <.field :if={reads?(@sys, @role, "_average_number")} label="Measurements per target">
            <.sv_input
              sys={@sys}
              role={@role}
              param="_average_number"
              field_label="Measurements per target"
            />
          </.field>
          <.field :if={reads?(@sys, @role, "_polynomial_order")} label="Polynomial order">
            <.sv_input
              sys={@sys}
              role={@role}
              param="_polynomial_order"
              field_label="Polynomial order"
            />
          </.field>
        </div>
      </details>
      <.field label="Latest result">
        <span :if={@points == 0} class="opacity-70">none</span>
        <.sv_value :if={@points > 0} sys={@sys} role={@role} param="value" path="device" />
        <.sv_command
          :if={@points > 0 and runs?(@sys, @role, "_apply")}
          sys={@sys}
          role={@role}
          command="_apply"
          label="Apply to device"
        />
      </.field>
      <div :if={@points > 0} class="overflow-x-auto">
        <table class="table table-sm w-full text-sm">
          <thead>
            <tr>
              <th class="text-right">Target</th><th class="text-right">Measured</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={index <- 0..(@points - 1)}>
              <td :for={member <- ~w(targets measurement)} class="text-right font-mono tabular-nums">
                <.readout sys={@sys} role={@role} param="value" path={"#{member}.#{index}"} />
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <.field :if={@points > 0} label="Forward coefficients">
        <.sv_value sys={@sys} role={@role} param="value" path="forward_calib_coeff" />
      </.field>
      <.field :if={@points > 0} label="Inverse coefficients">
        <.sv_value sys={@sys} role={@role} param="value" path="inverse_calib_coeff" />
      </.field>
    </.section>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc """
  The calibration at `at` as a box of a `View.drawing/1`, about 510 × 76: how
  far it is, `go` and `stop`, and what the next run calibrates. The other
  settings and the result, with the button that applies it, are in the
  panel: the coefficients are to be seen before they are written.
  """
  def box(assigns) do
    role = View.role(assigns.at, "calibration")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          role: role,
          targets: targets(assigns.sys, role),
          gas_path?: reads?(assigns.sys, role, "_gas_path")
        }
      end)

    ~H"""
    <.drawing_box title="Calibration">
      <:status>
        <span class="flex items-center gap-1 min-w-0">
          <.sv_status sys={@sys} role={@role} key="drawing" />
          <.sv_command
            :for={command <- ~w(go stop)}
            :if={runs?(@sys, @role, command)}
            sys={@sys}
            role={@role}
            command={command}
            key="drawing"
          />
        </span>
      </:status>
      <div style="display: grid; grid-template-columns: max-content minmax(0, 1fr) max-content minmax(0, 1fr); gap: 3px 6px; align-items: center; width: 100%;">
        <span>Device</span>
        <.sv_choice
          sys={@sys}
          role={@role}
          param="_device"
          key="drawing"
          label="Calibration: device"
        />
        <span :if={@gas_path?}>Gas path</span>
        <.sv_choice
          :if={@gas_path?}
          sys={@sys}
          role={@role}
          param="_gas_path"
          key="drawing"
          label="Calibration: gas path"
        />
        <span style="grid-column: 1;">Targets</span>
        <div class="flex items-center gap-2 min-w-0" style="grid-column: 2 / 5;">
          <span class="font-semibold truncate min-w-0" title={@targets}>{@targets}</span>
          <%!-- keeps its room beside a long list of targets --%>
          <div style="flex: 1 0 200px;">
            <.sv_input
              sys={@sys}
              role={@role}
              param="_targets"
              key="drawing"
              field_label="Calibration: targets"
              class="w-full"
            />
          </div>
        </div>
      </div>
    </.drawing_box>
    """
  end

  # the targets of the next run, each of them: a widget shows a longer array
  # only as its number of items
  defp targets(sys, role) do
    sys
    |> View.current(role, "_targets", nil, [])
    |> Enum.map_join(", ", &View.format_number(&1, nil))
  end
end
