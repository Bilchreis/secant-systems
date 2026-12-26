defmodule HZB.Systems.PotentiostatChannel.ControlsTest do
  @moduledoc """
  The buttons that start, pause and stop the queue: which of them work in
  which state of the queue, what they say, and what they run.
  """
  use SecantSystems.ViewCase, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias HZB.Systems.PotentiostatChannel
  alias HZB.Systems.PotentiostatChannel.Controls
  alias SecantServiceWeb.SystemView.Widgets
  alias SecantSystems.Samples.Potentiostat

  @waiting Potentiostat.queue([{"a", "CV", "queued"}])
  @running Potentiostat.queue([{"a", "CV", "running"}, {"b", "CA", "queued"}])

  defp sys(status, queue \\ @waiting, opts \\ []) do
    values = %{{"queue", "_queue"} => queue}
    values = if status, do: Map.put(values, {"queue", "status"}, status), else: values
    {modules, opts} = Keyword.pop(opts, :modules, [])
    view_context(PotentiostatChannel, 0, Potentiostat.modules(modules), [values: values] ++ opts)
  end

  defp update(socket \\ %Phoenix.LiveView.Socket{}, sys) do
    {:ok, socket} = Controls.update(%{id: "controls", role: "queue", sys: sys}, socket)
    socket
  end

  defp press(socket, command) do
    {:noreply, socket} = Controls.handle_event("run", %{"command" => command}, socket)
    socket
  end

  defp html(socket) do
    socket.assigns
    |> Map.merge(%{myself: %Phoenix.LiveComponent.CID{cid: 1}, __changed__: nil})
    |> Controls.render()
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  defp disabled(doc) do
    for command <- ~w(go hold stop),
        doc |> LazyHTML.query("#controls-#{command}[disabled]") |> Enum.count() == 1,
        do: command
  end

  defp text_of(doc, selector), do: doc |> LazyHTML.query(selector) |> LazyHTML.text()

  defp attribute(doc, selector, name),
    do: doc |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

  describe "phase/2" do
    test "reads the queue's status code" do
      for {code, phase} <- [
            {100, :idle},
            {150, :prepared},
            {151, :held},
            {300, :running},
            {340, :preparing},
            {400, :error},
            {402, :stop_failed},
            {0, :unknown}
          ] do
        assert Controls.phase(sys([code, "text"]), "queue") == phase
      end
    end

    test "is unknown without a status or on an error" do
      assert Controls.phase(sys(nil), "queue") == :unknown
      assert Controls.phase(sys({:error, "CommunicationFailed", "gone"}), "queue") == :unknown
    end

    test "only a running queue records" do
      assert Controls.recording?(:running)
      refute Enum.any?(~w(idle prepared held preparing error unknown)a, &Controls.recording?/1)
    end
  end

  describe "the buttons" do
    test "work only where the node would act on them" do
      assert [100, "idle"] |> sys() |> update() |> html() |> disabled() == ~w(hold stop)
      assert [300, "running"] |> sys(@running) |> update() |> html() |> disabled() == ~w(go)
      assert [151, "held"] |> sys(@running) |> update() |> html() |> disabled() == ~w(hold)
      assert [150, "loaded"] |> sys() |> update() |> html() |> disabled() == ~w(hold)
      assert [340, "loading"] |> sys() |> update() |> html() |> disabled() == ~w(hold stop)

      assert [402, "stop failed"] |> sys(@running) |> update() |> html() |> disabled() ==
               ~w(go hold)
    end

    test "Start is off with nothing queued, and the line says what to do" do
      doc = [100, "idle"] |> sys("[]") |> update() |> html()
      assert disabled(doc) == ~w(go hold stop)
      assert text_of(doc, "#controls-hint") =~ "Nothing is queued"
    end

    test "all work with a status the view does not know" do
      assert nil |> sys() |> update() |> html() |> disabled() == []
    end

    test "none works while the node is not connected, and none shows in a recorded session" do
      doc = [300, "running"] |> sys(@running, writable?: false) |> update() |> html()
      assert disabled(doc) == ~w(go hold stop)

      doc = [300, "running"] |> sys(@running, mode: :historical) |> update() |> html()
      assert doc |> LazyHTML.query("button") |> Enum.count() == 0
    end

    test "say what they do, and name their command in the tooltip" do
      doc = [300, "running"] |> sys(@running) |> update() |> html()
      assert text_of(doc, "#controls-go") =~ "Start"
      assert text_of(doc, "#controls-hold") =~ "Pause"
      assert text_of(doc, "#controls-stop") =~ "Stop"
      assert [title] = attribute(doc, "#controls-hold", "title")
      assert title =~ "(queue:hold)"
    end

    test "Start reads Resume on a paused queue" do
      doc = [151, "held"] |> sys(@running) |> update() |> html()
      assert text_of(doc, "#controls-go") =~ "Resume"
      assert text_of(doc, "#controls-hint") =~ "Paused"
    end

    test "Stop asks first while a measurement runs or is paused" do
      for status <- [[300, "running"], [151, "held"]] do
        doc = status |> sys(@running) |> update() |> html()
        assert [question] = attribute(doc, "#controls-stop", "data-confirm")
        assert question =~ "Stop the running measurement?"
        assert attribute(doc, "#controls-go", "data-confirm") == []
      end

      doc = [402, "stop failed"] |> sys(@running) |> update() |> html()
      assert attribute(doc, "#controls-stop", "data-confirm") == []
    end

    test "only those of the commands the node has" do
      doc = [100, "idle"] |> sys(@waiting, modules: [without: ["hold"]]) |> update() |> html()

      assert doc |> LazyHTML.query("button") |> LazyHTML.attribute("id") ==
               ~w(controls-go controls-stop)
    end
  end

  describe "pressing a button" do
    test "runs its command" do
      [100, "idle"] |> sys() |> update() |> press("go")
      assert_received {:sv_command, "queue", "go", nil, _session}

      [300, "running"] |> sys(@running) |> update() |> press("hold") |> press("stop")
      assert_received {:sv_command, "queue", "hold", nil, _session}
      assert_received {:sv_command, "queue", "stop", nil, _session}
    end

    test "runs nothing where the button is off, or for another command" do
      [300, "running"] |> sys(@running) |> update() |> press("go")
      [100, "idle"] |> sys() |> update() |> press("stop") |> press("_clear")
      [100, "idle"] |> sys(@waiting, writable?: false) |> update() |> press("go")
      refute_received {:sv_command, _role, _command, _arg, _session}
    end

    test "shows the node's refusal in words, the whole message in the tooltip" do
      sys = sys([100, "idle"])
      target = Widgets.command_target("queue", "go")

      doc =
        %{sys | writes: %{target => {:error, "IsBusy: The queue is shutting down"}}}
        |> update()
        |> html()

      assert text_of(doc, "#controls-hint") =~ "The queue is shutting down"
      refute text_of(doc, "#controls-hint") =~ "IsBusy"
      assert attribute(doc, "#controls-hint", "title") == ["IsBusy: The queue is shutting down"]
    end

    test "a command on its way shows, and cannot be sent twice, but Stop can" do
      sys = sys([300, "running"], @running)

      writes =
        Map.new(~w(hold stop), &{Widgets.command_target("queue", &1), {:pending, make_ref()}})

      doc = %{sys | writes: writes} |> update() |> html()
      assert disabled(doc) == ~w(go hold)
      assert doc |> LazyHTML.query("#controls-hold .loading") |> Enum.count() == 1
    end
  end

  test "friendly/1 drops the name of the error class" do
    assert Controls.friendly("IsBusy: The queue is empty") == "The queue is empty"
    assert Controls.friendly("BadValueError: No pending queue item") == "No pending queue item"
    assert Controls.friendly("Step 1: too long") == "Step 1: too long"
    assert Controls.friendly("too long") == "too long"
  end
end
