defmodule HZB.Systems.PotentiostatChannel.CellPlots do
  @moduledoc """
  The cell's potential and current over time, from one of two sources the
  user switches between: the monitors (`potential_monitor`,
  `current_monitor`), which read while the queue is idle but, on some
  potentiostats, not all the time while a technique runs, or the recorded
  channels (`potential`, `current`), which have data only while one runs.

  A LiveView component, given `sys` and the role paths `monitors` and
  `recorded` (each a `{potential, current}` pair): it keeps the chosen
  source, which starts at the monitors whenever the page loads. Without
  both recorded channels there is no switch, only the monitors' plots.
  """
  use Phoenix.LiveComponent

  import SecantServiceWeb.SystemView.Widgets, only: [sv_plot: 1]

  @sources [
    {"monitors", "Monitors", "The monitors: the present potential and current"},
    {"recorded", "Recorded", "The recorded channels: the samples of the running technique"}
  ]

  @impl true
  def mount(socket), do: {:ok, assign(socket, :source, "monitors")}

  @impl true
  def update(%{id: id, sys: sys, monitors: monitors, recorded: recorded}, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys, monitors: monitors, recorded: recorded)
     |> assign(:recorded?, recorded |> Tuple.to_list() |> Enum.all?(&is_map_key(sys.modules, &1)))}
  end

  @impl true
  def handle_event("source", %{"source" => source}, socket)
      when source in ~w(monitors recorded) do
    {:noreply, assign(socket, :source, source)}
  end

  def handle_event("source", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :sources, @sources)

    ~H"""
    <div id={@id} class="flex flex-col gap-2 min-w-0" data-source={shown(@source, @recorded?)}>
      <div :if={@recorded?} class="flex items-center justify-end gap-2 text-xs">
        <span class="opacity-60">Plots of</span>
        <div class="join" role="group" aria-label="What the plots show">
          <button
            :for={{source, label, title} <- @sources}
            id={@id <> "-" <> source}
            type="button"
            class={[
              "btn btn-xs join-item",
              if(source == @source, do: "btn-active", else: "btn-ghost opacity-60")
            ]}
            aria-pressed={to_string(source == @source)}
            title={title}
            phx-click="source"
            phx-value-source={source}
            phx-target={@myself}
          >
            {label}
          </button>
        </div>
      </div>
      <.sv_plot
        :for={role <- roles(shown(@source, @recorded?), @monitors, @recorded)}
        sys={@sys}
        role={role}
        height={200}
      />
    </div>
    """
  end

  defp shown("recorded", true), do: "recorded"
  defp shown(_source, _recorded?), do: "monitors"

  defp roles("recorded", _monitors, recorded), do: Tuple.to_list(recorded)
  defp roles("monitors", monitors, _recorded), do: Tuple.to_list(monitors)
end
