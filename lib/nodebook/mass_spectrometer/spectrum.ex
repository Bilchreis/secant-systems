defmodule HZB.Systems.MassSpectrometer.Spectrum do
  @moduledoc "The `spectrum` role of `HZB.Systems.MassSpectrometer`: the spectrum plotted against `_mass`."
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{ArrayPlot, LabelSource}

  def required_parameters, do: ~w(value _mass)
  def card, do: nil

  def plot,
    do: %ArrayPlot{labels: %LabelSource{param: "_mass", template: "m/z {}"}, axis_name: "m/z"}
end
