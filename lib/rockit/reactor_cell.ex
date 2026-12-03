defmodule HZB.Systems.ReactorCell do
  @moduledoc """
  ROCK-IT's `ReactorCell:0`: the heated flow reactor cell, a system of
  systems: its temperature controller (`heating`), the temperature at the
  sample (`sample_temperature`), and the pressures before and after the cell
  (`inlet_pressure`, `outlet_pressure`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, field: 1, grid: 1]

  alias HZB.Systems.{PressureSensor, TemperatureController, TemperatureSensor, View}

  def system, do: "ReactorCell"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.merge([
      TemperatureController.declarations(View.role(at, "heating")),
      TemperatureSensor.declarations(View.role(at, "sample_temperature")),
      PressureSensor.declarations(View.role(at, "inlet_pressure")),
      PressureSensor.declarations(View.role(at, "outlet_pressure"))
    ])
  end

  def body(assigns), do: ~H"<.panel sys={@sys} />"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :plot, :boolean, default: true

  @doc "The reactor cell at `at`: an overview, then its parts."
  def panel(assigns) do
    role = &View.role(View.role(assigns.at, &1), &2)

    assigns =
      assign(assigns,
        heating: View.role(assigns.at, "heating"),
        heater: role.("heating", "temperature"),
        sample: role.("sample_temperature", "temperature"),
        inlet: role.("inlet_pressure", "pressure"),
        outlet: role.("outlet_pressure", "pressure"),
        sample_at: View.role(assigns.at, "sample_temperature"),
        inlet_at: View.role(assigns.at, "inlet_pressure"),
        outlet_at: View.role(assigns.at, "outlet_pressure")
      )

    ~H"""
    <div class="flex flex-col gap-3">
      <.section title="Reactor cell">
        <.field label="Heater">
          <.sv_value sys={@sys} role={@heater} param="value" />
          <span class="opacity-70">→</span>
          <.sv_value sys={@sys} role={@heater} param="target" key="overview" />
        </.field>
        <.field label="Sample">
          <.sv_value sys={@sys} role={@sample} param="value" key="overview" />
        </.field>
        <.field label="Inlet">
          <.sv_value sys={@sys} role={@inlet} param="value" key="overview" />
        </.field>
        <.field label="Outlet">
          <.sv_value sys={@sys} role={@outlet} param="value" key="overview" />
        </.field>
      </.section>
      <.grid>
        <TemperatureController.panel sys={@sys} at={@heating} title="Heating" plot={@plot} />
        <TemperatureSensor.panel sys={@sys} at={@sample_at} title="Sample temperature" plot={@plot} />
        <PressureSensor.panel sys={@sys} at={@inlet_at} title="Inlet pressure" plot={@plot} />
        <PressureSensor.panel sys={@sys} at={@outlet_at} title="Outlet pressure" plot={@plot} />
      </.grid>
    </div>
    """
  end
end
