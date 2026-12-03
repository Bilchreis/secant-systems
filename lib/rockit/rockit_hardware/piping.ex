defmodule HZB.Systems.RockitHardware.Piping do
  @moduledoc """
  The piping of the ROCK-IT setup as a graph, for the synoptic
  (`HZB.Systems.RockitHardware.Synoptic`): which pipe sections carry flow for
  the current valve, switch and MFC readings.

  Edges are the pipe sections of the drawing, the valves, the MFCs, the
  devices in the line (reactor, back pressure controllers, flow calibrator,
  FTIR) and the internal connections of the switches. A section carries flow
  when it lies between a gas inlet whose MFC flows and an outlet (the pump,
  the two vents, the GC and the MS), along open valves and the switches'
  current connections. Dead-end branches (up to a closed valve) carry none.

  ## Switches

  The switches' connections are inferred from `Operation Modes_V2.csv` of the
  rock-it repository, whose modes set them; ports are named by their side in
  the drawing:

    * Switch 1 (3-way): 0 joins gas supply 2 (left) to gas supply 1 (up),
      1 sends it down to switch 2;
    * Switch 2: 0 sends gas supply 1 (top) to the reactor side (right) and
      switch 1's line (bottom) to the exhaust (left); 1 the other way round;
    * Switch 3: 0 bypasses the reactor (left to bottom; the reactor loop,
      top and right, closed on itself), 1 leads through it (left to top,
      right to bottom);
    * Switch 4: 0 leads the reactor loop to the reactor (bottom to right)
      and the MS dilution line to the evacuation valve V0_2 (left to top);
      1 purges the reactor from the MS dilution line (left to right) and
      evacuates the loop (bottom to top);
    * Switch 5: 0 passes (bottom to right), 1 leads through the flow
      calibrator (bottom to left, back from it top to right);
    * Switch 6 (3-way): 0 sends to the pump and the ambient exhaust (up),
      1 to the FTIR (down).

  The flow calibrator's return into switch 5's top port is an assumption:
  the mockup draws only its inlet.
  """

  alias HZB.Systems.View

  @min_flow 0.1

  # MFC rows: n => y
  @rows %{
    1 => 45,
    2 => 125,
    3 => 207,
    4 => 287,
    5 => 393,
    6 => 473,
    7 => 553,
    8 => 635,
    9 => 741,
    10 => 821
  }

  @switches %{
    "Switch1" => {657, 500, :way3},
    "Switch2" => {783, 635, :way4},
    "Switch3" => {916, 635, :way4},
    "Switch4" => {916, 315, :way4},
    "Switch5" => {1277, 635, :way4},
    "Switch6" => {1505, 635, :way3}
  }

  # the port pairs a switch connects, by state
  @connections %{
    "Switch1" => %{0 => [{:left, :up}], 1 => [{:left, :down}]},
    "Switch2" => %{
      0 => [{:top, :right}, {:bottom, :left}],
      1 => [{:top, :left}, {:bottom, :right}]
    },
    "Switch3" => %{
      0 => [{:left, :bottom}, {:top, :right}],
      1 => [{:left, :top}, {:right, :bottom}]
    },
    "Switch4" => %{
      0 => [{:bottom, :right}, {:top, :left}],
      1 => [{:left, :right}, {:bottom, :top}]
    },
    "Switch5" => %{
      0 => [{:bottom, :right}, {:left, :top}],
      1 => [{:bottom, :left}, {:top, :right}]
    },
    "Switch6" => %{0 => [{:left, :up}], 1 => [{:left, :down}]}
  }

  @sources for n <- 1..10, do: {:inlet, n}
  @sinks [:pump, :vent_ambient, :vent_ftir, :gc, :ms]

  @doc "The switches: name => `{x, y, :way3 | :way4}`."
  def switches, do: @switches

  @doc "The port pairs `switch` connects in `state` (0 or 1)."
  def connections(switch, state), do: get_in(@connections, [switch, state]) || []

  # what each position routes where, in words (Operation Modes_V2.csv)
  @routes %{
    "Switch1" => {"Gas supply 2 joins gas supply 1", "Gas supply 2 on its own to switch 2"},
    "Switch2" => {"GS1 → reactor, GS2 → exhaust", "GS1 → exhaust, GS2 → reactor"},
    "Switch3" => {"Bypassing the reactor", "Through the reactor"},
    "Switch4" =>
      {"Loop to reactor, MS dilution to V0_2", "MS dilution purges reactor, loop to V0_2"},
    "Switch5" => {"Straight on", "Through the flow calibrator"},
    "Switch6" => {"To pump and ambient exhaust", "To the FTIR"}
  }

  @doc "What `switch` routes where in `state` (0 or 1), in words; nil for an unknown state."
  def route(switch, state) when state in [0, 1],
    do: @routes |> Map.fetch!(switch) |> elem(state)

  def route(_switch, _state), do: nil

  @doc "The position (0 or 1) of a switch reading, nil when unknown."
  def position(reading), do: state(reading)

  @doc "The position of a switch port in the drawing."
  def port(switch, side) do
    {x, y, _} = Map.fetch!(@switches, switch)

    case side do
      s when s in [:top, :up] -> {x, y - 25}
      s when s in [:bottom, :down] -> {x, y + 25}
      :left -> {x - 25, y}
      :right -> {x + 25, y}
    end
  end

  @doc """
  The edges of the graph: `{id, a, b, kind, d}`, `d` the SVG path drawn for
  it (nil for edges drawn otherwise: valves, MFCs, switches). `kind` is
  `:pipe` (always open), `{:valve, name}`, `{:mfc, n}` or `:device`.
  """
  def edges do
    rows() ++ buses() ++ exhaust() ++ dilution() ++ reactor() ++ outlets()
  end

  defp rows do
    Enum.flat_map(@rows, fn {n, y} ->
      out = if n in [3, 4, 7, 8], do: "M493 #{y} H515", else: nil

      [
        {"in#{n}", {:inlet, n}, {:v1a, n}, :pipe, "M146 #{y} H154"},
        {"V#{n}_1", {:v1a, n}, {:v1b, n}, {:valve, "V#{n}_1"}, nil},
        {"to_mfc#{n}", {:v1b, n}, {:mfc_in, n}, :pipe, "M208 #{y} H245"},
        {"mfc#{n}", {:mfc_in, n}, {:mfc_out, n}, {:mfc, n}, nil}
      ] ++
        cond do
          n in [3, 4, 7, 8] ->
            [
              {"out#{n}a", {:mfc_out, n}, {:v2a, n}, :pipe, out},
              {"V#{n}_2", {:v2a, n}, {:v2b, n}, {:valve, "V#{n}_2"}, nil},
              {"out#{n}b", {:v2b, n}, {:bus, n}, :pipe, "M569 #{y} H595"}
            ]

          n in [1, 2, 5, 6] ->
            [{"out#{n}", {:mfc_out, n}, {:bus, n}, :pipe, "M493 #{y} H595"}]

          true ->
            []
        end
    end)
  end

  defp buses do
    {s1l, s1u, s1d} = {port("Switch1", :left), port("Switch1", :up), port("Switch1", :down)}
    {s2t, s2b} = {port("Switch2", :top), port("Switch2", :bottom)}

    [
      {"bus1a", {:bus, 1}, {:bus, 2}, :pipe, "M595 45 V125"},
      {"bus1b", {:bus, 2}, {:bus, 3}, :pipe, "M595 125 V207"},
      {"bus1c", {:bus, 3}, {:bus, 4}, :pipe, "M595 207 V287"},
      {"bus1d", {:bus, 4}, :gs1, :pipe, "M595 287 H663"},
      {"gs1_s2", :gs1, {"Switch2", :top}, :pipe,
       "M663 287 H715 A15 15 0 0 1 745 287 H783 V#{elem(s2t, 1)}"},
      {"gs1_s1", :gs1, {"Switch1", :up}, :pipe, "M663 287 V#{elem(s1u, 1)}"},
      {"bus2a", {:bus, 5}, {:bus, 6}, :pipe, "M595 393 V473"},
      {"bus2b", {:bus, 6}, {:bus, 7}, :pipe, "M595 473 V553"},
      {"bus2c", {:bus, 7}, {:bus, 8}, :pipe, "M595 553 V635"},
      {"gs2_s1", {:bus, 8}, {"Switch1", :left}, :pipe, "M595 635 H622 V500 H#{elem(s1l, 0)}"},
      {"s1_s2", {"Switch1", :down}, {"Switch2", :bottom}, :pipe,
       "M663 #{elem(s1d, 1)} V687 H783 V#{elem(s2b, 1)}"},
      {"s2_s3", {"Switch2", :right}, {"Switch3", :left}, :pipe,
       "M808 635 H835 A15 15 0 0 1 865 635 H891"}
    ]
  end

  defp exhaust do
    [
      {"s2_v01", {"Switch2", :left}, :v01b, :pipe, "M758 635 H730 V407"},
      {"V0_1", :v01b, :v01t, {:valve, "V0_1"}, nil},
      {"v01_top", :v01t, :top1, :pipe, "M730 353 V167 H916"},
      {"top_pump", :top1, :pump_line, :pipe, "M916 167 H1197 V475 H1625 V515"},
      {"top_v02", :top1, :v02t, :pipe, "M916 167 V193"},
      {"V0_2", :v02t, :v02b, {:valve, "V0_2"}, nil},
      {"v02_s4", :v02b, {"Switch4", :top}, :pipe, "M916 247 V290"}
    ]
  end

  defp dilution do
    [
      {"s4_ms", {"Switch4", :left}, :ms_top, :pipe, "M891 315 H850"},
      {"ms_v92", :ms_top, :v92t, :pipe, "M850 315 V353"},
      {"V9_2", :v92t, :v92b, {:valve, "V9_2"}, nil},
      {"v92_line", :v92b, :ms_junction, :pipe, "M850 407 V741"},
      {"out9", {:mfc_out, 9}, :ms_junction, :pipe, "M493 741 H850"},
      {"ms_v93", :ms_junction, :v93b, :pipe, "M850 741 H1425 V717"},
      {"V9_3", :v93b, :v93t, {:valve, "V9_3"}, nil},
      {"v93_line", :v93t, :x_ms_dilution, :pipe, "M1425 663 V635"},
      {"out10", {:mfc_out, 10}, :v102b, :pipe, "M493 821 H1532 V769"},
      {"V10_2", :v102b, :v102t, {:valve, "V10_2"}, nil},
      {"v102_line", :v102t, :ftir_junction, :pipe, "M1532 715 V687"}
    ]
  end

  defp reactor do
    [
      {"s4_reactor", {"Switch4", :right}, :reactor_in, :pipe, "M941 315 H1073 V327"},
      {"reactor", :reactor_in, :reactor_out, :device, "M1073 370 V392 M1073 517 V537"},
      {"reactor_s3", :reactor_out, {"Switch3", :right}, :pipe, "M1073 580 V635 H941"},
      {"s4_s3", {"Switch4", :bottom}, {"Switch3", :top}, :pipe, "M916 340 V610"},
      {"s3_pic1", {"Switch3", :bottom}, :pic1_in, :pipe, "M916 660 V687 H970"},
      {"pic1", :pic1_in, :pic1_out, :device, nil},
      {"pic1_s5", :pic1_out, {"Switch5", :bottom}, :pipe, "M1165 687 H1277 V660"},
      {"s5_cal", {"Switch5", :left}, :cal_in, :pipe, "M1252 635 H1197 V550 H1210"},
      {"calibrator", :cal_in, :cal_out, :device, nil},
      {"cal_s5", :cal_out, {"Switch5", :top}, :pipe, "M1277 581 V610"}
    ]
  end

  defp outlets do
    [
      {"s5_gc", {"Switch5", :right}, :gc_tap, :pipe, "M1302 635 H1383"},
      {"gc", :gc_tap, :gc, :pipe, "M1383 635 V580"},
      {"gc_ms", :gc_tap, :x_ms_dilution, :pipe, "M1383 635 H1425"},
      {"ms_tap", :x_ms_dilution, :ms_tap, :pipe, "M1425 635 H1450"},
      {"ms", :ms_tap, :ms, :pipe, "M1450 635 V580"},
      {"to_s6", :ms_tap, {"Switch6", :left}, :pipe, "M1450 635 H1480"},
      {"s6_up", {"Switch6", :up}, :up1, :pipe, "M1505 610 V567"},
      {"up_pump", :up1, :v03a, :pipe, "M1505 567 V515 H1545"},
      {"V0_3", :v03a, :v03b, {:valve, "V0_3"}, nil},
      {"v03_pic2", :v03b, :pump_line, :pipe, "M1599 515 H1625"},
      {"pump_pic2", :pump_line, :pic2_in, :pipe, "M1625 515 H1650"},
      {"pic2", :pic2_in, :pic2_out, :device, nil},
      {"pic2_pump", :pic2_out, :pump, :pipe, "M1845 515 H1935"},
      {"up_ambient", :up1, :v04a, :pipe, "M1505 567 H1545"},
      {"V0_4", :v04a, :v04b, {:valve, "V0_4"}, nil},
      {"vent_ambient", :v04b, :vent_ambient, :pipe, "M1599 567 H1935"},
      {"s6_down", {"Switch6", :down}, :ftir_line, :pipe, "M1505 660 V687"},
      {"ftir_join", :ftir_line, :ftir_junction, :pipe, "M1505 687 H1532"},
      {"to_ftir", :ftir_junction, :ftir_in, :pipe, "M1532 687 H1650"},
      {"ftir", :ftir_in, :ftir_out, :device, nil},
      {"vent_ftir", :ftir_out, :vent_ftir, :pipe, "M1715 687 H1935"}
    ]
  end

  @doc """
  The ids of the edges carrying flow, and the switch connections carrying
  flow as `{switch, pair}`, for a state: `valves` maps valve and switch names
  to their reading, `flows` MFC numbers to theirs.
  """
  def flow(valves, flows) do
    switch_edges =
      for {name, _} <- @switches,
          state = state(Map.get(valves, name)),
          state != nil,
          {a, b} = pair <- connections(name, state),
          do: {{:switch, name, pair}, {name, a}, {name, b}}

    open =
      for {id, a, b, kind, _d} <- edges(),
          passes?(kind, valves, flows),
          do: {id, a, b}

    graph = open ++ switch_edges
    graph |> components() |> Enum.flat_map(&carrying/1) |> MapSet.new()
  end

  @doc "`flow/2` for the readings of a view's context, roles as in the synoptic."
  def flow(sys, valves_role, mfc_role) do
    valves =
      Map.new(names(), fn name -> {name, View.current(sys, valves_role, "value", name)} end)

    flows = Map.new(1..10, fn n -> {n, View.current(sys, mfc_role.(n), "value")} end)
    flow(valves, flows)
  end

  defp names do
    Enum.flat_map(edges(), fn
      {_, _, _, {:valve, name}, _} -> [name]
      _ -> []
    end) ++ Map.keys(@switches)
  end

  defp passes?(:pipe, _valves, _flows), do: true
  defp passes?(:device, _valves, _flows), do: true
  defp passes?({:valve, name}, valves, _flows), do: state(Map.get(valves, name)) == 1

  defp passes?({:mfc, n}, _valves, flows),
    do: is_number(Map.get(flows, n)) and Map.get(flows, n) > @min_flow

  defp state(v) when v in [1, true, "open", "on"], do: 1
  defp state(v) when v in [0, false, "closed", "off"], do: 0
  defp state(_), do: nil

  # connected components of the edge list, each a list of edges
  defp components(edges) do
    adjacency =
      Enum.reduce(edges, %{}, fn {_, a, b} = e, acc ->
        acc |> Map.update(a, [e], &[e | &1]) |> Map.update(b, [e], &[e | &1])
      end)

    {components, _seen} =
      Enum.reduce(Map.keys(adjacency), {[], MapSet.new()}, fn node, {comps, seen} ->
        if MapSet.member?(seen, node) do
          {comps, seen}
        else
          {nodes, comp_edges} = explore([node], adjacency, MapSet.new([node]), MapSet.new())
          {[MapSet.to_list(comp_edges) | comps], MapSet.union(seen, nodes)}
        end
      end)

    components
  end

  defp explore([], _adjacency, nodes, edges), do: {nodes, edges}

  defp explore([node | rest], adjacency, nodes, edges) do
    {next, nodes, edges} =
      Enum.reduce(Map.get(adjacency, node, []), {rest, nodes, edges}, fn {_, a, b} = e,
                                                                         {queue, ns, es} ->
        other = if a == node, do: b, else: a

        if MapSet.member?(ns, other),
          do: {queue, ns, MapSet.put(es, e)},
          else: {[other | queue], MapSet.put(ns, other), MapSet.put(es, e)}
      end)

    explore(next, adjacency, nodes, edges)
  end

  # the edges of a component that carry flow: none without both an inlet
  # and an outlet; otherwise all but its dead-end branches
  defp carrying(edges) do
    nodes = edges |> Enum.flat_map(fn {_, a, b} -> [a, b] end) |> MapSet.new()

    if Enum.any?(@sources, &MapSet.member?(nodes, &1)) and
         Enum.any?(@sinks, &MapSet.member?(nodes, &1)) do
      edges |> prune() |> Enum.map(&elem(&1, 0))
    else
      []
    end
  end

  defp prune(edges) do
    degree =
      Enum.reduce(edges, %{}, fn {_, a, b}, acc ->
        acc |> Map.update(a, 1, &(&1 + 1)) |> Map.update(b, 1, &(&1 + 1))
      end)

    ends = for {node, 1} <- degree, node not in @sources and node not in @sinks, do: node

    case ends do
      [] -> edges
      _ -> edges |> Enum.reject(fn {_, a, b} -> a in ends or b in ends end) |> prune()
    end
  end
end
