defmodule HZB.Systems.PotentiostatChannel.QueueEditor do
  @moduledoc """
  The queue of a potentiostat channel: the items of `_queue` as a list that
  can be reordered, edited and pruned, the finished runs of `_history`, one
  of which can be queued again, and a form for a new item generated from
  `_item_schema` (`HZB.Systems.PotentiostatChannel.ItemSchema`).

  It is laid out as titled panels set into the section, each saying what
  can be done in it: the queue (its items numbered in the order they run,
  the running one marked, with the queue's `_clear`), the finished runs, and
  the form for a new item, which folds away. An item opened for editing
  shows its form in the queue's panel, under the list.

  A LiveView component, because it has state a view body cannot hold: the
  chosen technique, what the user typed, and the item open for editing. It
  is given `sys` and the queue's role path as `role`, and runs the queue's
  commands with `SecantServiceWeb.SystemView.run_command/4`, so the page's
  checks and feedback apply as for a command button.

  `update/2` runs on every value the view reads, so it assigns from `sys`
  only what the editor shows, each piece by itself: an assign that stays
  equal is not marked changed, and a monitor's new reading then re-sends
  nothing of the editor. The JSON of the queue, the history and the schema
  is parsed again only when its text changed.

  Dragging rows needs the browser: the runtime hook `.Queue` reports a
  queued item dropped in the queue as `drop` (`id`, and `before`, the queued
  item it was dropped above, or nil for the end), and a finished run dropped
  there as `again` (`run`, its `sequence`, and `before`). The up and down
  buttons reorder, and a run's button queues it again (appended), without it.

  The running item of a technique with cycles shows which one runs ("cycle
  2 / 5", `HZB.Systems.PotentiostatChannel.Cycle`), given the role paths of
  the `cycle` and `sequence` channels as `cycle` and `sequence`.
  """
  use Phoenix.LiveComponent

  import SecantServiceWeb.SystemView.Widgets, only: [sv_command: 1]

  alias HZB.Systems.PotentiostatChannel.Controls
  alias HZB.Systems.PotentiostatChannel.Cycle
  alias HZB.Systems.PotentiostatChannel.ItemSchema
  alias Phoenix.LiveView.JS
  alias SecantServiceWeb.SystemView
  alias SecantServiceWeb.SystemView.Widgets

  # parameters of an item named in its row before "+n more"
  @summary_length 4

  @commands ~w(_submit _move _edit _remove _clear)

  @impl true
  def update(%{sys: sys, role: role, id: id} = assigns, socket) do
    live? = sys.mode == :live

    present =
      for command <- @commands, Widgets.command(sys, role, command), do: command

    {:ok,
     socket
     |> assign_new(:editing, fn -> nil end)
     |> assign_new(:notice, fn -> nil end)
     |> assign_new(:submit_from, fn -> :form end)
     |> assign(id: id, role: role, sys: sys, live?: live?, can_act?: live? and sys.writable?)
     |> assign(:commands, present)
     |> assign(
       :runs,
       Map.new(@commands, &{&1, Map.get(sys.writes, Widgets.command_target(role, &1))})
     )
     |> assign(
       :drafts,
       Map.new(@commands, &{&1, Map.get(sys.drafts, Widgets.command_target(role, &1))})
     )
     |> assign_parsed(:schema_text, text(sys, role, "_item_schema"), &assign_techniques/2)
     |> assign_parsed(:queue_text, text(sys, role, "_queue"), &assign(&1, :queue, queue(&2)))
     |> assign_parsed(
       :history_text,
       text(sys, role, "_history"),
       &assign(&1, :history, history(&2))
     )
     |> assign(:cycle, Cycle.index(sys, role, assigns[:cycle], assigns[:sequence]))
     |> follow_editing()}
  end

  # The value of a string parameter the view reads: its text, `:absent` when
  # the module has no such parameter, nil before its first value or on an error.
  defp text(sys, role, param) do
    case Widgets.lookup(sys, role, param) do
      {:ok, value, _datainfo} when is_binary(value) -> value
      :missing -> :absent
      _none_or_error -> nil
    end
  end

  defp assign_parsed(socket, key, text, fun) do
    case socket.assigns do
      %{^key => ^text} -> socket
      _ -> socket |> assign(key, text) |> fun.(text)
    end
  end

  defp assign_techniques(socket, text) do
    case ItemSchema.parse(text) do
      {:ok, techniques} ->
        socket |> assign(:techniques, techniques) |> choose(current_name(socket))

      :error ->
        assign(socket, techniques: nil, technique: nil, entries: %{}, errors: %{})
    end
  end

  defp current_name(%{assigns: %{technique: %{name: name}}}), do: name
  defp current_name(_socket), do: nil

  # The form of technique `name`, or of the first when the schema has no
  # such technique: its fields at their defaults, unless it is the technique
  # already chosen (a schema read again keeps what the user typed).
  defp choose(socket, name) do
    techniques = socket.assigns.techniques
    technique = Enum.find(techniques, hd(techniques), &(&1.name == name))

    if technique.name == current_name(socket) do
      assign(socket,
        technique: technique,
        errors: ItemSchema.errors(technique, socket.assigns.entries)
      )
    else
      assign(socket, technique: technique, entries: ItemSchema.defaults(technique), errors: %{})
    end
  end

  # What `_queue` holds: `{:items, items}` for a JSON list of items,
  # `{:raw, text}` for any other text, `:unknown` without a value, `:absent`
  # without the parameter.
  defp queue(:absent), do: :absent
  defp queue(nil), do: :unknown

  defp queue(text) do
    with {:ok, entries} when is_list(entries) <- Jason.decode(text, objects: :ordered_objects),
         items = Enum.map(entries, &item/1),
         true <- Enum.all?(items) do
      {:items, items}
    else
      _ -> {:raw, text}
    end
  end

  defp item(%Jason.OrderedObject{} = entry) do
    with id when is_binary(id) <- entry["id"],
         technique when is_binary(technique) <- entry["technique"],
         {:ok, parameters} <- parameters(entry["parameters"]) do
      %{id: id, technique: technique, state: state(entry["state"]), parameters: parameters}
    else
      _ -> nil
    end
  end

  defp item(_other), do: nil

  # in the node's order, for the row and the list of an opened item
  defp parameters(nil), do: {:ok, []}

  defp parameters(%Jason.OrderedObject{values: values}),
    do: {:ok, for({name, value} <- values, do: {name, plain(value)})}

  defp parameters(_other), do: :error

  defp plain(%Jason.OrderedObject{values: values}),
    do: Map.new(values, fn {name, value} -> {name, plain(value)} end)

  defp plain(list) when is_list(list), do: Enum.map(list, &plain/1)
  defp plain(value), do: value

  defp state(state) when state in ~w(running held), do: state
  defp state(_queued), do: "queued"

  # The finished runs of `_history`, newest first; entries that are not a
  # run are left out, and a value that is not a list shows none.
  defp history(text) when is_binary(text) do
    case Jason.decode(text, objects: :ordered_objects) do
      {:ok, entries} when is_list(entries) ->
        entries |> Enum.map(&past_run/1) |> Enum.reject(&is_nil/1) |> Enum.reverse()

      _ ->
        []
    end
  end

  defp history(_absent_or_unknown), do: []

  defp past_run(%Jason.OrderedObject{} = entry) do
    with sequence when is_integer(sequence) <- entry["sequence"],
         technique when is_binary(technique) <- entry["technique"],
         {:ok, parameters} <- parameters(entry["parameters"]) do
      state = if is_binary(entry["state"]), do: entry["state"], else: "done"

      %{
        sequence: sequence,
        technique: technique,
        parameters: parameters,
        state: state,
        started: time(entry["started"]),
        ended: time(entry["ended"])
      }
    else
      _ -> nil
    end
  end

  defp past_run(_other), do: nil

  # a unix time of the node, nil for anything else
  defp time(seconds) when is_number(seconds) and seconds > 0, do: seconds
  defp time(_other), do: nil

  ## Events

  @impl true
  def handle_event("change", params, socket) do
    %{technique: technique, entries: entries} = socket.assigns

    case params do
      %{"technique" => name} when is_binary(name) and name != technique.name ->
        {:noreply, choose(socket, name)}

      _same_technique ->
        entries = typed(technique, entries, params)

        {:noreply,
         assign(socket, entries: entries, errors: ItemSchema.errors(technique, entries))}
    end
  end

  def handle_event("submit", params, socket) do
    %{technique: technique, entries: entries} = socket.assigns
    entries = typed(technique, entries, params)
    socket = assign(socket, entries: entries)

    case ItemSchema.item(technique, entries) do
      {:ok, item} when not is_nil(technique) ->
        position = if params["place"] == "next", do: 0, else: -1
        arg = Jason.encode!(%{"items" => Jason.encode!(item), "position" => position})
        {:noreply, socket |> assign(errors: %{}, submit_from: :form) |> run("_submit", arg)}

      {:error, errors} ->
        {:noreply, assign(socket, errors: errors)}
    end
  end

  def handle_event("open", %{"id" => id}, socket) when is_binary(id) do
    %{queue: queue, editing: editing, techniques: techniques} = socket.assigns
    socket = assign(socket, notice: nil)

    case {find_item(queue, id), editing} do
      {nil, _editing} -> {:noreply, socket}
      {_item, %{id: ^id}} -> {:noreply, assign(socket, editing: nil)}
      {item, _other} -> {:noreply, assign(socket, editing: open(item, techniques))}
    end
  end

  def handle_event("close", _params, socket), do: {:noreply, assign(socket, editing: nil)}

  def handle_event(
        "edit_change",
        params,
        %{assigns: %{editing: %{technique: %{} = t} = editing}} = socket
      ) do
    entries = typed(t, editing.entries, params)

    {:noreply,
     assign(socket, editing: %{editing | entries: entries, errors: ItemSchema.errors(t, entries)})}
  end

  def handle_event(
        "save",
        params,
        %{assigns: %{editing: %{technique: %{} = t} = editing}} = socket
      ) do
    entries = typed(t, editing.entries, params)
    editing = %{editing | entries: entries}

    case ItemSchema.changes(t, entries, Map.new(editing.parameters)) do
      {:ok, changes} when map_size(changes) == 0 ->
        {:noreply, assign(socket, editing: nil)}

      {:ok, changes} ->
        arg = Jason.encode!(%{"id" => editing.id, "parameters" => Jason.encode!(changes)})
        before = socket.assigns.runs["_edit"]
        saving = {:sent, before, arg}

        {:noreply,
         socket
         |> assign(editing: %{editing | errors: %{}, error: nil, saving: saving})
         |> run("_edit", arg)}

      {:error, errors} ->
        {:noreply, assign(socket, editing: %{editing | errors: errors})}
    end
  end

  def handle_event("remove", %{"id" => id}, socket) when is_binary(id) do
    if find_item(socket.assigns.queue, id),
      do: {:noreply, run(socket, "_remove", Jason.encode!([id]))},
      else: {:noreply, socket}
  end

  def handle_event("clear", _params, socket), do: {:noreply, run(socket, "_clear", nil)}

  # a copy of an item of the queue, with its parameters as the node has
  # them, at the end of the queue
  def handle_event("duplicate", %{"id" => id}, socket) when is_binary(id) do
    case find_item(socket.assigns.queue, id) do
      nil -> {:noreply, socket}
      item -> {:noreply, socket |> assign(submit_from: :history) |> resubmit(item, -1)}
    end
  end

  def handle_event("drop", %{"id" => id} = params, socket) when is_binary(id) do
    before = params["before"]
    {:noreply, move(socket, id, fn rest -> index_of(rest, before) end)}
  end

  # a finished run submitted again as a new item: its technique and
  # parameters, without its id, above queued item `before` (the end for nil)
  def handle_event("again", %{"run" => sequence} = params, socket) do
    %{history: history, queue: queue} = socket.assigns

    with %{} = past <- Enum.find(history, &(to_string(&1.sequence) == to_string(sequence))),
         position when is_integer(position) <- submit_position(queue, params["before"]) do
      {:noreply, socket |> assign(submit_from: :history) |> resubmit(past, position)}
    else
      _ -> {:noreply, socket}
    end
  end

  def handle_event("up", %{"id" => id}, socket) when is_binary(id),
    do: {:noreply, move(socket, id, fn _rest, index -> index - 1 end)}

  def handle_event("down", %{"id" => id}, socket) when is_binary(id),
    do: {:noreply, move(socket, id, fn _rest, index -> index + 1 end)}

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  # `_submit` of a new item with the technique and parameters of `source`
  # (an item or a finished run), without its id
  defp resubmit(socket, source, position) do
    item = %Jason.OrderedObject{
      values: [
        {"technique", source.technique},
        {"parameters", %Jason.OrderedObject{values: source.parameters}}
      ]
    }

    run(
      socket,
      "_submit",
      Jason.encode!(%{"items" => Jason.encode!(item), "position" => position})
    )
  end

  # What the user typed into the fields of `technique`, over `entries`.
  defp typed(nil, entries, _params), do: entries

  defp typed(technique, entries, params) do
    typed =
      for field <- ItemSchema.inputs(technique),
          value = get_in(params, ["p", field.name]),
          is_binary(value),
          into: %{},
          do: {field.name, value}

    Map.merge(entries, typed)
  end

  defp run(socket, command, arg) do
    %{sys: sys, role: role, can_act?: can_act?, commands: commands, runs: runs} = socket.assigns

    if can_act? and command in commands and not match?({:pending, _}, runs[command]) do
      :ok = SystemView.run_command(sys, role, command, arg)
    end

    socket
  end

  ## Reordering

  # `_move` of queued item `id` to the place `place` picks among the other
  # queued items: `place.(rest)` or, for the buttons, `place.(rest, index)`
  # with the item's present index. Nothing is sent when the order stays.
  defp move(socket, id, place) do
    queued = queued_ids(socket.assigns.queue)

    with index when is_integer(index) <- Enum.find_index(queued, &(&1 == id)),
         rest = List.delete(queued, id),
         position when is_integer(position) <- place_in(place, rest, index),
         position = min(max(position, 0), length(rest)),
         true <- List.insert_at(rest, position, id) != queued do
      run(socket, "_move", Jason.encode!(%{"ids" => [id], "position" => position}))
    else
      _ -> socket
    end
  end

  defp place_in(place, rest, _index) when is_function(place, 1), do: place.(rest)
  defp place_in(place, rest, index) when is_function(place, 2), do: place.(rest, index)

  # the place of item `before` among `rest`; the end for nil
  defp index_of(rest, nil), do: length(rest)
  defp index_of(rest, before) when is_binary(before), do: Enum.find_index(rest, &(&1 == before))
  defp index_of(_rest, _other), do: nil

  # `_submit`'s position for a new item above queued item `before`: its
  # index among the queued items; -1 (the end) for nil; nil for an id that
  # is not queued (any more)
  defp submit_position(_queue, nil), do: -1
  defp submit_position(queue, before), do: index_of(queued_ids(queue), before)

  defp queued_ids({:items, items}), do: for(%{state: "queued", id: id} <- items, do: id)
  defp queued_ids(_queue), do: []

  ## Editing

  defp find_item({:items, items}, id), do: Enum.find(items, &(&1.id == id))
  defp find_item(_queue, _id), do: nil

  # An item opened for editing: its technique from the schema (nil when the
  # schema does not have it: the item is then shown read-only), and the
  # entries its form starts with.
  defp open(item, techniques) do
    technique = Enum.find(techniques || [], &(&1.name == item.technique))
    parameters = Map.new(item.parameters)

    %{
      id: item.id,
      technique: technique,
      parameters: item.parameters,
      entries: if(technique, do: ItemSchema.entries(technique, parameters), else: %{}),
      errors: %{},
      error: nil,
      saving: nil
    }
  end

  # The item open for editing as the node's values change: its parameters
  # follow the queue; a save ends once the node answered `_edit` (closed on
  # success, open with the node's message on error); an item that leaves the
  # queue closes with a notice.
  defp follow_editing(%{assigns: %{editing: nil}} = socket), do: socket

  defp follow_editing(%{assigns: %{editing: editing, queue: queue}} = socket) do
    case find_item(queue, editing.id) do
      nil ->
        assign(socket,
          editing: nil,
          notice: "The measurement you had open is no longer in the queue."
        )

      item ->
        editing = %{editing | parameters: item.parameters}

        case saved(editing.saving, socket.assigns.runs["_edit"], socket.assigns.drafts["_edit"]) do
          :done -> assign(socket, editing: nil)
          {:failed, message} -> assign(socket, editing: %{editing | saving: nil, error: message})
          saving -> assign(socket, editing: %{editing | saving: saving})
        end
    end
  end

  # The state of a save from what the page reports for `_edit`: `{:sent,
  # run_before, arg}` until the page took it up (a run state other than the
  # one before), `{:pending, ref}` while the node has not answered.
  defp saved(nil, _run, _draft), do: nil

  defp saved({:sent, _before, arg}, _run, %{text: arg, error: error}) when is_binary(error),
    do: {:failed, error}

  defp saved({:sent, before, _arg} = sent, before, _draft), do: sent
  defp saved({:sent, _before, _arg}, {:pending, ref}, _draft), do: {:pending, ref}
  defp saved({:sent, _before, _arg}, {:error, message}, _draft), do: {:failed, message}
  defp saved({:sent, _before, _arg} = sent, _run, _draft), do: sent
  defp saved({:pending, ref}, {:pending, ref}, _draft), do: {:pending, ref}
  defp saved({:pending, _ref}, {:ok, _summary}, _draft), do: :done
  defp saved({:pending, _ref}, {:error, message}, _draft), do: {:failed, message}
  defp saved({:pending, _ref}, _run, _draft), do: :done

  ## Rendering

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="flex flex-col gap-3">
      <div id={@id <> "-lists"} class="flex flex-col gap-3" phx-hook=".Queue">
        <.panel
          :if={@queue != :absent or (@live? and ("_clear" in @commands or "_remove" in @commands))}
          id={@id <> "-queue"}
          title="Queue"
          note={waiting(@queue)}
          hint={
            queue_hint(
              @queue,
              @can_act? and "_move" in @commands,
              @can_act? and "_edit" in @commands and @techniques != nil
            )
          }
        >
          <:actions>
            <button
              :if={"_clear" in @commands and @live? and @queue != {:items, []}}
              type="button"
              id={@id <> "-clear"}
              class="btn btn-xs btn-ghost"
              title={"Remove every waiting measurement (#{@role}:_clear)"}
              phx-click="clear"
              phx-target={@myself}
              data-confirm="Remove every waiting measurement from the queue?"
              disabled={not @can_act? or match?({:pending, _}, @runs["_clear"])}
            >
              Clear queue
            </button>
          </:actions>
          <.queue_list
            :if={@queue != :absent}
            id={@id}
            myself={@myself}
            queue={@queue}
            techniques={@techniques}
            open_id={@editing && @editing.id}
            can_move?={@can_act? and "_move" in @commands}
            can_remove?={@can_act? and "_remove" in @commands}
            moving?={match?({:pending, _}, @runs["_move"])}
            removing?={match?({:pending, _}, @runs["_remove"])}
            cycle={@cycle}
          />
          <.sv_command
            :if={@queue == :absent and "_remove" in @commands and @live?}
            sys={@sys}
            role={@role}
            command="_remove"
            label="Remove"
          />
          <.feedback
            id={@id <> "-list-feedback"}
            runs={[@runs["_move"], @runs["_remove"], @runs["_clear"]]}
          />
          <p :if={@notice} id={@id <> "-notice"} class="text-sm opacity-70">{@notice}</p>
          <.edit_form
            :if={@editing}
            id={@id <> "-edit"}
            myself={@myself}
            editing={@editing}
            item={find_item(@queue, @editing.id)}
            can_save?={@can_act? and "_edit" in @commands and @editing.technique != nil}
            can_copy?={@can_act? and "_submit" in @commands}
            copying?={match?({:pending, _}, @runs["_submit"])}
          />
        </.panel>
        <.panel
          :if={@history != []}
          id={@id <> "-history"}
          title="Finished runs"
          note="newest first"
          hint={
            if(@can_act? and "_submit" in @commands and @queue != :absent,
              do: "Drag a run into the queue, or press ↺, to run it again with the same settings."
            )
          }
        >
          <.history_list
            id={@id}
            myself={@myself}
            history={@history}
            techniques={@techniques}
            can_submit?={@can_act? and "_submit" in @commands and @queue != :absent}
            submitting?={match?({:pending, _}, @runs["_submit"])}
          />
        </.panel>
      </div>
      <.feedback
        id={@id <> "-again-feedback"}
        runs={[@submit_from == :history && @runs["_submit"]]}
        invalid={@submit_from == :history && @drafts["_submit"] && @drafts["_submit"].error}
      />
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Queue" runtime>
        {
          // Dragging a queued item to another place, or a finished run into
          // the queue to run it again. The queue ([data-queue]) is where
          // drops land. The place comes from the pointer's height over the
          // whole queue (gaps and the running item included), so a drop
          // anywhere on it lands somewhere; the line showing the place sits
          // outside the DOM LiveView patches, so the node's updates during a
          // drag do not wipe it.
          mounted() {
            this.dragged = null // {id} of a queued item or {run} of a finished run
            this.line = null
            this.el.addEventListener("dragstart", (event) => {
              const row = this.element(event.target)?.closest("li[data-id], li[data-run]")
              if (!row || row.getAttribute("draggable") !== "true") return
              if (row.dataset.run !== undefined) {
                this.dragged = {run: row.dataset.run}
              } else if (row.dataset.state === "queued") {
                this.dragged = {id: row.dataset.id}
              } else {
                return
              }
              event.dataTransfer.effectAllowed = this.effect()
              event.dataTransfer.setData("text/plain", row.dataset.id || row.dataset.run)
            })
            this.el.addEventListener("dragover", (event) => {
              if (this.dragged === null) return
              if (!this.inQueue(event.target)) return this.mark(null)
              event.preventDefault()
              event.dataTransfer.dropEffect = this.effect()
              this.mark(this.place(event.clientY))
            })
            this.el.addEventListener("dragleave", (event) => {
              if (this.dragged !== null && !this.inQueue(event.relatedTarget)) this.mark(null)
            })
            this.el.addEventListener("drop", (event) => {
              if (this.dragged === null || !this.inQueue(event.target)) return
              event.preventDefault()
              const place = this.place(event.clientY)
              if (place && this.dragged.run !== undefined) {
                this.pushEventTo(this.el, "again", {run: this.dragged.run, before: place.before})
              } else if (place && !place.same) {
                this.pushEventTo(this.el, "drop", {id: this.dragged.id, before: place.before})
              }
              this.stop()
            })
            this.el.addEventListener("dragend", () => this.stop())
            this.localTimes()
          },
          updated() {
            this.localTimes()
          },
          // the times of the finished runs in the browser's time zone
          localTimes() {
            const format = {month: "short", day: "numeric", hour: "2-digit", minute: "2-digit"}
            this.el.querySelectorAll("time[data-local-time]").forEach((el) => {
              const at = new Date(el.getAttribute("datetime"))
              if (!isNaN(at)) el.textContent = at.toLocaleString(undefined, format)
            })
          },
          destroyed() {
            this.stop()
          },
          effect() {
            return this.dragged.run !== undefined ? "copy" : "move"
          },
          element(node) {
            return node && node.nodeType === 1 ? node : node && node.parentElement
          },
          inQueue(node) {
            const queue = this.el.querySelector("[data-queue]")
            const el = this.element(node)
            return !!(queue && el && queue.contains(el))
          },
          // A drop at height y goes above the first queued item whose middle
          // is below y, or at the end (before: null). `same`: a queued item
          // dropped where it already is.
          place(y) {
            const queue = this.el.querySelector("[data-queue]")
            if (!queue) return null
            const rows = Array.from(queue.querySelectorAll("li[data-id]"))
              .filter((row) => row.dataset.state === "queued")
            const found = rows.findIndex((row) => {
              const box = row.getBoundingClientRect()
              return y < box.top + box.height / 2
            })
            const at = found === -1 ? rows.length : found
            const from = this.dragged.id === undefined
              ? -1
              : rows.findIndex((row) => row.dataset.id === this.dragged.id)
            const edge = at < rows.length
              ? rows[at].getBoundingClientRect().top - 2
              : (rows.length ? rows[rows.length - 1] : queue).getBoundingClientRect().bottom + 2
            return {
              before: at < rows.length ? rows[at].dataset.id : null,
              same: from !== -1 && (at === from || at === from + 1),
              y: edge
            }
          },
          mark(place) {
            if (!place || place.same) {
              if (this.line) this.line.style.display = "none"
              return
            }
            if (!this.line) {
              this.line = document.createElement("div")
              this.line.style.cssText =
                "position: fixed; height: 3px; border-radius: 2px; pointer-events: none; z-index: 50; background: var(--color-primary);"
              document.body.appendChild(this.line)
            }
            const box = this.el.querySelector("[data-queue]").getBoundingClientRect()
            Object.assign(this.line.style, {
              display: "block",
              left: box.left + "px",
              width: box.width + "px",
              top: place.y - 1.5 + "px"
            })
          },
          stop() {
            this.dragged = null
            if (this.line) this.line.remove()
            this.line = null
          }
        }
      </script>
      <details
        :if={(@editing == nil and @techniques) && "_submit" in @commands && @can_act?}
        id={@id <> "-new"}
        open
        phx-mounted={JS.ignore_attributes(["open"])}
        class="rounded-box bg-base-200 p-2 min-w-0"
        style={inset()}
      >
        <summary class="cursor-pointer text-xs font-semibold uppercase tracking-wide">
          Add a measurement
        </summary>
        <form
          id={@id <> "-form"}
          phx-change="change"
          phx-submit="submit"
          phx-target={@myself}
          class="flex flex-col gap-2 mt-1"
        >
          <p class="text-xs opacity-60">
            Choose a technique and set its parameters. Add to queue puts it at the end.
          </p>
          <div class="flex flex-wrap items-center justify-between gap-2 text-sm">
            <label for={@id <> "-technique"} class="font-semibold">Technique</label>
            <select
              id={@id <> "-technique"}
              name="technique"
              class="select select-sm"
              style="width: 12rem;"
            >
              <option
                :for={technique <- @techniques}
                value={technique.name}
                selected={technique.name == @technique.name}
                title={about(technique)}
              >
                {technique.name}
              </option>
            </select>
          </div>
          <p :if={@technique.description} class="text-xs opacity-70 whitespace-pre-line">
            {@technique.description}
          </p>
          <div class="flex flex-col gap-2 border-t border-line pt-2">
            <.parameter
              :for={field <- @technique.fields}
              id={field_id(@id <> "-p", field)}
              field={field}
              entries={@entries}
              errors={@errors}
              enabled={ItemSchema.enabled?(field, @entries)}
            />
          </div>
          <div class="flex items-center justify-end gap-2">
            <.feedback
              id={@id <> "-submit-feedback"}
              runs={[@submit_from == :form && @runs["_submit"]]}
              invalid={@submit_from == :form && @drafts["_submit"] && @drafts["_submit"].error}
            />
            <button
              :if={waiting(@queue)}
              type="submit"
              name="place"
              value="next"
              id={@id <> "-submit-next"}
              class="btn btn-sm btn-ghost"
              title="Put it first among the waiting measurements"
              disabled={match?({:pending, _}, @runs["_submit"])}
            >
              Run next
            </button>
            <button
              type="submit"
              id={@id <> "-submit"}
              class="btn btn-sm btn-primary"
              title={"Put it at the end of the queue (#{@role}:_submit)"}
              disabled={match?({:pending, _}, @runs["_submit"])}
            >
              Add to queue
            </button>
          </div>
        </form>
      </details>
      <.panel
        :if={@techniques == nil and "_submit" in @commands and @live?}
        title="Add a measurement"
        hint="This node does not describe its techniques: enter the measurement as JSON."
      >
        <.sv_command sys={@sys} role={@role} command="_submit" label="Submit" />
      </.panel>
    </div>
    """
  end

  # how many items wait, beside the queue's title
  defp waiting({:items, items}) do
    case Enum.count(items, &(&1.state == "queued")) do
      0 -> nil
      n -> "#{n} waiting"
    end
  end

  defp waiting(_queue), do: nil

  defp queue_hint({:items, [_ | _]}, can_move?, editable?) do
    click =
      if editable?,
        do: "click one to change its parameters.",
        else: "click one to see its parameters."

    if can_move?,
      do: "Runs from the top. Drag a measurement to another place, " <> click,
      else: "Runs from the top; " <> click
  end

  defp queue_hint(_queue, _can_move?, _editable?), do: nil

  # a panel reads as set into the section, its rows as lying on it
  defp inset, do: "box-shadow: inset 0 1px 3px rgb(0 0 0 / 0.14);"

  attr :id, :string, default: nil
  attr :title, :string, required: true
  attr :note, :string, default: nil, doc: "beside the title"
  attr :hint, :string, default: nil, doc: "what can be done here"
  slot :actions
  slot :inner_block, required: true

  # a titled part of the editor
  defp panel(assigns) do
    ~H"""
    <div id={@id} class="rounded-box bg-base-200 p-2 flex flex-col gap-2 min-w-0" style={inset()}>
      <div class="flex items-start justify-between gap-2">
        <div class="min-w-0">
          <h4 class="text-xs font-semibold uppercase tracking-wide">
            {@title}
            <span :if={@note} class="font-normal opacity-60" style="text-transform: none;">
              · {@note}
            </span>
          </h4>
          <p :if={@hint} class="text-xs opacity-60">{@hint}</p>
        </div>
        <div :if={@actions != []} class="shrink-0">{render_slot(@actions)}</div>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :id, :string, required: true
  attr :runs, :list, required: true
  attr :invalid, :string, default: nil

  # a spinner while one of `runs` is pending, else the node's error of the
  # last of them that failed, or an argument that was not valid
  defp feedback(assigns) do
    assigns =
      assign(assigns,
        pending?: Enum.any?(assigns.runs, &match?({:pending, _}, &1)),
        message: assigns.invalid || Enum.find_value(assigns.runs, &error_message/1)
      )

    ~H"""
    <p :if={@pending? or @message} id={@id} class="flex items-center gap-2 text-xs">
      <span :if={@pending?} class="loading loading-spinner loading-xs"></span>
      <span :if={@pending?} class="opacity-70">Sending…</span>
      <span :if={not @pending? and @message} class="text-error" title={@message}>
        {Controls.friendly(@message)}
      </span>
    </p>
    """
  end

  defp error_message({:error, message}), do: message
  defp error_message(_run), do: nil

  attr :id, :string, required: true
  attr :myself, :any, required: true
  attr :editing, :map, required: true
  attr :item, :map, default: nil
  attr :can_save?, :boolean, required: true
  attr :can_copy?, :boolean, default: false
  attr :copying?, :boolean, default: false

  defp edit_form(%{can_save?: true} = assigns) do
    ~H"""
    <form
      id={@id}
      phx-change="edit_change"
      phx-submit="save"
      phx-target={@myself}
      class="flex flex-col gap-2 rounded-field border border-primary bg-base-100 shadow-sm p-2"
    >
      <.edit_title item={@item} verb="Edit" />
      <p
        :if={@item && @item.state != "queued"}
        id={@id <> "-running"}
        class="text-xs"
        style="color: var(--color-st-busy);"
      >
        This measurement is running. Saving ends the present run and continues with the new
        parameters as a new run, where the instrument allows it.
      </p>
      <.parameter
        :for={field <- @editing.technique.fields}
        id={field_id(@id <> "-p", field)}
        field={field}
        entries={@editing.entries}
        errors={@editing.errors}
        enabled={ItemSchema.enabled?(field, @editing.entries)}
      />
      <div class="flex items-center justify-end gap-2">
        <p
          :if={match?({:pending, _}, @editing.saving)}
          id={@id <> "-pending"}
          class="flex items-center gap-2 text-xs"
        >
          <span class="loading loading-spinner loading-xs"></span>
          <span class="opacity-70">Sending…</span>
        </p>
        <p
          :if={@editing.error}
          id={@id <> "-error"}
          class="text-xs text-error"
          title={@editing.error}
        >
          {Controls.friendly(@editing.error)}
        </p>
        <.copy_button :if={@can_copy?} id={@id} myself={@myself} item={@item} busy?={@copying?} />
        <button
          type="button"
          id={@id <> "-cancel"}
          class="btn btn-sm btn-ghost"
          phx-click="close"
          phx-target={@myself}
        >
          Cancel
        </button>
        <button
          type="submit"
          id={@id <> "-save"}
          class="btn btn-sm btn-primary"
          disabled={@editing.saving != nil}
        >
          Save
        </button>
      </div>
    </form>
    """
  end

  defp edit_form(assigns) do
    ~H"""
    <div
      id={@id}
      class="flex flex-col gap-1 rounded-field border border-primary bg-base-100 shadow-sm p-2 text-sm"
    >
      <.edit_title item={@item} verb="Parameters of" />
      <div :for={{name, value} <- @editing.parameters} class="flex flex-wrap justify-between gap-2">
        <span class="opacity-70">{name}</span>
        <span class="font-mono">{ItemSchema.show(value)}</span>
      </div>
      <div class="flex items-center justify-end gap-2">
        <.copy_button :if={@can_copy?} id={@id} myself={@myself} item={@item} busy?={@copying?} />
        <button
          type="button"
          id={@id <> "-close"}
          class="btn btn-sm btn-ghost"
          phx-click="close"
          phx-target={@myself}
        >
          Close
        </button>
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :myself, :any, required: true
  attr :item, :map, default: nil
  attr :busy?, :boolean, required: true

  # a copy of the open item at the end of the queue
  defp copy_button(assigns) do
    ~H"""
    <button
      :if={@item}
      type="button"
      id={@id <> "-duplicate"}
      class="btn btn-sm btn-ghost"
      title="Add a copy of this measurement to the end of the queue"
      phx-click="duplicate"
      phx-value-id={@item.id}
      phx-target={@myself}
      disabled={@busy?}
    >
      Duplicate
    </button>
    """
  end

  attr :item, :map, default: nil
  attr :verb, :string, required: true

  defp edit_title(assigns) do
    ~H"""
    <div
      :if={@item}
      class="flex items-center gap-2 text-sm border-b border-line"
      style="padding-bottom: 0.5rem;"
    >
      <span class="text-xs font-semibold uppercase tracking-wide opacity-70 shrink-0">{@verb}</span>
      <span class="font-mono font-semibold">{@item.technique}</span>
      <span :if={@item.state != "queued"} class="badge badge-sm badge-soft badge-warning">
        {if(@item.state == "held", do: "paused", else: @item.state)}
      </span>
      <span class="font-mono text-xs opacity-50 truncate min-w-0" title={"item id " <> @item.id}>
        {String.slice(@item.id, 0, 8)}
      </span>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :myself, :any, required: true
  attr :history, :list, required: true
  attr :techniques, :any, required: true
  attr :can_submit?, :boolean, required: true
  attr :submitting?, :boolean, required: true

  # the finished runs, newest first; one is queued again by dragging it into
  # the queue or with its button (appended)
  defp history_list(assigns) do
    ~H"""
    <ol class="flex flex-col gap-1 max-h-48 overflow-y-auto">
      <li
        :for={run <- @history}
        id={@id <> "-run-#{run.sequence}"}
        data-run={run.sequence}
        draggable={to_string(@can_submit? and not @submitting?)}
        class="flex items-center gap-2 rounded-field border border-line bg-base-100 px-2 py-1 text-sm min-w-0"
        style={if(@can_submit?, do: "cursor: grab;")}
      >
        <span class="text-xs opacity-60 shrink-0" title={"run #{run.sequence}"}>
          Run {run.sequence}
        </span>
        <span class="font-mono font-semibold shrink-0" title={about(run.technique, @techniques)}>
          {run.technique}
        </span>
        <span
          :if={run.state != "done"}
          class={["badge badge-sm badge-soft shrink-0", run_tone(run.state)]}
          title={run_state(run.state)}
        >
          {run.state}
        </span>
        <span class="truncate text-xs opacity-70 min-w-0 flex-1" title={raw_summary(run)}>
          {short_summary(run, @techniques)}
        </span>
        <span
          :if={run.ended}
          class="text-xs opacity-60 shrink-0 whitespace-nowrap"
          title={"started " <> clock(run.started) <> ", ended " <> clock(run.ended)}
        >
          <time datetime={iso(run.ended)} data-local-time>{clock(run.ended)}</time>
          <span :if={run.started}>· {duration(run.ended - run.started)}</span>
        </span>
        <button
          :if={@can_submit?}
          type="button"
          id={@id <> "-run-#{run.sequence}-again"}
          title="Run again: add to the end of the queue"
          class="btn btn-xs btn-ghost btn-square shrink-0"
          phx-click="again"
          phx-value-run={run.sequence}
          phx-target={@myself}
          disabled={@submitting?}
        >
          ↺
        </button>
      </li>
    </ol>
    """
  end

  attr :id, :string, required: true
  attr :myself, :any, required: true
  attr :queue, :any, required: true
  attr :techniques, :any, required: true
  attr :open_id, :string, default: nil
  attr :can_move?, :boolean, required: true
  attr :can_remove?, :boolean, required: true
  attr :moving?, :boolean, required: true
  attr :removing?, :boolean, required: true
  attr :cycle, :integer, default: nil

  defp queue_list(%{queue: {:items, []}} = assigns) do
    ~H"""
    <p
      id={@id <> "-items"}
      class="rounded-field border border-dashed border-line px-2 py-2 text-center text-sm opacity-70"
      data-queue
    >
      The queue is empty.
    </p>
    """
  end

  defp queue_list(%{queue: {:items, items}} = assigns) do
    queued = for %{state: "queued", id: id} <- items, do: id

    # a queued item with its place among those that wait
    {rows, _next} =
      Enum.map_reduce(items, 1, fn
        %{state: "queued"} = item, place -> {{item, place}, place + 1}
        item, place -> {{item, nil}, place}
      end)

    assigns =
      assign(assigns,
        rows: rows,
        first: List.first(queued),
        last: List.last(queued)
      )

    ~H"""
    <ol id={@id <> "-items"} class="flex flex-col gap-1" data-queue>
      <li
        :for={{item, place} <- @rows}
        id={item_id(@id, item)}
        data-id={item.id}
        data-state={item.state}
        data-open={item.id == @open_id}
        draggable={to_string(@can_move? and item.state == "queued" and not @moving?)}
        class={[
          "flex items-center gap-2 rounded-field border bg-base-100 shadow-sm px-2 py-1 text-sm min-w-0",
          if(item.id == @open_id, do: "border-primary", else: "border-line")
        ]}
        style={row_style(item, @can_move?)}
      >
        <div
          role="button"
          tabindex="0"
          id={item_id(@id, item) <> "-open"}
          phx-click="open"
          phx-keydown="open"
          phx-key="Enter"
          phx-value-id={item.id}
          phx-target={@myself}
          title="Show this measurement's parameters"
          class="flex items-center gap-2 min-w-0 flex-1 cursor-pointer"
        >
          <span
            :if={place}
            class="font-mono text-xs opacity-60 shrink-0 text-right"
            style="min-width: 2ch;"
            title={"place #{place} in the queue"}
          >
            {place}
          </span>
          <span
            :if={!place}
            class="font-mono text-xs shrink-0 text-right"
            style="min-width: 2ch; color: var(--color-st-busy);"
            aria-hidden="true"
          >
            ▸
          </span>
          <span class="font-mono font-semibold shrink-0" title={about(item.technique, @techniques)}>
            {item.technique}
          </span>
          <span :if={item.state != "queued"} class="badge badge-sm badge-soft badge-warning shrink-0">
            {if(item.state == "held", do: "paused", else: item.state)}
          </span>
          <Cycle.badge
            :if={(item.state != "queued" and @cycle) && Cycle.count(item, @techniques)}
            id={item_id(@id, item) <> "-cycle"}
            index={@cycle}
            count={Cycle.count(item, @techniques)}
          />
          <span class="truncate text-xs opacity-70 min-w-0" title={raw_summary(item)}>
            {short_summary(item, @techniques)}
          </span>
        </div>
        <div :if={item.state == "queued"} class="join shrink-0">
          <button
            :if={@can_move? and item.id != @first}
            type="button"
            id={item_id(@id, item) <> "-up"}
            title="Move up"
            class="btn btn-xs btn-ghost btn-square join-item"
            phx-click="up"
            phx-value-id={item.id}
            phx-target={@myself}
            disabled={@moving?}
          >
            ↑
          </button>
          <button
            :if={@can_move? and item.id != @last}
            type="button"
            id={item_id(@id, item) <> "-down"}
            title="Move down"
            class="btn btn-xs btn-ghost btn-square join-item"
            phx-click="down"
            phx-value-id={item.id}
            phx-target={@myself}
            disabled={@moving?}
          >
            ↓
          </button>
          <button
            :if={@can_remove?}
            type="button"
            id={item_id(@id, item) <> "-remove"}
            title="Remove from the queue"
            class="btn btn-xs btn-ghost btn-square join-item text-error"
            phx-click="remove"
            phx-value-id={item.id}
            phx-target={@myself}
            disabled={@removing?}
          >
            ✕
          </button>
        </div>
      </li>
    </ol>
    """
  end

  defp queue_list(%{queue: {:raw, text}} = assigns) do
    assigns = assign(assigns, :text, text)

    ~H"""
    <pre id={@id <> "-items"} class="font-mono text-xs whitespace-pre-wrap">{@text}</pre>
    """
  end

  defp queue_list(%{queue: :unknown} = assigns) do
    ~H"""
    <p id={@id <> "-items"} class="text-sm opacity-70">—</p>
    """
  end

  # the item that runs (or is held) carries the colour of a busy status
  defp row_style(%{state: "queued"}, true), do: "cursor: grab;"
  defp row_style(%{state: "queued"}, false), do: nil
  defp row_style(_running, _can_move?), do: "border-left: 3px solid var(--color-st-busy);"

  attr :id, :string, required: true
  attr :field, :map, required: true
  attr :entries, :map, required: true
  attr :errors, :map, required: true
  attr :enabled, :boolean, default: true, doc: "false: its switch is off"

  # A parameter of a technique: what it is on the left, its control with
  # the unit on the right. One whose switch is off is greyed and locked.
  # An object of one or two values has their controls side by side, a
  # larger one a line per value under its name.
  defp parameter(%{field: %{kind: :object, members: members}} = assigns)
       when length(members) > 2 do
    ~H"""
    <div id={@id} class={["flex flex-col gap-1 text-sm", not @enabled && "opacity-50"]}>
      <div title={@field.name}>
        <span>{@field.title}</span>
        <p :if={@field.description} class="text-xs opacity-60">{@field.description}</p>
      </div>
      <div class="flex flex-col gap-2 border-l border-line pl-3">
        <.parameter
          :for={member <- @field.members}
          id={field_id(@id, member)}
          field={member}
          entries={@entries}
          errors={@errors}
          enabled={@enabled}
        />
      </div>
    </div>
    """
  end

  defp parameter(assigns) do
    assigns =
      assign(assigns,
        controls: controls(assigns.field, assigns.id),
        wrong:
          for(
            {input, _id} <- controls(assigns.field, assigns.id),
            message = assigns.errors[input.name],
            do: if(input.member, do: "#{input.title}: #{message}", else: message)
          )
      )

    ~H"""
    <div
      class={["flex items-center justify-between gap-3 text-sm", not @enabled && "opacity-50"]}
      title={
        if(@enabled, do: @field.name, else: "#{@field.name}: switched on by #{@field.enabled_by}")
      }
    >
      <div class="min-w-0 flex-1">
        <label for={@controls |> hd() |> elem(1)}>{@field.title}</label>
        <p :if={@field.description} class="text-xs opacity-60">{@field.description}</p>
        <p :if={@wrong != []} id={@id <> "-error"} class="text-xs text-error">
          {Enum.join(@wrong, "; ")}
        </p>
      </div>
      <div
        :if={@field.kind == :object}
        class="flex items-center gap-1 shrink-0"
        style="width: 17rem;"
      >
        <.control
          :for={{input, id} <- @controls}
          id={id}
          field={input}
          value={Map.get(@entries, input.name, "")}
          error={@errors[input.name]}
          enabled={@enabled}
          label={hint(@field, input)}
          width="auto"
        />
      </div>
      <.control
        :for={{input, id} <- @controls}
        :if={@field.kind != :object}
        id={id}
        field={input}
        value={Map.get(@entries, input.name, "")}
        error={@errors[input.name]}
        enabled={@enabled}
      />
    </div>
    """
  end

  # What a control beside others is, for its tooltip and for a screen
  # reader: "Initial E: Value. Potential [V]". A unit that depends on
  # another value ("A | Ω | W") is too long to stand after the field, and
  # is read here.
  defp hint(field, input) do
    about =
      case {input.description, input.unit} do
        {nil, nil} -> ""
        {nil, unit} -> ". [#{unit}]"
        {description, nil} -> ". " <> description
        {description, unit} -> ". #{description} [#{unit}]"
      end

    "#{field.title}: #{input.title}" <> about
  end

  # the inputs of a parameter with the ids of their controls: its own, or
  # of an object those of its members
  defp controls(%{kind: :object, members: members}, id),
    do: for(member <- members, do: {member, field_id(id, member)})

  defp controls(field, id), do: [{field, id}]

  attr :id, :string, required: true
  attr :field, :map, required: true
  attr :value, :string, required: true
  attr :error, :string, default: nil
  attr :enabled, :boolean, default: true
  attr :label, :string, default: nil, doc: "for a control without a label of its own"
  attr :width, :string, default: "12rem", doc: "auto: it shares the width with others"

  # The control of an input: a checkbox, a select, or a text field with the
  # unit after it. A select of an input without a default starts at "the
  # node's default", an empty choice that sends nothing.
  defp control(assigns) do
    ~H"""
    <%= case @field.kind do %>
      <% :boolean -> %>
        <span class="shrink-0">
          <input type="hidden" name={"p[#{@field.name}]"} value="false" />
          <input
            type="checkbox"
            id={@id}
            name={"p[#{@field.name}]"}
            value="true"
            checked={@value == "true"}
            aria-label={@label}
            title={@label}
            class="checkbox checkbox-sm"
          />
        </span>
      <% :enum -> %>
        <select
          id={@id}
          name={"p[#{@field.name}]"}
          class="select select-sm shrink-0"
          style={"width: #{if(@width == "auto", do: "7.5rem", else: @width)};"}
          disabled={not @enabled}
          aria-label={@label}
          title={@label}
        >
          <option :if={not @field.has_default} value="" selected={@value == ""}>default</option>
          <option :for={option <- @field.options} value={option} selected={option == @value}>
            {option_label(option)}
          </option>
        </select>
      <% kind -> %>
        <div
          class={[
            "flex items-center gap-1",
            if(@width == "auto", do: "min-w-0 flex-1", else: "shrink-0")
          ]}
          style={@width != "auto" && "width: #{@width};"}
        >
          <input
            type="text"
            inputmode={if(kind in [:number, :integer], do: "decimal")}
            id={@id}
            name={"p[#{@field.name}]"}
            value={@value}
            autocomplete="off"
            phx-debounce="300"
            disabled={not @enabled}
            aria-label={@label}
            title={@label}
            placeholder={if(@field.member && not @field.has_default, do: "default")}
            class={[
              "input input-sm font-mono text-right min-w-0 flex-1",
              @error && "input-error"
            ]}
          />
          <span
            :if={@field.unit && (@width != "auto" or String.length(@field.unit) <= 4)}
            class="font-mono text-xs opacity-70 shrink-0"
            style={@width != "auto" && "min-width: 3ch;"}
          >
            {@field.unit}
          </span>
        </div>
    <% end %>
    """
  end

  # an option as the node spells it ("reference_electrode"), in words
  defp option_label(option),
    do: option |> String.replace("_", " ") |> String.capitalize()

  defp item_id(id, item), do: id <> "-item-" <> Base.encode16(item.id, case: :lower)
  defp field_id(prefix, field), do: prefix <> "-" <> Base.encode16(field.name, case: :lower)

  # The settings of an item in words ("Cycles 5, Step1 Potential 1.0 V"):
  # those that differ from the technique's defaults when the schema has the
  # technique (an item at its defaults says so), else all of them as the
  # node names them; at most `@summary_length`.
  defp short_summary(item, techniques) do
    technique = Enum.find(techniques || [], &(&1.name == item.technique))

    shown =
      case technique do
        nil -> item.parameters
        technique -> Enum.reject(item.parameters, &default?(technique, &1))
      end

    case {shown, technique} do
      {[], nil} ->
        ""

      {[], _technique} ->
        "default settings"

      {shown, technique} ->
        shown
        |> Enum.take(@summary_length)
        |> Enum.map_join(", ", &setting(technique, &1))
        |> more(shown, @summary_length)
    end
  end

  # every parameter the item lists, as the node names it
  defp raw_summary(%{parameters: []}), do: "no parameters set: the technique's defaults"
  defp raw_summary(%{parameters: parameters}), do: Enum.map_join(parameters, ", ", &pair/1)

  defp default?(technique, {name, value}) do
    case Enum.find(technique.fields, &(&1.name == name)) do
      %{has_default: true, default: default} -> default == value or same_object?(default, value)
      _ -> false
    end
  end

  defp same_object?(%Jason.OrderedObject{values: values}, value), do: Map.new(values) == value
  defp same_object?(_default, _value), do: false

  defp pair({name, value}), do: name <> "=" <> ItemSchema.show(value)

  defp setting(nil, parameter), do: pair(parameter)

  defp setting(technique, {name, value} = parameter) do
    case Enum.find(technique.fields, &(&1.name == name)) do
      nil -> pair(parameter)
      %{unit: nil} = field -> field.title <> " " <> shown_value(field, value)
      field -> field.title <> " " <> shown_value(field, value) <> " " <> field.unit
    end
  end

  defp shown_value(%{kind: :enum}, value) when is_binary(value), do: option_label(value)

  # an object in words, member by member: "0.5 V Eoc"
  defp shown_value(%{kind: :object, members: members}, %{} = value) do
    members
    |> Enum.filter(&is_map_key(value, &1.member))
    |> Enum.map_join(" ", fn member ->
      shown = shown_value(member, value[member.member])
      if member.unit, do: shown <> " " <> member.unit, else: shown
    end)
  end

  defp shown_value(_field, value), do: ItemSchema.show(value)

  defp more(text, shown, limit) when length(shown) > limit,
    do: text <> ", +#{length(shown) - limit} more"

  defp more(text, _shown, _limit), do: text

  # what a technique is, for a tooltip: the first line of its description
  defp about(%{description: description}) when is_binary(description),
    do: description |> String.split("\n", parts: 2) |> hd() |> String.trim()

  defp about(_technique), do: nil

  defp about(name, techniques),
    do: about(Enum.find(techniques || [], &(&1.name == name)))

  ## Finished runs

  defp run_tone(state) when state in ~w(failed interrupted), do: "badge-error"
  defp run_tone("stopped"), do: "badge-warning"
  defp run_tone(_state), do: nil

  defp run_state("stopped"), do: "Stopped before it finished; its data is kept"
  defp run_state("failed"), do: "Ended with an error of the instrument"
  defp run_state("interrupted"), do: "The node restarted while it ran"

  defp run_state("edited"),
    do: "Its parameters were changed while it ran; it continued as a new run"

  defp run_state(state), do: state

  # A time of the node as text: UTC here, which the browser rewrites to
  # its own time zone (`data-local-time`, the `.Queue` hook).
  defp clock(nil), do: "unknown"

  defp clock(seconds) do
    seconds |> trunc() |> DateTime.from_unix!() |> Calendar.strftime("%b %-d, %H:%M UTC")
  end

  defp iso(seconds), do: seconds |> trunc() |> DateTime.from_unix!() |> DateTime.to_iso8601()

  defp duration(seconds) when seconds < 60, do: "#{max(round(seconds), 0)} s"
  defp duration(seconds) when seconds < 3600, do: "#{round(seconds / 60)} min"

  defp duration(seconds) do
    minutes = round(seconds / 60)

    "#{div(minutes, 60)} h #{minutes |> rem(60) |> Integer.to_string() |> String.pad_leading(2, "0")} min"
  end
end
