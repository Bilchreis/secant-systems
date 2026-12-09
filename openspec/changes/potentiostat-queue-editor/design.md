# Design

## Context

See proposal.md for the motivation. What shapes the approach:

- **The node** (nodebook, branch `potentiostat-item-schema`, `modules/potentiostat/base/queue.py`). On the wire the custom names carry an underscore.
  - `_queue`: JSON list of `{id, technique, parameters, state}`; the running or held item first (`state` `running`/`held`), then the queued ones.
  - `_item_schema`: a constant string parameter, about 13 kB for the five BioLogic techniques. Pydantic's schema: with several techniques `oneOf` of `$ref`s plus a `discriminator`, each `<T>Item` having `technique: {const}` and `parameters: {$ref}`; with one technique the item object itself. All 55 parameters of the BioLogic techniques are `number`, `integer`, `boolean` or a string `enum`, each with `title`, `description` and `default`, some with `minimum`/`maximum`. Nothing is `required`.
  - `_submit {items: <JSON string>, position?: int}` (`-1` or absent appends), `_move {ids: [id], position: int}`, `_edit {id, parameters: <JSON string>}` (merged into the item), `_remove [id]`, `_clear`.
  - `_move`'s `position` is an index among the **queued** items after the moved ones are taken out; the running item is not counted, although `_queue` lists it first.
  - Every queue command is refused with an error while the queue is being loaded (status PREPARING).
- **The service.** A view body is a function component whose only assign is `sys`, called inside the page's LiveView (`SystemsLive.Show`, and `NodeBrowserLive.System` for recorded sessions). It has no state. The writing widgets are plain forms that send `sv_write`/`sv_command` to the page; the page checks the command against the view's declarations, validates the argument (JSON text) against the command's datainfo, runs it and reports through `sys.writes[{:cmd, role, command}]` (`{:pending, ref}`, `{:ok, summary}`, `{:error, message}`) and `sys.drafts`.
- **What a view can bring along** (checked in the locked service commit and LiveView 1.2.15):
  - The service compiles every `.ex` below `lib/` into its VM, so a `Phoenix.LiveComponent` defined here can be rendered from a body with `<.live_component>`; it then lives in the page's process and keeps state between renders.
  - LiveView's *runtime* colocated hooks (`<script :type={Phoenix.LiveView.ColocatedHook} name=".X" runtime>`) are sent as part of the page and registered by the browser, with no bundler. The service's pages set no `script-src` policy, so the inline script runs.
  - A component has no way to hand a command to the page today: the page runs commands only on the `sv_command` event from the browser and ignores messages it does not know. This is what the secant-service change `run-commands-from-view-components` adds (see proposal.md).
- `SecantSystems.ViewCase.render_view/4` renders with `Phoenix.LiveViewTest.render_component/2`, which renders nested LiveView components (first render only; it cannot send events).

## Goals / Non-Goals

**Goals:**

- Apart from the lock bump, the whole change lives in `lib/` of this repository.
- The editor works without its script, dragging aside: sending a command never depends on JavaScript.
- Every command still passes the page's checks (declared, node connected, argument valid against the datainfo); the component does not talk to the node itself.
- The logic (schema to fields, entries to an item, a drop to a `_move` argument) is plain functions with unit tests; the JavaScript only does what cannot be done on the server.

**Non-Goals:**

- A JSON Schema implementation. Only the shapes Pydantic emits for these models are read.
- Showing a queue order the node has not confirmed (no optimistic reordering).

## Decisions

### 1. A LiveView component holds the editor's state

