defmodule HZB.Systems.FTIRGasAnalyzer.Concentration do
  @moduledoc "The `concentration` role of `HZB.Systems.FTIRGasAnalyzer`: concentrations labelled by compound."
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{ArrayPlot, LabelSource}

  def required_parameters, do: ~w(value _gas_type)
  def card, do: nil
  def plot, do: %ArrayPlot{labels: %LabelSource{param: "_gas_type"}, axis_name: "compound"}
end
