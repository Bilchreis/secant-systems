defmodule HZB.Systems.TemperatureController do
  @moduledoc "nodebook's `TemperatureController:0`: one regulated temperature (`temperature`)."
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.{Regulated, View}

  def system, do: "TemperatureController"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.temperature_controller/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at), do: View.at(at, Regulated.declarations("temperature"))

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Temperature controller"
  attr :plot, :boolean, default: true

  @doc "The controller at `at` as a section."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "temperature")} end)

    ~H"""
    <Regulated.panel
      sys={@sys}
      role={@role}
      title={@title}
      target_label="Set temperature"
      plot={@plot}
      digits={1}
    />
    """
  end
end
