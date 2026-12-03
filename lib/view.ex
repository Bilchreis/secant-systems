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

  ## Layout

  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  slot :actions
  slot :inner_block, required: true

  @doc "A titled section of a view: a bordered box with a heading and optional actions."
  def section(assigns) do
    ~H"""
    <section class="rounded-box border bg-base-100 p-3 min-w-0">
      <div class="flex flex-wrap items-center justify-between gap-2 mb-2">
        <div class="min-w-0">
          <h3 class="text-sm font-semibold uppercase tracking-wide">{@title}</h3>
          <p :if={@subtitle} class="text-xs opacity-70 truncate">{@subtitle}</p>
        </div>
        <div :if={@actions != []} class="flex flex-wrap items-center gap-2">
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

  @doc "A responsive grid of sections."
  def grid(assigns) do
    ~H"""
    <div class={["grid grid-cols-1 gap-3 md:grid-cols-2", @class]}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
