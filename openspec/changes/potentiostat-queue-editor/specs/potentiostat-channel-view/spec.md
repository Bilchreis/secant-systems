# Spec Delta

## Purpose

The view of a `PotentiostatChannel` system: it shows the channel's technique queue and cell readings and lets the user fill, order and change the queue, on live nodes and in recorded sessions.

## ADDED Requirements

### Requirement: Roles the view needs
The view SHALL match a system whose `queue` role has `status` and whose `potential_monitor` and `current_monitor` roles have `value`. Every other parameter, command and role it uses SHALL be optional, and a part whose parameter, command or role is absent SHALL be left out without showing anything as missing.

#### Scenario: A node with only the required roles
- **WHEN** the system has `queue` with `status` and both monitors, and nothing else
- **THEN** the view renders the queue status and both readings, with no queue list, no technique form and no element marked missing

#### Scenario: A monitor is absent
- **WHEN** the system has no `current_monitor`
- **THEN** the view does not match the system

### Requirement: Queue list
When `queue` has `_queue` and its value is a JSON list of items, the view SHALL show one row per item in the node's order, each with its technique and a short summary of its parameters. An item whose state is `running` or `held` SHALL be marked with that state. An empty list SHALL be shown as an empty queue.

#### Scenario: A running item and two queued ones
- **WHEN** `_queue` holds a running `CV` item followed by queued `CA` and `OCV` items
- **THEN** the list shows three rows in that order, and the first is marked running

#### Scenario: Empty queue
- **WHEN** `_queue` is `[]`
- **THEN** the view says the queue is empty

#### Scenario: A value that is not a list of items
- **WHEN** `_queue` is not valid JSON, or not a list of objects
- **THEN** the view shows the value as text and offers no reordering, editing or removing

### Requirement: Techniques come from the item schema
When `queue` has `_item_schema`, the view SHALL offer a select of the techniques that schema lists, in the schema's order, whether the schema describes several techniques or one. It SHALL NOT use the `_get_schema` command.

#### Scenario: Several techniques
- **WHEN** the schema has variants for `OCV`, `CV`, `CA`, `CP` and `EIS`
- **THEN** the select offers these five

#### Scenario: One technique
- **WHEN** the schema describes a single item type with technique `CV`
- **THEN** the select offers `CV` only

#### Scenario: A schema that cannot be read
- **WHEN** `_item_schema` is not valid JSON or lists no technique
- **THEN** the view behaves as if the node had no `_item_schema`

### Requirement: Technique form
For the chosen technique the view SHALL show one field per parameter of the schema, labelled with the parameter's title and showing its description: a number field for a number or integer, an on/off control for a boolean, a select for an enumeration, a text field for a string, and a JSON text field for any other kind. Each field SHALL start at the schema's default.

#### Scenario: Fields of a technique
- **WHEN** the user chooses `CA`
- **THEN** the form shows a field for each `CA` parameter, with `cycles` at 1 and `potential_reference` as a select of its two values

#### Scenario: Changing the technique
- **WHEN** the user chooses another technique
- **THEN** the form shows that technique's parameters at their defaults

### Requirement: Entries are checked before sending
The view SHALL check each entry against its parameter's type, minimum and maximum while the user types and show what is wrong at the field. It SHALL NOT send a form with an invalid entry. The node's own validation remains the authority: an item the node refuses is reported as the node reports it.

#### Scenario: A number out of range
- **WHEN** the user enters 0 for `cycles`, whose minimum is 1
- **THEN** the field shows the allowed range and Submit sends nothing

#### Scenario: Text in a number field
- **WHEN** the user enters `abc` for a number
- **THEN** the field shows that a number is expected and Submit sends nothing

### Requirement: Submitting an item
When `queue` has the `_submit` command and a readable `_item_schema`, submitting the form SHALL run `_submit` with one item of the chosen technique and the form's parameters, appended to the queue. The form SHALL keep its entries afterwards, so a similar item can be submitted again.

