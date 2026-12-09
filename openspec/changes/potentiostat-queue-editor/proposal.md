# Proposal

## Why

The potentiostat channel view shows the queue as a block of JSON and takes new items as JSON typed into the `_submit` field, so queueing a technique means knowing its parameter names and writing them by hand. nodebook's queue now publishes the JSON Schema of an item in the constant parameter `_item_schema` (the `_get_schema` command is deprecated), and it has had `_move` and `_edit` for a while; the view can build the whole workflow from them.

## What Changes

- **Technique form.** A select offers the techniques the node's `_item_schema` lists. Choosing one shows a form generated from that technique's parameters (number, integer, on/off, choice, text), filled with the schema's defaults, with each parameter's description. Submit appends the item to the queue with `_submit`.
- **Queue list.** The pending items of `_queue` are shown as a list, the running or held item first and marked as such, each with its technique and a summary of its parameters, in place of the JSON block.
- **Reordering.** A queued item can be dragged to another place among the queued items, or moved one place up or down with buttons; the view sends `_move`. The running or held item stays where it is, and nothing can be put before it.
- **Editing.** Clicking an item opens the technique form filled with that item's parameters; saving sends only the changed parameters with `_edit`. The running or held item can be opened too; whether it can be changed is the node's decision, and its refusal is shown.
- **Removing.** Each queued item has a remove button (`_remove`); Clear stays.
- **Cycle of the running item.** A technique with cycles shows "cycle x / n" on the running item's row and in the voltammogram's heading, from the `cycle` channel and the item's `cycles`.
- **Voltammogram.** Current against potential, a line per cycle, for the running item (secant-service's `sv_xy_plot`, segment `_current_item`), above the cell readings; the potential and current plots stay.
- **Running a finished run again.** The finished runs of `_history` are listed below the queue, newest first, each with its run number, technique, end state and parameters. One dragged into the queue is submitted again (`_submit` with its technique and parameters, a new id) at the place it was dropped; its button appends it.
- **Feedback.** Every one of these actions shows that it is being sent, and the node's error when it refuses (an invalid parameter, a queue that is being loaded).
- **Older nodes and recorded sessions.** Without `_item_schema` the JSON `_submit` field stays; without `_move` or `_edit` the list has no reordering or is read-only; a `_queue` that is not the expected JSON is shown as text. In a historical view the list shows the queue as it was, items open read-only, and there is no form.
- The view gets its own LiveView component and a small script for the dragging, both in `lib/`. It is the first view here to carry state of its own. The script only reports drops; the commands are sent by the component on the server.
- The locked secant-service commit is bumped to one that lets a view's component run a declared command (see below).

Out of scope:

- The secant-service change itself. This change depends on one, here called `run-commands-from-view-components` (not proposed yet): a documented way for a LiveView component that a view body renders to run a command the view declares, through the page's usual checks and with the usual feedback in `sys.writes`, and the guide saying that a body may render such a component. Here it is only the bump of the locked commit and the use of it. No new widget is asked for.
- Any change to nodebook's queue, its commands or the schema it publishes.
- Inserting a new item at a chosen position (it is appended, then moved), moving or removing several items at once, and copying an item.
- `_device_synced` and the `prepare` command: the view shows and runs what it does today. The finished runs are listed only to be queued again: no opening, plotting or comparing of runs.
- Forms for parameters that are objects or lists: the BioLogic techniques have none; such a parameter gets a JSON text field.
- Dragging on touch screens (the up and down buttons work there).
- A general schema-form or sortable-list building block for other views. The parts are written so they could be moved to `lib/` later, but only the potentiostat channel uses them now.

## Capabilities

### New Capabilities

- `potentiostat-channel-view`: what the view of a `PotentiostatChannel` system shows and lets the user do: the technique queue (list, submit, reorder, edit, remove), the cell readings, and how it behaves for nodes without the optional parts and for recorded sessions.

### Modified Capabilities

None. This repository has no specs yet.

## Impact

- `lib/nodebook/potentiostat_channel.ex`: declares `_item_schema` (optional) and the commands `_move` and `_edit`; the queue section is rebuilt around the new component.
- New modules under `lib/nodebook/potentiostat_channel/`: the queue component and the reading of the item schema.
- `test/potentiostat_channel_test.exs` and new tests for the schema reading and the component.
- `test/fixtures/nodes/`: a description of nodebook's simulated potentiostat node, if that node can be started (none is saved yet).
- `AGENTS.md`: a note on views with a component and a script of their own, since this is the first.
- `mix.lock`: secant_service at the commit that has `run-commands-from-view-components`. Until that exists, only the parts that send nothing (schema reading, list, form rendering) can be built.
