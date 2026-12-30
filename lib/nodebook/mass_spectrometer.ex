defmodule HZB.Systems.MassSpectrometer do
  @moduledoc """
  nodebook's `MassSpectrometer:0`: a mass spectrometer whose acquisition
  (`spectrum`) records a spectrum against `_mass` on `go`.

  The view does not read the spectrum itself (`value`, `_mass`): its plot,
  labelled by mass (`HZB.Systems.MassSpectrometer.Spectrum`), loads them.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.View

  @settings [
    {"_start_mass", "Start mass"},
    {"_end_mass", "End mass"},
    {"_mass_increment", "Mass increment"},
    {"_electron_energy", "Electron energy"},
    {"_emission", "Emission"}
  ]

  def system, do: "MassSpectrometer"
  def versions, do: [0]
  def roles(0), do: %{"spectrum" => HZB.Systems.MassSpectrometer.Spectrum}
  def thumbnail(0), do: &HZB.Systems.Logo.mass_spectrometer/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"spectrum" => ~w(status)},
      optional: %{
        "spectrum" => ~w(_scan_cycle mode _vacuum_pressure) ++ Enum.map(@settings, &elem(&1, 0))
      },
      commands: %{"spectrum" => ~w(go hold stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Mass spectrometer"

  @doc "The mass spectrometer at `at` as a section."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{role: View.role(assigns.at, "spectrum"), settings: @settings}
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command
          :for={command <- ~w(go hold stop)}
          :if={runs?(@sys, @role, command)}
          sys={@sys}
          role={@role}
          command={command}
        />
      </:actions>
      <.field :if={reads?(@sys, @role, "_scan_cycle")} label="Scan">
        <.sv_choice sys={@sys} role={@role} param="_scan_cycle" />
      </.field>
      <.field :if={reads?(@sys, @role, "mode")} label="Mode">
        <.sv_choice sys={@sys} role={@role} param="mode" />
      </.field>
      <.field :if={reads?(@sys, @role, "_vacuum_pressure")} label="Vacuum pressure">
        <.readout sys={@sys} role={@role} param="_vacuum_pressure" digits={2} />
      </.field>
      <details phx-mounted={JS.ignore_attributes(["open"])} class="text-sm">
        <summary class="opacity-70">Scan settings</summary>
        <.field :for={{param, label} <- @settings} :if={reads?(@sys, @role, param)} label={label}>
          <.sv_input sys={@sys} role={@role} param={param} />
        </.field>
      </details>
      <.sv_plot sys={@sys} role={@role} />
    </.section>
    """
  end
end
