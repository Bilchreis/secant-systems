defmodule HZB.Systems.GasChromatograph.Concentration do
  @moduledoc "The `concentration` role of `HZB.Systems.GasChromatograph`: concentrations labelled by compound."
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{ArrayPlot, LabelSource}

  def required_parameters, do: ~w(value _peak_list)
  def card, do: nil
  def plot, do: %ArrayPlot{labels: %LabelSource{param: "_peak_list"}, axis_name: "compound"}
end
