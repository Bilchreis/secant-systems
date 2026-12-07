defmodule HZB.Systems.RockitTest do
  @moduledoc """
  The views of ROCK-IT's systems, against the sim node descriptions of the
  rock-it deployment (`test/fixtures/nodes/rockit_*.json`): systems of
  systems resolved through their subsystems, live and recorded.
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.{RockitGasRouting, RockitValveManifold}
  alias HZB.Systems.RockitAbstractionLayer.Overview

  defp text(html), do: html |> LazyHTML.from_fragment() |> LazyHTML.text()

  describe "ReactorCell" do
    test "shows the overview and every part, live and recorded" do
      values = %{
        {"heating.temperature", "value"} => 251.5,
        {"heating.temperature", "target"} => 300.0,
        {"sample_temperature.temperature", "value"} => 249.0,
        {"inlet_pressure.pressure", "value"} => 1.25,
        {"outlet_pressure.pressure", "value"} => 1.1
      }

      for mode <- [:live, :historical] do
        html =
          render_node_view(load_node("rockit_reactor_cell"), "reactor_cell_system",
            values: values,
            mode: mode
          )

        assert html =~ "251.5 °C"
        assert html =~ "249 °C" or html =~ "249.0 °C"
        assert html =~ "1.25"
        assert html =~ "Sample temperature"
        assert html =~ "Outlet pressure"
      end
    end
  end

  describe "RockitGasDosing" do
    test "has a row per MFC and every valve and switch" do
      node = load_node("rockit_gas_dosing")
      sys = node_context(node, "gas_dosing")
      for n <- 1..10, do: assert(Map.has_key?(sys.modules, "mfc_#{n}.flow"))

      html =
        render_node_view(node, "gas_dosing",
          values: %{{"mfc_3.flow", "value"} => 42.0, {"mfc_3.flow", "_gastype"} => "CO2"}
        )

      assert html =~ "MFC 10"
      assert html =~ "42 mln/min" or html =~ "42.0 mln/min"
      assert text(html) =~ "CO2"
      for name <- RockitValveManifold.names(), do: assert(html =~ name)
      assert html =~ "Back pressure 2"
      assert html =~ "Flow calibrator"
    end

    test "the valve terminal's fixed valves are those of the node" do
      sys = node_context(load_node("rockit_gas_dosing"), "valve_controller_system")

      assert Enum.sort(RockitValveManifold.names()) ==
               HZB.Systems.View.struct_members(sys, "valves", "target")
    end
  end

  describe "RockitGasAnalysis" do
    test "shows the three analyzers" do
      html =
        render_node_view(load_node("rockit_gas_analysis"), "gas_analysis",
          values: %{
            {"gas_chromatograph.concentration", "value"} => [1.5],
            {"gas_chromatograph.concentration", "_peak_list"} => ["CH4"]
          }
        )

      assert html =~ "Mass spectrometer"
      assert html =~ "Gas chromatograph"
      assert html =~ "FTIR"
      assert text(html) =~ "CH4"
    end
  end

  describe "RockitHardware" do
    test "resolves every part through the proxied subsystems" do
      node = load_node("rockit_hardware")
      sys = node_context(node, "hardware")

      for path <- [
            "gas_dosing.mfc_1.flow",
            "gas_dosing.valves.valves",
            "reactor_cell.heating.temperature",
            "gas_analysis.ftir.spectrum"
          ],
          do: assert(Map.has_key?(sys.modules, path), path)

      html =
        render_node_view(node, "hardware",
          values: %{{"reactor_cell.heating.temperature", "value"} => 251.5},
          mode: :historical
        )

      assert html =~ "251.5 °C"
      assert html =~ "Mass flow controllers"
      assert html =~ "Mass spectrometer"
    end

    test "draws every valve and switch of the terminal in the synoptic, by its target" do
      valves = Map.new(RockitValveManifold.names(), &{&1, if(&1 == "V3_2", do: 1, else: 0)})

      html =
        render_node_view(load_node("rockit_hardware"), "hardware",
          values: %{{"gas_dosing.valves.valves", "target"} => valves}
        )

      doc = LazyHTML.from_fragment(html)
      drawing = ~s(svg[viewBox="0 0 2000 870"])
      states = LazyHTML.query(doc, drawing <> " [data-state]")
      on = doc |> LazyHTML.query(drawing <> " [data-state=open]") |> Enum.count()
      # 27 valves and switches, and the three analyzers
      assert Enum.count(states) == 30
      assert on == 1

      for name <- RockitValveManifold.names() do
        title = String.replace(name, ~r/^Switch(\d)$/, "Switch \\1 (")
        assert html =~ ~r/<title>\s*#{Regex.escape(title)}/, name
      end

      # a switch names its route in words, from its value
      routed =
        render_node_view(load_node("rockit_hardware"), "hardware",
          values: %{{"gas_dosing.valves.valves", "value"} => %{"Switch3" => 1}}
        )

      assert routed =~ "Through the reactor"
    end

    test "a three-way switch fills the triangles of its current route" do
      html =
        render_node_view(load_node("rockit_hardware"), "hardware",
          values: %{{"gas_dosing.valves.valves", "value"} => %{"Switch1" => 1}}
        )

      green =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|svg path[fill^="var(--color-st-idle-fill"]|)
        |> Enum.map(&LazyHTML.attribute(&1, "d"))
        |> List.flatten()

      # Switch 1 at 1: gas supply 2 (left) down to switch 2; Switch 6 unknown
      assert green == ["M657 500 L631 486 V514 Z", "M657 500 L643 526 H671 Z"]
    end

    test "the open path is drawn thick and coloured, whether or not gas flows" do
      valves =
        Map.new(
          RockitValveManifold.names(),
          &{&1, if(&1 in ~w(V1_1 Switch1 V0_3), do: 1, else: 0)}
        )

      thick = fn values ->
        render_node_view(load_node("rockit_hardware"), "hardware", values: values)
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|svg path[stroke="var(--color-info)"]|)
        |> Enum.map(&LazyHTML.attribute(&1, "d"))
        |> List.flatten()
      end

      assert thick.(%{}) == []

      # MFC 1 through the bypass to the pump, with no flow reading at all
      open = thick.(%{{"gas_dosing.valves.valves", "value"} => valves})
      assert "M493 45 H595" in open
      assert "M1845 515 H1935" in open
      # the reactor loop is bypassed, MFC 2's line a dead end
      refute "M941 315 H1073 V327" in open
      refute "M493 125 H595" in open

      # and the same with the MFC at rest or flowing
      for flow <- [0.0, 25.0] do
        values = %{
          {"gas_dosing.valves.valves", "value"} => valves,
          {"gas_dosing.mfc_1.flow", "value"} => flow
        }

        assert thick.(values) == open
      end
    end

    test "every analyzer has a spinner, shown by its busy status" do
      html = render_node_view(load_node("rockit_hardware"), "hardware", values: %{})
      doc = LazyHTML.from_fragment(html)

      assert doc |> LazyHTML.query("svg .sv-svg-state > circle.rk-busy") |> Enum.count() == 3
      assert html =~ ~s([data-state="busy"] > .rk-busy)
    end

    test "the pressures and temperatures of the synoptic have their trend, live and recorded" do
      node = load_node("rockit_hardware")
      sys = node_context(node, "hardware")

      roles =
        ~w(reactor_cell.inlet_pressure.pressure reactor_cell.outlet_pressure.pressure
           reactor_cell.heating.temperature reactor_cell.sample_temperature.temperature
           gas_dosing.back_pressure_1.pressure gas_dosing.back_pressure_2.pressure)

      for mode <- [:live, :historical] do
        doc = node |> render_node_view("hardware", mode: mode) |> LazyHTML.from_fragment()
        trends = LazyHTML.query(doc, ~s|svg foreignObject [phx-hook="Sparkline"]|)

        assert trends |> Enum.map(&LazyHTML.attribute(&1, "id")) |> List.flatten() |> Enum.sort() ==
                 roles
                 |> Enum.map(&SecantServiceWeb.SystemView.Widgets.sparkline_id(sys.node.uuid, &1))
                 |> Enum.sort()
      end
    end

    test "role plots of subsystems come from their definitions" do
      sys = node_context(load_node("rockit_hardware"), "hardware")

      assert %SecantService.PlotDB.ArrayPlot{} =
               sys.plots["gas_analysis.mass_spectrometer.spectrum"]
    end
  end

  describe "RockitAbstractionLayer and RockitGasRouting" do
    test "the gas routing's fixed domains are those of the node" do
      sys = node_context(load_node("rockit_abstraction_layer"), "gas_op_mode_system")

      assert Enum.sort(RockitGasRouting.domains()) ==
               HZB.Systems.View.struct_members(sys, "operation", "target")
    end

    test "shows the routing, the three mixtures and calibrations" do
      html =
        render_node_view(load_node("rockit_abstraction_layer"), "abstraction_layer",
          values: %{{"gas_operation.operation", "value"} => %{"experiment" => 3}}
        )

      assert html =~ "Gas operation"
      assert text(html) =~ "Bypass_mode"
      assert html =~ "MFC group 3"
      assert html =~ "Calibration, group 3"
    end

    test "the drawing shows every group's mixture and every domain's mode, live and recorded" do
      values = %{
        {"gas_operation.operation", "value"} => %{"experiment" => 3},
        {"mfc_group_1.composition", "value"} => %{
          "gas_list" => ~w(N2 He CO2 H2),
          "composition" => [50.0, 10.0, 25.0, 15.0],
          "total_flow" => 120.0
        }
      }

      for mode <- [:live, :historical] do
        doc =
          load_node("rockit_abstraction_layer")
          |> render_node_view("abstraction_layer", values: values, mode: mode)
          |> LazyHTML.from_fragment()

        drawing = LazyHTML.query(doc, ~s(svg[viewBox="0 0 1560 560"]))
        shown = LazyHTML.text(drawing)

        for n <- 1..3, do: assert(shown =~ "MFC group #{n}")
        assert shown =~ "120.0 ml/min"
        assert shown =~ "CO2"
        assert shown =~ "25.0 %"
        assert shown =~ "Bypass_mode"

        # a select per domain, to set its mode, and per group, to set its
        # preset; none of them in a recorded view
        selects = LazyHTML.query(drawing, "foreignObject select")
        assert Enum.count(selects) == length(RockitGasRouting.domains()) + 3

        assert drawing
               |> LazyHTML.query(~s(foreignObject select[aria-label="Preset"]))
               |> Enum.count() == 3

        assert drawing |> LazyHTML.query("foreignObject select[disabled]") |> Enum.count() ==
                 if(mode == :live, do: 0, else: Enum.count(selects))
      end
    end

    test "the drawing has a row per gas of each group, as many as the node gives it" do
      doc =
        load_node("rockit_abstraction_layer")
        |> render_node_view("abstraction_layer")
        |> LazyHTML.from_fragment()

      gases = LazyHTML.query(doc, ~s(svg foreignObject div[style*="grid"] > div))
      # four gases in groups 1 and 2, one in group 3 (the MS dilution)
      assert Enum.count(gases) == 9
    end

    test "the drawing lights the way the modes lead the gas, from their value" do
      thick = fn modes ->
        load_node("rockit_abstraction_layer")
        |> render_node_view("abstraction_layer",
          values: %{{"gas_operation.operation", "value"} => modes}
        )
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|svg path[stroke="var(--color-info)"]|)
        |> Enum.map(&LazyHTML.attribute(&1, "d"))
        |> List.flatten()
      end

      assert thick.(%{}) == []
      # every domain UNDEFINED or Closed
      assert thick.(%{"gas_source_selection" => 0, "experiment" => 1}) == []

      # Parallel_Mode_GS1_Reactor_GS2_Exhaust, Reactor_line, Exhaust_via_vacuum_pump
      lit =
        thick.(%{"gas_source_selection" => 8, "experiment" => 2, "exhaust_and_analytics" => 2})

      # gas supply 1 to the reactor side, gas supply 2 to the exhaust
      assert "M300 72 H340 C410 72 410 150 480 150" in lit
      assert "M300 192 H340 C410 192 410 72 480 72" in lit
      refute "M300 72 H480" in lit
      # through the reactor, not past it, and on to the pump
      assert "M540 150 V80 H620 M720 80 H800 V150" in lit
      refute "M540 150 H800" in lit
      assert "M1440 72 H1500" in lit
      refute "M1160 150 H1500" in lit
    end

    test "the modes the drawing lights are modes of the node" do
      sys = node_context(load_node("rockit_abstraction_layer"), "gas_op_mode_system")

      assert Overview.modes() |> Map.keys() |> Enum.sort() ==
               Enum.sort(RockitGasRouting.domains())

      for {domain, modes} <- Overview.modes(), mode <- modes do
        members = HZB.Systems.View.member_info(sys, "operation", "value", domain)["members"]
        assert Map.has_key?(members, mode), "#{domain}: #{mode}"
      end
    end
  end
end
