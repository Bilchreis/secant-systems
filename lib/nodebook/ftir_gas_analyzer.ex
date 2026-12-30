defmodule HZB.Systems.FTIRGasAnalyzer do
  @moduledoc """
  nodebook's `FTIRGasAnalyzer:0`: the concentrations quantified by an FTIR
  (`concentration`) and, optionally, its raw spectrum (`spectrum`).

  The spectrum (`value`, `_wavenumber`, up to hundreds of thousands of
  points) is never read by the view, only plotted.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, grid: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.{Compounds, View}

  def system, do: "FTIRGasAnalyzer"
  def versions, do: [0]
  def roles(0), do: %{"concentration" => HZB.Systems.FTIRGasAnalyzer.Concentration}
  def thumbnail(0), do: &HZB.Systems.Logo.ftir_gas_analyzer/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"concentration" => ~w(value status)},
      optional: %{
        "concentration" => ~w(_gas_type _ftir_temp _ftir_pressure),
        "spectrum" => ~w(status _scan_cycle _resolution)
      },
      commands: %{
        "concentration" => ~w(go hold stop _background_measurement),
        "spectrum" => ~w(go hold stop)
      }
    })
  end

  def body(assigns) do
    ~H"""
    <View.root>
      <.grid><.panel sys={@sys} /></.grid>
    </View.root>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "FTIR"
  attr :plot, :boolean, default: true

  @doc """
  The FTIR at `at`, for a `View.grid/1`: a section for its concentrations
  and, when present, one for its spectrum.
  """
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          concentration: View.role(assigns.at, "concentration"),
          spectrum: View.role(assigns.at, "spectrum")
        }
      end)

    ~H"""
    <.section title={@title} subtitle="Concentrations">
      <:actions>
        <.status sys={@sys} role={@concentration} />
        <.sv_command
          :for={command <- ~w(go hold stop)}
          :if={runs?(@sys, @concentration, command)}
          sys={@sys}
          role={@concentration}
          command={command}
        />
      </:actions>
      <.field :if={reads?(@sys, @concentration, "_ftir_temp")} label="Cell temperature">
        <.readout sys={@sys} role={@concentration} param="_ftir_temp" digits={1} />
      </.field>
      <.field :if={reads?(@sys, @concentration, "_ftir_pressure")} label="Cell pressure">
        <.readout sys={@sys} role={@concentration} param="_ftir_pressure" digits={1} />
      </.field>
      <Compounds.table
        :if={reads?(@sys, @concentration, "_gas_type")}
        sys={@sys}
        role={@concentration}
        names="_gas_type"
      />
      <.sv_command
        :if={runs?(@sys, @concentration, "_background_measurement")}
        sys={@sys}
        role={@concentration}
        command="_background_measurement"
        label="Measure background"
      />
      <.sv_plot :if={@plot} sys={@sys} role={@concentration} height={200} />
    </.section>
    <.section :if={present?(@sys, @spectrum)} title={@title} subtitle="Spectrum">
      <:actions>
        <.status sys={@sys} role={@spectrum} />
        <.sv_command
          :for={command <- ~w(go hold stop)}
          :if={runs?(@sys, @spectrum, command)}
          sys={@sys}
          role={@spectrum}
          command={command}
        />
      </:actions>
      <.field :if={reads?(@sys, @spectrum, "_scan_cycle")} label="Scan">
        <.sv_choice sys={@sys} role={@spectrum} param="_scan_cycle" />
      </.field>
      <.field :if={reads?(@sys, @spectrum, "_resolution")} label="Resolution">
        <.sv_value sys={@sys} role={@spectrum} param="_resolution" />
      </.field>
      <.sv_plot :if={@plot} sys={@sys} role={@spectrum} />
    </.section>
    """
  end
end
