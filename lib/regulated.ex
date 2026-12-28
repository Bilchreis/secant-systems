defmodule HZB.Systems.Regulated do
  @moduledoc """
  The panel of a regulated quantity (a `Drivable`, mostly nodebook's
  `_Calibratable`): its value, target, setpoint, ramp and tolerance, the
  calibration readings, `stop`, and its plot. `MassFlowController`,
  `PressureController` and `TemperatureController` build on it.
  """
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  @optional ~w(setpoint ramp _tolerance _value_uncalibrated _target_calibrated)

  @doc """
  What `panel/1` reads and runs for the module at `role`: value, target and
  status are required, the rest (`extra` included) optional.
  """
  def declarations(role, extra \\ []) do
    %{
      required: %{role => ~w(value target status)},
      optional: %{role => @optional ++ extra},
      commands: %{role => ~w(stop)}
    }
  end

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :target_label, :string, default: "Set"
  attr :plot, :boolean, default: true
  attr :digits, :integer, default: 2, doc: "decimals of the readings"
  slot :inner_block, doc: "extra lines, after the tolerance"

  @doc "The regulated quantity at `role` as a section."
  def panel(assigns) do
    ~H"""
    <.section title={@title} subtitle={@subtitle}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command :if={runs?(@sys, @role, "stop")} sys={@sys} role={@role} command="stop" />
      </:actions>
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <span class="text-2xl font-semibold font-mono tabular-nums tracking-tight text-base-content">
          <.readout sys={@sys} role={@role} param="value" digits={@digits} width={12} align={:left} />
        </span>
        <.sv_input sys={@sys} role={@role} param="target" label={@target_label} />
      </div>
      <.field :if={reads?(@sys, @role, "setpoint")} label="Setpoint">
        <.readout sys={@sys} role={@role} param="setpoint" digits={@digits} width={14} />
      </.field>
      <.field :if={reads?(@sys, @role, "ramp")} label="Ramp">
        <.sv_input sys={@sys} role={@role} param="ramp" />
      </.field>
      <.field :if={reads?(@sys, @role, "_tolerance")} label="Tolerance">
        <.sv_input sys={@sys} role={@role} param="_tolerance" />
      </.field>
      {render_slot(@inner_block)}
      <details
        :if={reads?(@sys, @role, "_value_uncalibrated")}
        phx-mounted={JS.ignore_attributes(["open"])}
        class="sc-dev-block rounded-field border border-line bg-base-200/50 px-2.5 py-1.5 text-sm"
      >
        <summary class="cursor-pointer text-xs font-medium text-muted">Calibration</summary>
        <div class="mt-1.5 flex flex-col gap-1">
          <.field label="Uncalibrated reading">
            <.readout sys={@sys} role={@role} param="_value_uncalibrated" digits={@digits} />
          </.field>
          <.field :if={reads?(@sys, @role, "_target_calibrated")} label="Calibrated setpoint">
            <.readout sys={@sys} role={@role} param="_target_calibrated" digits={@digits} />
          </.field>
        </div>
      </details>
      <.sv_plot :if={@plot} sys={@sys} role={@role} height={200} />
    </.section>
    """
  end
end
