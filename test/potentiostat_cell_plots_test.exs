defmodule HZB.Systems.PotentiostatChannel.CellPlotsTest do
  @moduledoc """
  The cell plots' switch between the monitors and the recorded channels:
  the component's `update/2` and event handler called as LiveView calls
  them, and what it then renders.
  """
  use SecantSystems.ViewCase, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias HZB.Systems.PotentiostatChannel
  alias HZB.Systems.PotentiostatChannel.CellPlots
  alias SecantSystems.Samples.Potentiostat

  defp sys(modules \\ [], opts \\ []),
    do: view_context(PotentiostatChannel, 0, Potentiostat.modules(modules), opts)

  defp update(socket \\ nil, sys) do
    socket =
      socket ||
        %Phoenix.LiveView.Socket{} |> CellPlots.mount() |> elem(1)

    {:ok, socket} =
      CellPlots.update(
        %{
          id: "plots",
          sys: sys,
          queue: "queue",
          monitors: {"potential_monitor", "current_monitor"},
          recorded: {"potential", "current"}
        },
        socket
      )

    socket
  end

  defp choose(socket, source) do
    {:noreply, socket} = CellPlots.handle_event("source", %{"source" => source}, socket)
    socket
  end

  # rendered inside a live component, so that the plots render too
  defp html(socket, sys) do
    assigns = Map.merge(socket.assigns, %{myself: %Phoenix.LiveComponent.CID{cid: 1}})

    render_component(SecantSystems.ViewCase.Body,
      id: "body",
      sys: sys,
      body: fn _assigns -> CellPlots.render(assigns) end
    )
  end

  defp plots(html) do
    html
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#plots [id^=history-svplot-]")
    |> LazyHTML.attribute("id")
  end

  defp plot_id(role), do: "history-svplot-test-" <> Base.encode16(role, case: :lower)

  defp pressed(html, source) do
    html
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#plots-" <> source)
    |> LazyHTML.attribute("aria-pressed")
  end

  test "starts by following the queue: the monitors while it does not run" do
    for status <- [[100, "idle"], [151, "held"], [340, "loading queue"]] do
      sys = sys([], values: %{{"queue", "status"} => status})
      html = sys |> update() |> html(sys)
      assert plots(html) == Enum.map(~w(potential_monitor current_monitor), &plot_id/1)
      assert pressed(html, "auto") == ["true"]
      assert pressed(html, "monitors") == ["false"]
      assert pressed(html, "recorded") == ["false"]
    end
  end

  test "following the queue, shows the recorded channels while it runs" do
    idle = sys([], values: %{{"queue", "status"} => [100, "idle"]})
    busy = sys([], values: %{{"queue", "status"} => [300, "running CV (run 1)"]})

    socket = update(idle)
    assert plots(html(update(socket, busy), busy)) == Enum.map(~w(potential current), &plot_id/1)
    assert plots(html(update(socket, idle), idle)) |> hd() == plot_id("potential_monitor")
  end

  test "a fixed choice stays whatever the queue does" do
    busy = sys([], values: %{{"queue", "status"} => [300, "running"]})
    html = busy |> update() |> choose("monitors") |> html(busy)
    assert plots(html) == Enum.map(~w(potential_monitor current_monitor), &plot_id/1)
    assert pressed(html, "monitors") == ["true"]
  end

  test "switches to the recorded channels and back, live and recorded" do
    for mode <- [:live, :historical] do
      sys = sys([], mode: mode)
      socket = sys |> update() |> choose("recorded")
      html = html(socket, sys)
      assert plots(html) == Enum.map(~w(potential current), &plot_id/1)
      assert pressed(html, "monitors") == ["false"]
      assert pressed(html, "recorded") == ["true"]

      html = socket |> choose("monitors") |> html(sys)
      assert plots(html) == Enum.map(~w(potential_monitor current_monitor), &plot_id/1)
    end
  end

  test "keeps the choice as readings arrive" do
    old = sys()
    socket = old |> update() |> choose("recorded")
    new = %{old | values: Map.put(old.values, {"potential_monitor", "value"}, 0.2)}
    assert update(socket, new).assigns.source == "recorded"
  end

  test "ignores a source it does not know" do
    socket = sys() |> update() |> choose("nope")
    assert socket.assigns.source == "auto"
  end

  test "shows the monitors, without a switch, when a recorded channel is absent" do
    sys = sys(only: ~w(queue potential_monitor current_monitor potential))
    html = sys |> update() |> choose("recorded") |> html(sys)
    assert plots(html) == Enum.map(~w(potential_monitor current_monitor), &plot_id/1)
    assert pressed(html, "recorded") == []
  end
end