#### Scenario: Submit
- **WHEN** the user chooses `OCV`, sets `duration` to 120 and submits
- **THEN** the node receives `_submit` with an item of technique `OCV` whose `duration` is 120, at the end of the queue

#### Scenario: No schema
- **WHEN** `queue` has `_submit` but no readable `_item_schema`
- **THEN** the view shows a field for the item as JSON and a Submit button, as it did before

### Requirement: Reordering queued items
When `queue` has the `_move` command, the user SHALL be able to move a queued item to another place among the queued items, by dragging it there or by moving it one place up or down with buttons. The view SHALL run `_move` for that item with the place it was dropped at. The running or held item SHALL NOT be movable, and no item SHALL be placed before it.

#### Scenario: Dragging the last item to the front
- **WHEN** the queue is running `A`, queued `B`, `C`, `D`, and the user drags `D` above `B`
- **THEN** the node receives `_move` for `D` to the first queued place, and the list shows the order the node then reports

#### Scenario: Moving up with the button
- **WHEN** the user presses "up" on `C` in queued `B`, `C`, `D`
- **THEN** the node receives `_move` for `C` to the place before `B`

#### Scenario: The running item
- **WHEN** an item is running or held
- **THEN** it has no drag handle and no move buttons, and the first queued item has no "up" button

#### Scenario: A node without `_move`
- **WHEN** `queue` has no `_move` command
- **THEN** the list shows no drag handles and no move buttons

### Requirement: Editing an item
When `queue` has the `_edit` command and a readable `_item_schema`, clicking an item SHALL open the form of its technique filled with its parameters, with the technique fixed. Saving SHALL run `_edit` for that item with only the parameters the user changed, and close the form once the node accepts. Cancelling SHALL change nothing. The running or held item SHALL be editable in the same way; the node decides whether the change is possible.

#### Scenario: Changing one parameter
- **WHEN** the user opens a queued `CA` item, changes `cycles` from 1 to 3 and saves
- **THEN** the node receives `_edit` for that item with `cycles` 3 and no other parameter

#### Scenario: Nothing changed
- **WHEN** the user opens an item and saves without changing a field
- **THEN** nothing is sent and the form closes

#### Scenario: The node refuses
- **WHEN** the node answers `_edit` of the running item with an error
- **THEN** the form stays open with the user's entries and shows the node's message

#### Scenario: The item is gone
- **WHEN** an item open for editing is no longer in `_queue`
- **THEN** the form closes and the view says the item is no longer in the queue

#### Scenario: A node without `_edit`
- **WHEN** `queue` has no `_edit` command
- **THEN** clicking an item shows its parameters without a way to save them

### Requirement: Removing items
When `queue` has the `_remove` command, each queued item SHALL have a remove control that runs `_remove` for that item. The running or held item SHALL have none. When `queue` has `_clear`, the view SHALL offer it as before.

#### Scenario: Remove
- **WHEN** the user presses remove on queued item `C`
- **THEN** the node receives `_remove` for `C` alone

### Requirement: Finished runs
When `queue` has `_history`, the view SHALL list its finished runs below the queue, newest first, each with its run number, technique, end state (unless it is `done`) and parameters.

#### Scenario: No history
- **WHEN** `queue` has no `_history`, or its value is an empty list or not a list
- **THEN** no list of finished runs is shown

### Requirement: Queuing a finished run again
When `queue` has `_submit` and `_queue` and acting is possible, the user SHALL be able to drag a finished run into the queue. The view SHALL then run `_submit` with the run's technique and parameters, without its id, at the place it was dropped among the queued items. Each run SHALL also have a button that appends it. A drop outside the queue SHALL send nothing.

#### Scenario: Dragging a run between two queued items
- **WHEN** the queue is running `A`, queued `B`, `C`, and the user drags finished run 1 between `B` and `C`
- **THEN** the node receives `_submit` with run 1's technique and parameters at position 1, and the list shows the new item once the node reports it

