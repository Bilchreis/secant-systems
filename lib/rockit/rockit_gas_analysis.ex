defmodule HZB.Systems.RockitGasAnalysis do
  @moduledoc """
  ROCK-IT's `RockitGasAnalysis:0`: the gas analyzers, a system of systems:
  a mass spectrometer, a micro gas chromatograph and an FTIR. Every part is
  required.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import HZB.Systems.View, only: [grid: 1]

  alias HZB.Systems.{FTIRGasAnalyzer, GasChromatograph, MassSpectrometer, View}

  def system, do: "RockitGasAnalysis"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.merge([
      MassSpectrometer.declarations(View.role(at, "mass_spectrometer")),
      GasChromatograph.declarations(View.role(at, "gas_chromatograph")),
      FTIRGasAnalyzer.declarations(View.role(at, "ftir"))
    ])
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :plot, :boolean, default: true

  @doc "The analyzers at `at`."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{
          ms: View.role(assigns.at, "mass_spectrometer"),
          gc: View.role(assigns.at, "gas_chromatograph"),
          ftir: View.role(assigns.at, "ftir")
        }
      end)

    ~H"""
    <div class="flex flex-col gap-3">
      <.grid>
        <MassSpectrometer.panel sys={@sys} at={@ms} />
        <GasChromatograph.panel sys={@sys} at={@gc} plot={@plot} />
      </.grid>
      <FTIRGasAnalyzer.panel sys={@sys} at={@ftir} plot={@plot} />
    </div>
    """
  end
end
