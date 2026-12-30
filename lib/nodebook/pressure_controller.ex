defmodule HZB.Systems.PressureController do
  @moduledoc "nodebook's `PressureController:0`: one regulated gas pressure (`pressure`)."
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import HZB.Systems.View, only: [field: 1, readout: 1, reads?: 3]

  alias HZB.Systems.{Regulated, View}

  def system, do: "PressureController"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.pressure_controller/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at),
    do: View.at(at, Regulated.declarations("pressure", ~w(_valveposition _capacity)))

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Pressure controller"
  attr :plot, :boolean, default: true

  @doc "The controller at `at` as a section."
  def panel(assigns) do
    assigns = View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "pressure")} end)

    ~H"""
    <Regulated.panel
      sys={@sys}
      role={@role}
      title={@title}
      target_label="Set pressure"
      plot={@plot}
      digits={3}
    >
      <.field :if={reads?(@sys, @role, "_valveposition")} label="Valve">
        <.readout sys={@sys} role={@role} param="_valveposition" digits={1} width={7} />
      </.field>
      <.field :if={reads?(@sys, @role, "_capacity")} label="Full scale">
        <.readout sys={@sys} role={@role} param="_capacity" digits={1} />
      </.field>
    </Regulated.panel>
    """
  end
end
