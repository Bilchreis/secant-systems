defmodule HZB.Systems.PotentiostatChannel.QueueEditorTest do
  @moduledoc """
  The queue editor's state: its `update/2` and event handlers called as
  LiveView calls them, with the `sys` of the sample modules
  (`SecantSystems.Samples.Potentiostat`). What it renders is tested through
  the view (`HZB.Systems.PotentiostatChannelTest`).
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.PotentiostatChannel
  alias HZB.Systems.PotentiostatChannel.QueueEditor
  alias SecantSystems.Samples.Potentiostat

  defp sys(values \\ %{}, opts \\ []) do
    values = Map.put_new(values, {"queue", "_item_schema"}, Potentiostat.schema())
    view_context(PotentiostatChannel, 0, Potentiostat.modules(), [values: values] ++ opts)
  end

  defp update(socket \\ %Phoenix.LiveView.Socket{}, sys) do
    {:ok, socket} = QueueEditor.update(%{id: "editor", role: "queue", sys: sys}, socket)
    socket
  end

  defp event(socket, name, params) do
    {:noreply, socket} = QueueEditor.handle_event(name, params, socket)
    socket
  end

  describe "the form's entries" do
    test "start at the defaults of the first technique" do
      socket = update(sys())
      assert socket.assigns.technique.name == "OCV"
      assert socket.assigns.entries["duration"] == "60"
      assert socket.assigns.errors == %{}
    end

    test "another technique shows its defaults" do
      socket =
        sys() |> update() |> event("change", %{"technique" => "CA", "p" => %{"duration" => "5"}})

      assert socket.assigns.technique.name == "CA"
      assert socket.assigns.entries["cycles"] == "1"
      refute is_map_key(socket.assigns.entries, "duration")
    end

    test "what is typed is kept and checked" do
      socket =
        sys()
        |> update()
        |> event("change", %{"technique" => "OCV", "p" => %{"duration" => "-1", "nothing" => "x"}})

      assert socket.assigns.entries["duration"] == "-1"
      assert socket.assigns.entries["sample_period"] == "1.0"
      assert socket.assigns.errors == %{"duration" => "at least 0"}
      refute is_map_key(socket.assigns.entries, "nothing")

      socket = event(socket, "change", %{"technique" => "OCV", "p" => %{"duration" => "90"}})
      assert socket.assigns.errors == %{}
    end

    test "survive new readings and an unknown technique in the event" do
      old = sys()

      socket =
        old |> update() |> event("change", %{"technique" => "OCV", "p" => %{"duration" => "90"}})

      socket = update(socket, %{old | values: Map.put(old.values, {"queue", "_queue_length"}, 3)})
      assert socket.assigns.entries["duration"] == "90"

      socket = event(socket, "change", %{"technique" => "nope"})
      assert socket.assigns.technique.name == "OCV"
      assert socket.assigns.entries["duration"] == "90"
    end

    test "a schema without the chosen technique falls back to its first" do
      socket = sys() |> update() |> event("change", %{"technique" => "CA"})

      single = File.read!("test/fixtures/schemas/potentiostat_item_schema_single.json")
      socket = update(socket, sys(%{{"queue", "_item_schema"} => single}))
      assert socket.assigns.technique.name == "CV"
      assert socket.assigns.entries["cycles"] == "1"

      socket = update(socket, sys(%{{"queue", "_item_schema"} => "{}"}))
      assert socket.assigns.techniques == nil
    end
  end

  describe "the queue" do
    test "is parsed again only when its text changed" do
      queue =
        Potentiostat.queue([{"a", "CV", "running"}, {"b", "CA", "queued", %{"cycles" => 2}}])

      old = sys(%{{"queue", "_queue"} => queue})
      socket = update(old)

      assert {:items, [%{id: "a", state: "running"}, %{id: "b", parameters: [{"cycles", 2}]}]} =
               socket.assigns.queue

      again = update(socket, %{old | values: Map.put(old.values, {"queue", "_queue_length"}, 2)})
      assert :erts_debug.same(again.assigns.queue, socket.assigns.queue)
    end

    test "acting needs a live, connected node" do
      assert update(sys()).assigns.can_act?
      refute update(sys(%{}, mode: :historical)).assigns.can_act?
      refute update(sys(%{}, writable?: false)).assigns.can_act?
    end
  end

  @queue Potentiostat.queue([
           {"a", "CV", "running", %{"cycles" => 5}},
           {"b", "CA", "queued", %{"cycles" => 1}},
           {"c", "OCV", "queued"},
           {"d", "OCV", "queued", %{"duration" => 120}}
         ])

  defp with_queue(queue \\ @queue, opts \\ []), do: sys(%{{"queue", "_queue"} => queue}, opts)

  defp target(command), do: SecantServiceWeb.SystemView.Widgets.command_target("queue", command)

  # the context of the same system as the subsystem `at` of a larger one:
  # every role path under `at`
  defp under(sys, at) do
    prefix = fn role -> at <> "." <> role end
    rekey = fn map -> Map.new(map, fn {role, v} -> {prefix.(role), v} end) end

    %{
      sys
      | modules: rekey.(sys.modules),
        reads: rekey.(sys.reads),
        commands: rekey.(sys.commands),
        values: Map.new(sys.values, fn {{role, param}, v} -> {{prefix.(role), param}, v} end)
    }
  end

  describe "removing" do
    test "runs _remove with the item's id" do
      with_queue() |> update() |> event("remove", %{"id" => "c"})
      assert_received {:sv_command, "queue", "_remove", ~s(["c"]), _session}
    end

    test "under a subsystem, for the queue's role path there" do
      sys = with_queue() |> under("ch1")

      {:ok, socket} =
        QueueEditor.update(
          %{id: "editor", role: "ch1.queue", sys: sys},
          %Phoenix.LiveView.Socket{}
        )

      event(socket, "remove", %{"id" => "c"})
      assert_received {:sv_command, "ch1.queue", "_remove", ~s(["c"]), _session}
    end

    test "nothing for an unknown item, while a removal is pending, or when acting is not possible" do
      with_queue() |> update() |> event("remove", %{"id" => "zz"})

      pending = with_queue()

      %{pending | writes: %{target("_remove") => {:pending, make_ref()}}}
      |> update()
      |> event("remove", %{"id" => "c"})

      with_queue(@queue, mode: :historical) |> update() |> event("remove", %{"id" => "c"})
      with_queue(@queue, writable?: false) |> update() |> event("remove", %{"id" => "c"})

      refute_received {:sv_command, _, _, _, _session}
    end
  end

  describe "reordering" do
    defp moved(params, event \\ "drop", queue \\ @queue) do
      with_queue(queue) |> update() |> event(event, params)

      receive do
        {:sv_command, "queue", "_move", arg, _session} -> Jason.decode!(arg)
      after
        0 -> nil
      end
    end

    test "a drop gives the place among the other queued items" do
      assert moved(%{"id" => "d", "before" => "b"}) == %{"ids" => ["d"], "position" => 0}
      assert moved(%{"id" => "b", "before" => "d"}) == %{"ids" => ["b"], "position" => 1}
      assert moved(%{"id" => "b", "before" => nil}) == %{"ids" => ["b"], "position" => 2}
      assert moved(%{"id" => "b"}) == %{"ids" => ["b"], "position" => 2}
    end

    test "without a running item the first place is 0 as well" do
      queue = Potentiostat.queue([{"b", "CA", "queued"}, {"c", "OCV", "queued"}])

      assert moved(%{"id" => "c", "before" => "b"}, "drop", queue) == %{
               "ids" => ["c"],
               "position" => 0
             }
    end

    test "a drop that keeps the order sends nothing" do
      assert moved(%{"id" => "c", "before" => "d"}) == nil
      assert moved(%{"id" => "c", "before" => "c"}) == nil
      assert moved(%{"id" => "d", "before" => nil}) == nil
    end

    test "the running item is not moved, and nothing goes before it" do
      assert moved(%{"id" => "a", "before" => nil}) == nil
      assert moved(%{"id" => "c", "before" => "a"}) == nil
    end

    test "up and down move by one place" do
      assert moved(%{"id" => "c"}, "up") == %{"ids" => ["c"], "position" => 0}
      assert moved(%{"id" => "c"}, "down") == %{"ids" => ["c"], "position" => 2}
      assert moved(%{"id" => "b"}, "up") == nil
      assert moved(%{"id" => "d"}, "down") == nil
    end

    test "nothing while a move is pending" do
      sys = with_queue()

      %{sys | writes: %{target("_move") => {:pending, make_ref()}}}
      |> update()
      |> event("up", %{"id" => "c"})

      refute_received {:sv_command, _, _, _, _session}
    end
  end

  describe "submitting" do
    test "runs _submit with the item of the form, appended" do
      socket =
        sys()
        |> update()
        |> event("submit", %{"technique" => "OCV", "p" => %{"duration" => "120"}})

      assert_received {:sv_command, "queue", "_submit", arg, _session}
      assert %{"items" => items, "position" => -1} = Jason.decode!(arg)
      assert %{"technique" => "OCV", "parameters" => %{"duration" => 120}} = Jason.decode!(items)
      assert socket.assigns.entries["duration"] == "120"
    end

    test "an invalid entry sends nothing and shows its error" do
      socket = sys() |> update() |> event("submit", %{"p" => %{"duration" => "-5"}})
      refute_received {:sv_command, _, _, _, _session}
      assert socket.assigns.errors == %{"duration" => "at least 0"}
    end

    test "nothing while a submit is pending, or in a recorded session" do
      pending = sys()

      %{pending | writes: %{target("_submit") => {:pending, make_ref()}}}
      |> update()
      |> event("submit", %{})

      sys(%{}, mode: :historical) |> update() |> event("submit", %{})
      refute_received {:sv_command, _, _, _, _session}
    end
  end

  describe "running next, clearing and duplicating" do
    defp submitted do
      receive do
        {:sv_command, "queue", "_submit", arg, _session} ->
          %{"items" => items, "position" => position} = Jason.decode!(arg)
          {Jason.decode!(items), position}
      after
        0 -> nil
      end
    end

    test "Run next submits the form's item first among those that wait" do
      with_queue() |> update() |> event("submit", %{"place" => "next", "technique" => "OCV"})
      assert {%{"technique" => "OCV"}, 0} = submitted()
    end

    test "clear runs _clear, unless the node lacks it or the session is recorded" do
      with_queue() |> update() |> event("clear", %{})
      assert_received {:sv_command, "queue", "_clear", nil, _session}

      with_queue(@queue, mode: :historical) |> update() |> event("clear", %{})
      refute_received {:sv_command, _, _, _, _session}
    end

    test "duplicate submits a copy of the item at the end, without its id" do
      socket = with_queue() |> update() |> event("duplicate", %{"id" => "d"})
      assert {item, -1} = submitted()
      assert item == %{"technique" => "OCV", "parameters" => %{"duration" => 120}}
      assert socket.assigns.submit_from == :history

      with_queue() |> update() |> event("duplicate", %{"id" => "nope"})
      assert submitted() == nil
    end
  end

  describe "queuing a finished run again" do
    @history Potentiostat.history([
               {1, "OCV", "done", %{"duration" => 10, "sample_period" => 0.5}},
               {2, "CA", "stopped", %{"cycles" => 2}}
             ])

    defp with_history(opts \\ []),
      do: sys(%{{"queue", "_queue"} => @queue, {"queue", "_history"} => @history}, opts)

    defp again(params, sys \\ with_history()) do
      socket = sys |> update() |> event("again", params)

      receive do
        {:sv_command, "queue", "_submit", arg, _session} ->
          %{"items" => items, "position" => position} = Jason.decode!(arg)
          {Jason.decode!(items), position, socket}
      after
        0 -> nil
      end
    end

    test "the history is read newest first" do
      assert [%{sequence: 2, technique: "CA", state: "stopped"}, %{sequence: 1}] =
               update(with_history()).assigns.history
    end

    test "submits its technique and parameters, without its id, where it was dropped" do
      assert {item, 0, socket} = again(%{"run" => 1, "before" => "b"})

      assert item == %{
               "technique" => "OCV",
               "parameters" => %{"duration" => 10, "sample_period" => 0.5}
             }

      assert socket.assigns.submit_from == :history
      assert {_item, 2, _socket} = again(%{"run" => "2", "before" => "d"})
    end

    test "its button, or a drop below the last item, appends it" do
      assert {%{"technique" => "CA"}, -1, _socket} = again(%{"run" => "2"})
      assert {_item, -1, _socket} = again(%{"run" => 2, "before" => nil})
    end

    test "nothing for an unknown run, above an item that is not queued, or when acting is not possible" do
      assert again(%{"run" => 7}) == nil
      assert again(%{"run" => 1, "before" => "a"}) == nil
      assert again(%{"run" => 1, "before" => "gone"}) == nil
      assert again(%{"run" => 1}, with_history(mode: :historical)) == nil
      assert again(%{"run" => 1}, with_history(writable?: false)) == nil
    end
  end

  describe "editing" do
    defp opened(id, sys \\ with_queue()), do: sys |> update() |> event("open", %{"id" => id})

    test "an item opens with its parameters, at the defaults where it has none" do
      socket = opened("b")
      assert %{id: "b", technique: %{name: "CA"}} = socket.assigns.editing
      assert socket.assigns.editing.entries["cycles"] == "1"
      assert socket.assigns.editing.entries["step1_duration"] == "10"

      assert opened("zz").assigns.editing == nil
      assert opened("b") |> event("open", %{"id" => "b"}) |> then(& &1.assigns.editing) == nil
      assert opened("b") |> event("close", %{}) |> then(& &1.assigns.editing) == nil
    end

    test "saving sends only the changed parameters" do
      opened("b") |> event("save", %{"p" => %{"cycles" => "3"}})
      assert_received {:sv_command, "queue", "_edit", arg, _session}
      assert %{"id" => "b", "parameters" => parameters} = Jason.decode!(arg)
      assert Jason.decode!(parameters) == %{"cycles" => 3}
    end

    test "saving without a change sends nothing and closes" do
      socket = opened("b") |> event("save", %{"p" => %{"cycles" => "1"}})
      refute_received {:sv_command, _, _, _, _session}
      assert socket.assigns.editing == nil
    end

    test "an invalid entry sends nothing" do
      socket = opened("b") |> event("save", %{"p" => %{"cycles" => "0"}})
      refute_received {:sv_command, _, _, _, _session}
      assert socket.assigns.editing.errors == %{"cycles" => "at least 1"}
    end

    test "the running item can be edited too" do
      opened("a") |> event("save", %{"p" => %{"cycles" => "6"}})
      assert_received {:sv_command, "queue", "_edit", _arg, _session}
    end

    test "the form closes once the node accepts" do
      sys = with_queue()
      socket = opened("b", sys) |> event("save", %{"p" => %{"cycles" => "3"}})
      ref = make_ref()

      # a reading that arrives before the page took the run up changes nothing
      socket = update(socket, %{sys | values: Map.put(sys.values, {"queue", "_queue_length"}, 4)})
      assert socket.assigns.editing.saving != nil

      socket = update(socket, %{sys | writes: %{target("_edit") => {:pending, ref}}})
      assert socket.assigns.editing.saving == {:pending, ref}

      socket = update(socket, %{sys | writes: %{target("_edit") => {:ok, "done"}}})
      assert socket.assigns.editing == nil
    end

    test "an earlier accepted edit does not close the form" do
      sys = %{with_queue() | writes: %{target("_edit") => {:ok, "earlier"}}}
      socket = opened("b", sys) |> event("save", %{"p" => %{"cycles" => "3"}}) |> update(sys)
      assert socket.assigns.editing != nil
    end

    test "the form stays open with the node's message on a refusal" do
      sys = with_queue()
      socket = opened("a", sys) |> event("save", %{"p" => %{"cycles" => "6"}})
      ref = make_ref()
      socket = update(socket, %{sys | writes: %{target("_edit") => {:pending, ref}}})
      socket = update(socket, %{sys | writes: %{target("_edit") => {:error, "IsBusy: no hold"}}})

      assert %{error: "IsBusy: no hold", saving: nil} = socket.assigns.editing
      assert socket.assigns.editing.entries["cycles"] == "6"
    end

    test "an argument the page refuses is shown" do
      sys = with_queue()
      socket = opened("b", sys) |> event("save", %{"p" => %{"cycles" => "3"}})
      assert_received {:sv_command, "queue", "_edit", arg, _session}

      socket =
        update(socket, %{sys | drafts: %{target("_edit") => %{text: arg, error: "too long"}}})

      assert %{error: "too long", saving: nil} = socket.assigns.editing
    end

    test "an item that leaves the queue closes with a notice" do
      socket = opened("c")
      socket = update(socket, with_queue(Potentiostat.queue([{"a", "CV", "running"}])))
      assert socket.assigns.editing == nil
      assert socket.assigns.notice =~ "no longer in the queue"
    end

    test "an item of a technique the schema does not have opens read-only" do
      queue = Potentiostat.queue([{"x", "GCPL", "queued", %{"n" => 1}}])

      assert %{technique: nil, parameters: [{"n", 1}]} =
               opened("x", with_queue(queue)).assigns.editing
    end
  end

  describe "rendering" do
    defp html(socket) do
      socket.assigns
      |> Map.merge(%{myself: %Phoenix.LiveComponent.CID{cid: 1}, __changed__: nil})
      |> QueueEditor.render()
      |> rendered_to_string()
      |> LazyHTML.from_fragment()
    end

    defp text_of(doc, selector), do: doc |> LazyHTML.query(selector) |> LazyHTML.text()
    defp count_of(doc, selector), do: doc |> LazyHTML.query(selector) |> Enum.count()

    test "a pending removal disables the remove buttons and says so" do
      sys = with_queue()
      doc = %{sys | writes: %{target("_remove") => {:pending, make_ref()}}} |> update() |> html()

      assert count_of(doc, "button[id$=-remove][disabled]") == 3
      assert text_of(doc, "[id$=-list-feedback]") =~ "Sending"
    end

    test "the node's refusal is shown as text" do
      sys = with_queue()

      doc =
        %{sys | writes: %{target("_move") => {:error, "<b>IsBusy</b>: preparing"}}}
        |> update()
        |> html()

      assert text_of(doc, "[id$=-list-feedback]") =~ "<b>IsBusy</b>: preparing"
      assert count_of(doc, "[id$=-list-feedback] b") == 0
    end

    test "a pending submit disables Submit; a refused argument is shown" do
      sys = sys()
      doc = %{sys | writes: %{target("_submit") => {:pending, make_ref()}}} |> update() |> html()
      assert count_of(doc, "button[id$=-submit][disabled]") == 1

      doc =
        %{sys | drafts: %{target("_submit") => %{text: "x", error: "too long"}}}
        |> update()
        |> html()

      assert text_of(doc, "[id$=-submit-feedback]") =~ "too long"
    end

    test "a run queued again shows its feedback by the lists, not by the form" do
      sys = sys(%{{"queue", "_queue"} => @queue, {"queue", "_history"} => @history})
      socket = sys |> update() |> event("again", %{"run" => 1})
      assert_received {:sv_command, "queue", "_submit", _arg, _session}

      doc =
        socket
        |> update(%{sys | writes: %{target("_submit") => {:error, "IsBusy: preparing"}}})
        |> html()

      # without the name of the SECoP error class, which the tooltip keeps
      assert text_of(doc, "[id$=-again-feedback]") =~ "preparing"
      refute text_of(doc, "[id$=-again-feedback]") =~ "IsBusy"

      assert doc |> LazyHTML.query("[id$=-again-feedback] [title]") |> LazyHTML.attribute("title") ==
               ["IsBusy: preparing"]

      assert count_of(doc, "[id$=-submit-feedback]") == 0

      doc =
        socket
        |> event("submit", %{})
        |> update(%{sys | writes: %{target("_submit") => {:error, "full"}}})
        |> html()

      assert text_of(doc, "[id$=-submit-feedback]") =~ "full"
      assert count_of(doc, "[id$=-again-feedback]") == 0
    end

    test "an opened item replaces the new item's form, its row highlighted" do
      doc = with_queue() |> update() |> event("open", %{"id" => "b"}) |> html()

      assert count_of(doc, "form[id$=-form]") == 0
      assert count_of(doc, "form[id$=-edit][phx-submit=save]") == 1
      assert text_of(doc, "form[id$=-edit]") =~ "CA"
      assert count_of(doc, "form[id$=-edit] [id$=-cancel]") == 1
      assert count_of(doc, "li[data-open][data-id=b]") == 1
      assert count_of(doc, "li[data-open]") == 1

      assert doc
             |> LazyHTML.query(~s(form[id$=-edit] input[name="p[cycles]"]))
             |> LazyHTML.attribute("value") == ["1"]
    end

    test "a pending save disables Save" do
      sys = with_queue()
      socket = opened("b", sys) |> event("save", %{"p" => %{"cycles" => "3"}})

      doc =
        update(socket, %{sys | writes: %{target("_edit") => {:pending, make_ref()}}}) |> html()

      assert count_of(doc, "button[id$=-save][disabled]") == 1
      assert text_of(doc, "[id$=-edit-pending]") =~ "Sending"
    end

    test "an item opens read-only without _edit, without a schema, in a recorded session or disconnected" do
      without_edit =
        view_context(PotentiostatChannel, 0, Potentiostat.modules(without: ["_edit"]),
          values: %{
            {"queue", "_queue"} => @queue,
            {"queue", "_item_schema"} => Potentiostat.schema()
          }
        )

      for sys <- [
            without_edit,
            with_queue() |> Map.update!(:values, &Map.delete(&1, {"queue", "_item_schema"})),
            with_queue(@queue, mode: :historical),
            with_queue(@queue, writable?: false)
          ] do
        doc = sys |> update() |> event("open", %{"id" => "d"}) |> html()
        assert count_of(doc, "form[id$=-edit]") == 0
        assert text_of(doc, "div[id$=-edit]") =~ "duration"
        assert text_of(doc, "div[id$=-edit]") =~ "120"
        assert count_of(doc, "div[id$=-edit] [id$=-close]") == 1
      end
    end

    test "an open item can be duplicated, and a running one warns what saving does" do
      doc = opened("b") |> html()
      assert count_of(doc, "form[id$=-edit] button[id$=-duplicate][phx-click=duplicate]") == 1
      assert count_of(doc, "[id$=-edit-running]") == 0

      doc = opened("a") |> html()
      assert text_of(doc, "[id$=-edit-running]") =~ "Saving ends the present run"

      doc =
        with_queue(@queue, mode: :historical)
        |> update()
        |> event("open", %{"id" => "b"})
        |> html()

      assert count_of(doc, "button[id$=-duplicate]") == 0
    end

    test "a field whose switch is off is locked, and follows the switch" do
      limit = ~s(form[id$=-edit] input[name="p[current_limit]"])
      socket = opened("b")
      assert count_of(html(socket), limit <> "[disabled]") == 1

      socket = event(socket, "edit_change", %{"p" => %{"current_limit_enable" => "true"}})
      assert count_of(html(socket), limit <> "[disabled]") == 0
      assert count_of(html(socket), limit) == 1
    end

    test "Run next shows only while something waits" do
      assert count_of(html(update(with_queue())), "button[id$=-submit-next][name=place]") == 1
      idle = with_queue(Potentiostat.queue([{"a", "CV", "running"}]))
      assert count_of(html(update(idle)), "button[id$=-submit-next]") == 0
    end

    test "the notice of an item that left the queue" do
      socket = opened("c") |> update(with_queue(Potentiostat.queue([{"a", "CV", "running"}])))
      assert text_of(html(socket), "[id$=-notice]") =~ "no longer in the queue"
    end
  end

  describe "a parameter that is an object (gamry's potentials)" do
    @gamry File.read!("test/fixtures/schemas/gamry_item_schema.json")

    defp gamry(values \\ %{}), do: sys(Map.put(values, {"queue", "_item_schema"}, @gamry))

    defp cv(socket, parameters \\ %{}),
      do: event(socket, "change", %{"technique" => "cyclic_voltammetry", "p" => parameters})

    test "has a field for the value and a select for the reference, side by side" do
      doc = gamry() |> update() |> cv() |> html()

      assert count_of(doc, ~s(form input[name="p[initial_e.value]"])) == 1

      assert doc
             |> LazyHTML.query(~s(form select[name="p[initial_e.versus]"] option))
             |> Enum.map(&LazyHTML.text/1)
             |> Enum.map(&String.trim/1) == ["default", "Eref", "Eoc"]

      # nothing is entered as JSON
      assert count_of(doc, ~s(form input[name="p[initial_e]"])) == 0
      assert text_of(doc, "form") =~ "Initial E"
    end

    test "is submitted as an object" do
      gamry()
      |> update()
      |> cv()
      |> event("submit", %{
        "technique" => "cyclic_voltammetry",
        "p" => %{
          "initial_e.value" => "0",
          "initial_e.versus" => "",
          "scan_limit_1.value" => "0.5",
          "scan_limit_1.versus" => "eoc"
        }
      })

      assert_received {:sv_command, "queue", "_submit", arg, _session}

      %{"parameters" => parameters} =
        arg |> Jason.decode!() |> Map.fetch!("items") |> Jason.decode!()

      assert parameters["initial_e"] == %{"value" => 0}
      assert parameters["scan_limit_1"] == %{"value" => 0.5, "versus" => "eoc"}
      refute is_map_key(parameters, "scan_limit_2")
    end

    test "a member that does not fit is shown at its parameter, and nothing is sent" do
      socket = gamry() |> update() |> cv() |> cv(%{"initial_e.value" => "x"})
      assert socket.assigns.errors == %{"initial_e.value" => "a number is needed"}
      assert text_of(html(socket), "form [id$=-error]") =~ "Value: a number is needed"

      event(socket, "submit", %{"technique" => "cyclic_voltammetry", "p" => %{}})
      refute_received {:sv_command, _, _, _, _session}
    end

    test "an object of more values has a line for each" do
      doc =
        gamry()
        |> update()
        |> event("change", %{"technique" => "pwr_charge", "p" => %{}})
        |> html()

      for member <- ~w(enabled current_below max_time) do
        selector = ~s|form [name="p[voltage_finish.#{member}]"]:not([type=hidden])|
        assert count_of(doc, selector) == 1
      end
    end

    test "a queued item reads in words" do
      queue =
        Potentiostat.queue([
          {"a", "cyclic_voltammetry", "queued",
           %{"initial_e" => %{"value" => 0.5, "versus" => "eoc"}}}
        ])

      doc = gamry(%{{"queue", "_queue"} => queue}) |> update() |> html()
      assert text_of(doc, "[id$=-items]") =~ "Initial E 0.5 V Eoc"
    end
  end
end
