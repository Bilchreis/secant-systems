defmodule HZB.Systems.BatteryHotel.Overview do
  @moduledoc """
  The slots of the battery hotel side by side: a card per slot with what its
  queue does and the cell's potential, current, pressure and temperature
  (`HZB.Systems.BatteryHotelSlot.summary/1`). Nothing is operated here: a
  card is a link to the view of its slot, live from a live view and in the
  same session, at the same time, from a historical one.

  A LiveView component, given `sys`, the role path `at` of the hotel and the
  role paths of its slots as `slots` (`{role path, title}`). It looks the
  addresses of the slots' views up once the page is connected
  (`HZB.Systems.SubsystemLinks`); until then, and for a slot without a view,
  the card is no link.
  """
  use Phoenix.LiveComponent

  alias HZB.Systems.{BatteryHotelSlot, SubsystemLinks, View}
  alias SecantServiceWeb.SystemView.Widgets

  @impl true
  def mount(socket), do: {:ok, assign(socket, links: %{}, looked_up?: false)}

  # `sys` is new on every value update: the rest is assigned piece by piece
  @impl true
  def update(%{id: id, sys: sys, slots: slots}, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys)
     |> assign(
       :slots,
       for({slot, title} <- slots, BatteryHotelSlot.summary?(sys, slot), do: {slot, title})
     )
     |> assign(:query, SubsystemLinks.at_query(sys.mode, sys.at))
     |> look_up(sys, Enum.map(slots, &elem(&1, 0)))}
  end

  defp look_up(%{assigns: %{looked_up?: false}} = socket, sys, roles) do
    if connected?(socket) do
      origin = SubsystemLinks.origin(sys)

      socket
      |> assign(:looked_up?, true)
      |> start_async(:links, fn -> SubsystemLinks.lookup(origin, roles) end)
    else
      socket
    end
  end

  defp look_up(socket, _sys, _roles), do: socket

  @impl true
  def handle_async(:links, {:ok, links}, socket), do: {:noreply, assign(socket, :links, links)}
  # without the addresses the cards stay what they are
  def handle_async(:links, {:exit, _reason}, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id}>
      <p :if={@slots == []} class="text-sm opacity-70">No slot in this hotel.</p>
      <div
        :if={@slots != []}
        class="grid gap-3"
        style="grid-template-columns: repeat(auto-fill, minmax(min(100%, 22rem), 1fr));"
      >
        <.card
          :for={{slot, title} <- @slots}
          id={@id <> "-" <> slot}
          sys={@sys}
          slot={slot}
          title={title}
          href={@links[slot] && @links[slot] <> @query}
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
    <div id={@id} class="rounded-box border bg-base-100 p-3 min-w-0">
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
      class="block rounded-box border bg-base-100 p-3 min-w-0 transition-colors hover:bg-base-200"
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
    <div class="flex items-center justify-between gap-2 mb-2">
      <h3 class="text-sm font-semibold uppercase tracking-wide whitespace-nowrap">
        {@title}<span :if={@linked} class="opacity-50" aria-hidden="true"> ›</span>
      </h3>
      <Widgets.sv_status :if={@queue?} sys={@sys} role={@queue} width={22} />
    </div>
    <BatteryHotelSlot.summary sys={@sys} at={@slot} />
    """
  end
end
