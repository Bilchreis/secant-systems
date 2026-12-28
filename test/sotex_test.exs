defmodule HZB.Systems.SotexTest do
  @moduledoc """
  The views of the SOTEX battery hotel and of its slots, against the
  description of the deployment's simulated hotel node
  (`test/fixtures/nodes/sotex_hotel.json`).
  """
  use SecantSystems.ViewCase, async: true

  require Phoenix.LiveViewTest

  @environment ~w(pressure_control pressure temperature_control temperature)

  defp hotel, do: load_node("sotex_hotel")
  defp doc(html), do: LazyHTML.from_fragment(html)
  defp count(html, selector), do: html |> doc() |> LazyHTML.query(selector) |> Enum.count()
  defp text(html, selector), do: html |> doc() |> LazyHTML.query(selector) |> LazyHTML.text()
  defp titles(html), do: html |> doc() |> LazyHTML.query("h3") |> Enum.map(&LazyHTML.text/1)

  defp without_roles(node, local_name, roles),
    do: Enum.reduce(roles, node, &without_role(&2, local_name, &1))

  describe "BatteryHotelSlot" do
    @values %{
      {"potentiostat.queue", "status"} => [300, "running"],
      {"potentiostat.queue", "_current_technique"} => "CV",
      {"potentiostat.queue", "_queue_length"} => 3,
      {"potentiostat.potential_monitor", "value"} => 3.7,
      {"potentiostat.current_monitor", "value"} => 0.0125,
      {"pressure.pressure", "value"} => 12.5,
      {"pressure_control.pressure", "value"} => 12.4,
      {"pressure_control.pressure", "target"} => 13.0,
      {"temperature.temperature", "value"} => 24.9,
      {"temperature_control.temperature", "value"} => 25.2,
      {"temperature_control.temperature", "target"} => 25.0
    }

    test "draws the slot in the channel, over the cell's environment, live and recorded" do
      for mode <- [:live, :historical] do
        html = render_node_view(hotel(), "slot1", values: @values, mode: mode)
        refute html =~ ~r/>\s*missing\s*</

        drawing = "svg[viewBox='0 0 540 312']"
        assert count(html, drawing) == 1
        assert text(html, drawing) =~ ~r/Pressure.*Temperature.*Potentiostat/s
        assert text(html, drawing) =~ "12.500 bar"
        assert text(html, drawing) =~ "24.9 °C"
        assert text(html, drawing) =~ "3.7000 V"
        assert text(html, drawing) =~ ~r/Runs\s+CV/
        assert text(html, drawing) =~ ~r/Waiting\s+3/

        assert titles(html) |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == "")) == [
                 "Potentiostat channel",
                 "Voltammogram",
                 "Cell",
                 "Pressure control",
                 "Temperature control",
                 "Cell pressure",
                 "Cell temperature"
               ]
      end
    end

    test "sets the pressure and the temperature from the drawing, in a live view only" do
      targets = "svg foreignObject form input[name=value]"

      html = render_node_view(hotel(), "slot1", values: @values)
      assert count(html, targets) == 2
      assert count(html, targets <> "[disabled]") == 0

      html = render_node_view(hotel(), "slot1", values: @values, mode: :historical)
      assert count(html, targets) == count(html, targets <> "[disabled]")
    end

    test "needs only the potentiostat channel" do
      refute match?(
               {:ok, _, _},
               match_node_view(without_role(hotel(), "slot1", "potentiostat"), "slot1")
             )

      bare = without_roles(hotel(), "slot1", @environment)
      assert {:ok, _definition, _match} = match_node_view(bare, "slot1")

      for mode <- [:live, :historical] do
        html = render_node_view(bare, "slot1", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        drawing = text(html, "svg[viewBox='0 0 540 312']")
        assert drawing =~ "Potentiostat"
        refute drawing =~ "Pressure"
        refute drawing =~ "Temperature"

        assert Enum.map(titles(html), &String.trim/1) --
                 ["Potentiostat channel", "Voltammogram", "Cell"] == []
      end
    end

    test "a slot without a sensor or without a controller shows the other" do
      for {gone, title, kept} <- [
            {"pressure", "Cell pressure", "Pressure control"},
            {"temperature_control", "Temperature control", "Cell temperature"}
          ],
          mode <- [:live, :historical] do
        html = render_node_view(without_role(hotel(), "slot1", gone), "slot1", mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        refute html =~ title
        assert html =~ kept
        assert text(html, "svg[viewBox='0 0 540 312']") =~ ~r/Pressure.*Temperature/s
      end
    end
  end

  describe "BatteryHotel" do
    @values %{
      {"slot2.potentiostat.queue", "status"} => [300, "running"],
      {"slot2.potentiostat.queue", "_current_technique"} => "GCPL",
      {"slot2.potentiostat.queue", "_queue_length"} => 2,
      {"slot2.potentiostat.potential_monitor", "value"} => 3.7,
      {"slot2.potentiostat.current_monitor", "value"} => 0.0125,
      {"slot2.pressure.pressure", "value"} => 12.5,
      {"slot2.pressure_control.pressure", "target"} => 13.0,
      {"slot2.temperature.temperature", "value"} => 24.9,
      {"slot2.temperature_control.temperature", "target"} => 25.0
    }

    test "shows a card per slot with its readings, live and recorded" do
      for mode <- [:live, :historical] do
        html = render_node_view(hotel(), "hotel", values: @values, mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        assert Enum.map(titles(html), &String.trim/1) == for(n <- 1..6, do: "Slot #{n}")

        assert count(html, ".sv-panel > .sv-panel-heading") == 6
        card = text(html, "[id$='-slot2']")
        assert card =~ "running"
        assert card =~ ~r/Runs\s+GCPL\s+·\s+2\s+waiting/
        assert card =~ "3.7000 V"
        assert card =~ "0.0125 A"
        assert card =~ ~r/Pressure\s+12.50 bar\s+→\s+13.00 bar/
        assert card =~ ~r/Temperature\s+24.9 °C\s+→\s+25.0 °C/
      end
    end

    test "operates nothing" do
      html = render_node_view(hotel(), "hotel", values: @values)
      assert count(html, "form, input, select, button") == 0
      {:ok, _definition, match} = match_node_view(hotel(), "hotel")
      assert match.commands == %{}
    end

    test "shows the slots a hotel has, each with what it has" do
      node =
        hotel()
        |> without_role("hotel", "slot6")
        |> without_roles("slot3", @environment)
        |> without_role("slot4", "pressure")

      assert {:ok, _definition, _match} = match_node_view(node, "hotel")

      for mode <- [:live, :historical] do
        html =
          render_node_view(node, "hotel",
            mode: mode,
            values: %{{"slot4.pressure_control.pressure", "value"} => 7.25}
          )

        refute html =~ ~r/>\s*missing\s*</
        assert Enum.map(titles(html), &String.trim/1) == for(n <- 1..5, do: "Slot #{n}")
        refute text(html, "[id$='-slot3']") =~ "Pressure"
        # the controller's own reading, without the sensor at the cell
        assert text(html, "[id$='-slot4']") =~ ~r/Pressure\s+7.25 bar/
      end

      none = Enum.reduce(1..6, hotel(), &without_role(&2, "hotel", "slot#{&1}"))
      assert {:ok, _definition, _match} = match_node_view(none, "hotel")
      assert render_node_view(none, "hotel") =~ "No slot in this hotel."
    end

    test "a card is a link to its slot's view, in a recording at the time shown" do
      html = render_hotel(%{"slot1" => "/systems/n/slot1"}, mode: :live)
      assert count(html, "a") == 1
      assert href(html, "a[id$='-slot1']") == ["/systems/n/slot1"]
      assert count(html, "div[id$='-slot2']") == 1

      # the slots of a hotel spread over several nodes, too
      html =
        render_hotel(%{"slot1" => "/distributed/hotel:slot1/history"},
          mode: :historical,
          at: 1_700_000_000_000
        )

      assert ["/distributed/hotel:slot1/history?at=" <> at] = href(html, "a[id$='-slot1']")

      assert {:ok, ~U[2023-11-14 22:13:20.000Z], 0} =
               at |> URI.decode() |> DateTime.from_iso8601()
    end

    test "a card is no link when its slot has no view" do
      html = render_hotel(%{}, mode: :live)
      assert count(html, "a") == 0
      assert count(html, "div[id$='-slot1']") == 1
    end

    # the hotel with the addresses of its slots' views, by role path
    defp render_hotel(addresses, opts) do
      sys = %{node_context(hotel(), "hotel", opts) | subsystems: addresses}
      body = &HZB.Systems.BatteryHotel.body/1

      Phoenix.LiveViewTest.render_component(SecantSystems.ViewCase.Body, %{
        id: "body",
        body: body,
        sys: sys
      })
    end

    defp href(html, selector),
      do: html |> doc() |> LazyHTML.query(selector) |> LazyHTML.attribute("href")
  end
end
