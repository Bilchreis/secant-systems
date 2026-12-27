defmodule HZB.Systems.View do
  @moduledoc """
  Shared building blocks of the definitions in this repository.

  Every device definition exposes its view in two parts, so that systems of
  systems can reuse it for their subsystems:

    * `declarations(at)`: what its panel reads and runs, with every role
      path under the subsystem role path `at` (nil for the system itself);
    * `panel/1`: a function component taking `sys` and `at`.

  A system of systems merges the declarations of its parts
  (`merge/1`, `at/2`, `optional/1`) and renders their panels with the role
  path of each part, e.g. `MassFlowController.panel` with `at="mfc_1"` shows
  role path `"mfc_1.flow"`.

  The layout components use only classes secant-service already uses, since
  Tailwind does not scan this repository.
  """
  use Phoenix.Component

  @typedoc "The declarations of a view: role path => parameters or commands."
  @type declarations :: %{
          required: %{String.t() => [String.t()]},
          optional: %{String.t() => [String.t()]},
          commands: %{String.t() => [String.t()]}
        }

  alias SecantServiceWeb.SystemView
  alias SecantServiceWeb.SystemView.Widgets

  @doc "The role path of `role` under the subsystem role path `at` (nil: the system itself)."
  defdelegate role(at, role), to: SystemView, as: :role_path

  @doc "Declarations with every role path under the subsystem role path `at`."
  def at(at, declarations), do: SystemView.at(declarations, at)

  @doc "Declarations for an optional part: everything required becomes optional."
  defdelegate optional(declarations), to: SystemView

  @doc "Merges declarations; parameter and command lists are joined."
  defdelegate merge(list), to: SystemView

  @doc """
  Whether anything of the subsystem at the role path `at` is there: its panel
  is shown then, and marks what is not.
  """
  def part?(sys, at), do: Widgets.part_state(sys, at) in [:present, :offline]

  @doc """
  Assigns what `fun` computes from a component's assigns (a map of assign
  names to values), marking only what changed since the last render
  (`SecantServiceWeb.SystemView.Widgets.derive/2`). Use it instead of
  `assign/3` in every component between a body and its widgets: a key
  assigned with `assign/3` is marked changed on every render, and the
  widgets below it then re-send everything on every update. Compute
  everything that reads `sys` inside `fun`, from its argument: a value
  computed outside it is never seen to change.
  """
  defdelegate derive(assigns, fun), to: Widgets

  @doc """
  The `SecantServiceWeb.SystemView` of `declarations` with a body, or with
  `pages` for a list. Each role whose status the view reads belongs to the
  `roles` of a page, so that a fault marks its tab.
  """
  def view(declarations, body_or_pages) do
    view = %SecantServiceWeb.SystemView{
      required: declarations.required,
      optional: declarations.optional,
      commands: declarations.commands
    }

    if is_list(body_or_pages),
      do: %{view | pages: body_or_pages},
      else: %{view | body: body_or_pages}
  end

  @doc """
  Whether the view reads `param` of `role`: declared and present on the
  module. Hides the rows of optional parameters a device does not have.
  """
  def reads?(sys, role, param), do: param in Map.get(sys.reads, role, [])

  @doc "Whether the view may run `command` of `role`: declared and present."
  def runs?(sys, role, command), do: command in Map.get(sys.commands, role, [])

  @doc "The members of the struct parameter `param` of `role`, sorted, or `[]`."
  def struct_members(sys, role, param) do
    case SecantServiceWeb.SystemView.Widgets.parameter(sys, role, param) do
      %{datainfo: %{"type" => "struct", "members" => members}} ->
        members |> Map.keys() |> Enum.sort()

      _ ->
        []
    end
  end

  @doc "The datainfo of the member `member` of the struct parameter `param` of `role`, or nil."
  def member_info(sys, role, param, member) do
    case SecantServiceWeb.SystemView.Widgets.parameter(sys, role, param) do
      %{datainfo: %{"type" => "struct", "members" => %{^member => info}}} -> info
      _ -> nil
    end
  end

  @doc """
  The current value of `param` of `role` (along `path`), or `default` when
  there is none; the members of a struct are named by strings, in a live
  view and in a recorded one. Reading a value in a body re-sends what uses
  it on every update; use it only for what a widget cannot show, e.g. the
  length of a list to lay out.
  """
  def current(sys, role, param, path \\ nil, default \\ nil) do
    case SecantServiceWeb.SystemView.Widgets.lookup(sys, role, param, path) do
      {:ok, value, _info} -> string_keys(value)
      _ -> default
    end
  end

  # A live value names the members of a struct with atoms where they exist,
  # a recorded one with strings: here they are strings either way.
  defp string_keys(%{} = struct),
    do: Map.new(struct, fn {member, value} -> {to_string(member), string_keys(value)} end)

  defp string_keys(list) when is_list(list), do: Enum.map(list, &string_keys/1)
  defp string_keys(value), do: value

  @doc "The number of elements of the array parameter `param` of `role`, now (0 without a value)."
  def length_of(sys, role, param, path \\ nil) do
    case current(sys, role, param, path) do
      list when is_list(list) -> length(list)
      _ -> 0
    end
  end

  @doc """
  The name of the member the enum `param` of `role` (along `path`) is at
  now, or nil without a value. As for `current/5`: only for what a widget
  cannot show.
  """
  def enum_name(sys, role, param, path \\ nil) do
    case SecantServiceWeb.SystemView.Widgets.lookup(sys, role, param, path) do
      {:ok, code, %{"type" => "enum", "members" => members}} ->
        Enum.find_value(members, fn {name, member} -> member == code && name end)

      _ ->
        nil
    end
  end

  ## Readouts

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :param, :string, required: true
  attr :path, :string, default: nil
  attr :key, :any, default: nil
  attr :digits, :integer, default: 2, doc: "decimals of a number"
  attr :width, :integer, default: 10, doc: "the least width, in characters, unit included"
  attr :unit, :boolean, default: true
  attr :align, :atom, default: :right, values: [:left, :right]
  attr :blank, :string, default: "empty", doc: "shown for an empty string"
  attr :class, :any, default: nil

  @doc """
  A number with a fixed number of decimals, in a fixed least width, so a
  live value does not change the layout around it as it changes (`sv_value`
  shows every decimal the node sends). Anything that is not a number shows
  as `sv_value` would show it, an empty string as `blank`. Very large and
  very small numbers switch to exponent notation.
  """
  def readout(assigns) do
    ~H"""
    <Widgets.sv_value
      sys={@sys}
      role={@role}
      param={@param}
      path={@path}
      key={readout_key(@key)}
      digits={@digits}
      width={@width}
      unit={@unit}
      align={@align}
      blank={@blank}
      class={@class}
    />
    """
  end

  # ids of their own, apart from an `sv_value` of the same target
  defp readout_key(nil), do: "readout"
  defp readout_key(key), do: "readout-" <> to_string(key)

  @doc "A number as `readout/1` shows it: `digits` decimals, exponent notation outside 0.001…100000."
  defdelegate format_number(value, digits), to: Widgets

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :key, :string, default: nil

  @doc """
  `sv_status` in a fixed width, cut off when longer: a status text that
  changes length (most do) then moves nothing around it. The whole text is
  in its tooltip.
  """
  def status(assigns) do
    ~H"""
    <Widgets.sv_status sys={@sys} role={@role} key={@key} width={27} />
    """
  end

  attr :label, :string, required: true
  slot :inner_block, required: true

  @doc "A tile of an overview: a small label over a large readout."
  def tile(assigns) do
    ~H"""
    <div class="rounded-box border px-3 py-2 min-w-0">
      <div class="text-xs uppercase tracking-wide opacity-70">{@label}</div>
      <div class="text-lg font-semibold">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  ## Layout

  slot :inner_block, required: true

  @doc """
  The root of every view body here: the widgets' feedback (an invalid
  entry, "Accepted: …", the node's error) floats under its field instead of
  taking a line, so it moves nothing below it (the kit's
  `sv-float-feedback` class).
  """
  def root(assigns) do
    ~H"""
    <div class="hzb-view sv-float-feedback">
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  slot :actions
  slot :inner_block, required: true

  @doc "A titled section of a view: a bordered box with a heading and optional actions."
  def section(assigns) do
    ~H"""
    <section class="sv-panel rounded-box border bg-base-100 p-3 min-w-0">
      <div class="flex items-center justify-between gap-2 mb-2">
        <div class="min-w-0">
          <h3 class="text-sm font-semibold uppercase tracking-wide">{@title}</h3>
          <p :if={@subtitle} class="text-xs opacity-70 truncate">{@subtitle}</p>
        </div>
        <div :if={@actions != []} class="flex items-center gap-2 whitespace-nowrap">
          {render_slot(@actions)}
        </div>
      </div>
      <div class="sv-panel-body gap-2">
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  attr :label, :string, required: true
  slot :inner_block, required: true

  @doc "A labelled line of a section: the label on the left, its content on the right."
  def field(assigns) do
    ~H"""
    <div class="flex flex-wrap items-center justify-between gap-2 text-sm">
      <span class="opacity-70">{@label}</span>
      <span class="flex flex-wrap items-center gap-2 font-mono tabular-nums">
        {render_slot(@inner_block)}
      </span>
    </div>
    """
  end

  attr :min, :string, default: "26rem", doc: "the least width of a column"
  slot :inner_block, required: true

  @doc """
  A grid of sections, those of a row equally high, in columns at least `min`
  wide (class `sv-grid`): the service puts as many side by side as it takes
  for the page to fit the window, before it shows it smaller.
  """
  def grid(assigns) do
    ~H"""
    <div class="sv-grid" style={"--sv-grid-min: #{@min};"}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  slot :inner_block, required: true

  @doc """
  Sections on top of each other in one column of a `grid/1`. The last takes
  the height that others in the row need more.
  """
  def stack(assigns) do
    ~H"""
    <div class="sv-stack">
      {render_slot(@inner_block)}
    </div>
    """
  end

  ## Drawings

  attr :viewbox, :string, required: true, doc: "the drawing's coordinates, e.g. `0 0 2000 870`"
  attr :min_width, :integer, required: true, doc: "in pixels; a narrower screen scrolls sideways"

  attr :max_width, :integer,
    default: nil,
    doc: "in pixels, for a small drawing; nil: as wide as the view"

  slot :inner_block, required: true, doc: "the content of the `<svg>`"

  @doc """
  The frame of a drawing of a setup: an `<svg>` that the service fits to the
  screen, in width and height, or shows at its natural size, one pixel per
  unit of `viewbox` (class `sv-fit`, `--sv-drawing-w`). A service without
  fitting shows it as wide as the view, and scrolls it sideways once it would
  get narrower than `min_width`. About 1.9 times as wide as high fills a
  WQHD screen. Device boxes inside it are `drawing_box/1` in a
  `foreignObject`, pipes take `pipe_style/2`.
  """
  def drawing(assigns) do
    ~H"""
    <div
      class="sv-fit overflow-x-auto rounded-box border bg-base-100 p-3"
      style={"--sv-drawing-w: #{natural_width(@viewbox)}px"}
    >
      <style>
        .hzb-box { box-sizing: border-box; min-height: 100%; }
        .hzb-box[style*="--hzb-tint"] { border-color: var(--hzb-tint); background-color: color-mix(in oklab, var(--hzb-tint) 12%, var(--color-base-100)); }
        .hzb-box form { display: inline-flex; gap: 2px; margin: 0; }
        .hzb-box input { width: 6.5em; padding: 0 4px; height: 1.6em; font-size: 11px; }
        .hzb-box button { height: 1.6em; min-height: 0; padding: 0 6px; font-size: 11px; }
        .hzb-box select { width: 100%; height: 1.7em; min-height: 0; padding: 0 20px 0 4px; font-size: 11px; }
        .hzb-box [data-status] { font-size: inherit; font-family: var(--font-sans, sans-serif); min-width: 0; max-width: 100%; }
      </style>
      <svg
        viewBox={@viewbox}
        style={"display: block; min-width: #{@min_width}px; width: 100%;#{max_width(@max_width)}"}
        font-size="16"
      >
        {render_slot(@inner_block)}
      </svg>
    </div>
    """
  end

  attr :title, :string, required: true

  attr :tint, :string,
    default: nil,
    doc: "a CSS colour for the border and, faintly, the background (`zone/1` of the same colour)"

  slot :note, doc: "beside the title"
  slot :status, doc: "at the right of the title line"
  slot :inner_block, required: true

  @doc """
  A device box of a `drawing/1`: HTML in a `foreignObject`, in small type,
  with the usual widgets in it. The box is at least as high as its
  `foreignObject` and grows with what it holds, so nothing draws outside
  its border where a browser sets the text larger or a value takes another
  line: give the `foreignObject` `overflow="visible"`, and leave room below
  it. A status is in the box's type and is cut off where the line ends (its
  whole text is its tooltip); the title is never cut.
  """
  def drawing_box(assigns) do
    ~H"""
    <div
      xmlns="http://www.w3.org/1999/xhtml"
      class="hzb-box rounded-box border bg-base-100 px-2 py-1 text-xs leading-tight"
      style={@tint && "--hzb-tint: #{@tint}"}
    >
      <div class="flex items-center justify-between gap-1">
        <span style="flex: none; white-space: nowrap;">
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

  defp natural_width(viewbox) do
    [_x, _y, width, _height] = String.split(viewbox, ~r{[\s,]+}, trim: true)
    width
  end

  defp max_width(nil), do: nil
  defp max_width(pixels), do: " max-width: #{pixels}px; margin-inline: auto;"

  attr :colour, :string, required: true, doc: "a CSS colour"
  attr :rects, :list, required: true, doc: "`{x, y, width, height}` in the drawing's coordinates"

  @doc """
  A zone of a `drawing/1`: the part of the setup something is responsible
  for, as a faint area of `colour` behind what is drawn there, made of
  `rects` (they may overlap). Draw the zones first, and give the box that
  belongs to a zone the same colour (`drawing_box/1`, `tint`).
  """
  def zone(assigns) do
    ~H"""
    <g fill={@colour} opacity="0.16" pointer-events="none">
      <rect :for={{x, y, w, h} <- @rects} x={x} y={y} width={w} height={h} rx="10" />
    </g>
    """
  end

  @doc """
  The attributes of a pipe section of a `drawing/1`: thick and coloured
  when `open?` to gas, thin otherwise; `dashed?` for a section drawn dashed
  either way.
  """
  def pipe_style(open?, dashed? \\ false)

  def pipe_style(true, dashed?),
    do: [stroke: "var(--color-info)", "stroke-width": "5", "stroke-dasharray": dash(dashed?)]

  def pipe_style(false, dashed?),
    do: [stroke: "currentColor", "stroke-width": "2", "stroke-dasharray": dash(dashed?)]

  defp dash(true), do: "6 4"
  defp dash(false), do: nil
end
