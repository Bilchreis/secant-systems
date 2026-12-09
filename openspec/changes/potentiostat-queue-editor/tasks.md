# Tasks

## 1. The service contract and a proof

- [x] 1.1 Wait for the secant-service change `run-commands-from-view-components` to be merged, then bump secant_service in `mix.lock` to that commit; verify `mix deps.get && mix test` passes and that the guide in `deps/secant_service` documents running a command from a view's component. Groups 2, 3 and task 6.1 do not need this and may be done before it
- [x] 1.2 Add a minimal `HZB.Systems.PotentiostatChannel.QueueEditor` LiveView component (renders the queue's item count and a button that runs `_clear` through the service's function, with a runtime colocated hook `.Queue` on its root) and render it from `panel/1`; verify `mix test test/potentiostat_channel_test.exs` renders it in live and historical mode and `MIX_ENV=prod mix compile --warnings-as-errors` passes
- [x] 1.3 Load `lib/` with `check_systems` in the service image of the locked commit (README) and verify it reports no error for the component or the hook's script
- [x] 1.4 Open the view on a running service against nodebook's simulated potentiostat (branch `potentiostat-item-schema`) and verify in the browser that the button clears the queue, that a refusal by the node is shown, and that the hook mounts; if the hook does not mount, go on without dragging and note it in design.md

## 2. Reading the item schema

- [x] 2.1 Save the schema nodebook publishes (five BioLogic techniques) and a single-technique one as test fixtures under `test/fixtures/`; verify both are valid JSON and the first lists `OCV`, `CV`, `CA`, `CP`, `EIS`
- [x] 2.2 Implement `ItemSchema.parse/1` (design decision 4) and verify unit tests: techniques and fields in the schema's order for both fixtures, kinds for number, integer, boolean, enum, string and the JSON fallback, `:error` for invalid JSON and for a schema with no usable variant
- [x] 2.3 Implement `ItemSchema.cast/2`, `item/2` and `changes/3` and verify unit tests: type, minimum and maximum errors, the item built from entries, and only the changed parameters for an edit (none when nothing changed)

## 3. Queue list

- [x] 3.1 Parse `_queue` in the component's `update/2` and render the rows (technique, parameter summary, running/held mark, empty queue, raw text for a value that is not a list of items); verify view tests for each of these cases, live and historical
- [x] 3.2 Take from `sys` only the derived values (design decision 1) and add this view to `test/update_size_test.exs` with sample modules; verify that a changed monitor value re-sends nothing of the editor
- [x] 3.3 Add `_move` and `_edit` to the declared commands and `_item_schema` to the optional parameters; verify `match_view` still needs only the status and the two monitors, and that the view renders with none of the optional parts and nothing marked missing

## 4. Commands from the component

- [x] 4.1 Run commands from the component through the service's function (design decision 2); verify with a unit test of the component's event handlers that remove runs `_remove` with `["<id>"]` for the queue's role path, also under a subsystem path (`at`)
- [x] 4.2 Add the remove control per queued item (none on the running or held item, none without `_remove`, none when acting is not possible) and keep the `_remove` id field only when `_queue` is absent; verify view tests for these cases
- [x] 4.3 Show feedback from `sys.writes` and `sys.drafts` for the editor's commands (pending, node error as text) and disable a control while its command is pending; verify view tests with a pending and a failed `_remove`, and that markup in an error message is escaped

## 5. Reordering

- [x] 5.1 Implement the `drop` handler and the up/down buttons (design decision 3): position among the queued items with the moved one taken out, nothing sent for a drop that changes nothing or while `_move` is pending; verify unit tests for first, middle, last, with and without a running item
- [x] 5.2 Render drag handles and up/down buttons only for queued items, only with `_move` and only when acting is possible; verify view tests (no "up" on the first queued item, none on the running item, none in historical mode)
- [x] 5.3 Write the drag part of the hook (the whole of it: event delegation, drop marker by inline style, `drop` pushed to the component) and verify in the browser against the sim node that dragging the last item to the front reorders `_queue` and that the running item cannot be dragged or dropped before

