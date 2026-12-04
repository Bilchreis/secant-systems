defmodule HZB.Systems.GasMixture.Composition do
  @moduledoc """
  The `composition` role of `HZB.Systems.GasMixture`: the fraction of each
  gas (labelled from `gas_list`) and, on the second axis, the total flow.
  """
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{LabelSource, LinesPlot, Trace}

  def required_parameters, do: ~w(value target)
  def card, do: nil

  def plot do
    %LinesPlot{
      axes: [%{name: "fraction", unit: "%"}, %{name: "total flow"}],
      traces: [
        %Trace{
          param: "value",
          path: ["composition"],
          pick: :each,
          label: %LabelSource{path: ["gas_list"]}
        },
        %Trace{param: "value", path: ["total_flow"], label: "total flow", axis: 1},
        %Trace{
          param: "target",
          path: ["total_flow"],
          label: "total flow target",
          setpoint?: true,
          axis: 1
        }
      ]
    }
  end
end
