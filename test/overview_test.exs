defmodule HZB.Systems.RockitAbstractionLayer.OverviewTest do
  @moduledoc """
  The sections of the abstraction layer's drawing the operation modes light,
  for modes of `Operation Modes_V2.csv` (rock-it repository).
  """
  use ExUnit.Case, async: true

  alias HZB.Systems.RockitAbstractionLayer.Overview

  defp lit(modes), do: modes |> Overview.lit() |> Enum.sort()

  test "without a known mode nothing is lit" do
    assert lit(%{}) == []

    assert lit(%{
             "gas_source_selection" => "UNDEFINED",
             "experiment" => "Closed",
             "exhaust_and_analytics" => "Closed",
             "dilution_ms_sample_chg" => "Leak_testing_reactor_after_sample_installation_purging",
             "dilution_ftir" => "Closed",
             "setup_commissioning" => "Leak test"
           }) == []
  end

  test "each gas supply goes where the gas source selection sends it" do
    # by its name now, and by the one in data recorded before
    for mode <- ~w(Single_Mode_MFC_Group_1_GS1_Reactor Single_Mode_MFC_Group_1_GS1_Reactor_MFC) do
      assert lit(%{"gas_source_selection" => mode}) == [:gs1_reactor, :to_experiment]
    end

    assert lit(%{"gas_source_selection" => "Single_Mode_MFC_Group_2_GS2_Exhaust"}) ==
             [:exhaust, :gs2_exhaust, :pump_out]

    assert lit(%{"gas_source_selection" => "Mix_Mode_GS1_GS2_Reactor"}) ==
             [:gs1_reactor, :gs2_reactor, :to_experiment]

    assert lit(%{"gas_source_selection" => "Mix_Mode_GS1_GS2_Exhaust"}) ==
             [:exhaust, :gs1_exhaust, :gs2_exhaust, :pump_out]

    assert lit(%{"gas_source_selection" => "Parallel_Mode_GS1_Reactor_GS2_Exhaust"}) ==
             [:exhaust, :gs1_reactor, :gs2_exhaust, :pump_out, :to_experiment]

    assert lit(%{"gas_source_selection" => "Parallel_Mode_GS1_Exhaust_GS2_Reactor"}) ==
             [:exhaust, :gs1_exhaust, :gs2_reactor, :pump_out, :to_experiment]
  end

  test "the experiment leads through the reactor or past it" do
    assert lit(%{"experiment" => "Reactor_line"}) == [:reactor]
    assert lit(%{"experiment" => "Bypass_mode"}) == [:bypass]
  end

  test "the exhaust lights the line to the outlet it opens" do
    for mode <- ~w(Exhaust_via_vacuum_pump MS_Pressure_regulated) do
      assert lit(%{"exhaust_and_analytics" => mode}) ==
               [:pump, :pump_out, :straight, :trunk_in, :trunk_out]
    end

    assert lit(%{"exhaust_and_analytics" => "Exhaust_ambient_pressure"}) ==
             [:straight, :trunk_in, :trunk_out, :vent]

    assert lit(%{"exhaust_and_analytics" => "FTIR"}) ==
             [:ftir, :ftir_out, :straight, :trunk_in, :trunk_out]
  end

  test "the dilutions light their lines" do
    assert lit(%{"dilution_ms_sample_chg" => "Dilution_MS"}) == [:ms_dilution]
    assert lit(%{"dilution_ms_sample_chg" => "Sample_Installation_purging"}) == [:purge]
    assert lit(%{"dilution_ftir" => "Dilution_FTIR"}) == [:ftir_dilution, :ftir_out]
  end

  test "a calibration mode leads through the flow calibrator to the ambient exhaust" do
    assert lit(%{"setup_commissioning" => "Calibrabration_Mode_Reactor_line"}) ==
             [:calibrator, :reactor, :trunk_in, :trunk_out, :vent]

    # past the reactor, and not straight on even with an outlet open
    assert lit(%{
             "setup_commissioning" => "Calibrabration_Mode_Bypass_line",
             "exhaust_and_analytics" => "Exhaust_ambient_pressure"
           }) == [:bypass, :calibrator, :trunk_in, :trunk_out, :vent]
  end
end
