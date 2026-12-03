defmodule HZB.Systems.MassFlowController.Flow do
  @moduledoc """
  The `flow` role of `HZB.Systems.MassFlowController`, for the dashboard: a
  card with the gas as a badge beside the status, the flow, the target and
  the setpoint the controller regulates to now, and a module plot of flow, target and
  setpoint, with the control valve's opening on a second axis (hidden at
  first).
  """
  @behaviour SecantServiceWeb.SystemRole
  use Phoenix.Component

  import SecantServiceWeb.Systems.Components

  alias SecantService.PlotDB.{LinesPlot, Trace}

  def required_parameters, do: ~w(value target)

  def card,
    do: %{
      body: &body/1,
      shown_parameters: ~w(value target setpoint _gastype)
    }

  def plot do
    %LinesPlot{
      axes: [%{name: "flow"}, %{name: "valve", unit: "%"}],
      traces: [
        %Trace{param: "value", label: "flow"},
        %Trace{param: "target", label: "target", setpoint?: true},
        %Trace{param: "setpoint", label: "setpoint", hidden?: true},
        %Trace{param: "_valveposition", label: "valve", axis: 1, hidden?: true}
      ]
    }
  end

  def body(assigns) do
    ~H"""
    <div class="flex flex-col gap-1.5">
      <style>
        .hzb-gas-badge span { font-size: 0.95rem; font-weight: 600; line-height: 1.4; }
      </style>
      <div class="flex items-start justify-between gap-2">
        <.card_status node={@node} module={@module} node_state={@node_state} />
        <span
          class="hzb-gas-badge shrink-0 rounded-box border bg-base-200 px-2"
          title="Gas the controller is set up for"
        >
          <.card_param node={@node} module={@module} location={@location} name="_gastype" />
        </span>
      </div>
      <.card_param node={@node} module={@module} location={@location} name="value" variant={:hero} />
      <.card_param node={@node} module={@module} location={@location} name="target" variant={:target} />
      <.row label="Setpoint">
        <.card_param node={@node} module={@module} location={@location} name="setpoint" />
      </.row>
      <.card_sparkline node={@node} module={@module} />
      <.card_command node={@node} module={@module} location={@location} name="stop" />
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
