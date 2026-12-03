defmodule HZB.Systems.Sensor do
  @moduledoc """
  The panel of a plain reading (a `Readable`): value, status and plot.
  `PressureSensor` and `TemperatureSensor` build on it.
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1]

  @doc "What `panel/1` reads for the module at `role`."
  def declarations(role),
    do: %{required: %{role => ~w(value status)}, optional: %{}, commands: %{}}

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :title, :string, required: true
  attr :plot, :boolean, default: true

  @doc "The reading at `role` as a section."
  def panel(assigns) do
    ~H"""
    <.section title={@title}>
      <:actions><.sv_status sys={@sys} role={@role} /></:actions>
      <span class="text-xl font-semibold font-mono tabular-nums">
        <.sv_value sys={@sys} role={@role} param="value" />
      </span>
      <.sv_plot :if={@plot} sys={@sys} role={@role} height={200} />
    </.section>
    """
  end
end
