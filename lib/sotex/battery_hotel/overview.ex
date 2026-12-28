defmodule HZB.Systems.BatteryHotel.Overview do
  @moduledoc """
  The slots of the battery hotel side by side: a card per slot with what its
  queue does and the cell's potential, current, pressure and temperature
  (`HZB.Systems.BatteryHotelSlot.summary/1`). Nothing is operated here: a
  card is a link to the view of its slot, live from a live view and in the
  same recording, at the same time, from a historical one. The card of a slot
  without a view is no link.

  A LiveView component, given `sys`, the role path `at` of the hotel and the
  role paths of its slots as `slots` (`{role path, title}`).
  """
  use Phoenix.LiveComponent

  alias HZB.Systems.{BatteryHotelSlot, View}
  alias SecantServiceWeb.SystemView.Widgets

  # `sys` is new on every value update: the rest is assigned piece by piece
  @impl true
  def update(%{id: id, sys: sys, slots: slots}, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys)
     |> assign(
       :slots,
       for({slot, title} <- slots, BatteryHotelSlot.summary?(sys, slot), do: {slot, title})
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id}>
      <p :if={@slots == []} class="text-sm opacity-70">No slot in this hotel.</p>
      <div
        :if={@slots != []}
        class="grid gap-3"
        style="grid-template-columns: repeat(auto-fit, minmax(min(100%, max(22rem, (100% - 1.5rem) / 3)), 1fr));"
      >
        <.card
          :for={{slot, title} <- @slots}
          id={@id <> "-" <> slot}
          sys={@sys}
          slot={slot}
          title={title}
          href={Widgets.subsystem_path(@sys, slot)}
        />
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :sys, :map, required: true
  attr :slot, :string, required: true
  attr :title, :string, required: true
  attr :href, :string, default: nil

  defp card(%{href: nil} = assigns) do
    ~H"""
    <div id={@id} class="sv-panel rounded-box border border-line bg-base-100 p-3 min-w-0">
      <.content sys={@sys} slot={@slot} title={@title} />
    </div>
    """
  end

  defp card(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={@href}
      title={"Open " <> @title}
      class="sv-panel rounded-box border border-line bg-base-100 p-3 min-w-0 transition-colors hover:bg-base-200"
      style="color: inherit; text-decoration: none;"
    >
      <.content sys={@sys} slot={@slot} title={@title} linked />
    </.link>
    """
  end

  attr :sys, :map, required: true
  attr :slot, :string, required: true
  attr :title, :string, required: true
  attr :linked, :boolean, default: false

  defp content(assigns) do
    assigns =
      View.derive(assigns, fn a ->
        queue = View.role(a.slot, "potentiostat.queue")
        %{queue: queue, queue?: Widgets.present?(a.sys, queue)}
      end)

    ~H"""
    <div class="sv-panel-heading flex items-center justify-between gap-2 mb-2">
      <h3 class="text-base font-semibold tracking-tight whitespace-nowrap">
        {@title}<span :if={@linked} class="text-ink" aria-hidden="true"> ↗</span>
      </h3>
      <Widgets.sv_status :if={@queue?} sys={@sys} role={@queue} width={22} />
    </div>
    <BatteryHotelSlot.summary sys={@sys} at={@slot} />
    """
  end
end
