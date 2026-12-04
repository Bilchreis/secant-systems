defmodule HZB.Systems.GasMixture.Composition do
  @moduledoc """
  The `composition` role of `HZB.Systems.GasMixture`: a plot of two panels,
  the fraction of each gas (labelled from `gas_list`) as stacked areas, so
  the mixture shows at a glance, and below it the total flow with its
  target.
  """
  @behaviour SecantServiceWeb.SystemRole

  alias SecantService.PlotDB.{LabelSource, LinesPlot, Trace}

  def required_parameters, do: ~w(value target)
  def card, do: nil

  def plot do
    %LinesPlot{
      panels: [
        %{name: "composition", unit: "%", min: 0, max: 100},
        %{name: "total flow"}
      ],
      traces: [
        %Trace{
          param: "value",
          path: ["composition"],
          pick: :each,
          label: %LabelSource{path: ["gas_list"]},
          stack: "gases"
        },
        %Trace{param: "value", path: ["total_flow"], label: "total flow", panel: 1},
        %Trace{
          param: "target",
          path: ["total_flow"],
          label: "target",
          setpoint?: true,
          panel: 1
        }
      ]
    }
  end
end
