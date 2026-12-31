defmodule HZB.Systems.NodebookTest do
  @moduledoc """
  The views of nodebook's device systems, against the sim node descriptions
  of nodebook (`test/fixtures/nodes/nodebook_*.json`): values live and
  recorded, the rows of optional parameters, and absent optional parts.
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.FlowCalibration.Deviation

  defp text(html), do: html |> LazyHTML.from_fragment() |> LazyHTML.text()

  describe "MassFlowController" do
    setup do: %{node: load_node("nodebook_gas_dosing")}

    test "shows the flow, gas, setpoint and calibration, live and recorded", %{node: node} do
      values = %{
        {"flow", "value"} => 12.5,
        {"flow", "target"} => 15.0,
        {"flow", "setpoint"} => 14.0,
        {"flow", "_gastype"} => "N2",
        {"flow", "status"} => [300, "ramping"]
      }

      for mode <- [:live, :historical] do
        html = render_node_view(node, "massflow_contr1_system", values: values, mode: mode)
        assert html =~ "12.5 mln/min"
        assert html =~ "14 mln/min" or html =~ "14.0 mln/min"
        assert text(html) =~ "N2"
        assert html =~ "Set flow"
        assert html =~ "Calibration"
      end
    end

    test "requires the flow's target", %{node: node} do
      sys = node_context(node, "massflow_contr1_system")
      assert "target" in sys.reads["flow"]
      assert sys.commands["flow"] == ["stop"]
    end
  end

  describe "PressureController, TemperatureController and the sensors" do
    test "show their readings" do
      node = load_node("nodebook_reactor_cell")

      html =
        render_node_view(node, "temperature_reg_system",
          values: %{{"temperature", "value"} => 251.5, {"temperature", "target"} => 300.0}
        )

      assert html =~ "251.5 °C"
      assert html =~ "Set temperature"

      html =
        render_node_view(node, "pressure_inlet_system", values: %{{"pressure", "value"} => 1.2})

      assert html =~ "1.2"

      html = render_node_view(load_node("nodebook_gas_dosing"), "backpress_contr1_system")
      assert html =~ "Set pressure"
    end
  end

  describe "GasFlowCalibrator" do
    test "offers go and shows pressure and temperature" do
      html =
        render_node_view(load_node("nodebook_gas_dosing"), "gasflow_calibrator_system",
          values: %{{"flow", "value"} => 99.0, {"flow", "_pressure"} => 101.3}
        )

      assert html =~ "99 ml/min" or html =~ "99.0 ml/min"
      assert html =~ "101.3 kPa"
      assert html =~ ~r/>\s*go\s*</i
      assert html =~ ~r/>\s*reset\s*</i
    end
  end

  describe "ValveManifold" do
    test "lists every valve of target with its state" do
      node = load_node("nodebook_gas_dosing")
      sys = node_context(node, "valve_controller_system")
      valves = HZB.Systems.View.struct_members(sys, "valves", "target")
      assert length(valves) > 10

      html =
        render_node_view(node, "valve_controller_system",
          values: %{{"valves", "value"} => Map.new(valves, &{&1, 1})}
        )

      for valve <- valves, do: assert(html =~ valve)
      # the actual state as a dot per valve
      open_dots = html |> LazyHTML.from_fragment() |> LazyHTML.query("svg [data-state=open]")
      assert Enum.count(open_dots) == length(valves)
    end
  end

  describe "GasRouting" do
    test "lists the domains with their modes" do
      html =
        render_node_view(load_node("nodebook_gas_operation"), "gas_op_mode_system",
          values: %{{"operation", "value"} => %{"experiment" => 2}}
        )

      assert html =~ "Experiment"
      assert text(html) =~ "Reactor_line"
      # the modes are set together, each domain a select of the form
      assert html =~ "Set modes"
      assert html =~ ~s(<select name="members[experiment]")
    end
  end

  describe "MassSpectrometer" do
    test "does not read the spectrum, but plots it against the mass" do
      sys = node_context(load_node("nodebook_gas_analysis"), "mass_spec_system")
      refute "value" in sys.reads["spectrum"]
      refute "_mass" in sys.reads["spectrum"]
      assert %SecantService.PlotDB.ArrayPlot{} = sys.plots["spectrum"]

      html =
        render_node_view(load_node("nodebook_gas_analysis"), "mass_spec_system",
          values: %{{"spectrum", "_vacuum_pressure"} => 1.0e-6}
        )

      assert html =~ "Scan settings"
    end
  end

  describe "GasChromatograph" do
    test "tabulates the compounds of the last run" do
      html =
        render_node_view(load_node("nodebook_uGC"), "gas_chromatograph_system",
          values: %{
            {"concentration", "value"} => [78.1, 20.9],
            {"concentration", "_peak_list"} => ["N2", "O2"]
          }
        )

      assert text(html) =~ "N2"
      assert html =~ "78.10 %"
      assert html =~ "20.90 %"
    end

    test "shows no table before the first run" do
      html = render_node_view(load_node("nodebook_uGC"), "gas_chromatograph_system")
      assert html =~ "No result yet."
    end
  end

  describe "FTIRGasAnalyzer" do
    test "shows concentrations and the spectrum section, without reading the spectrum" do
      node = load_node("nodebook_FTIR")
      sys = node_context(node, "ftir")
      refute "value" in Map.get(sys.reads, "spectrum", [])

      html =
        render_node_view(node, "ftir",
          values: %{
            {"concentration", "value"} => [400.0],
            {"concentration", "_gas_type"} => ["CO2"]
          }
        )

      assert text(html) =~ "CO2"
      assert html =~ "Spectrum"
      assert html =~ "Measure background"
    end

    test "leaves out the spectrum when the node has none" do
      node = node_without("nodebook_FTIR", "ftir", "spectrum")
      html = render_node_view(node, "ftir")
      refute html =~ "Spectrum"
      refute html =~ ~r/>\s*missing\s*</
    end
  end

  describe "SampleChanger" do
    test "shows each slot, the mounted sample and the robot" do
      html =
        render_node_view(load_node("nodebook_sample_changer"), "sample_changer",
          values: %{
            {"storage", "value"} => ["S1", "", "S3", "", "", ""],
            {"position", "value"} => "S2"
          }
        )

      assert html =~ "Slot 1"
      assert html =~ "Slot 6"
      assert text(html) =~ "S3"
      assert html =~ "Mount"
      assert html =~ "Robot"
    end

    test "leaves out the robot when the node has none" do
      node = node_without("nodebook_sample_changer", "sample_changer", "robot")
      html = render_node_view(node, "sample_changer")
      refute html =~ "Robot"
      refute html =~ ~r/>\s*missing\s*</
      # two stations instead of three
      assert html =~ ~s(viewBox="0 0 526 356")
    end

    test "the drawing has every slot, the mounted sample and the way between, live and recorded" do
      node = load_node("nodebook_sample_changer")

      values = %{
        {"storage", "value"} => ["S1", "", "S3", "", "", ""],
        {"position", "value"} => "S3",
        {"position", "status"} => [101, "holding sample"]
      }

      for mode <- [:live, :historical] do
        doc =
          node
          |> render_node_view("sample_changer", values: values, mode: mode)
          |> LazyHTML.from_fragment()

        drawing = LazyHTML.query(doc, ~s(svg[viewBox="0 0 786 356"]))

        slots = LazyHTML.query(drawing, ~s(foreignObject [role="list"] [role="listitem"]))

        assert slots |> Enum.flat_map(&LazyHTML.attribute(&1, "title")) == [
                 "Slot 1: S1",
                 "Slot 2: empty",
                 # the sample at the measurement position keeps its slot
                 "Slot 3: S3, at the measurement position",
                 "Slot 4: empty",
                 "Slot 5: empty",
                 "Slot 6: empty"
               ]

        [held, empty, mounted | _] = Enum.flat_map(slots, &LazyHTML.attribute(&1, "style"))
        assert held =~ "background-color"
        assert empty =~ "1px dashed"
        assert mounted =~ "2px dashed var(--color-info)"

        assert drawing |> LazyHTML.query("g > title") |> LazyHTML.text() =~
                 "Measurement position: S3"

        # the robot in the colour of its status, a box per station
        assert drawing |> LazyHTML.query(".sv-svg-state .sv-shape") |> Enum.count() == 3
        boxes = drawing |> LazyHTML.query("foreignObject .hzb-box") |> LazyHTML.text()
        for title <- ["Measurement position", "Robot", "Storage"], do: assert(boxes =~ title)
        assert boxes =~ "6 slots"
        # nothing on its way
        assert LazyHTML.query(drawing, ~s|path[stroke="var(--color-info)"]|) |> Enum.count() == 0
      end

      # a sample on its way: the way is drawn like an open pipe
      moving = Map.put(values, {"position", "status"}, [301, "mounting"])

      assert node
             |> render_node_view("sample_changer", values: moving)
             |> LazyHTML.from_fragment()
             |> LazyHTML.query(~s|svg path[stroke="var(--color-info)"][stroke-width="5"]|)
             |> Enum.count() == 1
    end

    test "the drawing without values has the slots the node describes, all empty" do
      doc =
        load_node("nodebook_sample_changer")
        |> render_node_view("sample_changer")
        |> LazyHTML.from_fragment()

      slots = LazyHTML.query(doc, ~s(svg foreignObject [role="list"] [role="listitem"]))
      assert Enum.count(slots) == 6
      assert doc |> LazyHTML.query("svg g > title") |> LazyHTML.text() =~ "nothing mounted"
    end

    test "a storage of any size: the rack scrolls, the drawing keeps its size" do
      slots = 40

      node =
        update_in(
          load_node("nodebook_sample_changer"),
          [:modules, Access.filter(&(&1.name == "storage")), Access.key(:parameters)],
          fn parameters ->
            Enum.map(parameters, fn
              %{name: "value"} = value ->
                %{value | datainfo: %{value.datainfo | "minlen" => slots, "maxlen" => slots}}

              other ->
                other
            end)
          end
        )

      long = String.duplicate("sample-", 6) <> "17"
      ids = List.replace_at(List.duplicate("", slots), 38, long)

      doc =
        node
        |> render_node_view("sample_changer",
          values: %{{"storage", "value"} => ids, {"position", "value"} => long}
        )
        |> LazyHTML.from_fragment()

      # as large as with six slots
      drawing = LazyHTML.query(doc, ~s(svg[viewBox="0 0 786 356"]))
      rack = LazyHTML.query(drawing, ~s(foreignObject [role="list"]))
      assert rack |> LazyHTML.attribute("style") |> hd() =~ "overflow-y: auto"
      assert rack |> LazyHTML.query(~s([role="listitem"])) |> Enum.count() == slots
      assert LazyHTML.text(drawing) =~ "40 slots"

      # a long ID is cut off in the holder, and whole in its tooltip
      holder = LazyHTML.query(drawing, "g > text")
      assert LazyHTML.text(holder) =~ "…"
      refute LazyHTML.text(holder) =~ long
      assert drawing |> LazyHTML.query("g > title") |> LazyHTML.text() =~ long
    end
  end

  describe "SampleChanger in a setup's drawing" do
    import Phoenix.Component, only: [sigil_H: 2]
    import Phoenix.LiveViewTest, only: [render_component: 2]

    alias HZB.Systems.SampleChanger

    @values %{
      {"storage", "value"} => ["S1", "", "S3", "", "", ""],
      {"position", "value"} => "S3",
      {"position", "status"} => [301, "mounting"]
    }

    defp render_setup(body, values \\ @values) do
      node = load_node("nodebook_sample_changer")

      render_component(SecantSystems.ViewCase.Body,
        id: "body",
        sys: node_context(node, "sample_changer", values: values),
        body: body
      )
      |> LazyHTML.from_fragment()
    end

    test "in a row: the boxes side by side, the way between them, no holder" do
      doc =
        render_setup(fn assigns ->
          ~H"""
          <svg><SampleChanger.figure sys={@sys} layout={:row} holder={false} /></svg>
          """
        end)

      sys = node_context(load_node("nodebook_sample_changer"), "sample_changer")
      assert SampleChanger.size(sys, nil, :row) == {1120, 106}
      assert SampleChanger.position_anchor(sys, nil, :row) == {125, 104}

      boxes =
        for fo <- LazyHTML.query(doc, "foreignObject[y='0']"),
            [x] = LazyHTML.attribute(fo, "x"),
            do: x

      # the measurement position, the robot, the rack and the storage
      assert Enum.sort_by(boxes, &String.to_integer/1) == ~w(0 280 560 870)

      # the slots in two columns, all six shown
      rack = LazyHTML.query(doc, ~s([role="list"]))
      assert rack |> LazyHTML.attribute("style") |> hd() =~ "repeat(2, "
      assert rack |> LazyHTML.query(~s([role="listitem"])) |> Enum.count() == 6

      # no pictures of the holder or the robot; the way, lit while moving
      assert LazyHTML.query(doc, "g > title") |> Enum.count() == 0
      assert LazyHTML.query(doc, ".sv-svg-state") |> Enum.count() == 0

      assert doc
             |> LazyHTML.query(
               ~s|path[d="M250 52 H280 M530 52 H560"][stroke="var(--color-info)"]|
             )
             |> Enum.count() == 1
    end

    test "two by two: the storage and its rack above, the measurement position and the robot below" do
      doc =
        render_setup(fn assigns ->
          ~H"""
          <svg><SampleChanger.figure sys={@sys} layout={:grid} holder={false} /></svg>
          """
        end)

      sys = node_context(load_node("nodebook_sample_changer"), "sample_changer")
      assert SampleChanger.size(sys, nil, :grid) == {530, 240}
      # the bottom left: where a setup's line starts
      assert SampleChanger.position_anchor(sys, nil, :grid) == {125, 240}

      places =
        for fo <- LazyHTML.query(doc, "foreignObject"),
            [x] = LazyHTML.attribute(fo, "x"),
            [y] = LazyHTML.attribute(fo, "y"),
            title = fo |> LazyHTML.query(".font-semibold") |> LazyHTML.text(),
            do: {title, x, y}

      assert Enum.sort(places) == [
               {"", "280", "0"},
               {"Measurement position", "0", "136"},
               {"Robot", "280", "136"},
               {"Storage", "0", "0"}
             ]

      # the slots in two columns; no pictures of the holder or the robot
      assert doc |> LazyHTML.query(~s([role="list"])) |> LazyHTML.attribute("style") |> hd() =~
               "repeat(2, "

      assert LazyHTML.query(doc, "g > title") |> Enum.count() == 0

      # the way down from the rack to the robot and on, lit while moving
      assert doc
             |> LazyHTML.query(
               ~s|path[d="M250 188 H280 M405 106 V136"][stroke="var(--color-info)"]|
             )
             |> Enum.count() == 1
    end

    test "stacked without the holder: the way ends at the measurement position's box" do
      doc =
        render_setup(fn assigns ->
          ~H"""
          <svg><SampleChanger.figure sys={@sys} holder={false} /></svg>
          """
        end)

      assert LazyHTML.query(doc, "g > title") |> LazyHTML.text() == "Robot"

      assert LazyHTML.query(doc, ~s|path[d="M125 216 V101 H341 M431 101 H526"]|) |> Enum.count() ==
               1
    end

    test "the holder: the sample's ID filled like a held slot, dashed with none" do
      holder = fn values ->
        render_setup(
          fn assigns -> ~H"<SampleChanger.holder sys={@sys} />" end,
          values
        )
        |> LazyHTML.query(~s([title^="Measurement position"]))
      end

      mounted = holder.(@values)
      assert LazyHTML.attribute(mounted, "title") == ["Measurement position: S3"]
      assert LazyHTML.text(mounted) =~ "S3"
      assert mounted |> LazyHTML.attribute("style") |> hd() =~ "background-color"

      empty = holder.(%{{"position", "value"} => ""})
      assert LazyHTML.attribute(empty, "title") == ["Measurement position: nothing mounted"]
      assert empty |> LazyHTML.attribute("style") |> hd() =~ "1px dashed"
    end
  end

  describe "GasMixture" do
    @value %{
      "gas_list" => ["H2", "CO", "CO2", "N2"],
      "composition" => [10.0, 0.0, 5.0, 85.0],
      "total_flow" => 100.0
    }

    test "tabulates the gases and plots the composition" do
      node = load_node("nodebook_abstraction_layer")
      sys = node_context(node, "MFC_group_1_system")
      # the gases stacked on one panel, the total flow on a second
      assert %SecantService.PlotDB.LinesPlot{panels: [_, _], traces: traces} =
               sys.plots["composition"]

      assert [%{stack: "gases"}, %{panel: 1}, %{panel: 1, setpoint?: true}] = traces

      html =
        render_node_view(node, "MFC_group_1_system",
          values: %{{"composition", "value"} => @value, {"preset", "value"} => 1}
        )

      assert text(html) =~ "CO2"
      assert html =~ "85 %" or html =~ "85.0 %"
      assert html =~ "Total flow"
      assert html =~ "Preset"

      # one form sets the fractions and the total flow together
      assert html =~ "Set mixture"
      assert html =~ ~s(name="members[composition.3]")
      assert html =~ ~s(name="members[total_flow]")
    end

    test "the preset select offers undefined, no_flow and the presets that were written" do
      node = load_node("nodebook_abstraction_layer")
      gases = ["H2", "CO", "CO2", "N2"]
      # every slot as the node starts it
      unwritten = %{
        "name" => "default preset name",
        "gas_list" => gases,
        "composition" => [100.0, 0.0, 0.0, 0.0],
        "total_flow" => 0.0
      }

      slots =
        for n <- 1..10, into: %{}, do: {"preset_#{String.pad_leading("#{n}", 2, "0")}", unwritten}

      presets =
        Map.merge(slots, %{
          "no_flow" => %{unwritten | "name" => "no flow"},
          "preset_02" => %{
            unwritten
            | "name" => "Reduction",
              "composition" => [10.0, 0.0, 5.0, 85.0],
              "total_flow" => 100.0
          },
          # written under the default name: still a preset
          "preset_07" => %{unwritten | "total_flow" => 12.5}
        })

      options = fn values ->
        render_node_view(node, "MFC_group_1_system", values: values)
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s(select[aria-label="Preset"] option))
        |> Enum.map(&{String.trim(LazyHTML.text(&1)), LazyHTML.attribute(&1, "selected") != []})
      end

      assert options.(%{{"preset", "_presets"} => presets, {"preset", "target"} => 2}) == [
               {"undefined", false},
               {"Reduction · 100 ml/min · H2 10 %, CO2 5 %, N2 85 % (preset_02)", true},
               {"preset_07 · 12.5 ml/min · H2 100 %", false},
               {"no flow · 0 ml/min (no_flow)", false}
             ]

      assert [{"undefined", true}, {"Reduction" <> _, false}, _, _] =
               options.(%{{"preset", "_presets"} => presets, {"preset", "target"} => 0})

      # no preset written, no_flow under the default name: both still there
      assert options.(%{
               {"preset", "_presets"} => Map.put(slots, "no_flow", unwritten),
               {"preset", "target"} => 99
             }) == [{"undefined", false}, {"no_flow · 0 ml/min", true}]

      # a written slot the target is not at any more can be left, not chosen
      assert [{"preset_03", true}, {"undefined", false}, {"no_flow" <> _, false}] =
               options.(%{
                 {"preset", "_presets"} => Map.put(slots, "no_flow", unwritten),
                 {"preset", "target"} => 3
               })

      # the presets not read yet: every member, as the node names it
      assert {"preset_01", false} in options.(%{{"preset", "target"} => 0})
    end

    test "leaves out the preset when the node has none" do
      node = node_without("nodebook_abstraction_layer", "MFC_group_1_system", "preset")

      html =
        render_node_view(node, "MFC_group_1_system",
          values: %{{"composition", "value"} => @value}
        )

      refute html =~ "Preset"
      refute html =~ ~r/>\s*missing\s*</
    end
  end

  describe "FlowCalibration" do
    # of the simulated ROCK-IT abstraction layer
    @result %{
      "device" => "massflow_contr5",
      "targets" => [5.0, 15.0, 25.0],
      "measurement" => [4.975090105527624, 15.044526999404068, 25.00247097469781],
      "forward_calib_coeff" => [0.013309770278291723, 0.9986225119022757],
      "inverse_calib_coeff" => [-0.013172958667806987, 1.0013690434585092]
    }
    # before the first run, and, with its device, during one
    @no_result %{
      "device" => "",
      "targets" => [],
      "measurement" => [],
      "forward_calib_coeff" => [0.0, 1.0],
      "inverse_calib_coeff" => [0.0, 1.0]
    }

    defp calibration(values, opts \\ []) do
      load_node("nodebook_abstraction_layer")
      |> render_node_view("calibration_system", [values: values] ++ opts)
      |> LazyHTML.from_fragment()
    end

    defp texts(doc, selector),
      do: doc |> LazyHTML.query(selector) |> Enum.map(&String.trim(LazyHTML.text(&1)))

    test "sets the next run: its device, targets, gas path, averaging and order" do
      doc =
        calibration(%{
          {"calibration", "_device"} => 4,
          {"calibration", "_targets"} => [5.0, 15.0],
          {"calibration", "_gas_path"} => 1
        })

      assert texts(doc, ~s(select[aria-label="Device"] option[selected])) == ["massflow_contr5"]
      assert "temperature_reg" in texts(doc, ~s(select[aria-label="Device"] option))
      assert texts(doc, ~s(select[aria-label="Gas path"] option[selected])) == ["bypass"]

      for label <- ["Targets", "Measurements per target", "Polynomial order"] do
        assert doc |> LazyHTML.query(~s(input[aria-label="#{label}"])) |> Enum.count() == 1
      end

      for command <- ~w(go stop) do
        assert doc
               |> LazyHTML.query(~s(input[name="command"][value="#{command}"]))
               |> Enum.count() == 1
      end
    end

    test "lists every target of the next run, however many, live and recorded" do
      for mode <- [:live, :historical] do
        targets = Enum.map(1..10, &(&1 * 2.5))
        doc = calibration(%{{"calibration", "_targets"} => targets}, mode: mode)
        assert LazyHTML.text(doc) =~ "2.5, 5.0, 7.5, 10.0, 12.5, 15.0, 17.5, 20.0, 22.5, 25.0"
      end
    end

    test "shows the measurement at each target and the coefficients, live and recorded" do
      for mode <- [:live, :historical] do
        doc = calibration(%{{"calibration", "value"} => @result}, mode: mode)

        assert texts(doc, "tbody td") == ~w(5.00 4.98 15.00 15.04 25.00 25.00)
        shown = LazyHTML.text(doc)
        assert shown =~ "massflow_contr5"
        assert doc |> LazyHTML.query(~s(input[value="_apply"])) |> Enum.count() == 1
        # more digits from the service that comes with the new design on
        assert shown =~ ~r/\[0\.0133\d+, 0\.99862\d+\]/
        assert shown =~ ~r/\[-0\.01317\d+, 1\.001369\]/

        # nothing to set or run in a recorded view
        assert doc |> LazyHTML.query("button[disabled]") |> Enum.count() ==
                 if(mode == :live, do: 0, else: doc |> LazyHTML.query("button") |> Enum.count())
      end
    end

    test "has no result to show or apply before the first run or during one" do
      for device <- ["", "massflow_contr5"] do
        doc = calibration(%{{"calibration", "value"} => %{@no_result | "device" => device}})
        assert doc |> LazyHTML.query(~s(table, input[value="_apply"])) |> Enum.count() == 0
        refute LazyHTML.text(doc) =~ "coefficients"
        refute LazyHTML.text(doc) =~ "missing"
      end
    end

    test "plots the deviation at each target and the fit, live and recorded" do
      for mode <- [:live, :historical] do
        plot =
          calibration(%{{"calibration", "value"} => @result}, mode: mode)
          |> LazyHTML.query(~s(svg[role="img"]))

        assert texts(plot, "circle title") ==
                 ["Target 5.0: -0.0249", "Target 15.0: +0.0445", "Target 25.0: +0.0025"]

        assert plot |> LazyHTML.query("[data-fit]") |> Enum.count() == 1
      end

      doc = calibration(%{{"calibration", "value"} => @no_result})
      assert doc |> LazyHTML.query(~s(svg[role="img"])) |> Enum.empty?()
      assert LazyHTML.text(doc) =~ "No result yet."
    end

    test "the plot has the points in its frame and the fit through them" do
      # exact: measured = 1 + 1.1 * target - 0.01 * target²
      measure = &(1 + 1.1 * &1 - 0.01 * &1 * &1)
      targets = [0.0, 10.0, 40.0]
      plot = Deviation.plot(targets, Enum.map(targets, measure), [1.0, 1.1, -0.01])

      line =
        for point <- String.split(plot.line, " ") do
          [x, y] = String.split(point, ",")
          {String.to_float(x), String.to_float(y)}
        end

      # 0, 10 and 40 of 40 are samples 0, 15 and 60 of the line
      assert for({x, y, _title} <- plot.points, do: {x, y}) ==
               for(n <- [0, 15, 60], do: Enum.at(line, n))

      assert Enum.all?(line, fn {x, y} -> x >= 74 and x <= 546 and y >= 14 and y <= 288 end)
      assert Enum.map(plot.x_ticks, &elem(&1, 1)) == ~w(0 10 20 30 40)
      assert "0" in Enum.map(plot.y_ticks, &elem(&1, 1))
    end

    test "the plot copes with one target, no deviation and no coefficients" do
      assert %{points: [_], line: nil} = Deviation.plot([5.0], [5.0], [])
      assert %{points: [_, _]} = Deviation.plot([5, 10], [5, 10], [0, 1])
      assert %{points: [_, _]} = Deviation.plot([5.0, 5.0], [4.0, 6.0], [0.0, 1.0])
      assert Deviation.plot([], [], [0.0, 1.0]) == nil
    end

    test "leaves out the settings a calibrator does not have" do
      # nodebook's plain Calibrator has no gas path; averaging and order are optional
      modules = %{
        "calibration" =>
          module("calibration",
            parameters: %{
              "value" =>
                struct_of(%{
                  "device" => string(),
                  "targets" => array_of(double()),
                  "measurement" => array_of(double()),
                  "forward_calib_coeff" => array_of(double()),
                  "inverse_calib_coeff" => array_of(double())
                }),
              "status" => status(),
              "_device" => enum(%{"mfc" => 0}, readonly: false),
              "_targets" => array_of(double(), readonly: false)
            },
            commands: ["go", "stop"]
          )
      }

      for mode <- [:live, :historical] do
        html =
          render_view(HZB.Systems.FlowCalibration, 0, modules,
            values: %{{"calibration", "value"} => @result},
            mode: mode
          )

        assert html =~ "Targets"
        refute html =~ "Gas path"
        refute html =~ "Measurements per target"
        refute html =~ "Polynomial order"
        refute html =~ "Apply to device"
        refute html =~ "missing"
      end
    end
  end

  defp node_without(name, local_name, role),
    do: name |> load_node() |> without_role(local_name, role)
end
