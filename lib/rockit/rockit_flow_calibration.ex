defmodule HZB.Systems.RockitFlowCalibration do
  @moduledoc """
  ROCK-IT's `RockitFlowCalibration:0`: nodebook's `FlowCalibration` for the
  MFCs 1 to 8 and the heating of the reactor, with the way of the gas to the
  flow calibrator (`_gas_path`: through the reactor cell or around it). A
  calibration of the heating leaves the gas as it is.

  The view is that of `HZB.Systems.FlowCalibration`: the settings of the next
  run and the latest result, and the deviations with the fit beside them.
  """
  @behaviour SecantServiceWeb.SystemDefinition

  alias HZB.Systems.{FlowCalibration, View}

  def system, do: "RockitFlowCalibration"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.rockit_flow_calibration/1
  def view(0), do: View.view(declarations(nil), &FlowCalibration.body/1)

  @doc """
  What the panel reads and runs, under the subsystem role path `at`. The
  panel of a subsystem is `HZB.Systems.FlowCalibration.panel/1`.
  """
  defdelegate declarations(at), to: FlowCalibration
end
