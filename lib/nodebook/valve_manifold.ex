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
  import HZB.Systems.View, only: [section: 1, runs?: 3]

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

  def body(assigns), do: ~H"<.panel sys={@sys} />"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Valves"
  attr :names, :list, default: nil, doc: "the valves to show, in order; default: all of `target`"

  @doc "The valves at `at` as a section."
  def panel(assigns) do
    role = View.role(assigns.at, "valves")

    assigns =
      assigns
      |> assign(:role, role)
      |> assign(:names, assigns.names || View.struct_members(assigns.sys, role, "target"))

    ~H"""
    <.section title={@title}>
      <:actions>
        <.sv_status sys={@sys} role={@role} />
        <.sv_command :if={runs?(@sys, @role, "stop")} sys={@sys} role={@role} command="stop" />
      </:actions>
      <div class="grid grid-cols-2 gap-2 md:grid-cols-3 lg:grid-cols-4">
        <div
          :for={name <- @names}
          class="flex items-center justify-between gap-2 rounded-box border px-2 py-1 text-sm"
        >
          <span class="font-semibold">{name}</span>
          <span class="font-mono"><.sv_value sys={@sys} role={@role} param="value" path={name} /></span>
          <.sv_toggle sys={@sys} role={@role} param="target" path={name} />
        </div>
      </div>
    </.section>
    """
  end
end
