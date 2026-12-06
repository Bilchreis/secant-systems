defmodule HZB.Systems.RockitHardware.Synoptic do
  @moduledoc """
  The piping of the ROCK-IT setup as one drawing, after the user interface
  mockup ("User Interface_V2"): the ten gas lines with their valves and
  MFCs, the switches, the reactor cell, the back pressure controllers, the
  flow calibrator and the analyzers, in the mockup's coordinates
  (2000 × 870).

  Valves and switches are `sv_svg_state` groups on the valve terminal's
  `target`: a valve shows its requested state and a click switches it. A
  switch does not open or close but routes: it is drawn neutral, with the
  ports its current position connects drawn solid and those of its other
  position faint; its tooltip names the route, and a click switches it. The pipe
  sections open from a gas inlet to an outlet
  (`HZB.Systems.RockitHardware.Piping`, from the terminal's `value`) are
  drawn thick and coloured, whether or not gas flows, and each switch shows
  the ports it connects now. Device boxes hold the usual widgets in a
  `foreignObject`; the pressures and temperatures also show their trend
  over the last ten minutes (`sv_sparkline`), the controllers with their
  target. The analyzers show their status, with a spinner while they are
  busy; their settings are in the panels below the drawing.

  The roles are those of `RockitHardware` (`gas_dosing.mfc_1.flow`, ...);
  `at` puts them under another role path. Which back pressure controller
  sits where follows `Operation Modes_V2.csv`: PIC 1 (`back_pressure_1`)
  regulates the reactor, PIC 2 (`back_pressure_2`) the line before the
  vacuum pump.
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  alias HZB.Systems.RockitHardware.Piping
  alias HZB.Systems.View

  import HZB.Systems.View, only: [readout: 1]

  # MFC n: row centre y, inlet label, its small print
  @rows [
    {1, 45, "Inert", "Purge/Dilution"},
    {2, 125, "Inert", "Tracer"},
    {3, 207, "Reaction gas 1", nil},
    {4, 287, "Reaction gas 2", nil},
    {5, 393, "Inert", "Purge/Dilution"},
    {6, 473, "Inert", "Tracer"},
    {7, 553, "Reaction gas 1", nil},
    {8, 635, "Reaction gas 2", nil},
    {9, 741, "Inert", "MS dilution"},
    {10, 821, "Inert", "FTIR dilution"}
  ]

  # valve: centre, :h(orizontal) or :v(ertical), purpose (Operation Modes_V2.csv)
  @valves [
    {"V1_1", 181, 45, :h, "GS1 inert purge/dilution"},
    {"V2_1", 181, 125, :h, "GS1 inert tracer"},
    {"V3_1", 181, 207, :h, "GS1 reaction gas 1"},
    {"V4_1", 181, 287, :h, "GS1 reaction gas 2"},
    {"V5_1", 181, 393, :h, "GS2 inert purge/dilution"},
    {"V6_1", 181, 473, :h, "GS2 inert tracer"},
    {"V7_1", 181, 553, :h, "GS2 reaction gas 1"},
    {"V8_1", 181, 635, :h, "GS2 reaction gas 2"},
    {"V9_1", 181, 741, :h, "Inert purge/dilution MS"},
    {"V10_1", 181, 821, :h, "Inert dilution FTIR"},
    {"V3_2", 542, 207, :h, "GS1 reaction gas 1"},
    {"V4_2", 542, 287, :h, "GS1 reaction gas 2"},
    {"V7_2", 542, 553, :h, "GS2 reaction gas 1"},
    {"V8_2", 542, 635, :h, "GS2 reaction gas 2"},
    {"V0_1", 730, 380, :v, "Exhaust after switch 2"},
    {"V0_2", 916, 220, :v, "Evacuation reactor loop"},
    {"V9_2", 850, 380, :v, "Inert purge/dilution MS"},
    {"V9_3", 1425, 690, :v, "Inert purge/dilution MS"},
    {"V10_2", 1532, 742, :v, "Inert dilution FTIR"},
    {"V0_3", 1572, 515, :h, "Exhaust vacuum pump"},
    {"V0_4", 1572, 567, :h, "Exhaust ambient"}
  ]

  # switch: centre, :way4 (circle) or :way3 (three triangles), purpose, label position
  @switches [
    {"Switch1", 657, 500, :way3, "3-way, mix/parallel", {675, 505}},
    {"Switch2", 783, 635, :way4, "Switch GS1/GS2", {795, 680}},
    {"Switch3", 916, 635, :way4, "Reactor bypass", {945, 612}},
    {"Switch4", 916, 315, :way4, "Reactor loop purge/evacuation", {945, 292}},
    {"Switch5", 1277, 635, :way4, "Volume calibrator", {1305, 612}},
    {"Switch6", 1505, 635, :way3, "3-way FTIR", {1522, 640}}
  ]

  # the flow calibrator's sections, drawn dashed as in the mockup
  @dashed ~w(s5_cal cal_s5)

  @doc "The roles the drawing shows, under `at`."
  def roles(at) do
    role = &View.role(at, &1)

    %{
      valves: role.("gas_dosing.valves.valves"),
      mfc: fn n -> role.("gas_dosing.mfc_#{n}.flow") end,
      pic_reactor: role.("gas_dosing.back_pressure_1.pressure"),
      pic_pump: role.("gas_dosing.back_pressure_2.pressure"),
      calibrator: role.("gas_dosing.flow_calibrator.flow"),
      heater: role.("reactor_cell.heating.temperature"),
      sample: role.("reactor_cell.sample_temperature.temperature"),
      inlet: role.("reactor_cell.inlet_pressure.pressure"),
      outlet: role.("reactor_cell.outlet_pressure.pressure"),
      ms: role.("gas_analysis.mass_spectrometer.spectrum"),
      gc: role.("gas_analysis.gas_chromatograph.concentration"),
      ftir: role.("gas_analysis.ftir.concentration")
    }
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The drawing, scrolling sideways on narrow screens."
  def drawing(assigns) do
    roles = roles(assigns.at)

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          r: roles,
          mfcs: for({n, y, gas, note} <- @rows, do: {n, y, gas, note, roles.mfc.(n)}),
          valves: @valves,
          switches: @switches,
          pipes: for({id, _a, _b, _kind, d} <- Piping.edges(), d != nil, do: {id, d}),
          dashed: @dashed,
          open: Piping.open(assigns.sys, roles.valves),
          connections: connections(assigns.sys, roles.valves),
          routes: routes(assigns.sys, roles.valves),
          open_sides: open_sides(assigns.sys, roles.valves)
        }
      end)

    ~H"""
    <div class="overflow-x-auto rounded-box border bg-base-100 p-3">
      <style>
        .rk-box form { display: inline-flex; gap: 2px; margin: 0; }
        .rk-box input { width: 6.5em; padding: 0 4px; height: 1.6em; font-size: 11px; }
        .rk-box button { height: 1.6em; min-height: 0; padding: 0 6px; font-size: 11px; }
        .rk-busy { display: none; transform-box: fill-box; transform-origin: center; }
        .rk-label { transition: transform 0.2s ease; }
        [data-state="busy"] > .rk-busy { display: inline; animation: rk-spin 1s linear infinite; }
        [data-state="busy"] > .rk-label { transform: translateX(-8px); }
        @keyframes rk-spin { to { transform: rotate(360deg); } }
        @media (prefers-reduced-motion: reduce) {
          [data-state="busy"] > .rk-busy { animation-duration: 4s; }
        }
      </style>
      <svg viewBox="0 0 2000 870" style="min-width: 1400px; width: 100%;" font-size="16">
        <%!-- heating box --%>
        <rect
          x="877"
          y="596"
          width="720"
          height="239"
          fill="none"
          stroke="currentColor"
          stroke-dasharray="8 6"
          opacity="0.5"
        />
        <text x="1597" y="855" font-size="14" text-anchor="end" fill="currentColor" opacity="0.7">
          Heating box
        </text>

        <%!-- pipes; the sections open from an inlet to an outlet thick and coloured --%>
        <path
          :for={{id, d} <- @pipes}
          d={d}
          fill="none"
          stroke-linejoin="round"
          {pipe_style(MapSet.member?(@open, id), id in @dashed)}
        />

        <%!-- inlets and outlets --%>
        <g :for={{_n, y, gas, note, _role} <- @mfcs}>
          <path
            d={"M8 #{y - 16} H128 L146 #{y} L128 #{y + 16} H8 Z"}
            fill="none"
            stroke="currentColor"
          />
          <text x="13" y={y + 5} font-size="14" fill="currentColor">
            {gas}
            <tspan :if={note} font-size="10" dx="3">{note}</tspan>
          </text>
          <path d={"M146 #{y} H154 M208 #{y} H245"} stroke="currentColor" stroke-width="2" />
        </g>
        <g :for={{label, y} <- [{"Pump", 515}, {"Vent", 567}, {"Vent", 687}]}>
          <path
            d={"M1935 #{y - 16} V#{y + 16} L1975 #{y} Z"}
            fill="none"
            stroke="currentColor"
          />
          <text x="1932" y={y - 20} font-size="14" text-anchor="end" fill="currentColor">
            {label}
          </text>
        </g>

        <%!-- valves and switches --%>
        <.sv_svg_state
          :for={{name, x, y, dir, purpose} <- @valves}
          sys={@sys}
          role={@r.valves}
          param="target"
          path={name}
          key="drawing"
          label={"#{name}: #{purpose}"}
        >
          <title>{name}: {purpose}</title>
          <path d={valve_path(x, y, dir)} class="sv-shape" stroke="currentColor" />
          <text {valve_label(x, y, dir)} font-size="14" fill="currentColor">{label(name)}</text>
        </.sv_svg_state>
        <.sv_svg_state
          :for={{name, x, y, kind, purpose, {lx, ly}} <- @switches}
          sys={@sys}
          role={@r.valves}
          param="target"
          path={name}
          key="drawing"
          label={"#{label(name)} (#{purpose}): #{@routes[name] || "position unknown"}"}
        >
          <title>
            {label(name)} ({purpose}): {@routes[name] || "position unknown"}. Click to switch.
          </title>
          <circle
            :if={kind == :way4}
            cx={x}
            cy={y}
            r="25"
            fill="var(--color-base-100)"
            stroke="currentColor"
          />
          <path
            :for={side <- [:left, :up, :down]}
            :if={kind == :way3}
            d={triangle(x, y, side)}
            fill={
              if(side in Map.get(@open_sides, name, []),
                do: "var(--color-st-idle-fill, var(--color-st-idle))",
                else: "var(--color-base-100)"
              )
            }
            stroke="currentColor"
          />
          <text x={lx} y={ly} font-size="14" fill="currentColor">{label(name)}</text>
        </.sv_svg_state>

        <%!-- the switches route: what each connects now (its value), and,
             faint, what its other position would connect --%>
        <path
          :for={{name, pair, d, active?} <- @connections}
          d={d}
          fill="none"
          pointer-events="none"
          {switch_style(active?, MapSet.member?(@open, {:switch, name, pair}))}
        />

        <%!-- the MFCs --%>
        <foreignObject
          :for={{n, y, _gas, _note, role} <- @mfcs}
          overflow="visible"
          x="245"
          y={y - 32}
          width="250"
          height="66"
        >
          <.box title={"MFC #{n}"}>
            <:note><.sv_value sys={@sys} role={role} param="_gastype" key="drawing" /></:note>
            <:status><.sv_status sys={@sys} role={role} key="drawing" /></:status>
            <b><.readout sys={@sys} role={role} param="value" key="drawing" digits={1} width={12} /></b>
            <.sv_input sys={@sys} role={role} param="target" key="drawing" />
          </.box>
        </foreignObject>

        <%!-- the reactor cell --%>
        <foreignObject overflow="visible" x="970" y="327" width="210" height="50">
          <.box title="Reactor in">
            <.readout sys={@sys} role={@r.inlet} param="value" key="drawing" digits={3} width={9} />
            <.trend sys={@sys} role={@r.inlet} />
          </.box>
        </foreignObject>
        <foreignObject overflow="visible" x="970" y="392" width="210" height="126">
          <.box title="Reactor temperature">
            <:status><.sv_status sys={@sys} role={@r.heater} key="drawing" /></:status>
            <b><.readout sys={@sys} role={@r.heater} param="value" key="drawing" digits={1} width={9} /></b>
            <.sv_input sys={@sys} role={@r.heater} param="target" key="drawing" />
            <.trend sys={@sys} role={@r.heater} row />
            <span>Sample:
            <.readout sys={@sys} role={@r.sample} param="value" key="drawing" digits={1} width={9} /></span>
            <.trend sys={@sys} role={@r.sample} />
          </.box>
        </foreignObject>
        <foreignObject overflow="visible" x="970" y="531" width="210" height="50">
          <.box title="Reactor out">
            <.readout sys={@sys} role={@r.outlet} param="value" key="drawing" digits={3} width={9} />
            <.trend sys={@sys} role={@r.outlet} />
          </.box>
        </foreignObject>

        <%!-- the back pressure controllers --%>
        <foreignObject
          :for={
            {title, role, x, y} <- [
              {"PIC 1 reactor", @r.pic_reactor, 970, 648},
              {"PIC 2 pump", @r.pic_pump, 1650, 467}
            ]
          }
          overflow="visible"
          x={x}
          y={y}
          width="197"
          height="82"
        >
          <.box title={title}>
            <:status><.sv_status sys={@sys} role={role} key="drawing" /></:status>
            <b><.readout sys={@sys} role={role} param="value" key="drawing" digits={3} width={9} /></b>
            <.sv_input sys={@sys} role={role} param="target" key="drawing" />
            <.trend sys={@sys} role={role} row />
          </.box>
        </foreignObject>

        <%!-- the flow calibrator --%>
        <foreignObject overflow="visible" x="1210" y="515" width="142" height="66">
          <.box title="Gas flow calibration">
            <b><.readout
              sys={@sys}
              role={@r.calibrator}
              param="value"
              key="drawing"
              digits={1}
              width={11}
            /></b>
            <.sv_command sys={@sys} role={@r.calibrator} command="go" key="drawing" />
          </.box>
        </foreignObject>

        <%!-- the analyzers, coloured by their status, with a spinner while busy --%>
        <.sv_svg_state
          :for={
            {label, role, x, y, w} <- [
              {"GC", @r.gc, 1356, 553, 54},
              {"MS", @r.ms, 1423, 553, 54},
              {"FTIR", @r.ftir, 1650, 673, 65}
            ]
          }
          sys={@sys}
          role={role}
          param="status"
          key="drawing"
        >
          <title>{label}: see its panel below</title>
          <rect x={x} y={y} width={w} height="27" class="sv-shape" stroke="currentColor" />
          <text
            x={x + w / 2}
            y={y + 19}
            text-anchor="middle"
            font-size="15"
            fill="currentColor"
            class="rk-label"
          >
            {label}
          </text>
          <circle
            cx={x + w - 10}
            cy={y + 13.5}
            r="5"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-dasharray="20 11.4"
            class="rk-busy"
          />
        </.sv_svg_state>
      </svg>
    </div>
    """
  end

  attr :title, :string, required: true
  slot :note
  slot :status
  slot :inner_block, required: true

  # A device box of the drawing: HTML in a foreignObject, small type.
  defp box(assigns) do
    ~H"""
    <div
      xmlns="http://www.w3.org/1999/xhtml"
      class="rk-box h-full rounded-box border bg-base-100 px-2 py-1 text-xs leading-tight"
    >
      <div class="flex items-center justify-between gap-1">
        <span class="truncate">
          <span class="font-semibold">{@title}</span> {render_slot(@note)}
        </span>
        {render_slot(@status)}
      </div>
      <div class="flex flex-wrap items-center gap-1 mt-1 font-mono tabular-nums">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :row, :boolean, default: false, doc: "on a line of its own; else it fills its line"

  # The trend of a role in a device box: nothing for an absent role.
  defp trend(assigns) do
    ~H"""
    <span style={"min-width: 0; flex: 1 1 #{if(@row, do: "100%", else: "3em")};"}>
      <.sv_sparkline sys={@sys} role={@role} height={if(@row, do: 22, else: 20)} />
    </span>
    """
  end

  defp pipe_style(true, dashed?),
    do: [stroke: "var(--color-info)", "stroke-width": "5", "stroke-dasharray": dash(dashed?)]

  defp pipe_style(false, dashed?),
    do: [stroke: "currentColor", "stroke-width": "2", "stroke-dasharray": dash(dashed?)]

  defp dash(true), do: "6 4"
  defp dash(false), do: nil

  # the port pairs of both positions of each switch, as curves through its
  # centre, marked active for its current position (value); with the
  # position unknown, none is active
  defp connections(sys, valves_role) do
    for {name, {x, y, _}} <- Piping.switches(),
        position = Piping.position(View.current(sys, valves_role, "value", name)),
        state <- [0, 1],
        {a, b} = pair <- Piping.connections(name, state) do
      {ax, ay} = Piping.port(name, a)
      {bx, by} = Piping.port(name, b)
      {name, pair, "M#{ax} #{ay} Q#{x} #{y} #{bx} #{by}", state == position}
    end
    # the inactive routes first, so the active ones are drawn over them
    |> Enum.sort_by(&elem(&1, 3))
  end

  # what each switch routes now, in words
  defp routes(sys, valves_role) do
    Map.new(Piping.switches(), fn {name, _} ->
      {name, Piping.route(name, Piping.position(View.current(sys, valves_role, "value", name)))}
    end)
  end

  defp switch_style(true, open?), do: pipe_style(open?, false)

  defp switch_style(false, _open?),
    do: [
      stroke: "currentColor",
      "stroke-width": "1.5",
      "stroke-dasharray": "3 3",
      opacity: "0.35"
    ]

  defp valve_path(x, y, :h),
    do: "M#{x - 27} #{y - 14} L#{x + 27} #{y + 14} V#{y - 14} L#{x - 27} #{y + 14} Z"

  defp valve_path(x, y, :v),
    do: "M#{x - 14} #{y - 27} L#{x + 14} #{y + 27} H#{x - 14} L#{x + 14} #{y - 27} Z"

  defp valve_label(x, y, :h), do: [x: x, y: y - 20, "text-anchor": "middle"]
  defp valve_label(x, y, :v), do: [x: x + 20, y: y + 5]

  # three triangles meeting at the centre: left, up and down
  # one triangle of a three-way switch, its tip at the centre
  defp triangle(x, y, :left), do: "M#{x} #{y} L#{x - 26} #{y - 14} V#{y + 14} Z"
  defp triangle(x, y, :up), do: "M#{x} #{y} L#{x - 14} #{y - 26} H#{x + 14} Z"
  defp triangle(x, y, :down), do: "M#{x} #{y} L#{x - 14} #{y + 26} H#{x + 14} Z"

  # the sides of each switch on its current route (value): the triangles of
  # a three-way switch filled like an open valve
  defp open_sides(sys, valves_role) do
    Map.new(Piping.switches(), fn {name, _} ->
      position = Piping.position(View.current(sys, valves_role, "value", name))

      sides =
        if position,
          do: Enum.flat_map(Piping.connections(name, position), &Tuple.to_list/1),
          else: []

      {name, sides}
    end)
  end

  defp label("Switch" <> n), do: "Switch " <> n
  defp label(name), do: name
end
