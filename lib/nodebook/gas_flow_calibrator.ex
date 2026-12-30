defmodule HZB.Systems.GasFlowCalibrator do
  @moduledoc """
  nodebook's `GasFlowCalibrator:0`: a reference flow meter (`flow`, an
  `Acquisition`) that measures a flow on `go`.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "GasFlowCalibrator"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.gas_flow_calibrator/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"flow" => ~w(value status)},
      optional: %{"flow" => ~w(_gastype _pressure _temperature)},
      commands: %{"flow" => ~w(go stop hold reset)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Flow calibrator"
  attr :plot, :boolean, default: true

  @doc "The flow meter at `at` as a section."
  def panel(assigns) do
    assigns = View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "flow")} end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command
          :for={command <- ~w(go hold stop reset)}
          :if={runs?(@sys, @role, command)}
          sys={@sys}
          role={@role}
          command={command}
        />
      </:actions>
      <span class="text-xl font-semibold font-mono tabular-nums">
        <.readout sys={@sys} role={@role} param="value" digits={1} width={12} align={:left} />
      </span>
      <.field :if={reads?(@sys, @role, "_gastype")} label="Gas">
        <.sv_value sys={@sys} role={@role} param="_gastype" />
      </.field>
      <.field :if={reads?(@sys, @role, "_pressure")} label="Pressure">
        <.readout sys={@sys} role={@role} param="_pressure" digits={1} />
      </.field>
      <.field :if={reads?(@sys, @role, "_temperature")} label="Temperature">
        <.readout sys={@sys} role={@role} param="_temperature" digits={1} />
      </.field>
      <.sv_plot :if={@plot} sys={@sys} role={@role} height={200} />
    </.section>
    """
  end
end