#### Scenario: The button
- **WHEN** the user presses the "queue again" button of a finished run
- **THEN** the node receives `_submit` with the run's technique and parameters at position -1

#### Scenario: A recorded session
- **WHEN** the view shows a recorded session, the node is disconnected, or `queue` has no `_submit`
- **THEN** the finished runs are listed without buttons and cannot be dragged

### Requirement: Feedback on queue actions
For submit, move, edit and remove the view SHALL show that the command is being sent, and when the node refuses it SHALL show the node's message as text. While a command of one kind is being sent, the control that sends it SHALL be disabled.

#### Scenario: The queue is being loaded
- **WHEN** the user moves an item while the node prepares the queue and the node answers that it is busy
- **THEN** the list keeps the node's order and shows the node's message

### Requirement: When acting is not possible
In a historical view and while the node is disconnected, the view SHALL show the queue list and let the user open an item to read its parameters, and SHALL NOT offer submitting, moving, saving or removing.

#### Scenario: A recorded session
- **WHEN** a recorded session is shown at a time when the queue held two items
- **THEN** the list shows those two items, an item opens read-only, and there is no technique form, drag handle, move button or remove control

### Requirement: Queue state and controls
The view SHALL show the queue's status, and the commands `go`, `hold` and `stop` where the node has them. It SHALL show the number of pending items, the running item's id, its technique and its run number where the node has these parameters.

#### Scenario: A node without `hold`
- **WHEN** `queue` has `go` and `stop` but not `hold`
- **THEN** the view shows buttons for `go` and `stop` only

### Requirement: Cell readings
The view SHALL show the present potential and current from the two monitors with their plots, and the last sample of each recorded channel role (`t`, `potential`, `current`, `cycle`, `sequence`, `frequency`) the system has.

#### Scenario: No frequency channel
- **WHEN** the system has no `frequency` role
- **THEN** the last sample lists the other channels and no frequency row

### Requirement: Cycle of the running item
The running (or held) item of a technique with cycles SHALL show which cycle runs as "cycle x / n", on its row and in the voltammogram's heading: x from the `cycle` channel (0-based, shown from 1, at most n), n from the item's `cycles` parameter or, when the item leaves it out, its technique's default in the schema. Without the `cycle` role, and for a technique without cycles, there SHALL be no indicator.

#### Scenario: Second of five cycles
- **WHEN** the running item is a CV with `cycles` 5 and the `cycle` channel reads 1 for the running run
- **THEN** its row and the voltammogram's heading show "cycle 2 / 5"

#### Scenario: A sample of the run before
- **WHEN** the `cycle` channel's latest sample belongs to an earlier run (`sequence` differing from the queue's `_current_sequence`)
- **THEN** the running item shows its first cycle

#### Scenario: A technique without cycles
- **WHEN** the running item is an OCV
- **THEN** its row shows no cycle

### Requirement: Voltammogram
The view SHALL plot the recorded current against the recorded potential (secant-service's `sv_xy_plot`), a line per cycle, for the queue's running item: the plot SHALL start afresh when `_current_item` changes and keep the last run while the queue is idle. It SHALL come before the cell readings, and SHALL be left out when the system has no `potential` or no `current` role.

#### Scenario: A live and a recorded session
- **WHEN** the system has the `potential` and `current` roles, live or recorded
- **THEN** the view shows the voltammogram with potential in V on the x axis and current in A on the y axis

#### Scenario: No recorded current
- **WHEN** the system has no `current` role
- **THEN** the view shows no voltammogram

### Requirement: Text from the node
Everything the view takes from the node (technique names, parameter names, titles, descriptions, values, item ids, error messages) SHALL be shown as text and never interpreted as markup or script.

#### Scenario: Markup in a description
- **WHEN** a parameter's description in the schema contains `<script>`
- **THEN** the page shows those characters and runs nothing