`HZB.Systems.PotentiostatChannel.QueueEditor` (`lib/nodebook/potentiostat_channel/queue_editor.ex`), rendered by `panel/1` with an id from `Widgets.dom_id/3` and the assigns `sys` and `role` (the queue's role path). Its state: the chosen technique, the entries of the form, and the id of the item open for editing.

`update/2` takes from `sys` only what the editor shows and assigns each piece separately: the parsed queue, the parsed schema (parsed again only when the string changed), whether acting is possible (`sys.mode == :live and sys.writable?`), which commands the node has (`Widgets.command/3`), and the `sys.writes`/`sys.drafts` entries of its four commands. `assign/3` leaves an equal value unmarked, so a monitor reading that changes `sys` several times a second sends nothing for the editor. `sys` itself is kept as well, for `run_command/4`, but the template reads it only in the JSON `_submit` fallback.

*Alternatives.* (a) New widgets in secant-service (a schema form, a sortable list): the durable home if a second view needs them, but two repositories, a release and a lock bump for one view; nothing here prevents moving the parts later. (b) Everything in JavaScript from `data-` attributes, with `phx-update="ignore"`: a small client application inside an Elixir string, untestable here. (c) No state at all, one `<details>` per technique: 55 fields in the page, and editing an item still needs to know which one is open.

The usage rules say to avoid LiveView components without a strong need; the need here is state that the body cannot hold.

### 2. The component runs commands through the page, on the server

The component builds each command's argument as JSON text and passes it to the page with the function the service change provides. Its shape is the service's to decide; what this view needs is:

- called from the component's `handle_event/3` with `sys`, the role path, the command name and the argument as JSON text, it has the page run the command exactly as for a press on an `sv_command` button: refused unless the view declares the command and the node is connected, the argument validated against the command's datainfo, the same timeout;
- the outcome appears in `sys.writes[{:cmd, role, command}]` and an invalid argument in `sys.drafts`, as for the widget, so the component reads feedback where it already does;
- in a historical view it does nothing.

The arguments:

| Action | Command | Argument |
| --- | --- | --- |
| Submit | `_submit` | `{"items": "<item as JSON text>", "position": -1}`, the item `{"technique": T, "parameters": {…}}` with every field of the form |
| Move | `_move` | `{"ids": [id], "position": p}` |
| Save | `_edit` | `{"id": id, "parameters": "<changed parameters as JSON text>"}` |
| Remove | `_remove` | `[id]` |

*Alternatives.* (a) No service change: the component pushes the argument to a hook, which pushes it back to the page as `sv_command`. It works on the commit locked now, but every command then depends on the script and on an event the guide does not promise. (b) A form whose `phx-change` goes to the component and whose `phx-submit` goes to the page with a hidden `arg`: the hidden field is filled by the reply to the last change, so a fast Enter sends the previous entry. (c) Calling `NodeControl` from the component: skips the page's checks and its feedback.

### 3. One runtime hook, for dragging only

A hook `.Queue` on the list, in the component's template, written in plain browser JavaScript (no bundler sees it), about 90 lines. It uses HTML5 drag and drop by event delegation from the list element, so the server may re-render the rows freely. A queued row is `draggable`. The place a drop goes to comes from the pointer's height over the whole list, not from the row under the pointer: before the first queued row whose middle is below the pointer, or the end. So a drop in the gap between rows, or over the running row, still lands (the running row counts as above the first queued place). While dragging, a line in the gap marks that place; it is an element of its own in `document.body`, outside the DOM LiveView patches, because the node updates the page several times a second and a patch would wipe a style or attribute set on a row (first manual test: drops missed unless placed exactly). On drop the hook pushes `drop` with `{id, before}` to the component (`pushEventTo`), `before` being the id of the queued row the item goes above, or nil for the end; a place that leaves the order as it is shows no line and sends nothing.

The component turns a drop into `position`: the index of `before` among the queued items with the dragged one taken out, or their count for the end; a drop that changes nothing sends nothing. The up and down buttons are plain `phx-click`s on the component that end in the same code, so reordering works when the script does not (a touch screen, a script policy).

*Alternatives.* A drag library (SortableJS): cannot be loaded, the service bundles its own assets. No script at all: up and down buttons only, which is slow for a long queue.

A finished run is queued again with `_submit`, `position` being the index among the queued items of the item it was dropped above (nodebook's `submit` counts only pending items, as `move` does), or -1 for the end and for its button. The item is the run's technique and parameters in the node's order, without its id (the node gives it a new one; the old id may still be the running item's). The hook's drop target is the queue alone (`[data-queue]`, also on the "empty" line), and the hook sits on an element around both lists so that a drag can start in the history and end in the queue. A `_submit` started from the history shows its feedback below the lists, one from the form beside Submit (`submit_from`).

### 4. Reading the schema

`HZB.Systems.PotentiostatChannel.ItemSchema` (`lib/nodebook/potentiostat_channel/item_schema.ex`), pure:

- `parse(json)` → `{:ok, [%{name, description, fields: [field]}]}` or `:error`. It follows `oneOf` (or `anyOf`) of `$ref`s into `$defs`, or takes the root as the one item; the technique's name is `properties.technique.const`, its fields are the properties of what `properties.parameters` refers to, in the schema's order.
  The order matters and JSON objects decode into maps: decode with `Jason.decode(json, objects: :ordered_objects)` so the fields appear as the node wrote them.
- A field: `%{name, title, description, kind, default, minimum, maximum, options}` with `kind` one of `:number`, `:integer`, `:boolean`, `:enum`, `:string`, `:json` (anything else, including `anyOf` and nested objects).
- `cast(field, text)` → `{:ok, value} | {:error, message}`: type, `minimum`, `maximum`; `:json` must parse.
- `item(technique, entries)` and `changes(fields, entries, parameters)` (the entries that differ from the item's present parameters, for `_edit`).

A variant that does not have this shape is skipped; a schema with no usable variant is `:error`, and the view then behaves as without `_item_schema`.

### 5. The form

One `<form phx-change="change" phx-submit="submit" phx-target={@myself}>` with the technique select and the fields. Entries are kept as text per field name, starting at the defaults (for an edit, at the item's parameters; a parameter the item lacks starts at the default and is not sent unless changed). Each `change` casts the entries and shows errors at the fields; `submit` sends only when all cast.

Number fields are `type="text" inputmode="decimal"`, not `type="number"`: a browser's number field hides what it cannot parse and steps badly for values like `1e-6`. Booleans are a checkbox with the classes of `sv_toggle`; descriptions go under the field in small text, as they carry the unit (`[V]`).

Editing replaces the technique form with the same form for the item (technique fixed, buttons Save and Cancel) rather than adding a second one: one form on the page at a time, and it sits in the same place. While an item is open its row is highlighted. The form closes when `sys.writes` for `_edit` goes from pending to ok, and stays on error. Since a reading can arrive between the save and the page taking the run up, the component remembers the run state at the save and waits for a pending run before it reads ok as success; an argument the page refuses (its draft for `_edit` with the save's argument and an error) counts as an error too. A parameter the item does not list counts as being at its default, so saving without a change sends nothing.

With `_edit` absent, or when acting is not possible, opening an item shows its parameters as a read-only list (name and value, no fields).

### 6. Roles and what is absent

Declarations (`declarations/1`): required unchanged (`queue` `status`; both monitors `value`). Optional on `queue` gains `_item_schema` and `_history`. Commands on `queue` gain `_move` and `_edit`.

| Present | Shown |
| --- | --- |
| `_queue` (valid) | the list; otherwise the raw value as text, or nothing if the parameter is absent |
| `_item_schema` (valid) + `_submit` | technique form |
| `_submit` without schema | the `sv_command` JSON field, as today |
| `_move` | drag handles, up/down |
| `_edit` + schema | Save in an opened item; otherwise read-only |
| `_history` (a JSON list of runs) | the finished runs, newest first; with `_submit` (and `_queue`, the drop target) draggable into the queue and a button to queue one again. A run is `{sequence, technique, parameters, state}`; entries without these are left out, a value that is not a list shows no list |
| `_remove` | remove control per queued item (the `_remove` id field of today goes; it stays only when `_queue` is absent) |
| `_clear`, `go`, `hold`, `stop`, the info parameters | as today |

In a historical view `_item_schema` is not needed (items open read-only from their own parameters), so a recorded session without it loses nothing.

### 7. Feedback

Below the list and below the form, one line each fed from `sys.writes` and `sys.drafts` of the commands concerned: a spinner while pending, the node's message on error (as text). The list never shows an order of its own: after a move it changes when `_queue` does. A drop while `_move` is pending is ignored.

### 8. Styling

Only daisyUI/Tailwind classes that secant-service's own templates already use (`btn btn-sm`, `input input-sm`, `select select-sm`, `badge`, `join`, `loading`, `text-sm`, `opacity-70`, …), checked by grepping the service; everything else (the drop marker, the grab cursor, the row highlight) is inline style with theme variables.

## Risks / Trade-offs

- [This change cannot be finished before the secant-service change is merged] → Groups 2, 3 and the rendering of the form need nothing from it and can be built first; the rest waits for the lock bump. If the service change ends with another shape than decision 2 assumes, only the one call in the component changes.
- [A later `script-src` policy in the service would stop the runtime hook] → Only dragging is lost; the buttons reorder, and every command is sent from the server.
- [The hook's JavaScript has no automated test here] → It only reports drops; what a drop does is tested Elixir. One manual check against a sim node is a task.
- [`_item_schema` (13 kB) is a declared parameter, so the historical view reads it at every chosen time] → A constant string, one row per session; the guide's warning is about long arrays that change. If scrubbing a potentiostat session turns out slow, drop it from the declarations in historical use by a service-side option; not now.
- [`sys` is passed to the component, whose `update/2` runs on every value update] → It only compares and assigns a handful of small values; the schema is re-parsed only when its string changes. `test/update_size_test.exs` gets a case for this view.
- [Two browsers on the same channel] → Each sees the node's queue; a move computed from a stale list addresses items by id and lands where the node puts it. An item opened for editing that disappears closes with a message.
- [`_edit` on the running item pauses and continues the run on the device] → The node's behaviour, unchanged; the form says "running" on the item so the user knows what they are editing.

## Open Questions

- Should a parameter's description be shown under each field or as a tooltip? Under the field is planned; 15 fields of `CP` make a long form. Decide when it is on screen.
