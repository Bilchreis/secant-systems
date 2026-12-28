defmodule HZB.Systems.PotentiostatChannelTest do
  @moduledoc """
  The view of nodebook's `PotentiostatChannel`, against sample modules built
  from its schema (`SecantSystems.Samples.Potentiostat`).
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.PotentiostatChannel
  alias SecantSystems.Samples.Potentiostat

  defp render(opts \\ []) do
    {modules, opts} = Keyword.pop(opts, :modules, [])
    render_view(PotentiostatChannel, 0, Potentiostat.modules(modules), opts)
  end

  defp doc(html), do: LazyHTML.from_fragment(html)
  defp count(html, selector), do: html |> doc() |> LazyHTML.query(selector) |> Enum.count()
  defp text(html, selector), do: html |> doc() |> LazyHTML.query(selector) |> LazyHTML.text()

  defp attribute(html, selector, name),
    do: html |> doc() |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

  describe "queue state and cell" do
    test "shows the queue's state and the readings, live and recorded" do
      values = %{
        {"queue", "_queue_length"} => 2,
        {"queue", "_current_technique"} => "CV",
        {"potential_monitor", "value"} => 0.45
      }

      for mode <- [:live, :historical] do
        html = render(values: values, mode: mode)
        assert html =~ "CV"
        assert html =~ "0.4500 V"
        assert html =~ "Measurement queue"
      end
    end

    test "the queue's counters are folded away, only those the node has" do
      html = render(values: %{{"queue", "_queue_length"} => 2})
      fold = "div.sv-grid > section:first-child > div > details"
      assert text(html, fold <> " > summary") =~ "Node values"
      assert count(html, fold <> ".sc-advanced") == 1
      assert attribute(html, fold, "open") == []
      assert text(html, fold) =~ ~r/Waiting\s+queue:_queue_length\s+2/
      assert count(html, fold <> " > div.flex") == 4

      html = render(modules: [without: ~w(_current_item _current_technique)])
      assert count(html, fold <> " > div.flex") == 2

      without = ~w(_queue_length _current_item _current_technique _current_sequence)
      assert count(render(modules: [without: without]), fold) == 0
    end

    test "the queue, the voltammogram and the cell are side by side" do
      html = render()
      assert count(html, "div.sv-grid > section") == 3
      assert text(html, "div.sv-grid > section:nth-child(2) h3") =~ "Voltammogram"
      assert text(html, "div.sv-grid > section:nth-child(3) h3") =~ "Cell"
    end

    test "the cell plots the monitors while the queue is idle, the recorded channels while it runs" do
      for mode <- [:live, :historical] do
        html = render(mode: mode, values: %{{"queue", "status"} => [100, "idle"]})
        assert attribute(html, "[id$=-auto]", "aria-pressed") == ["true"]
        assert attribute(html, "[id$=-monitors]", "aria-pressed") == ["false"]
        assert attribute(html, "[id$=-recorded]", "aria-pressed") == ["false"]
        assert count(html, "[data-source=monitors] [id^=history-svplot-]") == 2
        assert text(html, "[id$=-shown]") =~ "Live readings"

        html = render(mode: mode, values: %{{"queue", "status"} => [300, "running"]})
        assert count(html, "[data-source=recorded] [id^=history-svplot-]") == 2
        assert text(html, "[id$=-shown]") =~ "Recorded samples"
      end
    end

    test "each plot says what it shows" do
      assert text(render(), "[data-source] h4") =~ ~r/Potential\s*Current/
    end

    test "no switch without the recorded potential or current" do
      for missing <- ~w(potential current) do
        roles = ~w(queue potential_monitor current_monitor potential current) -- [missing]
        html = render(modules: [only: roles])
        assert count(html, "button[phx-click=source]") == 0
        assert count(html, "[data-source=monitors] [id^=history-svplot-]") == 2
      end
    end

    test "shows only the commands the node has" do
      html = render(modules: [without: ["hold"]])
      assert count(html, "button[phx-click=run][phx-value-command=go]") == 1
      assert count(html, "button[phx-click=run][phx-value-command=stop]") == 1
      assert count(html, "button[phx-click=run][phx-value-command=hold]") == 0
    end

    test "a recorded session has no buttons to start, pause or stop" do
      assert count(render(mode: :historical), "button[phx-click=run]") == 0
    end

    test "leaves out the optional frequency" do
      html = render()
      refute html =~ "Frequency"
      refute html =~ ~r/>\s*missing\s*</
    end

    test "needs both monitors and the queue's status, and nothing else" do
      modules = Potentiostat.modules()

      assert {:error, [{:missing_role, "current_monitor"}]} =
               match_view(PotentiostatChannel, 0, Map.delete(modules, "current_monitor"))

      least =
        Potentiostat.modules(only: ~w(queue potential_monitor current_monitor))
        |> Map.put("queue", module("queue", parameters: %{"status" => status()}))

      assert {:ok, _match} = match_view(PotentiostatChannel, 0, least)

      for mode <- [:live, :historical] do
        html = render_view(PotentiostatChannel, 0, least, mode: mode)
        refute html =~ ~r/>\s*missing\s*</
        assert count(html, "[id$=-items]") == 0
        assert count(html, "select[name=technique]") == 0
        assert count(html, "input[name=command]") == 0
      end
    end
  end

  describe "voltammogram" do
    test "plots the recorded current against the recorded potential, live and recorded" do
      for mode <- [:live, :historical] do
        html = render(mode: mode)
        plot = "[phx-hook=XYChart][aria-label]"
        assert count(html, plot) == 1
        assert attribute(html, plot, "data-x-unit") == ["V"]
        assert attribute(html, plot, "data-y-unit") == ["A"]
      end
    end

    test "the heading shows the running item's cycle, live and recorded" do
      values = %{
        {"queue", "_queue"} => Potentiostat.queue([{"a", "CV", "running", %{"cycles" => 5}}]),
        {"queue", "_current_sequence"} => 3,
        {"sequence", "value"} => 3,
        {"cycle", "value"} => 1
      }

      for mode <- [:live, :historical] do
        html = render(values: values, mode: mode)
        badge = "section > div > div > span > [id$=-badge]"
        assert text(html, badge) |> String.split() |> Enum.join(" ") == "cycle 2 / 5"
      end

      ocv = Potentiostat.queue([{"a", "OCV", "running"}])
      html = render(values: %{values | {"queue", "_queue"} => ocv})
      assert count(html, "[id$=-badge]") == 0
    end

    test "is left out without the recorded potential or current" do
      for missing <- ~w(potential current) do
        roles = ~w(queue potential_monitor current_monitor potential current cycle) -- [missing]
        html = render(modules: [only: roles])
        refute html =~ "Voltammogram"
        assert count(html, "[phx-hook=XYChart]") == 0
      end
    end
  end

  describe "queue list" do
    @queue Potentiostat.queue([
             {"a", "CV", "running", %{"cycles" => 5}},
             {"b", "CA", "queued"},
             {"c", "OCV", "queued", %{"duration" => 120, "sample_period" => 0.5}}
           ])

    test "one row per item in the node's order, the running one marked" do
      for mode <- [:live, :historical] do
        html = render(values: %{{"queue", "_queue"} => @queue}, mode: mode)

        assert attribute(html, "ol[id$=-items] > li", "data-state") == ~w(running queued queued)
        assert text(html, "ol[id$=-items] > li:nth-child(1)") =~ ~r/CV\s*running/
        refute text(html, "ol[id$=-items] > li:nth-child(2)") =~ "running"
        assert text(html, "ol[id$=-items] > li:nth-child(3)") =~ "OCV"
      end
    end

    test "queued items are numbered from 1, and the title says how many wait" do
      html = render(values: %{{"queue", "_queue"} => @queue})
      place = "ol[id$=-items] > li span[title^=place]"
      assert html |> text(place) |> String.split() == ~w(1 2)
      assert count(html, "ol[id$=-items] > li:nth-child(1) span[title^=place]") == 0
      assert text(html, "[id$=-queue] h4") =~ "2 waiting"
    end

    test "the queue says what can be done with it" do
      values = %{
        {"queue", "_queue"} => @queue,
        {"queue", "_item_schema"} => Potentiostat.schema()
      }

      hint = "[id$=-queue] h4 + p"

      assert text(render(values: values), hint) =~ "Drag a measurement"
      assert text(render(values: values), hint) =~ "change its parameters"

      for opts <- [[mode: :historical], [writable?: false]] do
        html = render([values: values] ++ opts)
        refute text(html, hint) =~ "Drag"
        assert text(html, hint) =~ "see its parameters"
      end

      assert count(render(values: %{{"queue", "_queue"} => "[]"}), hint) == 0
    end

    test "a row names the settings that differ from the technique's defaults, in words" do
      schema = %{{"queue", "_item_schema"} => Potentiostat.schema()}
      html = render(values: Map.put(schema, {"queue", "_queue"}, @queue))

      assert text(html, "ol[id$=-items] > li:nth-child(1)") =~ "Cycles 5"
      assert text(html, "ol[id$=-items] > li:nth-child(2)") =~ "default settings"

      assert text(html, "ol[id$=-items] > li:nth-child(3)") =~
               "Duration 120 s, Sample Period 0.5 s"

      # as the node names them, in the tooltip
      assert attribute(html, "ol[id$=-items] > li:nth-child(3) span.truncate[title]", "title") ==
               ["duration=120, sample_period=0.5"]
    end

    test "a row's technique says what it is in its tooltip" do
      schema = %{{"queue", "_item_schema"} => Potentiostat.schema()}
      html = render(values: Map.put(schema, {"queue", "_queue"}, @queue))

      assert [about | _] =
               attribute(html, "ol[id$=-items] > li:nth-child(1) span.font-semibold", "title")

      assert about =~ "CV: sweep between the vertex potentials"
    end

    test "without a schema a row names its parameters, a long list cut short" do
      many = Map.new(1..6, &{"p#{&1}", &1})
      queue = Potentiostat.queue([{"a", "CV", "queued", many}, {"b", "CA", "queued"}])
      html = render(values: %{{"queue", "_queue"} => queue})

      assert text(html, "ol[id$=-items] > li:nth-child(1)") =~ "+2 more"

      assert [title] =
               attribute(html, "ol[id$=-items] > li:nth-child(1) span.truncate[title]", "title")

      assert title =~ "p6=6"
      refute text(html, "ol[id$=-items] > li:nth-child(2)") =~ "defaults"
    end

    test "the running item of a technique with cycles shows which one runs" do
      values = %{
        {"queue", "_queue"} => @queue,
        {"queue", "_current_sequence"} => 3,
        {"sequence", "value"} => 3,
        {"cycle", "value"} => 1
      }

      for mode <- [:live, :historical] do
        html = render(values: values, mode: mode)
        assert text(html, "[id$=-cycle]") =~ ~r/cycle\s+2\s+\/\s+5/
        assert count(html, "ol[id$=-items] > li:nth-child(1) [id$=-cycle]") == 1
      end

      # a sample of the run before: the running item's first cycle
      html = render(values: %{values | {"sequence", "value"} => 2, {"cycle", "value"} => 4})
      assert text(html, "[id$=-cycle]") =~ ~r/cycle\s+1\s+\/\s+5/
    end

    test "the number of cycles is the schema's default when the item leaves it out" do
      schema = Potentiostat.schema()

      for {technique, shown} <- [{"CV", "cycle 1 / 1"}, {"OCV", nil}] do
        queue = Potentiostat.queue([{"a", technique, "running"}])

        html =
          render(
            values: %{
              {"queue", "_queue"} => queue,
              {"queue", "_item_schema"} => schema,
              {"cycle", "value"} => 0
            }
          )

        if shown,
          do: assert(text(html, "[id$=-cycle]") |> String.split() |> Enum.join(" ") == shown),
          else: assert(count(html, "[id$=-cycle]") == 0)
      end
    end

    test "no cycle without the cycle channel, and none for a queued item" do
      html =
        render(
          values: %{{"queue", "_queue"} => @queue},
          modules: [only: ~w(queue potential_monitor current_monitor potential current)]
        )

      assert count(html, "[id$=-cycle]") == 0

      queue = Potentiostat.queue([{"a", "CV", "queued", %{"cycles" => 5}}])
      html = render(values: %{{"queue", "_queue"} => queue, {"cycle", "value"} => 1})
      assert count(html, "[id$=-cycle]") == 0
    end

    test "an empty queue says so" do
      html = render(values: %{{"queue", "_queue"} => "[]"})
      assert text(html, "[id$=-items]") =~ "The queue is empty"
    end

    test "a value that is not a list of items is shown as text" do
      for raw <- ["not json", ~s({"id": "a"}), ~s([{"technique": "CV"}]), ~s([1, 2])] do
        html = render(values: %{{"queue", "_queue"} => raw})
        assert text(html, "pre[id$=-items]") == raw
        assert count(html, "ol[id$=-items]") == 0
      end
    end

    test "text from the node is not markup" do
      queue = Potentiostat.queue([{"a", "<b>CV</b>", "queued", %{"<i>x</i>" => "<script>"}}])
      html = render(values: %{{"queue", "_queue"} => queue})

      assert count(html, "ol[id$=-items] b, ol[id$=-items] i, ol[id$=-items] script") == 0
      assert text(html, "ol[id$=-items] > li") =~ "<b>CV</b>"
    end

    test "a node without _queue has no list, and its _remove field" do
      html = render(modules: [without: ["_queue"]])
      assert count(html, "[id$=-items]") == 0
      assert count(html, "input[name=command][value=_remove]") == 1
    end

    test "with the list there is no _remove field" do
      html = render(values: %{{"queue", "_queue"} => @queue})
      assert count(html, "input[name=command][value=_remove]") == 0
      assert count(html, "[id$=-queue] button[id$=-clear][phx-click=clear][data-confirm]") == 1
    end

    test "an empty queue has nothing to clear" do
      assert count(render(values: %{{"queue", "_queue"} => "[]"}), "button[id$=-clear]") == 0
    end

    test "a recorded session has nothing to clear or remove" do
      for modules <- [[], [without: ["_queue"]]] do
        html = render(modules: modules, mode: :historical)

        assert count(html, "button[id$=-clear]") == 0
        assert count(html, "input[name=command][value=_remove]") == 0
      end
    end
  end

  describe "technique form" do
    @schema %{{"queue", "_item_schema"} => Potentiostat.schema()}

    test "offers the schema's techniques, the first chosen" do
      html = render(values: @schema)

      assert attribute(html, "select[name=technique] option", "value") == ~w(OCV CV CA CP EIS)
      assert attribute(html, "select[name=technique] option[selected]", "value") == ["OCV"]
    end

    test "shows a field per parameter at its default, with title and description" do
      html = render(values: @schema)

      assert attribute(html, ~s(input[name="p[duration]"]), "value") == ["60"]
      assert attribute(html, ~s(input[name="p[sample_period]"]), "value") == ["1.0"]
      assert html =~ "Sample Period"
      assert html =~ ~r/Total measurement time\s*</
      refute html =~ "Total measurement time [s]"

      # the unit beside the field
      unit = ~s(input[name="p[duration]"] + span)
      assert text(html, unit) =~ "s"
      assert count(html, "form[id$=-form] input[type=text]") == 4
      assert count(html, "form[id$=-form] input[type=checkbox]") == 1
    end

    test "an enumeration is a select and a boolean a checkbox" do
      # CA first, so its form is the one shown
      schema =
        Potentiostat.schema()
        |> Jason.decode!()
        |> Map.update!("oneOf", &Enum.sort_by(&1, fn ref -> ref["$ref"] != "#/$defs/CAItem" end))
        |> Jason.encode!()

      html = render(values: %{{"queue", "_item_schema"} => schema})

      assert attribute(html, "select[name=technique] option[selected]", "value") == ["CA"]
      assert attribute(html, ~s(input[name="p[cycles]"]), "value") == ["1"]

      assert attribute(html, ~s(select[name="p[potential_reference]"] option), "value") ==
               ~w(reference_electrode open_circuit)

      assert count(html, ~s(input[type=checkbox][name="p[current_autorange]"][checked])) == 1
      assert count(html, ~s(input[type=checkbox][name="p[current_limit_enable]"][checked])) == 0
      assert count(html, "form[id$=-form] [id*=-p-]") == 14
    end

    test "a node without a readable schema takes the item as JSON" do
      for values <- [
            %{},
            %{{"queue", "_item_schema"} => "{}"},
            %{{"queue", "_item_schema"} => "{"}
          ] do
        html = render(values: values)
        assert count(html, "select[name=technique]") == 0
        assert count(html, "input[name=command][value=_submit]") == 1
        assert count(html, "form[phx-submit=sv_command] input[name=arg]") >= 1
      end

      html = render(modules: [without: ["_item_schema"]])
      assert count(html, "input[name=command][value=_submit]") == 1
    end

    test "a node without _submit has no form" do
      html = render(modules: [without: ["_submit"]], values: @schema)
      assert count(html, "select[name=technique]") == 0
      assert count(html, "input[name=command][value=_submit]") == 0
    end

    test "there is no form in a recorded session or while the node is disconnected" do
      for opts <- [[mode: :historical], [writable?: false]] do
        html = render([values: @schema] ++ opts)
        assert count(html, "select[name=technique]") == 0
        assert count(html, "form[id$=-form]") == 0
      end

      html = render(mode: :historical)
      assert count(html, "input[name=command][value=_submit]") == 0
    end

    test "markup in a description is text" do
      schema =
        Potentiostat.schema()
        |> Jason.decode!()
        |> put_in(
          ~w($defs OpenCircuitVoltage properties duration description),
          "<script>x</script>"
        )
        |> Jason.encode!()

      html = render(values: %{{"queue", "_item_schema"} => schema})
      assert count(html, "form[id$=-form] script") == 0
      assert text(html, "form[id$=-form]") =~ "<script>x</script>"
    end
  end

  describe "queue controls" do
    @queue Potentiostat.queue([
             {"a", "CV", "running"},
             {"b", "CA", "queued"},
             {"c", "OCV", "queued"},
             {"d", "OCV", "queued"}
           ])

    defp controls(opts \\ []) do
      {values, opts} = Keyword.pop(opts, :values, %{})
      render([values: Map.put(values, {"queue", "_queue"}, @queue)] ++ opts)
    end

    defp ids(html, selector),
      do:
        html
        |> attribute(selector, "id")
        |> Enum.map(&(&1 |> String.split("-item-") |> List.last()))

    defp item(id), do: Base.encode16(id, case: :lower)

    test "queued items can be removed, the running one not" do
      html = controls()
      assert ids(html, "button[id$=-remove]") == Enum.map(~w(b c d), &(item(&1) <> "-remove"))
    end

    test "queued items move up and down, the first not up and the last not down" do
      html = controls()
      assert ids(html, "button[id$=-up]") == Enum.map(~w(c d), &(item(&1) <> "-up"))
      assert ids(html, "button[id$=-down]") == Enum.map(~w(b c), &(item(&1) <> "-down"))
      assert attribute(html, "ol[id$=-items] > li", "draggable") == ~w(false true true true)
      assert attribute(html, "[id$=-lists]", "phx-hook") |> length() == 1
      assert count(html, "[id$=-lists] [data-queue] > ol[id$=-items]") == 1
      assert count(html, "script[data-phx-runtime-hook]") == 1
    end

    test "without _move or _remove there are no such controls" do
      html = controls(modules: [without: ["_move", "_remove"]])
      assert count(html, "button[id$=-up], button[id$=-down], button[id$=-remove]") == 0
      assert attribute(html, "ol[id$=-items] > li", "draggable") == ~w(false false false false)
    end

    test "in a recorded session or while disconnected the list only shows" do
      for opts <- [[mode: :historical], [writable?: false]] do
        html = controls(opts)
        assert count(html, "button[id$=-up], button[id$=-down], button[id$=-remove]") == 0
        assert attribute(html, "ol[id$=-items] > li", "draggable") == ~w(false false false false)
        assert count(html, "ol[id$=-items] [phx-click=open]") == 4
      end
    end

    test "an empty queue still takes drops" do
      html = render(values: %{{"queue", "_queue"} => "[]"})
      assert count(html, "[id$=-lists] p[id$=-items][data-queue]") == 1
    end

    test "the form has a button that adds the item, and folds away" do
      html = controls(values: %{{"queue", "_item_schema"} => Potentiostat.schema()})
      form = "details[id$=-new][open] > form[id$=-form][phx-submit=submit]"
      assert text(html, form <> " button[type=submit]") =~ "Add to queue"
      assert text(html, "details[id$=-new] > summary") =~ "Add a measurement"
    end
  end

  describe "finished runs" do
    @history Potentiostat.history([
               {1, "OCV", "done", %{"duration" => 10}},
               {2, "CA", "stopped", %{}},
               {3, "CV", "done", %{"cycles" => 3}}
             ])

    defp runs(opts \\ []) do
      {values, opts} = Keyword.pop(opts, :values, %{})

      values =
        Map.merge(
          %{
            {"queue", "_queue"} => Potentiostat.queue([{"a", "CV", "running"}]),
            {"queue", "_history"} => @history
          },
          values
        )

      render([values: values] ++ opts)
    end

    test "are listed newest first, a state other than done marked" do
      html = runs()
      assert attribute(html, "[id$=-history] li", "data-run") == ~w(3 2 1)
      assert text(html, "[id$=-history] li:nth-child(1)") =~ ~r/Run 3\s*CV/
      assert text(html, "[id$=-history] li:nth-child(2)") =~ "stopped"
      refute text(html, "[id$=-history] li:nth-child(3)") =~ "done"
    end

    test "say when they ended and how long they took" do
      html = runs()

      assert attribute(html, "[id$=-history] li:nth-child(1) time[data-local-time]", "datetime") ==
               ["2025-12-06T05:46:43Z"]

      assert text(html, "[id$=-history] li:nth-child(1) time") =~ "Dec 6, 05:46 UTC"
      assert text(html, "[id$=-history] li:nth-child(1)") =~ "· 1 s"
    end

    test "a failed run is marked as an error, a stopped one as a warning" do
      history = Potentiostat.history([{1, "CA", "failed", %{}}, {2, "CA", "stopped", %{}}])
      html = runs(values: %{{"queue", "_history"} => history})
      assert count(html, "[id$=-history] li:nth-child(1) .badge-warning") == 1
      assert count(html, "[id$=-history] li:nth-child(2) .badge-error") == 1
    end

    test "can be dragged into the queue or queued again with a button" do
      html = runs()
      assert attribute(html, "[id$=-history] li", "draggable") == ~w(true true true)
      assert count(html, "[id$=-history] button[phx-click=again]") == 3
      assert count(html, "[id$=-lists][phx-hook] [id$=-history]") == 1
      assert text(html, "[id$=-history] h4 + p") =~ "run it again"
    end

    test "only show in a recorded session, while disconnected or without _submit" do
      for opts <- [[mode: :historical], [writable?: false], [modules: [without: ["_submit"]]]] do
        html = runs(opts)
        assert attribute(html, "[id$=-history] li", "draggable") == ~w(false false false)
        assert count(html, "[id$=-history] button") == 0
        assert count(html, "[id$=-history] h4 + p") == 0
      end
    end

    test "no list without runs, without _history or for a value that is not a list" do
      for values <- [%{{"queue", "_history"} => "[]"}, %{{"queue", "_history"} => "oops"}] do
        assert count(runs(values: values), "[id$=-history]") == 0
      end

      html =
        render(
          values: %{{"queue", "_queue"} => Potentiostat.queue([{"a", "CV", "running"}])},
          modules: [without: ["_history"]]
        )

      assert count(html, "[id$=-history]") == 0
    end
  end
end
