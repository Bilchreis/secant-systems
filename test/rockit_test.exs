defmodule HZB.Systems.RockitTest do
  @moduledoc """
  The views of ROCK-IT's systems, against the sim node descriptions of the
  rock-it deployment (`test/fixtures/nodes/rockit_*.json`): systems of
  systems resolved through their subsystems, live and recorded.
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.{RockitGasRouting, RockitValveManifold}
  alias HZB.Systems.RockitAbstractionLayer.Overview

  # the abstraction layer's drawing, higher where there is a sample changer
  @overview ~s(svg[viewBox*=" 1750 "])

  defp text(html), do: html |> LazyHTML.from_fragment() |> LazyHTML.text()
  defp text_of(node), do: node |> LazyHTML.text() |> String.trim()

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

    test "the gas of an MFC is a coloured select, with the reported one if it is another" do
      values = %{
        {"mfc_1.flow", "_gastype_select"} => 6,
        {"mfc_1.flow", "_gastype"} => "N2",
        {"mfc_2.flow", "_gastype_select"} => 1,
        {"mfc_2.flow", "_gastype"} => "CO",
        {"mfc_3.flow", "_gastype_select"} => 1,
        {"mfc_3.flow", "_gastype"} => {:error, "CommunicationFailed", "no reply"}
      }

      for mode <- [:live, :historical] do
        selects =
          load_node("rockit_gas_dosing")
          |> render_node_view("gas_dosing", values: values, mode: mode)
          |> LazyHTML.from_fragment()
          |> LazyHTML.query(~s|td:has(select[aria-label$=": gas"])|)

        assert Enum.count(selects) == 10
        [first, second, third | _] = Enum.to_list(selects)

        for {cell, chosen, reported} <- [{first, "N2", []}, {second, "H2", ["CO"]}] do
          assert cell |> LazyHTML.query("option[selected]") |> text_of() == chosen
          assert cell |> LazyHTML.query("span.text-warning") |> Enum.map(&text_of/1) == reported

          assert cell |> LazyHTML.query("select[disabled]") |> Enum.count() ==
                   if(mode == :live, do: 0, else: 1)
        end

        # the controller's gas could not be read
        assert third |> LazyHTML.query("span.text-warning") |> text_of() =~ "CommunicationFailed"

        # each gas in its own colour
        [one, other] =
          Enum.map(
            [first, second],
            &LazyHTML.attribute(LazyHTML.query(&1, ".sv-coloured"), "class")
          )

        refute one == other
      end
    end

    test "every analyzer's panel is directly in the one grid of the gas analysis" do
      doc =
        load_node("rockit_gas_analysis")
        |> render_node_view("gas_analysis")
        |> LazyHTML.from_fragment()

      assert doc |> LazyHTML.query(".sv-grid") |> Enum.count() == 1
      assert doc |> LazyHTML.query(".sv-grid > .sv-panel") |> Enum.count() == 4
    end

    test "a gas dosing without the FTIR dilution's MFC leaves its row out, live and recorded" do
      node = without_role(load_node("rockit_gas_dosing"), "gas_dosing", "mfc_10")
      assert {:ok, _definition, _match} = match_node_view(node, "gas_dosing")

      for mode <- [:live, :historical] do
        html = render_node_view(node, "gas_dosing", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        assert html =~ "MFC 9"
        refute html =~ "MFC 10"
      end

      # any other MFC is required
      refute match?(
               {:ok, _definition, _match},
               match_node_view(
                 without_role(load_node("rockit_gas_dosing"), "gas_dosing", "mfc_9"),
                 "gas_dosing"
               )
             )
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

    test "a setup with a sample changer has it in the drawing, and its sample in the reactor cell" do
      node = load_node("rockit_hardware_sample_changer")

      name =
        Enum.find(SecantService.Systems.entries(node), &(&1.system == "RockitHardware")).local_name

      values = %{
        {"sample_changer.storage", "value"} => ["S1", "S2", "", "", "", ""],
        {"sample_changer.position", "value"} => "S2"
      }

      for mode <- [:live, :historical] do
        html = render_node_view(node, name, values: values, mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, ~s(svg[viewBox="0 0 2000 870"]))

        assert LazyHTML.text(drawing) =~ "Sample changer"

        assert drawing
               |> LazyHTML.query(~s(foreignObject [role="list"] [role="listitem"]))
               |> Enum.flat_map(&LazyHTML.attribute(&1, "title")) ==
                 ["Slot 1: S1", "Slot 2: S2, at the measurement position"] ++
                   for(n <- 3..6, do: "Slot #{n}: empty")

        # as far right as it goes, with a line from its measurement position
        # to the reactor temperature's box
        assert LazyHTML.query(drawing, ~s|g[transform="translate(1214 88)"]|) |> Enum.count() == 1
        assert LazyHTML.query(drawing, ~s|path[d="M1339 408 V468 H1192"]|) |> Enum.count() == 1

        # that box has the holder with the sample, and the room for it; the
        # changer's figure is without it
        [reactor] =
          drawing
          |> LazyHTML.query(~s|foreignObject[y="377"][height="150"] .hzb-box|)
          |> Enum.to_list()

        assert LazyHTML.text(reactor) =~ "Reactor temperature"

        assert reactor
               |> LazyHTML.query(~s([title="Measurement position: S2"]))
               |> LazyHTML.text() =~ "S2"

        refute drawing |> LazyHTML.query("g > title") |> LazyHTML.text() =~ "Measurement position"

        # and its panel is on its own page
        assert doc |> LazyHTML.query("#view-page-sample-changer") |> LazyHTML.text() =~
                 "Next sample"
      end

      # the three analyzers, the valves and switches, and the robot
      assert node
             |> render_node_view(name)
             |> LazyHTML.from_fragment()
             |> LazyHTML.query(~s(svg[viewBox="0 0 2000 870"] [data-state]))
             |> Enum.count() == 31
    end

    test "a setup without a sample changer has none in the drawing" do
      for node <- [
            load_node("rockit_hardware"),
            "rockit_hardware_sample_changer"
            |> load_node()
            |> then(fn node ->
              name =
                Enum.find(SecantService.Systems.entries(node), &(&1.system == "RockitHardware")).local_name

              without_role(node, name, "sample_changer")
            end)
          ] do
        name =
          Enum.find(SecantService.Systems.entries(node), &(&1.system == "RockitHardware")).local_name

        html = render_node_view(node, name)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, ~s(svg[viewBox="0 0 2000 870"]))

        refute LazyHTML.text(drawing) =~ "Sample changer"
        assert LazyHTML.query(drawing, ~s([role="list"])) |> Enum.count() == 0
        refute LazyHTML.text(doc) =~ "Next sample"

        # the reactor temperature's box as it is without a sample to name
        [reactor] =
          drawing
          |> LazyHTML.query(~s|foreignObject[y="392"][height="126"] .hzb-box|)
          |> Enum.to_list()

        assert LazyHTML.text(reactor) =~ "Sample:"
        assert reactor |> LazyHTML.query(~s([title^="Measurement position"])) |> Enum.count() == 0
      end
    end

    test "a setup without the FTIR dilution's MFC has its place empty, its line as ever" do
      with_mfc = load_node("rockit_hardware_sample_changer")
      without_mfc = without_role(with_mfc, "gas_dosing", "mfc_10")

      for mode <- [:live, :historical] do
        html = render_node_view(without_mfc, "hardware_layer", mode: mode)
        refute html =~ ~r/>\s*missing\s*</

        drawing =
          html |> LazyHTML.from_fragment() |> LazyHTML.query(~s(svg[viewBox="0 0 2000 870"]))

        boxes = drawing |> LazyHTML.query("foreignObject .hzb-box") |> LazyHTML.text()
        assert boxes =~ "MFC 9"
        refute boxes =~ "MFC 10"

        # a dashed frame where the MFC's box would be
        assert LazyHTML.query(drawing, ~s|rect[x="245"][y="789"][stroke-dasharray]|)
               |> Enum.count() == 1

        assert LazyHTML.text(drawing) =~ "no MFC 10"
        # the inlet and the valves are the valve terminal's
        assert LazyHTML.text(drawing) =~ "FTIR dilution"
        for valve <- ~w(V10_1 V10_2), do: assert(LazyHTML.text(drawing) =~ valve)
      end

      drawing =
        with_mfc
        |> render_node_view("hardware_layer")
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s(svg[viewBox="0 0 2000 870"]))

      assert drawing |> LazyHTML.query("foreignObject .hzb-box") |> LazyHTML.text() =~ "MFC 10"
      refute LazyHTML.text(drawing) =~ "no MFC"
    end

    test "the gas analysis page is the view of the gas analysis, with all its plots" do
      for mode <- [:live, :historical] do
        page =
          load_node("rockit_hardware_sample_changer")
          |> render_node_view("hardware_layer", mode: mode)
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("#view-page-gas-analysis")

        assert page |> LazyHTML.query(~s([id^="history-svplot-"])) |> Enum.count() == 4
      end
    end

    test "the gas dosing page has the plots of its own view" do
      node = load_node("rockit_hardware_sample_changer")

      for mode <- [:live, :historical] do
        page =
          node
          |> render_node_view("hardware_layer", mode: mode)
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("#view-page-gas-dosing")

        # two back pressures and the flow calibrator
        assert page |> LazyHTML.query(~s([id^="history-svplot-"])) |> Enum.count() == 3

        assert page
               |> LazyHTML.query(~s([aria-label="MFC 1: gas"]))
               |> LazyHTML.attribute("data-question") == ["Set the gas of MFC 1 to %{option}?"]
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

    test "shows the modes, the three mixtures and the calibration" do
      html =
        render_node_view(load_node("rockit_abstraction_layer"), "abstraction_layer",
          values: %{{"gas_operation.operation", "value"} => %{"experiment" => 3}}
        )

      assert text(html) =~ "Bypass_mode"
      assert html =~ "MFC group 3"

      # one calibration for all groups
      doc = LazyHTML.from_fragment(html)
      titles = doc |> LazyHTML.query("h3") |> Enum.map(&LazyHTML.text/1)
      assert Enum.count(titles, &(&1 =~ "Calibration")) == 1

      assert doc
             |> LazyHTML.query(~s(select[aria-label="Device"] option))
             |> Enum.map(&String.trim(LazyHTML.text(&1)))
             |> Enum.reject(&(&1 == "—")) ==
               Enum.map(1..8, &"massflow_contr#{&1}") ++ ["temperature_reg"]
    end

    test "the drawing has the calibration under the flow calibrator, live and recorded" do
      values = %{
        {"calibration.calibration", "status"} => [300, "massflow_contr5: target 15 (2 of 3)"],
        {"calibration.calibration", "_device"} => 4,
        {"calibration.calibration", "_gas_path"} => 1,
        {"calibration.calibration", "_targets"} => Enum.map(1..10, &(&1 * 2.5))
      }

      for mode <- [:live, :historical] do
        [box] =
          load_node("rockit_abstraction_layer")
          |> render_node_view("abstraction_layer", values: values, mode: mode)
          |> LazyHTML.from_fragment()
          |> LazyHTML.query(~s|#{@overview} foreignObject[x="676"][y="292"] .hzb-box|)
          |> Enum.to_list()

        assert LazyHTML.text(box) =~ "massflow_contr5: target 15 (2 of 3)"
        # every target, however many
        assert LazyHTML.text(box) =~ "2.5, 5.0, 7.5, 10.0, 12.5, 15.0, 17.5, 20.0, 22.5, 25.0"

        for {label, chosen} <- [{"device", "massflow_contr5"}, {"gas path", "bypass"}] do
          assert box
                 |> LazyHTML.query(
                   ~s(select[aria-label="Calibration: #{label}"] option[selected])
                 )
                 |> LazyHTML.text()
                 |> String.trim() == chosen
        end

        # to run it, not to apply its result, which only the panel shows
        assert box
               |> LazyHTML.query(~s(input[name="command"]))
               |> LazyHTML.attribute("value") == ~w(go stop)

        assert box |> LazyHTML.query("button[disabled]") |> Enum.count() ==
                 if(mode == :live, do: 0, else: 3)
      end
    end

    test "the calibration has a view of its own, live and recorded" do
      node = load_node("rockit_abstraction_layer_reactor")

      assert {:ok, HZB.Systems.RockitFlowCalibration, _match} =
               match_node_view(node, "calibration_system")

      values = %{
        {"calibration", "_gas_path"} => 1,
        {"calibration", "value"} => %{
          "device" => "massflow_contr5",
          "targets" => [5.0, 15.0, 25.0],
          "measurement" => [4.98, 15.04, 25.0],
          "forward_calib_coeff" => [0.013, 0.9986],
          "inverse_calib_coeff" => [-0.013, 1.0014]
        }
      }

      for mode <- [:live, :historical] do
        doc =
          node
          |> render_node_view("calibration_system", values: values, mode: mode)
          |> LazyHTML.from_fragment()

        assert doc
               |> LazyHTML.query(~s(select[aria-label="Gas path"] option[selected]))
               |> LazyHTML.text()
               |> String.trim() == "bypass"

        assert doc
               |> LazyHTML.query(~s(input[name="command"]))
               |> LazyHTML.attribute("value")
               |> Enum.sort() == ~w(_apply go stop)

        assert doc |> LazyHTML.query(~s(svg[role="img"] circle)) |> Enum.count() == 3
      end
    end

    test "a node from before the one calibration still has its view, without it" do
      node =
        without_role(load_node("rockit_abstraction_layer"), "abstraction_layer", "calibration")

      assert {:ok, _definition, _match} = match_node_view(node, "abstraction_layer")

      for mode <- [:live, :historical] do
        html = render_node_view(node, "abstraction_layer", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        titles = doc |> LazyHTML.query("h3") |> LazyHTML.text()
        assert titles =~ "MFC group 3"
        refute titles =~ "Calibration"
        # nor its box, nor the zone behind it
        drawing = LazyHTML.query(doc, @overview)
        assert drawing |> LazyHTML.query(~s|foreignObject[x="676"]|) |> Enum.count() == 0
        assert drawing |> LazyHTML.query(~s|g > rect[x="668"]|) |> Enum.count() == 0
      end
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

        drawing = LazyHTML.query(doc, @overview)
        shown = LazyHTML.text(drawing)

        for n <- 1..3, do: assert(shown =~ "MFC group #{n}")

        # a group's box is titled with what it supplies, its name beside that
        for {y, supplies} <- [{12, "Gas supply 1"}, {150, "Gas supply 2"}, {350, "MS dilution"}] do
          title =
            drawing
            |> LazyHTML.query(~s|foreignObject[x="10"][y="#{y}"] .hzb-box span.font-semibold|)
            |> Enum.at(0)

          assert LazyHTML.text(title) == supplies
        end

        assert shown =~ "120.0 ml/min"
        assert shown =~ "CO2"
        assert shown =~ "25.0 %"
        assert shown =~ "Bypass_mode"

        # a select per domain, to set its mode, per group, to set its preset,
        # and the calibration's device and gas path; none of them in a
        # recorded view
        selects = LazyHTML.query(drawing, "foreignObject select")
        assert Enum.count(selects) == length(RockitGasRouting.domains()) + 3 + 2

        assert drawing
               |> LazyHTML.query(~s(foreignObject select[aria-label="Preset"]))
               |> Enum.count() == 3

        assert drawing |> LazyHTML.query("foreignObject select[disabled]") |> Enum.count() ==
                 if(mode == :live, do: 0, else: Enum.count(selects))
      end
    end

    test "a setup with the FTIR dilution's MFC group has its box, panels and line" do
      node = load_node("rockit_abstraction_layer_ftir_dilution")

      values = %{
        {"mfc_group_4.composition", "value"} => %{
          "gas_list" => ["H2"],
          "composition" => [100.0],
          "total_flow" => 50.0
        }
      }

      for mode <- [:live, :historical] do
        html = render_node_view(node, "abstraction_layer", values: values, mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, @overview)

        # the group's box, where its line starts
        box = LazyHTML.query(drawing, ~s|foreignObject[x="10"][y="480"] .hzb-box|)

        assert box |> LazyHTML.query("span.font-semibold") |> Enum.at(0) |> LazyHTML.text() ==
                 "FTIR dilution"

        assert LazyHTML.text(box) =~ "MFC group 4"
        assert LazyHTML.text(box) =~ "50.0 ml/min"
        assert LazyHTML.text(box) =~ "100.0 %"
        assert LazyHTML.query(drawing, ~s|path[d="M320 520 H1560 V245"]|) |> Enum.count() == 1
        # and not the bare inlet
        assert LazyHTML.query(drawing, ~s|path[d^="M10 504"]|) |> Enum.count() == 0
        refute LazyHTML.text(drawing) =~ "Inert"

        # its mixture with the others'
        panels = doc |> LazyHTML.query("h3") |> LazyHTML.text()
        assert panels =~ "MFC group 4"
      end
    end

    test "a setup without the FTIR dilution's MFC group has the bare inlet in its place" do
      for node <- [
            # a node without the MFC, and one that has left the group out
            load_node("rockit_abstraction_layer"),
            "rockit_abstraction_layer_ftir_dilution"
            |> load_node()
            |> without_role("abstraction_layer", "mfc_group_4")
          ],
          mode <- [:live, :historical] do
        assert {:ok, _definition, _match} = match_node_view(node, "abstraction_layer")
        html = render_node_view(node, "abstraction_layer", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, @overview)

        assert LazyHTML.query(drawing, ~s|foreignObject[x="10"] .hzb-box|) |> Enum.count() == 3
        refute LazyHTML.text(drawing) =~ "MFC group 4"
        # the inlet ends where the line starts
        assert LazyHTML.query(drawing, ~s|path[d="M10 504 H302 L320 520 L302 536 H10 Z"]|)
               |> Enum.count() == 1

        assert LazyHTML.text(drawing) =~ "FTIR dilution"
        assert LazyHTML.query(drawing, ~s|path[d="M320 520 H1560 V245"]|) |> Enum.count() == 1

        panels = doc |> LazyHTML.query("h3") |> LazyHTML.text()
        assert panels =~ "MFC group 3"
        refute panels =~ "group 4"
      end

      # the first three groups are required
      refute match?(
               {:ok, _definition, _match},
               match_node_view(
                 without_role(
                   load_node("rockit_abstraction_layer"),
                   "abstraction_layer",
                   "mfc_group_3"
                 ),
                 "abstraction_layer"
               )
             )
    end

    test "the drawing has a row per gas of each group, as many as the node gives it" do
      doc =
        load_node("rockit_abstraction_layer")
        |> render_node_view("abstraction_layer")
        |> LazyHTML.from_fragment()

      gases = LazyHTML.query(doc, ~s(svg foreignObject[x="10"] div[style*="grid"] > div))
      # four gases in groups 1 and 2, one in group 3 (the MS dilution)
      assert Enum.count(gases) == 9
    end

    test "the drawing has the reactor's readings and, above it, the sample changer, live and recorded" do
      node = load_node("rockit_abstraction_layer_reactor")

      values = %{
        {"heating.temperature", "value"} => 251.5,
        {"heating.temperature", "target"} => 300.0,
        {"sample_temperature.temperature", "value"} => 249.0,
        {"reactor_pressure.pressure", "value"} => 1.25,
        {"sample_changer.storage", "value"} => ["S1", "S2", "", "", "", ""],
        {"sample_changer.position", "value"} => "S2"
      }

      for mode <- [:live, :historical] do
        html = render_node_view(node, "abstraction_layer", values: values, mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, @overview)

        # higher by the sample changer and the plots above it
        assert [viewbox] = drawing |> Enum.at(0) |> LazyHTML.attribute("viewBox")
        assert viewbox == "0 -322 1750 962"

        # the reactor's box on the reactor line, as high as its rows
        [reactor] =
          drawing
          |> LazyHTML.query(~s|foreignObject[x="656"][y="29"][height="123"] .hzb-box|)
          |> Enum.to_list()

        shown = LazyHTML.text(reactor)
        assert shown =~ "Reactor"
        assert shown =~ "251.5 °C"
        assert shown =~ "249.0 °C"
        assert shown =~ "1.250 bar"
        # the holder with the sample: it is in the reactor, not in the changer
        assert reactor
               |> LazyHTML.query(~s([title="Measurement position: S2"]))
               |> LazyHTML.text() =~ "S2"

        refute drawing |> LazyHTML.query("g > title") |> LazyHTML.text() =~ "Measurement position"

        # its heater's target, set from the drawing in a live view only
        assert reactor
               |> LazyHTML.query(~s|input[name="value"]:not([disabled])|)
               |> Enum.count() == if(mode == :live, do: 1, else: 0)

        # the sample changer two by two in the top right, and a line from its
        # measurement position down, over to the reactor and into its box
        assert LazyHTML.text(drawing) =~ "Sample changer"

        assert drawing
               |> LazyHTML.query(~s(foreignObject [role="list"] [role="listitem"]))
               |> Enum.flat_map(&LazyHTML.attribute(&1, "title")) ==
                 ["Slot 1: S1", "Slot 2: S2, at the measurement position"] ++
                   for(n <- 3..6, do: "Slot #{n}: empty")

        assert LazyHTML.query(drawing, ~s|g[transform="translate(1196 -282)"]|) |> Enum.count() ==
                 1

        assert LazyHTML.query(drawing, ~s|path[d="M1321 -42 V0 H781 V17"]|) |> Enum.count() == 1

        # their panels on pages of their own
        assert tabs(doc) == ["Overview", "MFC groups", "Reactor", "Sample changer"]
        reactor = doc |> LazyHTML.query("#view-page-reactor") |> LazyHTML.text()
        assert reactor =~ "Heating"
        assert reactor =~ "Sample temperature"
        assert reactor =~ "Reactor pressure"

        assert doc |> LazyHTML.query("#view-page-sample-changer") |> LazyHTML.text() =~
                 "Next sample"
      end
    end

    test "a sample changer with some of its parts shows those on its page" do
      for {name, layer, changer} <- [
            {"rockit_abstraction_layer_reactor", "abstraction_layer", "sample_changer"},
            {"rockit_hardware_sample_changer", "hardware_layer", "sample_changer"}
          ],
          mode <- [:live, :historical] do
        page =
          load_node(name)
          |> without_role(changer, "position")
          |> render_node_view(layer, mode: mode)
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("#view-page-sample-changer")
          |> LazyHTML.text()

        assert page =~ "Storage"
        assert page =~ "Load"
      end
    end

    test "a setup without the reactor's parts or the sample changer leaves them out" do
      # without the gas analysis too, which has the drawing higher by its plots
      node =
        "rockit_abstraction_layer_reactor"
        |> load_node()
        |> without_role("abstraction_layer", "gas_analysis")

      without = fn roles ->
        Enum.reduce(roles, node, &without_role(&2, "abstraction_layer", &1))
      end

      parts = ~w(heating sample_temperature reactor_pressure sample_changer)

      for {node, height, part} <- [
            # a node without a sample changer, and one that has left them all out
            {load_node("rockit_abstraction_layer"), 95, "Reactor"},
            {without.(parts), 32, nil},
            {without.(["sample_changer"]), 95, "Reactor"},
            {without.(~w(heating sample_temperature reactor_pressure)), 60, "Sample changer"}
          ],
          mode <- [:live, :historical] do
        assert {:ok, _definition, _match} = match_node_view(node, "abstraction_layer")
        html = render_node_view(node, "abstraction_layer", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        doc = LazyHTML.from_fragment(html)
        drawing = LazyHTML.query(doc, @overview)

        changer? = part == "Sample changer"
        [viewbox] = drawing |> Enum.at(0) |> LazyHTML.attribute("viewBox")
        assert viewbox == "0 0 1750 640" or changer?
        assert LazyHTML.text(drawing) =~ "Sample changer" == changer?

        [reactor] =
          drawing
          |> LazyHTML.query(~s|foreignObject[x="656"][height="#{height}"] .hzb-box|)
          |> Enum.to_list()

        assert LazyHTML.text(reactor) =~ "Reactor"
        # the reactor's rows only where it has its parts
        assert LazyHTML.text(reactor) =~ "Heater" == (part == "Reactor")

        # the pages of those the setup has
        assert tabs(doc) == ["Overview", "MFC groups"] ++ List.wrap(part)
      end

      # without the heater only: no target to set, the rest as ever
      reactor =
        without.(["heating"])
        |> render_node_view("abstraction_layer")
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s|#{@overview} foreignObject[x="656"] .hzb-box|)

      refute LazyHTML.text(reactor) =~ "Heater"
      assert LazyHTML.text(reactor) =~ "Pressure"
      assert LazyHTML.query(reactor, "input") |> Enum.count() == 0
    end

    test "the gas analysis' plots, one at a time, in the top left, live and recorded" do
      node = load_node("rockit_abstraction_layer_reactor")

      for mode <- [:live, :historical] do
        html = render_node_view(node, "abstraction_layer", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        drawing = html |> LazyHTML.from_fragment() |> LazyHTML.query(@overview)

        [box] =
          drawing
          |> LazyHTML.query(~s|foreignObject[x="10"][y="-310"][width="1156"][height="290"]|)
          |> Enum.to_list()

        # a tab for each analyzer's plot, the first one shown, and only it
        assert box
               |> LazyHTML.query(~s([aria-label="Gas analysis plot"] [role="tab"]))
               |> Enum.map(&String.trim(LazyHTML.text(&1))) ==
                 ["MS", "GC", "FTIR", "FTIR spectrum"]

        assert box
               |> LazyHTML.query(~s([aria-label="Gas analysis plot"] [aria-selected="true"]))
               |> LazyHTML.text()
               |> String.trim() == "MS"

        assert [shown] = box |> LazyHTML.query("[data-plot]") |> LazyHTML.attribute("data-plot")
        assert shown == "ms"
        assert box |> LazyHTML.query(~s([id^="history-svplot-"])) |> Enum.count() == 1
      end
    end

    test "the gas analysis' plots: only the analyzers the setup has, and none without any" do
      node = load_node("rockit_abstraction_layer_reactor")

      tabs = fn node ->
        node
        |> render_node_view("abstraction_layer")
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s(#{@overview} [aria-label="Gas analysis plot"] [role="tab"]))
        |> Enum.map(&String.trim(LazyHTML.text(&1)))
      end

      # without the FTIR, then without the gas analysis
      without_ftir = without_role(node, "gas_analysis_system", "ftir")
      assert {:ok, _definition, _match} = match_node_view(without_ftir, "abstraction_layer")
      assert tabs.(without_ftir) == ["MS", "GC"]

      # without the sample changer, as wide as the drawing
      assert node
             |> without_role("abstraction_layer", "sample_changer")
             |> render_node_view("abstraction_layer")
             |> LazyHTML.from_fragment()
             |> LazyHTML.query(~s|#{@overview} foreignObject[x="10"][width="1726"]|)
             |> Enum.count() == 1

      without = without_role(node, "abstraction_layer", "gas_analysis")
      assert {:ok, _definition, _match} = match_node_view(without, "abstraction_layer")
      assert tabs.(without) == []
      refute without |> render_node_view("abstraction_layer") =~ "Gas analysis"
    end

    test "the gas analysis' plots: a tab shows its plot, while the setup has it" do
      alias HZB.Systems.RockitGasAnalysis.Plots

      node = load_node("rockit_abstraction_layer_reactor")
      sys = node_context(node, "abstraction_layer")
      {:ok, socket} = Plots.mount(%Phoenix.LiveView.Socket{})
      {:ok, socket} = Plots.update(%{id: "plots", sys: sys, at: "gas_analysis"}, socket)
      assert elem(socket.assigns.shown, 0) == "ms"

      {:noreply, socket} = Plots.handle_event("show", %{"plot" => "ftir_spectrum"}, socket)

      assert socket.assigns.shown ==
               {"ftir_spectrum", "FTIR spectrum", "FTIR: spectrum", "gas_analysis.ftir.spectrum"}

      # the setup loses the FTIR: the first plot it has
      without =
        node_context(without_role(node, "gas_analysis_system", "ftir"), "abstraction_layer")

      {:ok, socket} = Plots.update(%{id: "plots", sys: without, at: "gas_analysis"}, socket)
      assert elem(socket.assigns.shown, 0) == "ms"

      # an unknown tab: the first
      {:noreply, socket} = Plots.handle_event("show", %{"plot" => "nmr"}, socket)
      assert elem(socket.assigns.shown, 0) == "ms"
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
      assert "M320 75 H360 C430 75 430 160 500 160" in lit
      assert "M320 213 H360 C430 213 430 75 500 75" in lit
      refute "M320 75 H500" in lit
      # through the reactor, not past it, and on to the pump
      assert "M610 160 V90 H656 M906 90 H910 V160" in lit
      refute "M610 160 H910" in lit
      assert "M1630 75 H1690" in lit
      refute "M1330 160 H1690" in lit
    end

    test "every domain has a zone of the drawing and its box in one colour" do
      doc =
        load_node("rockit_abstraction_layer")
        |> render_node_view("abstraction_layer")
        |> LazyHTML.from_fragment()

      drawing = LazyHTML.query(doc, @overview)

      zones =
        drawing
        |> LazyHTML.query("svg > g[opacity][fill]")
        |> Enum.flat_map(&LazyHTML.attribute(&1, "fill"))

      tints =
        drawing
        |> LazyHTML.query("foreignObject .hzb-box[style]")
        |> Enum.flat_map(&LazyHTML.attribute(&1, "style"))
        |> Enum.filter(&String.starts_with?(&1, "--hzb-tint: "))
        |> Enum.map(&String.replace_prefix(&1, "--hzb-tint: ", ""))

      # six domains, six colours, the same for the zones and the boxes
      assert length(zones) == length(RockitGasRouting.domains())
      assert Enum.uniq(zones) == zones
      assert tints == zones

      # the boxes of the groups, of the reactor, of the calibration and of the
      # module have none
      assert drawing |> LazyHTML.query("foreignObject .hzb-box") |> Enum.count() ==
               length(zones) + 6
    end

    test "a mode's name too long for its box takes another line, not the box's border" do
      html =
        load_node("rockit_abstraction_layer")
        |> render_node_view("abstraction_layer",
          values: %{{"gas_operation.operation", "value"} => %{"dilution_ms_sample_chg" => 3}}
        )

      doc = LazyHTML.from_fragment(html)
      assert LazyHTML.text(doc) =~ "Leak_testing_reactor_after_sample_installation_purging"

      modes =
        LazyHTML.query(doc, ~s(svg foreignObject .hzb-box b[style*="overflow-wrap: anywhere"]))

      assert Enum.count(modes) == length(RockitGasRouting.domains())
      assert LazyHTML.query(doc, "svg foreignObject .hzb-box b.truncate") |> Enum.count() == 0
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

  # the titles of a view's pages
  defp tabs(doc),
    do: doc |> LazyHTML.query("#view-tabs a") |> Enum.map(&String.trim(LazyHTML.text(&1)))
end
