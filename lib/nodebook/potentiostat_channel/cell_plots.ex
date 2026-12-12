defmodule HZB.Systems.PotentiostatChannel.CellPlots do
  @moduledoc """
  The cell's potential and current over time, from one of two sources: the
  monitors (`potential_monitor`, `current_monitor`), which read while the
  queue is idle but, on some potentiostats, not all the time while a
  technique runs, or the recorded channels (`potential`, `current`), which
  have data only while one runs.

  By itself ("Auto") it shows the recorded channels while the queue runs
  (`HZB.Systems.PotentiostatChannel.Controls.phase/2`) and the monitors
  otherwise; the user can fix either. Each plot is headed by what it shows.

  A LiveView component, given `sys` and the role paths `queue`, `monitors`
  and `recorded` (each of the latter a `{potential, current}` pair): it
  keeps the choice, which starts at Auto whenever the page loads. Without
  both recorded channels there is no switch, only the monitors' plots.
  """
  use Phoenix.LiveComponent

  import SecantServiceWeb.SystemView.Widgets, only: [sv_plot: 1]

  alias HZB.Systems.PotentiostatChannel.Controls

  @choices [
    {"auto", "Auto", "Recorded samples while the queue runs, live readings otherwise"},
    {"monitors", "Live", "The monitors: the present potential and current"},
    {"recorded", "Recorded", "The recorded channels: the samples of the running measurement"}
  ]

  @impl true
  def mount(socket), do: {:ok, assign(socket, :source, "auto")}

  @impl true
  def update(%{id: id, sys: sys, monitors: monitors, recorded: recorded} = assigns, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys, monitors: monitors, recorded: recorded)
     |> assign(:recorded?, recorded |> Tuple.to_list() |> Enum.all?(&is_map_key(sys.modules, &1)))
     |> assign(
       :recording?,
       is_binary(assigns[:queue]) and Controls.recording?(Controls.phase(sys, assigns.queue))
     )
     |> show()}
  end

  @impl true
  def handle_event("source", %{"source" => source}, socket)
      when source in ~w(auto monitors recorded) do
    {:noreply, socket |> assign(:source, source) |> show()}
  end

  def handle_event("source", _params, socket), do: {:noreply, socket}

  # what the plots show, of the choice and the queue: an assign, so that a
  # reading that changes neither re-sends nothing
  defp show(socket) do
    %{source: source, recorded?: recorded?, recording?: recording?} = socket.assigns
    shown = shown(source, recorded?, recording?)

    {potential, current} =
      if shown == "recorded", do: socket.assigns.recorded, else: socket.assigns.monitors

    assign(socket, shown: shown, potential: potential, current: current)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="flex flex-col gap-2 min-w-0" data-source={@shown}>
      <div :if={@recorded?} class="flex flex-wrap items-center justify-between gap-2 text-xs">
        <span id={@id <> "-shown"} class="opacity-70">{caption(@shown, @source)}</span>
        <div class="join" role="group" aria-label="What the plots show">
          <button
            :for={{source, label, title} <- choices()}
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
      <div class="flex flex-col min-w-0">
        <h4 class="text-xs font-semibold uppercase tracking-wide opacity-70">Potential</h4>
        <.sv_plot sys={@sys} role={@potential} height={200} />
      </div>
      <div class="flex flex-col min-w-0">
        <h4 class="text-xs font-semibold uppercase tracking-wide opacity-70">Current</h4>
        <.sv_plot sys={@sys} role={@current} height={200} />
      </div>
    </div>
    """
  end

  defp choices, do: @choices

  defp shown("recorded", true, _recording?), do: "recorded"
  defp shown("auto", true, true), do: "recorded"
  defp shown(_source, _recorded?, _recording?), do: "monitors"

  defp caption("recorded", "auto"), do: "Recorded samples, as the queue runs"
  defp caption("monitors", "auto"), do: "Live readings, as the queue does not run"
  defp caption("recorded", _fixed), do: "Recorded samples"
  defp caption("monitors", _fixed), do: "Live readings"
end
