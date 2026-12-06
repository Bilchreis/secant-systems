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

  @doc "The `SecantServiceWeb.SystemView` of `declarations` with `body`."
  def view(declarations, body) do
    %SecantServiceWeb.SystemView{
      required: declarations.required,
      optional: declarations.optional,
      commands: declarations.commands,
      body: body
    }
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
  there is none. Reading a value in a body re-sends what uses it on every
  update; use it only for what a widget cannot show, e.g. the length of a
  list to lay out.
  """
  def current(sys, role, param, path \\ nil, default \\ nil) do
    case SecantServiceWeb.SystemView.Widgets.lookup(sys, role, param, path) do
      {:ok, value, _info} -> value
      _ -> default
    end
  end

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
    <section class="rounded-box border bg-base-100 p-3 min-w-0">
      <div class="flex items-center justify-between gap-2 mb-2">
        <div class="min-w-0">
          <h3 class="text-sm font-semibold uppercase tracking-wide">{@title}</h3>
          <p :if={@subtitle} class="text-xs opacity-70 truncate">{@subtitle}</p>
        </div>
        <div :if={@actions != []} class="flex items-center gap-2 whitespace-nowrap">
          {render_slot(@actions)}
        </div>
      </div>
      <div class="flex flex-col gap-2">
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

  attr :class, :string, default: nil
  slot :inner_block, required: true

  @doc "A responsive grid of sections, each as high as its content."
  def grid(assigns) do
    ~H"""
    <div class={["grid grid-cols-1 gap-3 md:grid-cols-2", @class]} style="align-items: start;">
      {render_slot(@inner_block)}
    </div>
    """
  end

  ## Drawings

  attr :viewbox, :string, required: true, doc: "the drawing's coordinates, e.g. `0 0 2000 870`"
  attr :min_width, :integer, required: true, doc: "in pixels; a narrower screen scrolls sideways"
  slot :inner_block, required: true, doc: "the content of the `<svg>`"

  @doc """
  The frame of a drawing of a setup: an `<svg>` as wide as the view, in a
  box that scrolls sideways once the drawing would get narrower than
  `min_width`. Device boxes inside it are `drawing_box/1` in a
  `foreignObject`, pipes take `pipe_style/2`.
  """
  def drawing(assigns) do
    ~H"""
    <div class="overflow-x-auto rounded-box border bg-base-100 p-3">
      <style>
        .hzb-box form { display: inline-flex; gap: 2px; margin: 0; }
        .hzb-box input { width: 6.5em; padding: 0 4px; height: 1.6em; font-size: 11px; }
        .hzb-box button { height: 1.6em; min-height: 0; padding: 0 6px; font-size: 11px; }
        .hzb-box select { width: 100%; height: 1.7em; min-height: 0; padding: 0 20px 0 4px; font-size: 11px; }
      </style>
      <svg viewBox={@viewbox} style={"min-width: #{@min_width}px; width: 100%;"} font-size="16">
        {render_slot(@inner_block)}
      </svg>
    </div>
    """
  end

  attr :title, :string, required: true
  slot :note, doc: "beside the title"
  slot :status, doc: "at the right of the title line"
  slot :inner_block, required: true

  @doc """
  A device box of a `drawing/1`: HTML in a `foreignObject`, in small type,
  with the usual widgets in it. Give the `foreignObject` `overflow="visible"`,
  so a box that grows (a feedback line) is not cut off.
  """
  def drawing_box(assigns) do
    ~H"""
    <div
      xmlns="http://www.w3.org/1999/xhtml"
      class="hzb-box h-full rounded-box border bg-base-100 px-2 py-1 text-xs leading-tight"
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
