defmodule SecantSystems.Samples.Spectrum do
  @moduledoc "The spectrometer role of `SecantSystems.Samples.Sample`: an intensity plot."
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{ArrayPlot, LabelSource}

  def required_parameters, do: ["intensity", "_mass"]
  def card, do: nil

  def plot,
    do: %ArrayPlot{labels: %LabelSource{param: "_mass", template: "m/z {}"}, axis_name: "m/z"}
end
