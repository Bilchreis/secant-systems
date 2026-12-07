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

  `figure/1` is the drawing without its frame, an SVG group `size/2` large,
  for the drawing of a setup the sample changer is part of
  (`HZB.Systems.RockitHardware.Synoptic`).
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

  def system, do: "SampleChanger"
  def versions, do: [0]
  def roles(0), do: %{}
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
          <summary class="text-sm font-semibold uppercase tracking-wide">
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
  The width and height of `figure/1` for the sample changer at `at`: wider
  with a robot, higher with more slots, up to those the rack shows.
  """
  def size(sys, at) do
    stations = if present?(sys, View.role(at, "robot")), do: 3, else: 2

    {stations * @station + (stations - 1) * @gap,
     pictures(slot_count(sys, View.role(at, "storage"))) + @below + @box}
  end

  @doc """
  Where the box of the measurement position ends in `figure/1`, as
  `{x, y}` of the middle of its lower edge: where a drawing of a setup
  starts its line to what the sample is measured in.
  """
  def position_anchor(sys, at) do
    {div(@station, 2),
     pictures(slot_count(sys, View.role(at, "storage"))) + @below + @position_box}
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :x, :integer, default: 0
  attr :y, :integer, default: 0

  @doc """
  The sample changer at `at` as an SVG group at `x`, `y` of a
  `HZB.Systems.View.drawing/1`, `size/2` large: the measurement position,
  the robot (where there is one) and the storage, each a picture above its
  box. Its widgets have the key `"drawing"`.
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
        pictures = pictures(count)
        middle = div(pictures, 2)
        storage_x = if robot?, do: 2 * (@station + @gap), else: @station + @gap
        rack_x = storage_x + div(@station - @rack, 2)
        cell_x = div(@station - @cell_w, 2)

        %{
          storage: storage,
          position: position,
          robot: robot,
          robot?: robot?,
          transform: "translate(#{assigns.x} #{assigns.y})",
          station: @station,
          label_style: "font-family: var(--font-sans, sans-serif);",
          robot_box: %{x: @station + @gap, height: @box},
          position_box: @position_box,
          frame: %{width: @cell_w + 24, height: @cell_h + 24},
          boxes_y: pictures + @below,
          middle: middle,
          mounted: mounted,
          slot_count: count,
          holder: %{x: cell_x, y: middle - div(@cell_h, 2)},
          robot_x: @station + @gap + div(@station, 2),
          storage_x: storage_x,
          rack: %{x: rack_x, width: @rack, height: pictures},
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
          # the way of a sample, in pieces between the pictures
          way:
            if robot? do
              robot_x = @station + @gap + div(@station, 2)

              "M#{cell_x + @cell_w + 12} #{middle} H#{robot_x - 44} M#{robot_x + 46} #{middle} H#{rack_x}"
            else
              "M#{cell_x + @cell_w + 12} #{middle} H#{rack_x}"
            end,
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

      <%!-- the robot, in the colour of its status --%>
      <.sv_svg_state :if={@robot?} sys={@sys} role={@robot} param="status" key="drawing">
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
      <foreignObject x={@rack.x} y="0" width={@rack.width} height={@rack.height}>
        <div
          xmlns="http://www.w3.org/1999/xhtml"
          class="rounded-box border bg-base-100 text-xs"
          style="box-sizing: border-box; height: 100%; overflow-y: auto; scrollbar-width: thin; padding: 5px; display: grid; grid-template-columns: minmax(0, 1fr); grid-auto-rows: 26px; gap: 6px; align-content: start;"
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
        y={@boxes_y}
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
        y={@boxes_y}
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
      <foreignObject overflow="visible" x={@storage_x} y={@boxes_y} width={@station} height="76">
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
