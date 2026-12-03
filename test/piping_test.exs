defmodule HZB.Systems.RockitHardware.PipingTest do
  @moduledoc """
  The flow through the ROCK-IT piping for modes of `Operation Modes_V2.csv`
  (rock-it repository): the switch connections inferred from it lead the gas
  where each mode says.
  """
  use ExUnit.Case, async: true

  alias HZB.Systems.RockitHardware.Piping

  # every valve and switch closed (0) unless given
  defp valves(open) do
    names = ~w(V1_1 V2_1 V3_1 V3_2 V4_1 V4_2 V5_1 V6_1 V7_1 V7_2 V8_1 V8_2 V9_1 V9_2 V9_3
               V10_1 V10_2 V0_1 V0_2 V0_3 V0_4 Switch1 Switch2 Switch3 Switch4 Switch5 Switch6)

    Map.new(names, &{&1, if(&1 in open, do: 1, else: 0)})
  end

  defp flow(open, flowing), do: Piping.flow(valves(open), Map.new(flowing, &{&1, 10.0}))

  test "gas supply 1 through the reactor to the vacuum pump" do
    # Single_Mode_MFC_Group_1_GS1_Reactor_MFC, Reactor_line, Exhaust_via_vacuum_pump
    f = flow(~w(V1_1 Switch1 Switch3 V0_3), [1])

    for id <- ~w(in1 mfc1 out1 bus1a bus1b bus1c bus1d gs1_s2 s2_s3 s4_s3 s4_reactor reactor
                 reactor_s3 s3_pic1 pic1 pic1_s5 s5_gc to_s6 s6_up up_pump V0_3 pic2 pic2_pump),
        do: assert(id in f, id)

    assert {:switch, "Switch2", {:top, :right}} in f
    assert {:switch, "Switch3", {:left, :top}} in f
    # gas supply 1's branch to switch 1 leads nowhere in this mode
    refute "gs1_s1" in f
    refute "vent_ambient" in f
    refute "s2_v01" in f
  end

  test "the reactor bypass leaves the reactor loop without flow" do
    # Bypass_mode
    f = flow(~w(V1_1 Switch1 V0_3), [1])
    assert {:switch, "Switch3", {:left, :bottom}} in f
    refute "reactor" in f
    refute "s4_reactor" in f
    assert "pic2_pump" in f
  end

  test "gas supply 2 to the exhaust, over the top line" do
    # Single_Mode_MFC_Group_2_GS2_Exhaust
    f = flow(~w(V5_1 V0_1 Switch1), [5])

    for id <- ~w(out5 bus2a bus2b bus2c gs2_s1 s1_s2 s2_v01 V0_1 v01_top top_pump pic2 pic2_pump),
        do: assert(id in f, id)

    refute "s2_s3" in f
  end

  test "mixing both gas supplies into the reactor" do
    # Mix_Mode_GS1_GS2_Reactor (Switch 1 and 2 at 0), Reactor_line
    f = flow(~w(V1_1 V5_1 Switch3 V0_3), [1, 5])
    assert {:switch, "Switch1", {:left, :up}} in f
    assert "gs1_s1" in f
    assert "gs2_s1" in f
    assert "reactor" in f
  end

  test "switch 6 sends to the FTIR" do
    f = flow(~w(V1_1 Switch1 Switch6), [1])
    assert "vent_ftir" in f
    refute "s6_up" in f
  end

  test "the flow calibrator is passed through with switch 5 set" do
    # Calibrabration_Mode_Bypass_line
    f = flow(~w(V1_1 Switch1 Switch5 V0_4), [1])
    assert "calibrator" in f
    assert "s5_cal" in f
    assert "vent_ambient" in f
  end

  test "no flow without a flowing MFC, and none into a closed valve" do
    assert flow(~w(V1_1 Switch1 Switch3 V0_3), []) == MapSet.new()

    # MFC 4 flows, but V4_2 is closed: its line is a dead end
    f = flow(~w(V1_1 V4_1 Switch1 V0_3), [1, 4])
    refute "mfc4" in f
    refute "out4a" in f
    assert "mfc1" in f
  end

  test "MS dilution joins before switch 6" do
    # Dilution_MS with the pump exhaust
    f = flow(~w(V9_1 V9_3 V0_3), [9])
    for id <- ~w(out9 ms_v93 V9_3 v93_line ms_tap to_s6 s6_up pic2_pump), do: assert(id in f, id)
    refute "v92_line" in f
  end
end
