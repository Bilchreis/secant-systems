defmodule HZB.Systems.RockitGasAnalysis.Plots do
  @moduledoc """
  The plots of the gas analyzers of a `RockitGasAnalysis`, one at a time:
  the mass spectrometer's spectrum, the gas chromatograph's
  concentrations, the FTIR's concentrations and its spectrum. A tab for
  each of them the setup has (each analyzer is optional), and the status of
  the analyzer shown beside them.

  A LiveView component, given `sys`, `at` (the role path of the gas
  analysis) and `height` (of the plot, in pixels): it keeps the plot
  chosen, which starts at the first one the setup has whenever the page
  loads. Only the plot shown is rendered, and so loaded.
  """
  use Phoenix.LiveComponent

  import SecantServiceWeb.SystemView.Widgets, only: [sv_plot: 1, sv_status: 1]

  alias HZB.Systems.View

  # key, tab, what it shows, role path under the gas analysis
  @plots [
    {"ms", "MS", "Mass spectrometer: spectrum", "mass_spectrometer.spectrum"},
    {"gc", "GC", "Gas chromatograph: concentrations", "gas_chromatograph.concentration"},
    {"ftir", "FTIR", "FTIR: concentrations", "ftir.concentration"},
    {"ftir_spectrum", "FTIR spectrum", "FTIR: spectrum", "ftir.spectrum"}
  ]

  @doc "The role paths of the plots, under the gas analysis at `at`."
  def roles(at), do: for({_key, _tab, _title, role} <- @plots, do: View.role(at, role))

  @impl true
  def mount(socket), do: {:ok, assign(socket, :choice, nil)}

  @impl true
  def update(%{id: id, sys: sys, at: at} = assigns, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys, height: Map.get(assigns, :height, 160))
     |> assign(
       :tabs,
       for(
         {key, tab, title, role} <- @plots,
         role = View.role(at, role),
         is_map_key(sys.modules, role),
         do: {key, tab, title, role}
       )
     )
     |> show()}
  end

  @impl true
  def handle_event("show", %{"plot" => key}, socket),
    do: {:noreply, socket |> assign(:choice, key) |> show()}

  # the plot shown: the one chosen, while the setup has it, else the first
  defp show(socket) do
    %{tabs: tabs, choice: choice} = socket.assigns
    shown = List.keyfind(tabs, choice, 0) || List.first(tabs)
    assign(socket, :shown, shown)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      id={@id}
      class="sc-surface rounded-box border border-line bg-base-100 px-2.5 py-1.5 text-xs"
      style="box-sizing: border-box; min-height: 100%; display: flex; flex-direction: column; gap: 4px;"
    >
      <div class="flex flex-wrap items-center gap-2">
        <span class="font-semibold">Gas analysis</span>
        <div :if={@shown} class="join" role="tablist" aria-label="Gas analysis plot">
          <button
            :for={{key, tab, title, _role} <- @tabs}
            id={@id <> "-" <> key}
            type="button"
            role="tab"
            class={[
              "btn btn-xs join-item",
              if(key == elem(@shown, 0), do: "btn-active", else: "btn-ghost opacity-60")
            ]}
            aria-selected={to_string(key == elem(@shown, 0))}
            title={title}
            phx-click="show"
            phx-value-plot={key}
            phx-target={@myself}
          >
            {tab}
          </button>
        </div>
        <span style="flex: 1;"></span>
        <span :if={@shown} style="min-width: 0; max-width: 45%;">
          <.sv_status sys={@sys} role={elem(@shown, 3)} key="gas_analysis_plots" />
        </span>
      </div>
      <div :if={@shown} id={@id <> "-shown"} data-plot={elem(@shown, 0)} class="flex min-w-0">
        <.sv_plot sys={@sys} role={elem(@shown, 3)} height={@height} />
      </div>
      <span :if={!@shown} class="opacity-60">No gas analyzer</span>
    </div>
    """
  end
end
