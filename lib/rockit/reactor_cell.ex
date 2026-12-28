defmodule HZB.Systems.ReactorCell do
  @moduledoc """
  ROCK-IT's `ReactorCell:0`: the heated flow reactor cell, a system of
  systems: its temperature controller (`heating`), the temperature at the
  sample (`sample_temperature`), and the pressures before and after the cell
  (`inlet_pressure`, `outlet_pressure`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import HZB.Systems.View, only: [grid: 1, readout: 1, tile: 1]

  alias HZB.Systems.{PressureSensor, TemperatureController, TemperatureSensor, View}

  def system, do: "ReactorCell"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Thumbnail.reactor/1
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

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :plot, :boolean, default: true

  @doc "The reactor cell at `at`: an overview, then its parts."
  def panel(assigns) do
    role = &View.role(View.role(assigns.at, &1), &2)

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          heating: View.role(assigns.at, "heating"),
          heater: role.("heating", "temperature"),
          sample: role.("sample_temperature", "temperature"),
          inlet: role.("inlet_pressure", "pressure"),
          outlet: role.("outlet_pressure", "pressure"),
          sample_at: View.role(assigns.at, "sample_temperature"),
          inlet_at: View.role(assigns.at, "inlet_pressure"),
          outlet_at: View.role(assigns.at, "outlet_pressure")
        }
      end)

    ~H"""
    <div class="flex flex-col gap-3">
      <div class="grid gap-3" style="grid-template-columns: repeat(auto-fit, minmax(10rem, 1fr));">
        <.tile label="Heater">
          <.readout
            sys={@sys}
            role={@heater}
            param="value"
            key="overview"
            digits={1}
            width={8}
            align={:left}
          />
        </.tile>
        <.tile label="Sample">
          <.readout
            sys={@sys}
            role={@sample}
            param="value"
            key="overview"
            digits={1}
            width={8}
            align={:left}
          />
        </.tile>
        <.tile label="Inlet">
          <.readout
            sys={@sys}
            role={@inlet}
            param="value"
            key="overview"
            digits={3}
            width={8}
            align={:left}
          />
        </.tile>
        <.tile label="Outlet">
          <.readout
            sys={@sys}
            role={@outlet}
            param="value"
            key="overview"
            digits={3}
            width={8}
            align={:left}
          />
        </.tile>
      </div>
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
