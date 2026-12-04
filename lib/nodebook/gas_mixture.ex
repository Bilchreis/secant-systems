defmodule HZB.Systems.GasMixture do
  @moduledoc """
  nodebook's `GasMixture:0`: a gas mixture made by a group of flow
  controllers, set as a composition and a total flow (`composition`), and
  optionally chosen from stored mixtures (`preset`).

  The panel shows the mixture's plot (the fractions stacked, the total flow
  below) above one form for the whole `target`: the composition table has
  one row per gas of the current `value`, and the fractions and the total
  flow are sent together with one Set button, since the node checks them
  together.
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

  @doc "The gas mixture at `at` as a section: its plot above the form that sets it."
  def panel(assigns) do
    composition = View.role(assigns.at, "composition")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          composition: composition,
          preset: View.role(assigns.at, "preset"),
          gases: gases(assigns.sys, composition)
        }
      end)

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
      <.sv_plot :if={@plot} sys={@sys} role={@composition} height={340} />
      <.sv_form sys={@sys} role={@composition} param="target" label="Set mixture">
        <div class="overflow-x-auto">
          <table class="table table-sm w-full text-sm">
            <thead>
              <tr>
                <th>Gas</th><th class="text-right">Now</th><th>New</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={index <- indexes(@gases)}>
                <td>
                  <.sv_value
                    sys={@sys}
                    role={@composition}
                    param="value"
                    path={"gas_list.#{index}"}
                  />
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
                  <.sv_field
                    sys={@sys}
                    role={@composition}
                    param="target"
                    path={"composition.#{index}"}
                  />
                </td>
              </tr>
              <tr>
                <td class="font-semibold">Total flow</td>
                <td class="text-right font-mono tabular-nums">
                  <.readout
                    sys={@sys}
                    role={@composition}
                    param="value"
                    path="total_flow"
                    digits={1}
                    width={12}
                  />
                </td>
                <td>
                  <.sv_field sys={@sys} role={@composition} param="target" path="total_flow" />
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </.sv_form>
    </.section>
    """
  end

  # one row per gas of the current value, else of the target's fixed length
  defp gases(sys, composition) do
    case View.length_of(sys, composition, "value", "gas_list") do
      0 ->
        case View.member_info(sys, composition, "target", "gas_list") do
          %{"maxlen" => n, "minlen" => n} when is_integer(n) -> n
          _ -> 0
        end

      n ->
        n
    end
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
