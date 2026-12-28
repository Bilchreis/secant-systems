defmodule HZB.Systems.GasRouting do
  @moduledoc """
  nodebook's `GasRouting:0`: the operation mode of a gas supply per domain,
  one enum member of the `value`/`target` struct per domain (`operation`).

  The panel lists the domains of the module's `target` datainfo, or the
  `domains` given (`RockitGasRouting` fixes them), each with its mode and a
  select; the selects are sent together, as one `target`, with one Set
  button.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "GasRouting"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Thumbnail.routing/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"operation" => ~w(value target status)},
      optional: %{},
      commands: %{"operation" => ~w(stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Gas routing"

  attr :domains, :list,
    default: nil,
    doc: "the domains to show, in order; default: all of `target`"

  @doc "The operation modes at `at` as a section."
  def panel(assigns) do
    role = View.role(assigns.at, "operation")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          role: role,
          domains: assigns.domains || View.struct_members(assigns.sys, role, "target")
        }
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command :if={runs?(@sys, @role, "stop")} sys={@sys} role={@role} command="stop" />
      </:actions>
      <.sv_form sys={@sys} role={@role} param="target" label="Set modes">
        <div class="overflow-x-auto">
          <table class="table table-sm w-full text-sm">
            <thead>
              <tr>
                <th>Domain</th><th>Mode</th><th>New</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={domain <- @domains}>
                <td class="whitespace-nowrap font-semibold">{humanize(domain)}</td>
                <td class="font-mono">
                  <.sv_value sys={@sys} role={@role} param="value" path={domain} />
                </td>
                <td><.sv_field sys={@sys} role={@role} param="target" path={domain} /></td>
              </tr>
            </tbody>
          </table>
        </div>
      </.sv_form>
    </.section>
    """
  end

  defp humanize(name), do: name |> String.replace("_", " ") |> String.capitalize()
end