## 6. Technique form

- [x] 6.1 Render the technique select and the generated fields from the parsed schema with defaults, titles and descriptions; verify view tests for the fields of `CA` and for the JSON `_submit` field when there is no readable schema
- [x] 6.2 Handle `change` (technique switch resets to that technique's defaults, entries cast with errors at the fields) and `submit` (`_submit` with the item and position -1, entries kept); verify unit tests of the handlers, including that an invalid entry sends nothing
- [x] 6.3 Verify in the browser against the sim node that an `OCV` with a changed duration appears at the end of `_queue`, and that an item the node refuses shows the node's message

## 7. Editing an item

- [x] 7.1 Open an item on click: its technique's form filled with its parameters, technique fixed, Save and Cancel, the row highlighted; read-only parameter list without `_edit`, without a schema, in historical mode and while disconnected; verify unit and view tests for each case
- [x] 7.2 Save sends `_edit` with only the changed parameters and nothing when unchanged; the form closes when `_edit` goes from pending to ok, stays with the entries on error, and closes with a message when the item leaves `_queue`; verify unit tests driving `update/2` with successive `sys` values
- [x] 7.3 Verify in the browser against the sim node: edit a queued item, and try the running one (the node's answer is shown either way)

## 9. Running a finished run again

- [x] 9.1 Parse `_history` in `update/2` (only when its text changed) and list the finished runs newest first below the queue, with a button per run that runs `_submit` (appended) and draggable rows, only with `_submit` and `_queue` and when acting is possible; verify view tests for live, recorded, disconnected, without `_submit`, without `_history` and for a value that is not a list
- [x] 9.2 Handle `again` (`run`, `before`): `_submit` with the run's technique and parameters, no id, at the index of `before` among the queued items or -1; nothing for an unknown run or a `before` that is not queued; feedback below the lists, not at the form; verify unit tests
- [x] 9.3 Move the hook to an element around both lists with the queue as the only drop target, a run dragged as a copy and pushed as `again`; verify in the browser against the sim node that a run dropped between two queued items and one dropped on the last item are submitted there, and remove them again

## 10. Voltammogram

- [x] 10.1 Bump the lock to a secant-service with `sv_xy_plot` (#238) and add a "Voltammogram" section before "Cell": `x` potential, `y` current, `series` cycle, `segment` `{queue, "_current_item"}`, left out without the `potential` or `current` role; verify view tests for live, recorded and each missing role, and `mix precommit`
- [x] 10.2 Show "cycle x / n" on the running item's row: x from the `cycle` channel (0-based, a sample of an earlier run by `sequence` counting as the first), n from the item's `cycles` or the schema's default; nothing without the `cycle` role or for a technique without cycles; verify view tests live and recorded, for the default, an earlier run's sample, a queued item and a missing role
- [x] 10.3 Show the same badge in the voltammogram's heading: a component (`Cycle`) that parses `_queue` and `_item_schema` only when their text changes, sharing the cycle and count logic with the editor's row; verify view tests live and recorded, and none for a technique without cycles

## 8. Fixture, documentation, checks

- [x] 8.1 Capture the description of nodebook's simulated potentiostat node into `test/fixtures/nodes/` as its README describes and add the commit to its table; verify `mix test test/nodes_test.exs` matches and renders its `PotentiostatChannel` without missing widgets. If the node has no sim configuration that declares the system, note that in the view test's moduledoc instead and keep the sample modules
- [x] 8.2 Update the moduledoc of `HZB.Systems.PotentiostatChannel` (it still says no node declares the system and that the queue is shown as text) and add to `AGENTS.md` how a view carries a component of its own, runs commands from it and adds a runtime hook; verify both read correctly against the finished code
- [x] 8.3 Check every class used by the editor against secant-service's templates (design decision 8); verify with a grep that each one occurs there
- [x] 8.4 Run `mix precommit` and fix what it reports; verify it passes

## Workflow follow-up

- Archive the change once the view has been used on the real BioLogic node.
