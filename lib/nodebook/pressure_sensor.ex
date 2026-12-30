defmodule HZB.Systems.PressureSensor do
  @moduledoc "nodebook's `PressureSensor:0`: A pressure gauge or transducer (`pressure`)."
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.{Sensor, View}

  def system, do: "PressureSensor"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.pressure_sensor/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads, under the subsystem role path `at`."
  def declarations(at), do: View.at(at, Sensor.declarations("pressure"))

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Pressure sensor"
  attr :plot, :boolean, default: true

  @doc "The sensor at `at` as a section."
  def panel(assigns) do
    assigns = View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "pressure")} end)
    ~H"<Sensor.panel sys={@sys} role={@role} title={@title} plot={@plot} digits={3} />"
  end
end
