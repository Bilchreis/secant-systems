defmodule HZB.Systems.SampleChanger do
  @moduledoc """
  nodebook's `SampleChanger:0`: a storage of numbered slots (`storage`), the
  measurement position (`position`, mounted by setting `target` to a sample
  ID) and, optionally, the robot that moves the samples (`robot`).

  The view is the sample changer as a drawing (`drawing/1`), then its panel
  (`panel/1`), folded, with every slot's whole sample ID and the rest of
  what the robot reports.

  The drawing shows the way of a sample, from the right to the left: the
  storage with its slots, the robot, and the measurement position, each
  above a box with its status and what it runs. A slot is filled when it
  holds a sample and shows the sample's ID, cut off when long (its tooltip
  has all of it). The sample at the measurement position keeps its slot:
  that slot is drawn dashed in the colour of the way, which is drawn thick
  in the same colour while the measurement position is busy, a sample on
  its way. The robot is in the colour of its status.

  How many slots a storage has is known only from its node, so the rack
  shows up to six slots, one below the other with room for a whole sample
  ID, and scrolls for the rest; the drawing has the same size for a storage
  of six slots and one of a hundred.

  `figure/1` is the drawing without its frame, an SVG group `size/3` large,
  for the drawing of a setup the sample changer is part of
  (`HZB.Systems.RockitHardware.Synoptic`,
  `HZB.Systems.RockitAbstractionLayer.Overview`). A setup draws the holder
  where the sample is measured, in what it is measured in (`holder/1`), and
  the figure then leaves it out: the way of a sample ends at the
  measurement position's box, where the setup's line to the sample starts.
  In a `:row` the stations are their boxes side by side, the way between
  them, and the rack beside the storage's box, its slots in two columns:
  a strip for a drawing with little room above or below it. In a `:grid`
  they are two by two: the storage's box and the rack above, the
  measurement position and the robot below, the way from the rack down to
  the robot and on to the measurement position, whose box is at the
  bottom left, where a setup's line starts.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [
      drawing_box: 1,
      section: 1,
      field: 1,
      grid: 1,
      reads?: 3,
      runs?: 3,
      status: 1,
      readout: 1
    ]

  alias HZB.Systems.View
  alias Phoenix.LiveView.JS

  # The figure: three stations side by side, each a picture above a box.
  # station width, the gap between two, the height of the highest box and
  # of the measurement position's
  @station 250
  @gap 10
  @box 104
  @position_box 104
  # the holder at the measurement position, and the characters of a sample
  # ID it has room for
  @cell_w 170
  @cell_h 26
  @id_chars 22
  # the rack: its width, the height of a slot's row, and how many slots it
  # shows at least and at most (more scroll)
  @rack 238
  @row 32
  @min_rows 3
  @max_rows 6
  # the distance of the pictures to the boxes
  @below 14
  # a :row: the way between two boxes, the rack's width and the rows of
  # slots it shows at least and at most (two slots a row; more scroll)
  @row_way 30
  @row_rack 300
  @row_min_rows 2
  @row_max_rows 3

  def system, do: "SampleChanger"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.sample_changer/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"storage" => ~w(value status), "position" => ~w(value target status)},
      optional: %{
        "robot" => ~w(value status _robotmode _safetystatus _program_running _powerstate)
      },
      commands: %{
        "storage" => ~w(_load _unload _scan),
        "position" => ~w(_next stop),
        "robot" => ~w(stop)
      }
    })
  end

  def body(assigns) do
    ~H"""
    <View.root>
      <div class="flex flex-col gap-6">
        <.drawing sys={@sys} />
        <details phx-mounted={JS.ignore_attributes(["open"])}>
          <summary class="cursor-pointer text-[15px] font-bold">
            Sample changer in detail
          </summary>
          <div class="mt-2"><.panel sys={@sys} /></div>
        </details>
      </div>
    </View.root>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The sample changer at `at` as a drawing of its own, no wider than it reads well."
  def drawing(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        {width, height} = size(assigns.sys, assigns.at)
        # room below the boxes, which grow with long values
        %{viewbox: "0 0 #{width + 16} #{height + 36}", max_width: round((width + 16) * 1.3)}
      end)

    ~H"""
    <View.drawing viewbox={@viewbox} min_width={640} max_width={@max_width}>
      <.figure sys={@sys} at={@at} x={8} y={8} />
    </View.drawing>
    """
  end

  @doc """
  The width and height of `figure/1` for the sample changer at `at`, in
  `layout` (`:stacked`, `:row` or `:grid`): wider with a robot (but for a
  `:grid`), higher with more slots, up to those the rack shows.
  """
  def size(sys, at, layout \\ :stacked)

  def size(sys, at, :stacked) do
    stations = if present?(sys, View.role(at, "robot")), do: 3, else: 2

    {stations * @station + (stations - 1) * @gap,
     pictures(slot_count(sys, View.role(at, "storage"))) + @below + @box}
  end

  def size(sys, at, :row) do
    %{storage_box_x: x} = row_places(present?(sys, View.role(at, "robot")))
    {x + @station, max(@box, row_rack(slot_count(sys, View.role(at, "storage"))))}
  end

  def size(sys, at, :grid) do
    {2 * @station + @row_way,
     row_rack(slot_count(sys, View.role(at, "storage"))) + @row_way + @position_box}
  end

  @doc """
  Where the box of the measurement position ends in `figure/1`, as
  `{x, y}` of the middle of its lower edge: where a drawing of a setup
  starts its line to what the sample is measured in.
  """
  def position_anchor(sys, at, layout \\ :stacked)

  def position_anchor(sys, at, :stacked) do
    {div(@station, 2),
     pictures(slot_count(sys, View.role(at, "storage"))) + @below + @position_box}
  end

  def position_anchor(_sys, _at, :row), do: {div(@station, 2), @position_box}

  def position_anchor(sys, at, :grid), do: {div(@station, 2), elem(size(sys, at, :grid), 1)}

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :x, :integer, default: 0
  attr :y, :integer, default: 0
  attr :layout, :atom, default: :stacked, values: [:stacked, :row, :grid]

  attr :holder, :boolean,
    default: true,
    doc: "false: the setup draws the holder (`holder/1`); `:row` never has it"

  @doc """
  The sample changer at `at` as an SVG group at `x`, `y` of a
  `HZB.Systems.View.drawing/1`, `size/3` large. `:stacked`: the
  measurement position, the robot (where there is one) and the storage,
  each a picture above its box; `:row`: their boxes side by side, the rack
  beside the storage's; `:grid`: their boxes and the rack two by two. Its widgets have the key `"drawing"`.
  """
  def figure(assigns) do
    storage = View.role(assigns.at, "storage")
    position = View.role(assigns.at, "position")
    robot = View.role(assigns.at, "robot")

    assigns =
      View.derive(assigns, fn assigns ->
        sys = assigns.sys
        robot? = present?(sys, robot)
        count = slot_count(sys, storage)
        mounted = sample(View.current(sys, position, "value"))
        places = places(assigns.layout, robot?, count)
        %{middle: middle, cell_x: cell_x} = places

        %{
          storage: storage,
          position: position,
          robot: robot,
          robot?: robot?,
          transform: "translate(#{assigns.x} #{assigns.y})",
          station: @station,
          label_style: "font-family: var(--font-sans, sans-serif);",
          robot_box: %{x: places.robot_box_x, y: places.robot_y, height: @box},
          position_y: places.position_y,
          storage_y: places.storage_y,
          position_box: @position_box,
          frame: %{width: @cell_w + 24, height: @cell_h + 24},
          boxes_y: places.boxes_y,
          middle: middle,
          mounted: mounted,
          slot_count: count,
          holder:
            (assigns.holder and assigns.layout == :stacked) &&
              %{x: cell_x, y: middle - div(@cell_h, 2)},
          robot_picture?: robot? and assigns.layout == :stacked,
          robot_x: @station + @gap + div(@station, 2),
          storage_x: places.storage_box_x,
          rack: places.rack,
          slots:
            for {id, index} <- Enum.with_index(slot_ids(sys, storage, count)) do
              %{
                number: index + 1,
                id: id,
                # the sample at the measurement position keeps its slot
                state:
                  cond do
                    id == nil -> :empty
                    id == mounted -> :mounted
                    true -> :held
                  end
              }
            end,
          way: way(assigns.layout, assigns.holder, robot?, places),
          moving?: busy?(View.current(sys, position, "status"))
        }
      end)

    ~H"""
    <g transform={@transform}>
      <%!-- the way of a sample between the storage and the measurement position --%>
      <path
        d={@way}
        fill="none"
        stroke-linecap="round"
        {way_style(@moving?)}
      />

      <%!-- the measurement position: a holder with the sample in it --%>
      <g :if={@holder}>
        <rect
          x={@holder.x - 12}
          y={@holder.y - 12}
          width={@frame.width}
          height={@frame.height}
          rx="10"
          fill="var(--color-base-100)"
          stroke="currentColor"
        />
        <g>
          <title>Measurement position: {@mounted || "nothing mounted"}</title>
          <rect
            x={@holder.x}
            y={@holder.y}
            width={@frame.width - 24}
            height={@frame.height - 24}
            rx="6"
            {holder_style(@mounted)}
          />
          <text
            x={@holder.x + div(@frame.width - 24, 2)}
            y={@holder.y + 17}
            text-anchor="middle"
            font-size="11"
            font-family="var(--font-mono, monospace)"
            fill="currentColor"
          >
            {short(@mounted)}
          </text>
        </g>
      </g>

      <%!-- the robot, in the colour of its status --%>
      <.sv_svg_state :if={@robot_picture?} sys={@sys} role={@robot} param="status" key="drawing">
        <title>Robot</title>
        <path
          d={"M#{@robot_x - 6} #{@middle + 30} V#{@middle + 14} L#{@robot_x - 20} #{@middle - 16} L#{@robot_x + 20} #{@middle - 30}"}
          fill="none"
          stroke="currentColor"
          stroke-width="6"
          stroke-linecap="round"
          stroke-linejoin="round"
        />
        <%!-- the gripper --%>
        <path
          d={"M#{@robot_x + 20} #{@middle - 38} V#{@middle - 22} M#{@robot_x + 32} #{@middle - 38} H#{@robot_x + 20} M#{@robot_x + 32} #{@middle - 22} H#{@robot_x + 20}"}
          fill="none"
          stroke="currentColor"
          stroke-width="3"
          stroke-linecap="round"
        />
        <rect
          x={@robot_x - 28}
          y={@middle + 28}
          width="44"
          height="12"
          rx="3"
          class="sv-shape"
          stroke="currentColor"
        />
        <circle cx={@robot_x - 6} cy={@middle + 14} r="6" class="sv-shape" stroke="currentColor" />
        <circle cx={@robot_x - 20} cy={@middle - 16} r="6" class="sv-shape" stroke="currentColor" />
      </.sv_svg_state>

      <%!-- the storage: a rack of slots, that scrolls when there are more
            than it shows --%>
      <foreignObject x={@rack.x} y={@rack.y} width={@rack.width} height={@rack.height}>
        <div
          xmlns="http://www.w3.org/1999/xhtml"
          class="rounded-lg border border-line bg-base-100 text-xs"
          style={"box-sizing: border-box; height: 100%; overflow-y: auto; scrollbar-width: thin; padding: 5px; display: grid; grid-template-columns: repeat(#{@rack.columns}, minmax(0, 1fr)); grid-auto-rows: 26px; gap: 6px; align-content: start;"}
          role="list"
          aria-label="Storage slots"
          tabindex="0"
        >
          <div
            :for={slot <- @slots}
            role="listitem"
            title={slot_title(slot)}
            style={slot_style(slot.state)}
          >
            <span style="opacity: 0.6;">{slot.number}</span>
            <span class="truncate font-mono">{slot.id}</span>
          </div>
        </div>
      </foreignObject>

      <%!-- the boxes --%>
      <foreignObject
        overflow="visible"
        x="0"
        y={@position_y}
        width={@station}
        height={@position_box}
      >
        <.drawing_box title="Measurement position">
          <:status>
            <.sv_command
              :if={runs?(@sys, @position, "stop")}
              sys={@sys}
              role={@position}
              command="stop"
              key="drawing"
            />
          </:status>
          <.sv_status sys={@sys} role={@position} key="drawing" class="w-full" />
          <b style="width: 100%; overflow-wrap: anywhere;">
            <.sv_value
              sys={@sys}
              role={@position}
              param="value"
              key="drawing"
              blank="nothing mounted"
            />
          </b>
          <.sv_input
            sys={@sys}
            role={@position}
            param="target"
            key="drawing"
            label="Mount"
            field_label="Sample to mount"
          />
          <.sv_command
            :if={runs?(@sys, @position, "_next")}
            sys={@sys}
            role={@position}
            command="_next"
            key="drawing"
            label="Next sample"
          />
        </.drawing_box>
      </foreignObject>
      <foreignObject
        :if={@robot?}
        overflow="visible"
        x={@robot_box.x}
        y={@robot_box.y}
        width={@station}
        height={@robot_box.height}
      >
        <.drawing_box title="Robot">
          <:status>
            <.sv_status sys={@sys} role={@robot} key="drawing" />
            <.sv_command
              :if={runs?(@sys, @robot, "stop")}
              sys={@sys}
              role={@robot}
              command="stop"
              key="drawing"
            />
          </:status>
          <div style="display: grid; grid-template-columns: max-content minmax(0, 1fr); gap: 0 8px; width: 100%;">
            <span class="opacity-70" style={@label_style}>Program</span>
            <span style="overflow-wrap: anywhere;">
              <.sv_value sys={@sys} role={@robot} param="value" key="drawing" blank="none" />
            </span>
            <div
              :for={
                {param, label} <- [
                  {"_robotmode", "Mode"},
                  {"_safetystatus", "Safety"},
                  {"_powerstate", "Power"}
                ]
              }
              :if={reads?(@sys, @robot, param)}
              style="display: contents;"
            >
              <span class="opacity-70" style={@label_style}>{label}</span>
              <span style="overflow-wrap: anywhere;">
                <.sv_value sys={@sys} role={@robot} param={param} key="drawing" />
              </span>
            </div>
          </div>
        </.drawing_box>
      </foreignObject>
      <foreignObject overflow="visible" x={@storage_x} y={@storage_y} width={@station} height="76">
        <.drawing_box title="Storage">
          <:note>{@slot_count} slots</:note>
          <:status><.sv_status sys={@sys} role={@storage} key="drawing" /></:status>
          <.sv_command
            :for={{command, label} <- [{"_load", "Load"}, {"_scan", "Scan"}, {"_unload", "Unload"}]}
            :if={runs?(@sys, @storage, command)}
            sys={@sys}
            role={@storage}
            command={command}
            key="drawing"
            label={label}
          />
        </.drawing_box>
      </foreignObject>
    </g>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :key, :string, default: "holder"

  @doc """
  The holder of the measurement position of the sample changer at `at`,
  with the sample in it, as HTML for a box of a setup's drawing
  (`HZB.Systems.View.drawing_box/1`), in what the sample is measured in:
  filled like a held slot with the sample's ID (cut off when long, whole in
  its tooltip), dashed and empty with none. Draw `figure/1` with
  `holder={false}` beside it.
  """
  def holder(assigns) do
    position = View.role(assigns.at, "position")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          position: position,
          mounted: sample(View.current(assigns.sys, position, "value"))
        }
      end)

    ~H"""
    <div
      title={"Measurement position: #{@mounted || "nothing mounted"}"}
      style={holder_box_style(@mounted)}
    >
      <span class="truncate" style="min-width: 0;">
        <.sv_value sys={@sys} role={@position} param="value" key={@key} blank="nothing mounted" />
      </span>
    </div>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The sample changer at `at`: position, storage and robot sections."
  def panel(assigns) do
    storage = View.role(assigns.at, "storage")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          storage: storage,
          position: View.role(assigns.at, "position"),
          robot: View.role(assigns.at, "robot"),
          slots: View.length_of(assigns.sys, storage, "value")
        }
      end)

    ~H"""
    <.grid>
      <.section title="Measurement position">
        <:actions>
          <.status sys={@sys} role={@position} />
          <.sv_command
            :if={runs?(@sys, @position, "_next")}
            sys={@sys}
            role={@position}
            command="_next"
            label="Next sample"
          />
          <.sv_command
            :if={runs?(@sys, @position, "stop")}
            sys={@sys}
            role={@position}
            command="stop"
          />
        </:actions>
        <.field label="Mounted">
          <.readout sys={@sys} role={@position} param="value" blank="nothing mounted" />
        </.field>
        <.sv_input sys={@sys} role={@position} param="target" label="Mount" />
      </.section>
      <.section title="Storage">
        <:actions>
          <.status sys={@sys} role={@storage} />
          <.sv_command
            :for={{command, label} <- [{"_load", "Load"}, {"_scan", "Scan"}]}
            :if={runs?(@sys, @storage, command)}
            sys={@sys}
            role={@storage}
            command={command}
            label={label}
          />
        </:actions>
        <.field :for={slot <- slot_indexes(@slots)} label={"Slot #{slot + 1}"}>
          <.readout sys={@sys} role={@storage} param="value" path={"#{slot}"} />
        </.field>
        <.sv_command
          :if={runs?(@sys, @storage, "_unload")}
          sys={@sys}
          role={@storage}
          command="_unload"
          label="Unload"
        />
      </.section>
      <.section :if={present?(@sys, @robot)} title="Robot">
        <:actions>
          <.status sys={@sys} role={@robot} />
          <.sv_command :if={runs?(@sys, @robot, "stop")} sys={@sys} role={@robot} command="stop" />
        </:actions>
        <.field label="State"><.sv_value sys={@sys} role={@robot} param="value" /></.field>
        <.field
          :for={
            {param, label} <- [
              {"_robotmode", "Mode"},
              {"_safetystatus", "Safety"},
              {"_program_running", "Program running"},
              {"_powerstate", "Power"}
            ]
          }
          :if={reads?(@sys, @robot, param)}
          label={label}
        >
          <.sv_value sys={@sys} role={@robot} param={param} />
        </.field>
      </.section>
    </.grid>
    """
  end

  defp slot_indexes(0), do: []
  defp slot_indexes(n), do: Enum.to_list(0..(n - 1))

  # the number of slots: those of the storage's value, else its fixed length
  defp slot_count(sys, storage) do
    case View.length_of(sys, storage, "value") do
      0 ->
        case parameter(sys, storage, "value") do
          %{datainfo: %{"type" => "array", "maxlen" => n, "minlen" => n}} when is_integer(n) -> n
          _ -> 0
        end

      n ->
        n
    end
  end

  # the sample ID in each of `count` slots, nil for an empty one
  defp slot_ids(sys, storage, count) do
    ids =
      case View.current(sys, storage, "value") do
        ids when is_list(ids) -> ids
        _ -> []
      end

    for index <- slot_indexes(count), do: sample(Enum.at(ids, index))
  end

  # a sample ID, nil for none (the node's empty string)
  defp sample(id) when is_binary(id) and id != "", do: id
  defp sample(_none), do: nil

  # the height of the pictures above the boxes: that of the rack
  defp pictures(count), do: (count |> max(@min_rows) |> min(@max_rows)) * @row + 10

  # the height of the rack of a :row, two slots a row
  defp row_rack(count),
    do: (div(count + 1, 2) |> max(@row_min_rows) |> min(@row_max_rows)) * @row + 10

  # where the parts of the figure are, in `layout`: the boxes' left edges
  # and top, the rack, the middle of the way and the holder's left edge
  defp places(:stacked, robot?, count) do
    pictures = pictures(count)
    storage_x = if robot?, do: 2 * (@station + @gap), else: @station + @gap

    rack_x = storage_x + div(@station - @rack, 2)

    %{
      robot_box_x: @station + @gap,
      storage_box_x: storage_x,
      boxes_y: pictures + @below,
      position_y: pictures + @below,
      robot_y: pictures + @below,
      storage_y: pictures + @below,
      middle: div(pictures, 2),
      rack_x: rack_x,
      rack: %{x: rack_x, y: 0, width: @rack, height: pictures, columns: 1},
      cell_x: div(@station - @cell_w, 2)
    }
  end

  defp places(:row, robot?, count) do
    places = row_places(robot?)
    rack = %{x: places.rack_x, y: 0, width: @row_rack, height: row_rack(count), columns: 2}

    Map.merge(places, %{
      boxes_y: 0,
      position_y: 0,
      robot_y: 0,
      storage_y: 0,
      middle: div(@position_box, 2),
      rack: rack,
      cell_x: 0
    })
  end

  # a :grid: the storage's box and the rack above, the measurement position
  # and the robot below them
  defp places(:grid, _robot?, count) do
    rack_h = row_rack(count)
    right = @station + @row_way
    bottom = rack_h + @row_way

    %{
      robot_box_x: right,
      storage_box_x: 0,
      boxes_y: bottom,
      position_y: bottom,
      robot_y: bottom,
      storage_y: 0,
      middle: bottom + div(@position_box, 2),
      rack_x: right,
      rack: %{x: right, y: 0, width: @station, height: rack_h, columns: 2},
      cell_x: 0
    }
  end

  # a :row from the left: the measurement position, the way, the robot (where
  # there is one), the way, the rack and the storage
  defp row_places(robot?) do
    robot_x = @station + @row_way
    rack_x = if robot?, do: robot_x + @station + @row_way, else: robot_x

    %{robot_box_x: robot_x, rack_x: rack_x, storage_box_x: rack_x + @row_rack + @gap}
  end

  # the way of a sample, in pieces between the pictures, or in a :row
  # between the boxes; without the holder from the measurement position's
  # box
  defp way(:row, _holder?, true, places) do
    m = places.middle

    "M#{@station} #{m} H#{places.robot_box_x} M#{places.robot_box_x + @station} #{m} H#{places.rack_x}"
  end

  defp way(:row, _holder?, false, places),
    do: "M#{@station} #{places.middle} H#{places.rack_x}"

  # a :grid: down from the rack to the robot, and on to the measurement
  # position; without a robot down from the rack and over to it
  defp way(:grid, _holder?, true, places) do
    centre = places.rack_x + div(@station, 2)

    "M#{@station} #{places.middle} H#{places.robot_box_x} M#{centre} #{places.rack.height} V#{places.robot_y}"
  end

  defp way(:grid, _holder?, false, places) do
    centre = places.rack_x + div(@station, 2)
    "M#{centre} #{places.rack.height} V#{places.middle} H#{@station}"
  end

  defp way(:stacked, holder?, robot?, places) do
    m = places.middle

    start =
      if holder?,
        do: "M#{places.cell_x + @cell_w + 12} #{m}",
        else: "M#{div(@station, 2)} #{places.boxes_y} V#{m}"

    if robot? do
      robot_x = @station + @gap + div(@station, 2)
      "#{start} H#{robot_x - 44} M#{robot_x + 46} #{m} H#{places.rack_x}"
    else
      "#{start} H#{places.rack_x}"
    end
  end

  # a status of the busy kind (300 to 399): something is on its way
  defp busy?([code | _text]) when is_integer(code), do: code >= 300 and code < 400
  defp busy?(_status), do: false

  # a sample ID as short as the holder has room for
  defp short(nil), do: nil

  defp short(id) do
    if String.length(id) > @id_chars,
      do: String.slice(id, 0, @id_chars - 1) <> "…",
      else: id
  end

  # the way of a sample: dotted, and like an open pipe while one is on it
  defp way_style(true), do: View.pipe_style(true)

  defp way_style(false),
    do: [stroke: "currentColor", "stroke-width": "2", "stroke-dasharray": "2 6", opacity: "0.6"]

  # a place that holds a sample: the colour of an idle status, faint enough
  # for the sample's ID to read on it in a light and in a dark theme
  @held "color-mix(in oklab, var(--color-st-idle) 35%, var(--color-base-100))"

  defp holder_style(nil),
    do: [
      fill: "var(--color-base-100)",
      stroke: "currentColor",
      "stroke-dasharray": "3 3",
      "stroke-opacity": "0.5"
    ]

  defp holder_style(_sample),
    do: [fill: @held, stroke: "currentColor"]

  @holder_box "display: flex; align-items: center; justify-content: center; width: 100%; min-width: 0; box-sizing: border-box; height: 24px; padding: 0 8px; border-radius: 6px;"

  defp holder_box_style(nil),
    do:
      @holder_box <>
        " border: 1px dashed color-mix(in oklab, currentColor 50%, transparent); opacity: 0.7;"

  defp holder_box_style(_sample),
    do: @holder_box <> " border: 1px solid currentColor; background-color: #{@held};"

  defp slot_title(%{state: :empty} = slot), do: "Slot #{slot.number}: empty"

  defp slot_title(%{state: :mounted} = slot),
    do: "Slot #{slot.number}: #{slot.id}, at the measurement position"

  defp slot_title(slot), do: "Slot #{slot.number}: #{slot.id}"

  @slot "display: flex; align-items: center; gap: 6px; min-width: 0; box-sizing: border-box; padding: 0 6px; border-radius: 6px;"

  defp slot_style(:held),
    do:
      @slot <>
        " border: 1px solid currentColor; background-color: #{@held};"

  # its sample is at the measurement position
  defp slot_style(:mounted), do: @slot <> " border: 2px dashed var(--color-info);"

  defp slot_style(:empty),
    do: @slot <> " border: 1px dashed color-mix(in oklab, currentColor 50%, transparent);"
end
