defmodule HZB.Systems.RockitAbstractionLayer.Overview do
  @moduledoc """
  The gas operation of the ROCK-IT setup as one drawing, at the level of the
  abstraction layer: the MFC groups with their mixtures on the left,
  and the way the operation modes (`gas_operation`, a `RockitGasRouting`)
  lead their gas: gas supply 1 and 2 to the reactor side or to the exhaust,
  through the reactor or past it, through the flow calibrator, and on to the
  pump, the ambient exhaust or the FTIR; below them the MS dilution and the
  FTIR dilution (1750 × 640).

  The reactor is a box on the reactor line, after the reactor cell of
  `HZB.Systems.RockitHardware.Synoptic`: the heater's temperature with its
  target, the temperature at the sample and the pressure in the reactor,
  those two with their trend (`heating`, `sample_temperature`,
  `reactor_pressure`, all optional); it has a row for each of them the
  setup has, and grows about the line. A setup with a sample changer
  (`sample_changer`, optional) has it two by two in the top right, above
  the drawing (`HZB.Systems.SampleChanger.figure/1`, `:grid`), the drawing
  higher by it, with a line from its measurement position down, over to
  the reactor and into it, which is where a mounted sample is: the holder
  with the sample (`HZB.Systems.SampleChanger.holder/1`) is at the top of
  the reactor's box.

  A setup with a gas analysis (`gas_analysis`, optional, each analyzer by
  itself) has the plots of its analyzers in the top left, above the
  drawing, one at a time (`HZB.Systems.RockitGasAnalysis.Plots`): as wide
  as the room left of the sample changer, or the drawing's width without
  one.

  A setup with a calibration (`calibration`, optional) has its box
  (`HZB.Systems.FlowCalibration.box/1`) under the flow calibrator, in the
  zone of the setup commissioning, whose modes a calibration sets.

  A group's box shows its total flow and its gases, and sets its preset
  (`HZB.Systems.GasMixture.preset_choice/1`) where the group has one.

  Every domain has a box with its current mode and a select that sets it;
  a mode's name too long for the box takes a second line, and the box grows
  by it into the room left below.
  The sections a mode leads gas through are drawn thick and coloured
  (`lit/1`, after `Operation Modes_V2.csv` of the rock-it repository). Each
  domain lights its own part of the drawing, so a gap shows which domain
  still closes the way. Modes that only close (`Closed`, the leak tests) or
  that the table gives no valves for (`Leak test`, `Purge`, `Evacuation`)
  light nothing.

  Every domain also has a colour: a faint zone behind the part of the
  drawing its modes are mostly responsible for (`View.zone/1`), and its box
  in the same colour. A line of one domain that passes through the part of
  another (the purge into the reactor loop, the dilutions into the analyzer
  lines) keeps its own colour there.

  The drawing knows the modes, not the valves: a domain whose valves do not
  match its mode reads `UNDEFINED` and lights nothing, and whether gas flows
  is up to the mixtures. `HZB.Systems.RockitHardware.Synoptic` shows the
  piping valve by valve.

  The roles are those of `RockitAbstractionLayer` (`gas_operation.operation`,
  `mfc_group_<n>.composition`, `heating.temperature`, ...); `at` puts them
  under another role path. The
  groups follow the node's configuration: group 1 is gas supply 1 (MFC 1 to
  4), group 2 gas supply 2 (MFC 5 to 8), group 3 the MS dilution (MFC 9),
  group 4 the FTIR dilution (MFC 10). Group 4 is optional: a setup without
  that MFC has no such group, and the drawing then shows the bare inlet of
  the FTIR dilution in its place.
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [drawing_box: 1, readout: 1, runs?: 3]

  alias HZB.Systems.{FlowCalibration, GasMixture, SampleChanger, View}
  alias HZB.Systems.RockitGasAnalysis.Plots

  # MFC group n: what it supplies (the title of its box, the group's name
  # beside it), the top and the height of its box
  # (a box is higher than what it holds in the type of the browsers tried,
  # and has room below it: another browser may set the type larger)
  @groups [
    {1, "Gas supply 1", 12, 126},
    {2, "Gas supply 2", 150, 126},
    {3, "MS dilution", 350, 80},
    {4, "FTIR dilution", 480, 80}
  ]

  # domain: title, position of its box (250 × 76, at least 16 free below it),
  # its colour and its zone: the part of the drawing it is mostly responsible
  # for, as rectangles. No blue, which is the colour of a lit line.
  @domains [
    {"gas_source_selection", "Gas source selection", 340, 240, "oklch(0.62 0.17 300)",
     [{328, 46, 270, 290}]},
    # the reactor and the bypass
    {"experiment", "Experiment", 666, 190, "oklch(0.64 0.17 35)", [{602, 20, 320, 262}]},
    {"setup_commissioning", "Setup, commissioning", 934, 190, "oklch(0.66 0.11 195)",
     [{928, 78, 262, 198}]},
    {"exhaust_and_analytics", "Exhaust and analytics", 1300, 268, "oklch(0.66 0.15 148)",
     [{1196, 46, 544, 308}]},
    # the dilution line to the MS, and the purge line up into the reactor loop
    {"dilution_ms_sample_chg", "Dilution MS, sample change", 340, 404, "oklch(0.64 0.18 352)",
     [{328, 376, 976, 28}, {328, 376, 270, 114}, {1276, 146, 28, 258}, {636, 76, 28, 328}]},
    # the inlet, the line and its way up to the FTIR
    {"dilution_ftir", "Dilution FTIR", 340, 534, "oklch(0.70 0.14 85)",
     [{328, 500, 1246, 40}, {328, 500, 270, 120}, {1546, 231, 28, 309}]}
  ]

  # the sections a mode can lead gas through, in the order drawn
  @sections [
    gs1_exhaust: "M320 75 H500",
    gs2_exhaust: "M320 213 H360 C430 213 430 75 500 75",
    gs1_reactor: "M320 75 H360 C430 75 430 160 500 160",
    gs2_reactor: "M320 213 H360 C430 213 430 160 500 160",
    exhaust: "M500 75 H520 V16 H1630 V75",
    to_experiment: "M500 160 H610",
    reactor: "M610 160 V90 H656 M906 90 H910 V160",
    bypass: "M610 160 H910",
    trunk_in: "M910 160 H936",
    straight: "M936 160 H1180",
    calibrator: "M936 160 V106 H990 M1126 106 H1180 V160",
    trunk_out: "M1180 160 H1330 M1222 160 V125 M1290 160 V125",
    pump: "M1330 160 C1400 160 1380 75 1450 75 H1630",
    pump_out: "M1630 75 H1690",
    vent: "M1330 160 H1690",
    ftir: "M1330 160 C1400 160 1380 245 1450 245 H1560",
    ftir_out: "M1560 245 H1590 M1650 245 H1690",
    ms_dilution: "M320 390 H1290 V160",
    # hops over the bypass line
    purge: "M320 390 H650 V175 A15 15 0 0 1 650 145 V90",
    ftir_dilution: "M320 520 H1560 V245"
  ]

  # The reactor's box, on the reactor line (y 90): its left edge and width,
  # the height of its title and of each of its rows; it grows with the rows
  # of the roles the setup has, about the line.
  @reactor_x 656
  @reactor_w 250
  @reactor_title 32
  @reactor_row 21
  # the row of the holder with the mounted sample
  @holder_row 28

  # The sample changer: two by two above the drawing, in the top right; the
  # room between its frame and the drawing, and the frame's right edge
  @changer_gap 34
  @changer_right 1736

  # The plots of the gas analysis: top left, above the drawing, as wide as
  # the room left of the sample changer; the box's left edge and height,
  # the room between it and the drawing and the sample changer, and the
  # height of the plot in it
  @plots_x 10
  @plots_h 290
  @plots_gap 20
  @plot_height 200

  # the line of the sample changer runs over to the reactor this high,
  # between the plots and the drawing
  @changer_line_y 0

  # The box of the calibration: left of and below that of the setup
  # commissioning, over the line of the MS dilution; and what it adds to that
  # domain's zone
  @calibration %{x: 676, y: 292, width: 506, height: 76}
  @calibration_domain "setup_commissioning"
  @calibration_zone [{668, 284, 522, 90}, {928, 260, 262, 40}]

  # the flow calibrator's loop, drawn dashed as in the hardware drawing
  @dashed [:calibrator]

  # the modes that light something, by domain (Operation Modes_V2.csv)
  @gs1_reactor ~w(Single_Mode_MFC_Group_1_GS1_Reactor Mix_Mode_GS1_GS2_Reactor
                  Parallel_Mode_GS1_Reactor_GS2_Exhaust)
  @gs1_exhaust ~w(Single_Mode_MFC_Group_1_GS1_Exhaust Mix_Mode_GS1_GS2_Exhaust
                  Parallel_Mode_GS1_Exhaust_GS2_Reactor)
  @gs2_reactor ~w(Single_Mode_MFC_Group_2_GS2_Reactor Mix_Mode_GS1_GS2_Reactor
                  Parallel_Mode_GS1_Exhaust_GS2_Reactor)
  @gs2_exhaust ~w(Single_Mode_MFC_Group_2_GS2_Exhaust Mix_Mode_GS1_GS2_Exhaust
                  Parallel_Mode_GS1_Reactor_GS2_Exhaust)
  # what nodes before 2026-12-23 call the first one, still in recorded data
  @gs1_reactor_before "Single_Mode_MFC_Group_1_GS1_Reactor_MFC"
  @to_pump ~w(Exhaust_via_vacuum_pump MS_Pressure_regulated)
  # as the node spells them
  @calibration_reactor "Calibrabration_Mode_Reactor_line"
  @calibration_bypass "Calibrabration_Mode_Bypass_line"

  @doc "The roles the drawing shows, under `at`."
  def roles(at) do
    %{
      operation: View.role(at, "gas_operation.operation"),
      group: fn n -> View.role(at, "mfc_group_#{n}") end,
      heater: View.role(at, "heating.temperature"),
      sample: View.role(at, "sample_temperature.temperature"),
      pressure: View.role(at, "reactor_pressure.pressure"),
      sample_changer: View.role(at, "sample_changer"),
      gas_analysis: View.role(at, "gas_analysis"),
      calibration: View.role(at, "calibration")
    }
  end

  @doc "The modes that light a section of the drawing, by domain."
  def modes do
    %{
      "gas_source_selection" =>
        Enum.uniq(@gs1_reactor ++ @gs1_exhaust ++ @gs2_reactor ++ @gs2_exhaust),
      "experiment" => ~w(Reactor_line Bypass_mode),
      "setup_commissioning" => [@calibration_reactor, @calibration_bypass],
      "exhaust_and_analytics" => @to_pump ++ ~w(Exhaust_ambient_pressure FTIR),
      "dilution_ms_sample_chg" => ~w(Dilution_MS Sample_Installation_purging),
      "dilution_ftir" => ~w(Dilution_FTIR)
    }
  end

  @doc """
  The sections of the drawing the modes lead gas through: `modes` maps each
  domain to the name of its mode (nil or absent: unknown).

  The gas source selection lights the way of each gas supply to the reactor
  side or to the exhaust, the experiment the reactor or the bypass, the
  exhaust the line from there to the outlet it opens, the dilutions their
  lines. The calibration modes of the setup commissioning lead through the
  flow calibrator to the ambient exhaust, by the reactor or the bypass as
  they are named.
  """
  def lit(modes) do
    source = modes["gas_source_selection"]
    experiment = modes["experiment"]
    commissioning = modes["setup_commissioning"]
    exhaust = modes["exhaust_and_analytics"]
    dilution_ms = modes["dilution_ms_sample_chg"]

    calibration = commissioning in [@calibration_reactor, @calibration_bypass]
    gs1_reactor = source in [@gs1_reactor_before | @gs1_reactor]
    gs2_reactor = source in @gs2_reactor
    gs1_exhaust = source in @gs1_exhaust
    gs2_exhaust = source in @gs2_exhaust
    pump = exhaust in @to_pump
    vent = exhaust == "Exhaust_ambient_pressure" or calibration
    ftir = exhaust == "FTIR"
    ftir_dilution = modes["dilution_ftir"] == "Dilution_FTIR"
    outlet = pump or vent or ftir

    for {section, true} <- [
          gs1_reactor: gs1_reactor,
          gs2_reactor: gs2_reactor,
          gs1_exhaust: gs1_exhaust,
          gs2_exhaust: gs2_exhaust,
          to_experiment: gs1_reactor or gs2_reactor,
          exhaust: gs1_exhaust or gs2_exhaust,
          reactor: experiment == "Reactor_line" or commissioning == @calibration_reactor,
          bypass: experiment == "Bypass_mode" or commissioning == @calibration_bypass,
          trunk_in: outlet,
          straight: outlet and not calibration,
          calibrator: calibration,
          trunk_out: outlet,
          pump: pump,
          pump_out: pump or gs1_exhaust or gs2_exhaust,
          vent: vent,
          ftir: ftir,
          ftir_out: ftir or ftir_dilution,
          ms_dilution: dilution_ms == "Dilution_MS",
          purge: dilution_ms == "Sample_Installation_purging",
          ftir_dilution: ftir_dilution
        ],
        into: MapSet.new(),
        do: section
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The drawing, scrolling sideways on narrow screens."
  def drawing(assigns) do
    roles = roles(assigns.at)

    assigns =
      View.derive(assigns, fn assigns ->
        lit = lit(current_modes(assigns.sys, roles.operation))

        reactor = reactor(assigns.sys, roles)
        plots = plots(assigns.sys, roles.gas_analysis, roles.sample_changer)
        changer = changer(assigns.sys, roles.sample_changer, reactor, plots)
        calibration? = present?(assigns.sys, View.role(roles.calibration, "calibration"))

        %{
          operation: roles.operation,
          r: roles,
          reactor: reactor,
          changer: changer,
          plots: plots,
          calibration: calibration? && @calibration,
          viewbox: viewbox(changer, plots),
          groups:
            for {n, supplies, y, height} <- @groups,
                group = roles.group.(n),
                role = View.role(group, "composition"),
                present?(assigns.sys, role) do
              gases = indexes(GasMixture.gas_count(assigns.sys, role))
              preset? = present?(assigns.sys, View.role(group, "preset"))
              {n, supplies, y, height, role, gases, preset? && group}
            end,
          # a setup without the FTIR dilution's MFC group: its bare inlet
          ftir_inlet: not present?(assigns.sys, View.role(roles.group.(4), "composition")),
          domains:
            for(
              {domain, title, x, y, colour, _rects} <- @domains,
              do: {domain, title, x, y, colour}
            ),
          zones:
            for {domain, _title, _x, _y, colour, rects} <- @domains do
              added =
                if calibration? and domain == @calibration_domain, do: @calibration_zone, else: []

              {colour, rects ++ added}
            end,
          # the lit sections last, so they are drawn over the others
          sections:
            @sections
            |> Enum.map(fn {id, d} -> {d, MapSet.member?(lit, id), id in @dashed} end)
            |> Enum.sort_by(&elem(&1, 1))
        }
      end)

    ~H"""
    <View.drawing viewbox={@viewbox} min_width={1300}>
      <%!-- the part of the drawing each domain is responsible for --%>
      <View.zone :for={{colour, rects} <- @zones} colour={colour} rects={rects} />
      <%!-- the sample changer's frame, and its line to the reactor, under the
            exhaust line it crosses --%>
      <g :if={@changer}>
        <rect
          x={@changer.x - 10}
          y={@changer.y - 12}
          width={@changer.width + 20}
          height={@changer.height + 26}
          fill="none"
          stroke="currentColor"
          stroke-dasharray="8 6"
          opacity="0.5"
        />
        <text
          x={@changer.x - 10}
          y={@changer.y - 20}
          font-size="14"
          fill="currentColor"
          opacity="0.7"
        >
          Sample changer
        </text>
        <path
          d={@changer.line}
          fill="none"
          stroke="currentColor"
          stroke-width="2"
          stroke-dasharray="2 6"
          stroke-linecap="round"
          opacity="0.6"
        />
        <path d={@changer.arrow} fill="currentColor" opacity="0.6" />
        <text
          x={@changer.label.x}
          y={@changer.label.y}
          font-size="12"
          text-anchor="middle"
          fill="currentColor"
          opacity="0.7"
        >
          sample
        </text>
      </g>

      <%!-- the sections; those a mode leads gas through thick and coloured --%>
      <path
        :for={{d, lit?, dashed?} <- @sections}
        d={d}
        fill="none"
        stroke-linejoin="round"
        {View.pipe_style(lit?, dashed?)}
      />
      <text x="536" y="34" font-size="13" fill="currentColor" opacity="0.7">Exhaust</text>
      <text x="760" y="178" font-size="13" text-anchor="middle" fill="currentColor" opacity="0.7">
        Bypass
      </text>

      <%!-- what the lines lead through --%>
      <g :for={
        {label, x, y, w, h} <- [
          {"Flow calibrator", 990, 90, 136, 32},
          {"GC", 1200, 98, 44, 27},
          {"MS", 1268, 98, 44, 27},
          {"FTIR", 1590, 231, 60, 28}
        ]
      }>
        <rect x={x} y={y} width={w} height={h} fill="var(--color-base-100)" stroke="currentColor" />
        <text
          x={x + w / 2}
          y={y + h / 2 + 5}
          font-size="13"
          text-anchor="middle"
          fill="currentColor"
        >
          {label}
        </text>
      </g>

      <%!-- the FTIR dilution's inlet, where it has no MFC group, and the outlets --%>
      <g :if={@ftir_inlet}>
        <path
          d="M10 504 H302 L320 520 L302 536 H10 Z"
          fill="var(--color-base-100)"
          stroke="currentColor"
        />
        <text x="16" y="525" font-size="14" fill="currentColor">
          Inert
          <tspan font-size="11" dx="3">FTIR dilution</tspan>
        </text>
      </g>
      <g :for={{label, y} <- [{"Pump", 75}, {"Vent", 160}, {"Vent", 245}]}>
        <path d={"M1690 #{y - 16} V#{y + 16} L1730 #{y} Z"} fill="none" stroke="currentColor" />
        <text x="1687" y={y - 20} font-size="14" text-anchor="end" fill="currentColor">
          {label}
        </text>
      </g>

      <%!-- the MFC groups: total flow and mixture --%>
      <foreignObject
        :for={{n, supplies, y, height, role, gases, preset_at} <- @groups}
        overflow="visible"
        x="10"
        y={y}
        width="310"
        height={height}
      >
        <.drawing_box title={supplies}>
          <:note>MFC group {n}</:note>
          <:status><.sv_status sys={@sys} role={role} key="drawing" /></:status>
          <b>
            <.readout
              sys={@sys}
              role={role}
              param="value"
              path="total_flow"
              key="drawing"
              digits={1}
              width={12}
            />
          </b>
          <GasMixture.preset_choice
            :if={preset_at}
            sys={@sys}
            at={preset_at}
            key="drawing"
            class="flex-1 min-w-0"
          />
          <%!-- a row per gas: its name and its fraction, each in a column --%>
          <div style="display: grid; grid-template-columns: max-content max-content; gap: 0 12px; width: 100%;">
            <div :for={index <- gases} style="display: contents;">
              <.sv_value
                sys={@sys}
                role={role}
                param="value"
                path={"gas_list.#{index}"}
                key="drawing"
                class="font-semibold"
              />
              <.readout
                sys={@sys}
                role={role}
                param="value"
                path={"composition.#{index}"}
                key="drawing"
                digits={1}
                width={7}
              />
            </div>
          </div>
        </.drawing_box>
      </foreignObject>

      <%!-- the domains: the mode now, and the select that sets it --%>
      <foreignObject
        :for={{domain, title, x, y, colour} <- @domains}
        overflow="visible"
        x={x}
        y={y}
        width="250"
        height="76"
      >
        <.drawing_box title={title} tint={colour}>
          <%!-- a long name takes a second line --%>
          <b style="width: 100%; overflow-wrap: anywhere;">
            <.sv_value sys={@sys} role={@operation} param="value" path={domain} key="drawing" />
          </b>
          <.sv_choice
            sys={@sys}
            role={@operation}
            param="target"
            path={domain}
            key="drawing"
            label={"#{title}: mode"}
            class="w-full"
          />
        </.drawing_box>
      </foreignObject>

      <%!-- the reactor: its heating, the sample's temperature, the pressure in
            it, and the sample the changer has mounted --%>
      <foreignObject
        overflow="visible"
        x={@reactor.x}
        y={@reactor.y}
        width={@reactor.width}
        height={@reactor.height}
      >
        <.drawing_box title="Reactor">
          <:status :if={@reactor.heater?}>
            <.sv_status sys={@sys} role={@r.heater} key="drawing" />
          </:status>
          <div
            :if={@reactor.rows?}
            style="display: grid; grid-template-columns: max-content max-content minmax(0, 1fr); gap: 3px 6px; align-items: center; width: 100%;"
          >
            <%!-- the sample the changer has mounted: it is in the reactor --%>
            <div :if={@changer} style="grid-column: 1 / 4; min-width: 0;">
              <SampleChanger.holder sys={@sys} at={@r.sample_changer} />
            </div>
            <div :if={@reactor.heater?} style="display: contents;">
              <span>Heater</span>
              <b><.readout
                sys={@sys}
                role={@r.heater}
                param="value"
                key="drawing"
                digits={1}
                width={9}
              /></b>
              <.sv_input sys={@sys} role={@r.heater} param="target" key="drawing" />
            </div>
            <div :if={@reactor.sample?} style="display: contents;">
              <span>Sample</span>
              <.readout sys={@sys} role={@r.sample} param="value" key="drawing" digits={1} width={9} />
              <.sv_sparkline sys={@sys} role={@r.sample} height={16} />
            </div>
            <div :if={@reactor.pressure?} style="display: contents;">
              <span>Pressure</span>
              <.readout
                sys={@sys}
                role={@r.pressure}
                param="value"
                key="drawing"
                digits={3}
                width={9}
              />
              <.sv_sparkline sys={@sys} role={@r.pressure} height={16} />
            </div>
          </div>
        </.drawing_box>
      </foreignObject>

      <%!-- the calibration, under the flow calibrator --%>
      <foreignObject
        :if={@calibration}
        overflow="visible"
        x={@calibration.x}
        y={@calibration.y}
        width={@calibration.width}
        height={@calibration.height}
      >
        <FlowCalibration.box sys={@sys} at={@r.calibration} />
      </foreignObject>

      <%!-- the plots of the gas analysis, one at a time --%>
      <foreignObject
        :if={@plots}
        overflow="visible"
        x={@plots.x}
        y={@plots.y}
        width={@plots.width}
        height={@plots.height}
      >
        <div xmlns="http://www.w3.org/1999/xhtml" style="height: 100%;">
          <.live_component
            module={Plots}
            id={@plots.id}
            sys={@sys}
            at={@plots.at}
            height={@plots.plot_height}
          />
        </div>
      </foreignObject>

      <%!-- the sample changer --%>
      <SampleChanger.figure
        :if={@changer}
        sys={@sys}
        at={@r.sample_changer}
        x={@changer.x}
        y={@changer.y}
        layout={:grid}
        holder={false}
      />

      <%!-- the module that sets the modes --%>
      <foreignObject overflow="visible" x="1430" y="556" width="300" height="58">
        <.drawing_box title="Gas operation">
          <:status>
            <.sv_command
              :if={runs?(@sys, @operation, "stop")}
              sys={@sys}
              role={@operation}
              command="stop"
              key="drawing"
            />
          </:status>
          <.sv_status sys={@sys} role={@operation} key="drawing" />
        </.drawing_box>
      </foreignObject>
    </View.drawing>
    """
  end

  # The reactor's box: about the reactor line, as high as the rows of the
  # roles the setup has (with none, just its title).
  defp reactor(sys, roles) do
    heater? = present?(sys, roles.heater)
    sample? = present?(sys, roles.sample)
    pressure? = present?(sys, roles.pressure)
    mounted? = present?(sys, View.role(roles.sample_changer, "position"))

    height =
      @reactor_title + if(mounted?, do: @holder_row, else: 0) +
        @reactor_row * Enum.count([heater?, sample?, pressure?], & &1)

    %{
      x: @reactor_x,
      y: 90 - div(height, 2),
      width: @reactor_w,
      height: height,
      heater?: heater?,
      sample?: sample?,
      pressure?: pressure?,
      rows?: heater? or sample? or pressure? or mounted?
    }
  end

  # Where the sample changer at `at` is drawn, above the drawing with its
  # measurement position over the reactor, and its line down into the
  # reactor's box; nil without one. Beside the plots, its top is theirs.
  defp changer(sys, at, reactor, plots) do
    if present?(sys, View.role(at, "position")) do
      {width, height} = SampleChanger.size(sys, at, :grid)
      {anchor_x, anchor_y} = SampleChanger.position_anchor(sys, at, :grid)
      x = changer_x(width)
      line_x = x + anchor_x
      reactor_x = reactor.x + div(reactor.width, 2)
      # the frame's lower edge, its boxes grown, @changer_gap above the
      # drawing; or its label as high as the plots' top
      y = if plots, do: plots.y + 28, else: -@changer_gap - 14 - height

      %{
        x: x,
        y: y,
        width: width,
        height: height,
        position: View.role(at, "position"),
        # down from the measurement position, over to the reactor's middle
        # and down into it
        line: "M#{line_x} #{y + anchor_y} V#{@changer_line_y} H#{reactor_x} V#{reactor.y - 12}",
        arrow: "M#{reactor_x} #{reactor.y - 2} l-6 -12 h12 Z",
        label: %{x: div(line_x + reactor_x, 2), y: @changer_line_y - 6}
      }
    end
  end

  # Where the plots of the gas analysis at `at` are, above the drawing; nil
  # without any analyzer that has one.
  defp plots(sys, at, changer_at) do
    if Enum.any?(Plots.roles(at), &present?(sys, &1)) do
      right =
        if present?(sys, View.role(changer_at, "position")),
          do: changer_x(elem(SampleChanger.size(sys, changer_at, :grid), 0)) - 10 - @plots_gap,
          else: @changer_right

      %{
        x: @plots_x,
        y: -@plots_gap - @plots_h,
        width: right - @plots_x,
        height: @plots_h,
        plot_height: @plot_height,
        at: at,
        id: dom_id(sys, [:gas_analysis_plots, at])
      }
    end
  end

  # the left edge of the sample changer `width` wide, its frame at the right
  defp changer_x(width), do: @changer_right - 10 - width

  # the drawing's coordinates: higher by the sample changer and the plots
  # above it, where there are any
  defp viewbox(nil, nil), do: "0 0 1750 640"

  defp viewbox(changer, plots) do
    top =
      [changer && changer.y - 40, plots && plots.y - 12]
      |> Enum.reject(&is_nil/1)
      |> Enum.min()

    "0 #{top} 1750 #{640 - top}"
  end

  # domain => the name of its current mode (value), nil when unknown
  defp current_modes(sys, operation) do
    Map.new(@domains, fn {domain, _title, _x, _y, _colour, _rects} ->
      {domain, View.enum_name(sys, operation, "value", domain)}
    end)
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
