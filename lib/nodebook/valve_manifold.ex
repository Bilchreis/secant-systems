defmodule HZB.Systems.ValveManifold do
  @moduledoc """
  nodebook's `ValveManifold:0`: on/off valves switched together, one member
  of the `value`/`target` struct per valve (`valves`).

  The panel lists the valves of the module's `target` datainfo, or the
  `names` given (`RockitValveManifold` fixes them). Each shows its state and
  a switch that writes that one member of `target`.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "ValveManifold"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"valves" => ~w(value target status)},
      optional: %{},
      commands: %{"valves" => ~w(stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Valves"

  attr :groups, :list,
    default: nil,
    doc: """
    `[{heading, valve names}]` in order, or `{heading, names, route}` for a group
    of routing valves (switches): `route.(name, position)` names what the
    position (0, 1 or nil) routes where. Default: all of `target`, ungrouped.
    """

  @doc """
  The valves at `at` as one section. Each valve shows its actual state as a
  dot (the colour of `value`: open like an idle status, closed neutral) and
  a switch for its requested state (`target`), which writes it. A routing
  valve is not open or closed: it shows the route of its current position
  (`value`) in words instead, beside its switch.
  """
  def panel(assigns) do
    role = View.role(assigns.at, "valves")

    assigns =
      View.derive(assigns, fn assigns ->
        groups =
          Enum.map(
            assigns.groups || [{nil, View.struct_members(assigns.sys, role, "target")}],
            fn
              {heading, names} -> {heading, names, nil}
              {heading, names, route} -> {heading, names, route}
            end
          )

        # the words of each routing valve's position, computed here so a
        # value update re-sends only the labels that changed
        routes =
          for {_heading, names, route} <- groups,
              route != nil,
              name <- names,
              into: %{},
              do: {name, route.(name, View.current(assigns.sys, role, "value", name))}

        %{role: role, groups: groups, routes: routes}
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command :if={runs?(@sys, @role, "stop")} sys={@sys} role={@role} command="stop" />
      </:actions>
      <div :for={{heading, names, route} <- @groups} class="flex flex-col gap-1.5">
        <h4 :if={heading} class="text-[11px] font-semibold uppercase tracking-wider text-muted">
          {heading}
        </h4>
        <%!-- a route needs more room than a valve --%>
        <div
          class="grid gap-2"
          style={"grid-template-columns: repeat(auto-fill, minmax(min(100%, #{if route, do: "21rem", else: "13rem"}), 1fr));"}
        >
          <div
            :for={name <- names}
            :if={route}
            class="flex items-center gap-2 rounded-field border border-line bg-base-200/40 px-2.5 py-1.5 text-sm min-w-0"
          >
            <span class="font-mono text-xs font-semibold">{name}</span>
            <.sv_toggle
              sys={@sys}
              role={@role}
              param="target"
              path={name}
              label={@routes[name]}
              class="min-w-0 truncate"
            />
          </div>
          <div
            :for={name <- names}
            :if={!route}
            class="flex items-center justify-between gap-2 rounded-field border border-line bg-base-200/40 px-2.5 py-1.5 text-sm"
          >
            <span class="flex items-center gap-2 font-mono text-xs font-semibold">
              <svg width="12" height="12" viewBox="0 0 12 12" aria-hidden="true">
                <.sv_svg_state sys={@sys} role={@role} param="value" path={name} key="dot">
                  <circle cx="6" cy="6" r="5" class="sv-shape" />
                </.sv_svg_state>
              </svg>
              {name}
            </span>
            <.sv_toggle sys={@sys} role={@role} param="target" path={name} />
          </div>
        </div>
      </div>
    </.section>
    """
  end
end
