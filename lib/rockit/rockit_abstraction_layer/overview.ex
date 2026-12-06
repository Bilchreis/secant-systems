defmodule HZB.Systems.RockitAbstractionLayer.Overview do
  @moduledoc """
  The gas operation of the ROCK-IT setup as one drawing, at the level of the
  abstraction layer: the three MFC groups with their mixtures on the left,
  and the way the operation modes (`gas_operation`, a `RockitGasRouting`)
  lead their gas: gas supply 1 and 2 to the reactor side or to the exhaust,
  through the reactor or past it, through the flow calibrator, and on to the
  pump, the ambient exhaust or the FTIR; below them the MS dilution and the
  FTIR dilution (1560 × 560).

  A group's box shows its total flow and its gases, and sets its preset
  (`HZB.Systems.GasMixture.preset_choice/1`) where the group has one.

  Every domain has a box with its current mode and a select that sets it.
  The sections a mode leads gas through are drawn thick and coloured
  (`lit/1`, after `Operation Modes_V2.csv` of the rock-it repository). Each
  domain lights its own part of the drawing, so a gap shows which domain
  still closes the way. Modes that only close (`Closed`, the leak tests) or
  that the table gives no valves for (`Leak test`, `Purge`, `Evacuation`)
  light nothing.

  The drawing knows the modes, not the valves: a domain whose valves do not
  match its mode reads `UNDEFINED` and lights nothing, and whether gas flows
  is up to the mixtures. `HZB.Systems.RockitHardware.Synoptic` shows the
  piping valve by valve.

  The roles are those of `RockitAbstractionLayer` (`gas_operation.operation`,
  `mfc_group_<n>.composition`); `at` puts them under another role path. The
  groups follow the node's configuration: group 1 is gas supply 1 (MFC 1 to
  4), group 2 gas supply 2 (MFC 5 to 8), group 3 the MS dilution (MFC 9).
  The FTIR dilution (MFC 10) is in no group, so it has no mixture here.
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [drawing_box: 1, readout: 1, runs?: 3]

  alias HZB.Systems.{GasMixture, View}

  # MFC group n: what it supplies, the top and the height of its box
  @groups [
    {1, "gas supply 1", 14, 116},
    {2, "gas supply 2", 134, 116},
    {3, "MS dilution", 310, 70}
  ]

  # domain: title, position of its box
  @domains [
    {"gas_source_selection", "Gas source selection", 320, 212},
    {"experiment", "Experiment", 592, 170},
    {"setup_commissioning", "Setup, commissioning", 842, 170},
    {"exhaust_and_analytics", "Exhaust and analytics", 1115, 250},
    {"dilution_ms_sample_chg", "Dilution MS, sample change", 320, 360},
    {"dilution_ftir", "Dilution FTIR", 320, 485}
  ]

  # the sections a mode can lead gas through, in the order drawn
  @sections [
    gs1_exhaust: "M300 72 H480",
    gs2_exhaust: "M300 192 H340 C410 192 410 72 480 72",
    gs1_reactor: "M300 72 H340 C410 72 410 150 480 150",
    gs2_reactor: "M300 192 H340 C410 192 410 150 480 150",
    exhaust: "M480 72 H500 V14 H1440 V72",
    to_experiment: "M480 150 H540",
    reactor: "M540 150 V80 H620 M720 80 H800 V150",
    bypass: "M540 150 H800",
    trunk_in: "M800 150 H846",
    straight: "M846 150 H984",
    calibrator: "M846 150 V96 H858 M972 96 H984 V150",
    trunk_out: "M984 150 H1160 M1030 150 V115 M1100 150 V115",
    pump: "M1160 150 C1230 150 1210 72 1280 72 H1440",
    pump_out: "M1440 72 H1500",
    vent: "M1160 150 H1500",
    ftir: "M1160 150 C1230 150 1210 228 1280 228 H1360",
    ftir_out: "M1360 228 H1390 M1450 228 H1500",
    ms_dilution: "M300 345 H1100 V150",
    # hops over the bypass line
    purge: "M300 345 H580 V165 A15 15 0 0 1 580 135 V80",
    ftir_dilution: "M218 470 H1360 V228"
  ]

  # the flow calibrator's loop, drawn dashed as in the hardware drawing
  @dashed [:calibrator]

  # the modes that light something, by domain (Operation Modes_V2.csv)
  @gs1_reactor ~w(Single_Mode_MFC_Group_1_GS1_Reactor_MFC Mix_Mode_GS1_GS2_Reactor
                  Parallel_Mode_GS1_Reactor_GS2_Exhaust)
  @gs1_exhaust ~w(Single_Mode_MFC_Group_1_GS1_Exhaust Mix_Mode_GS1_GS2_Exhaust
                  Parallel_Mode_GS1_Exhaust_GS2_Reactor)
  @gs2_reactor ~w(Single_Mode_MFC_Group_2_GS2_Reactor Mix_Mode_GS1_GS2_Reactor
                  Parallel_Mode_GS1_Exhaust_GS2_Reactor)
  @gs2_exhaust ~w(Single_Mode_MFC_Group_2_GS2_Exhaust Mix_Mode_GS1_GS2_Exhaust
                  Parallel_Mode_GS1_Reactor_GS2_Exhaust)
  @to_pump ~w(Exhaust_via_vacuum_pump MS_Pressure_regulated)
  # as the node spells them
  @calibration_reactor "Calibrabration_Mode_Reactor_line"
  @calibration_bypass "Calibrabration_Mode_Bypass_line"

  @doc "The roles the drawing shows, under `at`."
  def roles(at) do
    %{
      operation: View.role(at, "gas_operation.operation"),
      group: fn n -> View.role(at, "mfc_group_#{n}") end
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
    gs1_reactor = source in @gs1_reactor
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

        %{
          operation: roles.operation,
          groups:
            for {n, supplies, y, height} <- @groups do
              group = roles.group.(n)
              role = View.role(group, "composition")
              gases = indexes(GasMixture.gas_count(assigns.sys, role))
              preset? = present?(assigns.sys, View.role(group, "preset"))
              {n, supplies, y, height, role, gases, preset? && group}
            end,
          domains: @domains,
          # the lit sections last, so they are drawn over the others
          sections:
            @sections
            |> Enum.map(fn {id, d} -> {d, MapSet.member?(lit, id), id in @dashed} end)
            |> Enum.sort_by(&elem(&1, 1))
        }
      end)

    ~H"""
    <View.drawing viewbox="0 0 1560 560" min_width={1200}>
      <%!-- the sections; those a mode leads gas through thick and coloured --%>
      <path
        :for={{d, lit?, dashed?} <- @sections}
        d={d}
        fill="none"
        stroke-linejoin="round"
        {View.pipe_style(lit?, dashed?)}
      />
      <text x="516" y="32" font-size="13" fill="currentColor" opacity="0.7">Exhaust</text>
      <text x="670" y="142" font-size="13" text-anchor="middle" fill="currentColor" opacity="0.7">
        Bypass
      </text>

      <%!-- what the lines lead through --%>
      <g :for={
        {label, x, y, w, h} <- [
          {"Reactor", 620, 62, 100, 36},
          {"Flow calibrator", 858, 80, 114, 32},
          {"GC", 1008, 88, 44, 27},
          {"MS", 1078, 88, 44, 27},
          {"FTIR", 1390, 214, 60, 28}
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

      <%!-- the FTIR dilution's inlet (MFC 10, in no group) and the outlets --%>
      <path d="M8 454 H200 L218 470 L200 486 H8 Z" fill="none" stroke="currentColor" />
      <text x="13" y="475" font-size="14" fill="currentColor">
        Inert
        <tspan font-size="11" dx="3">FTIR dilution, MFC 10</tspan>
      </text>
      <g :for={{label, y} <- [{"Pump", 72}, {"Vent", 150}, {"Vent", 228}]}>
        <path d={"M1500 #{y - 16} V#{y + 16} L1540 #{y} Z"} fill="none" stroke="currentColor" />
        <text x="1497" y={y - 20} font-size="14" text-anchor="end" fill="currentColor">
          {label}
        </text>
      </g>

      <%!-- the MFC groups: total flow and mixture --%>
      <foreignObject
        :for={{n, supplies, y, height, role, gases, preset_at} <- @groups}
        overflow="visible"
        x="10"
        y={y}
        width="290"
        height={height}
      >
        <.drawing_box title={"MFC group #{n}"}>
          <:note>{supplies}</:note>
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
        :for={{domain, title, x, y} <- @domains}
        overflow="visible"
        x={x}
        y={y}
        width="230"
        height="62"
      >
        <.drawing_box title={title}>
          <b class="truncate" style="width: 100%;">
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

      <%!-- the module that sets the modes --%>
      <foreignObject overflow="visible" x="1115" y="490" width="230" height="46">
        <.drawing_box title="Gas operation">
          <.sv_status sys={@sys} role={@operation} key="drawing" />
          <.sv_command
            :if={runs?(@sys, @operation, "stop")}
            sys={@sys}
            role={@operation}
            command="stop"
            key="drawing"
          />
        </.drawing_box>
      </foreignObject>
    </View.drawing>
    """
  end

  # domain => the name of its current mode (value), nil when unknown
  defp current_modes(sys, operation) do
    Map.new(@domains, fn {domain, _title, _x, _y} ->
      {domain, View.enum_name(sys, operation, "value", domain)}
    end)
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
