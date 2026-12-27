defmodule HZB.Systems.Compounds do
  @moduledoc """
  A table of compounds and their concentrations: `value` is an array of
  numbers, a second array parameter names its elements. Used by
  `GasChromatograph` (`_peak_list`) and `FTIRGasAnalyzer` (`_gas_type`).

  The rows follow the names read now, so the table is re-sent with each
  update of them; both arrays are short (one element per compound).
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Layout, only: [sv_scroll: 1]
  import SecantServiceWeb.SystemView.Widgets

  alias HZB.Systems.View

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :names, :string, required: true, doc: "the parameter naming the elements of `value`"

  def table(assigns) do
    assigns =
      View.derive(assigns, fn assigns ->
        %{count: max(View.length_of(assigns.sys, assigns.role, "value"), 0)}
      end)

    ~H"""
    <.sv_scroll height="16rem" label="Concentrations">
      <table class="table w-full text-sm">
        <thead>
          <tr>
            <th>Compound</th><th class="text-right">Concentration</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={index <- indexes(@count)}>
            <td><.sv_value sys={@sys} role={@role} param={@names} path={"#{index}"} /></td>
            <td class="text-right font-mono tabular-nums">
              <HZB.Systems.View.readout sys={@sys} role={@role} param="value" path={"#{index}"} />
            </td>
          </tr>
        </tbody>
      </table>
      <p :if={@count == 0} class="text-sm opacity-70">No result yet.</p>
    </.sv_scroll>
    """
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
