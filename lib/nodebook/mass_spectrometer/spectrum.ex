defmodule HZB.Systems.MassSpectrometer.Spectrum do
  @moduledoc """
  The `spectrum` role of `HZB.Systems.MassSpectrometer`, for the dashboard:
  a card with the scan settings that matter while measuring (scan cycle,
  mode, vacuum pressure) and go/stop, in place of the generic card's value,
  which for a spectrum is a long array; and the spectrum plotted against
  `_mass`.
  """
  @behaviour SecantServiceWeb.SystemRole
  use Phoenix.Component

  import SecantServiceWeb.Systems.Components

  alias SecantService.PlotDB.{ArrayPlot, LabelSource}

  def required_parameters, do: ~w(value _mass)

  def card,
    do: %{body: &body/1, shown_parameters: ~w(_scan_cycle mode _vacuum_pressure)}

  def plot,
    do: %ArrayPlot{labels: %LabelSource{param: "_mass", template: "m/z {}"}, axis_name: "m/z"}

  def body(assigns) do
    ~H"""
    <div class="flex flex-col gap-1.5">
      <.card_status node={@node} module={@module} node_state={@node_state} />
      <.row label="Vacuum pressure">
        <.card_param node={@node} module={@module} location={@location} name="_vacuum_pressure" />
      </.row>
      <.row label="Scan">
        <.card_param node={@node} module={@module} location={@location} name="_scan_cycle" />
      </.row>
      <.row label="Mode">
        <.card_param node={@node} module={@module} location={@location} name="mode" />
      </.row>
      <div class="flex flex-wrap gap-2">
        <.card_command node={@node} module={@module} location={@location} name="go" />
        <.card_command node={@node} module={@module} location={@location} name="stop" />
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  slot :inner_block, required: true

  # a card line with its label (card_param's row shows the value alone)
  defp row(assigns) do
    ~H"""
    <div class="flex items-center justify-between gap-2 text-sm">
      <span class="opacity-70 whitespace-nowrap">{@label}</span>
      <div class="min-w-0">{render_slot(@inner_block)}</div>
    </div>
    """
  end
end
