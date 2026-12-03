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

  @doc "The role path of `role` under the subsystem role path `at` (nil: the system itself)."
  def role(nil, role), do: role
  def role(at, role), do: at <> "." <> role

  @doc "Declarations with every role path under the subsystem role path `at`."
  def at(nil, declarations), do: declarations

  def at(at, declarations) do
    Map.new(declarations, fn {kind, paths} ->
      {kind, Map.new(paths, fn {path, names} -> {role(at, path), names} end)}
    end)
  end

  @doc "Declarations for an optional part: everything required becomes optional."
  def optional(%{required: required, optional: optional} = declarations) do
    %{declarations | required: %{}, optional: merge_paths(optional, required)}
  end

  @doc "Merges declarations; parameter and command lists are joined."
  def merge(list) do
    Enum.reduce(list, %{required: %{}, optional: %{}, commands: %{}}, fn declarations, acc ->
      %{
        required: merge_paths(acc.required, Map.get(declarations, :required, %{})),
        optional: merge_paths(acc.optional, Map.get(declarations, :optional, %{})),
        commands: merge_paths(acc.commands, Map.get(declarations, :commands, %{}))
      }
    end)
  end

  defp merge_paths(a, b), do: Map.merge(a, b, fn _path, x, y -> Enum.uniq(x ++ y) end)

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

  ## Readouts

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :param, :string, required: true
  attr :path, :string, default: nil
  attr :key, :string, default: nil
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
    assigns =
      SecantServiceWeb.SystemView.Widgets.derive(assigns, fn a ->
        shown = SecantServiceWeb.SystemView.Widgets.lookup(a.sys, a.role, a.param, a.path)

        %{
          text: readout_text(shown, a.digits, a.unit, a.blank),
          state: readout_state(shown),
          title: readout_title(shown),
          id:
            SecantServiceWeb.SystemView.Widgets.dom_id(
              a.sys,
              [:r, a.role, a.param, a.path],
              a.key
            )
        }
      end)

    ~H"""
    <span
      id={@id}
      class={["font-mono tabular-nums", @state, @class]}
      title={@title}
      style={"display: inline-block; min-width: #{@width}ch; text-align: #{@align}; white-space: nowrap;"}
    >
      {@text}
    </span>
    """
  end

  @doc "A number as `readout/1` shows it: `digits` decimals, exponent notation outside 0.001…100000."
  def format_number(value, digits) when is_float(value) do
    magnitude = abs(value)

    if magnitude != 0.0 and (magnitude >= 100_000 or magnitude < 0.001),
      do: :io_lib.format("~.#{max(digits, 1)}e", [value]) |> to_string(),
      else: :erlang.float_to_binary(value, decimals: digits)
  end

  def format_number(value, _digits) when is_integer(value), do: Integer.to_string(value)

  defp readout_text({:ok, "", _info}, _digits, _unit?, blank), do: blank

  defp readout_text({:ok, value, info}, digits, unit?, _blank) when is_number(value) do
    case {unit?, info} do
      {true, %{"unit" => unit}} when is_binary(unit) and unit != "" ->
        format_number(value, digits) <> " " <> unit

      _ ->
        format_number(value, digits)
    end
  end

  defp readout_text({:ok, value, info}, _digits, _unit?, _blank),
    do: SecantServiceWeb.SystemView.Widgets.format(value, info)

  defp readout_text({:error, cls, _msg}, _digits, _unit?, _blank), do: cls
  defp readout_text({:none, _info}, _digits, _unit?, _blank), do: "—"
  defp readout_text(:missing, _digits, _unit?, _blank), do: "missing"

  defp readout_state({:ok, "", _}), do: "text-muted"
  defp readout_state({:error, _, _}), do: "text-error"
  defp readout_state({:none, _}), do: "text-muted"
  defp readout_state(:missing), do: "text-muted italic"
  defp readout_state(_shown), do: nil

  defp readout_title({:error, cls, msg}), do: "#{cls}: #{msg}"
  defp readout_title(:missing), do: "Not available on this node"
  defp readout_title(_shown), do: nil

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :key, :string, default: nil

  @doc """
  `sv_status` in a fixed width, cut off when longer: a status text that
  changes length (most do) then moves nothing around it. The whole text is
  in its tooltip.
  """
  def status(assigns) do
    assigns =
      SecantServiceWeb.SystemView.Widgets.derive(assigns, fn a ->
        %{title: status_title(a.sys, a.role)}
      end)

    ~H"""
    <span
      class="truncate"
      title={@title}
      style="display: inline-block; width: 13rem; text-align: right; vertical-align: middle;"
    >
      <SecantServiceWeb.SystemView.Widgets.sv_status sys={@sys} role={@role} key={@key} />
    </span>
    """
  end

  defp status_title(sys, role) do
    case Map.get(sys.values, {role, "status"}) do
      %{stat_string: text} when is_binary(text) -> text
      %{error_report: [cls, msg | _]} -> "#{cls}: #{msg}"
      _ -> nil
    end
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

  # The widgets' feedback (an invalid draft, "Accepted: …", the node's
  # error) is a line under their field, which would grow the panel and move
  # everything below it: show it floating under the field instead, and let an
  # accepted write fade. Ids and classes are the widgets' own; Tailwind does
  # not scan this repository, so this is plain CSS.

  slot :inner_block, required: true

  @doc """
  The root of every view body here: carries the styles the bodies share
  (widget feedback floats under its field instead of taking a line).
  """
  def root(assigns) do
    ~H"""
    <div class="hzb-view">
      <style>
        .hzb-view :is(form, span):has(> [id$="-feedback"], > [id$="-feedback-draft"]) {
        position: relative;
        }
        .hzb-view [id$="-feedback"], .hzb-view [id$="-feedback-draft"] {
        position: absolute; top: calc(100% + 2px); right: 0; z-index: 20;
        max-width: 24rem; padding: 1px 6px; border: 1px solid currentColor; border-radius: 4px;
        background: var(--color-base-100); box-shadow: 0 1px 4px rgb(0 0 0 / 0.15);
        white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
        }
        .hzb-view [id$="-feedback"].text-st-idle { animation: hzb-fade 4s forwards; }
        @keyframes hzb-fade { 0%, 75% { opacity: 1; } 100% { opacity: 0; visibility: hidden; } }
      </style>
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
end
