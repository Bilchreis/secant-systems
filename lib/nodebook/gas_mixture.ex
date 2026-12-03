defmodule HZB.Systems.GasMixture do
  @moduledoc """
  nodebook's `GasMixture:0`: a gas mixture made by a group of flow
  controllers, set as a composition and a total flow (`composition`), and
  optionally chosen from stored mixtures (`preset`).

  The composition table has one row per gas of the current `value`; each
  fraction and the total flow write one member of `target`.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, field: 1, readout: 1, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "GasMixture"
  def versions, do: [0]
  def roles(0), do: %{"composition" => HZB.Systems.GasMixture.Composition}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"composition" => ~w(value target status)},
      optional: %{"composition" => ~w(_gas_list), "preset" => ~w(value target status)},
      commands: %{"composition" => ~w(stop), "preset" => ~w(stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Gas mixture"
  attr :plot, :boolean, default: true

  @doc "The gas mixture at `at` as a section."
  def panel(assigns) do
    composition = View.role(assigns.at, "composition")

    assigns =
      assign(assigns,
        composition: composition,
        preset: View.role(assigns.at, "preset"),
        gases: View.length_of(assigns.sys, composition, "value", "gas_list")
      )

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@composition} />
        <.sv_command
          :if={runs?(@sys, @composition, "stop")}
          sys={@sys}
          role={@composition}
          command="stop"
        />
      </:actions>
      <.field :if={present?(@sys, @preset)} label="Preset">
        <.sv_value sys={@sys} role={@preset} param="value" />
        <.sv_choice sys={@sys} role={@preset} param="target" />
      </.field>
      <div class="overflow-x-auto">
        <table class="table w-full text-sm">
          <thead>
            <tr>
              <th>Gas</th><th class="text-right">Fraction</th><th>Set</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={index <- indexes(@gases)}>
              <td>
                <.sv_value sys={@sys} role={@composition} param="value" path={"gas_list.#{index}"} />
              </td>
              <td class="text-right font-mono tabular-nums">
                <.readout
                  sys={@sys}
                  role={@composition}
                  param="value"
                  path={"composition.#{index}"}
                  digits={1}
                  width={7}
                />
              </td>
              <td>
                <.sv_input
                  sys={@sys}
                  role={@composition}
                  param="target"
                  path={"composition.#{index}"}
                />
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <.field label="Total flow">
        <.readout
          sys={@sys}
          role={@composition}
          param="value"
          path="total_flow"
          digits={1}
          width={12}
        />
        <.sv_input sys={@sys} role={@composition} param="target" path="total_flow" />
      </.field>
      <.sv_plot :if={@plot} sys={@sys} role={@composition} height={200} />
    </.section>
    """
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
