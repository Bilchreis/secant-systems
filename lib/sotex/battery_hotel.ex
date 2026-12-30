defmodule HZB.Systems.BatteryHotel do
  @moduledoc """
  SOTEX's `BatteryHotel:0`: the battery hotel, a system of its six slots
  (`slot1` … `slot6`, each a `BatteryHotelSlot`).

  The view is an overview and operates nothing: a card per slot shows what
  the slot's queue does and the cell's potential, current, pressure and
  temperature, and leads to the view of that slot
  (`HZB.Systems.BatteryHotel.Overview`, `HZB.Systems.BatteryHotelSlot`).

  No slot is required, and of a slot nothing is: the view shows the slots a
  hotel has, each with what it has.
  The simulated battery hotel declares the system
  (`test/fixtures/nodes/sotex_hotel.json`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.BatteryHotel.Overview
  alias HZB.Systems.{BatteryHotelSlot, View}
  alias SecantServiceWeb.SystemView.Widgets

  @slots for n <- 1..6, do: {"slot#{n}", "Slot #{n}"}

  def system, do: "BatteryHotel"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.battery_hotel/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads, under the subsystem role path `at`."
  def declarations(at) do
    View.merge(
      for {slot, _title} <- @slots do
        BatteryHotelSlot.summary_declarations(View.role(at, slot))
      end
    )
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The hotel at `at`: its slots as cards."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn a ->
        %{
          id: Widgets.dom_id(a.sys, [:battery_hotel, a.at || ""]),
          slots: for({slot, title} <- @slots, do: {View.role(a.at, slot), title})
        }
      end)

    ~H"""
    <.live_component module={Overview} id={@id} sys={@sys} slots={@slots} />
    """
  end
end
