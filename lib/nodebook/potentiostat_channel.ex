defmodule HZB.Systems.PotentiostatChannel do
  @moduledoc """
  nodebook's `PotentiostatChannel:0`: one channel of a potentiostat. A
  queue of techniques (`queue`, an `AcquisitionController`) records the
  channels `t`, `potential`, `current`, `cycle`, `sequence` and optionally
  `frequency`; two monitors show the present potential and current.
  The cell's plots show the recorded potential and current while the queue
  runs and the monitors otherwise, or either as the user fixes it
  (`HZB.Systems.PotentiostatChannel.CellPlots`): on some potentiostats the
  monitors do not read all the time while a technique runs.

  The queue, the voltammogram and the cell are side by side where there is
  room. Under the queue's status come the buttons that start, pause and
  stop it (`HZB.Systems.PotentiostatChannel.Controls`), which work only
  where the queue's status lets them and say what the queue waits for. The
  queue's counters (`_queue_length` and the running item's id, technique and
  run number) are folded away at the bottom as "Node values": the list
  shows the same better.

  The queue's items (`_queue`) are shown as a list that can be reordered
  (dragged, or moved with buttons), edited (click an item) and pruned, and a
  new item is entered in a form generated from the queue's `_item_schema`.
  The finished runs (`_history`) are listed below with when they ended and
  how long they took, and one dragged into the queue runs again. All of it
  is in `HZB.Systems.PotentiostatChannel.QueueEditor`. A node without
  `_item_schema` takes the item as JSON in the `_submit` field.

  The voltammogram plots the recorded current against the recorded
  potential, a line per cycle, for the running item: it starts afresh when
  `_current_item` changes and keeps the last run while the queue is idle.
  The running item of a technique with cycles shows which cycle runs, on
  its row and in the voltammogram's heading
  (`HZB.Systems.PotentiostatChannel.Cycle`).
  nodebook's simulated potentiostat declares the system
  (`test/fixtures/nodes/nodebook_potentiostat.json`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  import SecantServiceWeb.SystemView.Widgets

  alias SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, grid: 1, readout: 1, reads?: 3, status: 1]

  alias HZB.Systems.PotentiostatChannel.CellPlots
  alias HZB.Systems.PotentiostatChannel.Controls
  alias HZB.Systems.PotentiostatChannel.Cycle
  alias HZB.Systems.PotentiostatChannel.QueueEditor
  alias HZB.Systems.View

  # the queue's own counters, folded away under the list, which shows the
  # same better: for who implements or tests the node
  @queue_info [
    {"_queue_length", "Waiting"},
    {"_current_sequence", "Run"},
    {"_current_technique", "Technique"},
    {"_current_item", "Item id"}
  ]

  @channels [
    {"t", "Time"},
    {"potential", "Potential"},
    {"current", "Current"},
    {"cycle", "Cycle"},
    {"sequence", "Run"},
    {"frequency", "Frequency"}
  ]

  def system, do: "PotentiostatChannel"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{
        "queue" => ~w(status),
        "potential_monitor" => ~w(value),
        "current_monitor" => ~w(value)
      },
      optional:
        Map.merge(
          %{
            "queue" => [
              "_queue",
              "_history",
              "_item_schema" | Enum.map(@queue_info, &elem(&1, 0))
            ]
          },
          Map.new(@channels, fn {role, _} -> {role, ~w(value)} end)
        ),
      commands: %{"queue" => ~w(go hold stop _clear _submit _remove _move _edit)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Potentiostat channel"

  @doc "The channel at `at`: queue, monitors and recorded channels."
  def panel(assigns) do
    ~H"""
    <.grid>
      <.queue sys={@sys} at={@at} title={@title} />
      <.voltammogram sys={@sys} at={@at} />
      <.cell sys={@sys} at={@at} />
    </.grid>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Potentiostat channel"

  @doc """
  The queue of the channel at `at`, one column of `panel/1`: its status and
  buttons, the items and the finished runs. A system of systems that puts
  something of its own in the other column takes this,
  `voltammogram/1` and `cell/1`.
  """
  def queue(assigns) do
    role = &View.role(assigns.at, &1)

    assigns =
      View.derive(assigns, fn a ->
        %{
          queue: role.("queue"),
          editor_id: Widgets.dom_id(a.sys, [:queue_editor, role.("queue")]),
          controls_id: Widgets.dom_id(a.sys, [:controls, role.("queue")]),
          cycle: role.("cycle"),
          sequence: role.("sequence"),
          queue_info: @queue_info
        }
      end)

    ~H"""
    <.section title={@title} subtitle="Measurement queue">
      <:actions>
        <.status sys={@sys} role={@queue} />
      </:actions>
      <.live_component module={Controls} id={@controls_id} sys={@sys} role={@queue} />
      <.live_component
        module={QueueEditor}
        id={@editor_id}
        sys={@sys}
        role={@queue}
        cycle={@cycle}
        sequence={@sequence}
      />
      <details
        :if={Enum.any?(@queue_info, fn {param, _} -> reads?(@sys, @queue, param) end)}
        phx-mounted={JS.ignore_attributes(["open"])}
        class="sc-dev-block space-y-1 rounded-field border border-line bg-base-200/50 px-2.5 py-1.5 text-xs"
      >
        <summary class="cursor-pointer font-medium text-muted">Node values</summary>
        <div
          :for={{param, label} <- @queue_info}
          :if={reads?(@sys, @queue, param)}
          class="flex flex-wrap justify-between gap-x-3 text-muted"
        >
          <span>{label} <span class="font-mono text-muted">{@queue}:{param}</span></span>
          <.sv_value sys={@sys} role={@queue} param={param} />
        </div>
      </details>
    </.section>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc """
  The voltammogram of the channel at `at`, a section, where the node records
  potential and current.
  """
  def voltammogram(assigns) do
    role = &View.role(assigns.at, &1)

    assigns =
      View.derive(assigns, fn a ->
        %{
          queue: role.("queue"),
          cycle_id: Widgets.dom_id(a.sys, [:cycle, role.("queue")]),
          xy: Map.new(~w(potential current cycle), &{&1, role.(&1)}),
          sequence: role.("sequence")
        }
      end)

    ~H"""
    <.section
      :if={present?(@sys, @xy["potential"]) and present?(@sys, @xy["current"])}
      title="Voltammogram"
    >
      <:actions>
        <.live_component
          module={Cycle}
          id={@cycle_id}
          sys={@sys}
          queue={@queue}
          cycle={@xy["cycle"]}
          sequence={@sequence}
        />
      </:actions>
      <.sv_xy_plot
        sys={@sys}
        x={@xy["potential"]}
        y={@xy["current"]}
        series={@xy["cycle"]}
        segment={{@queue, "_current_item"}}
        height={320}
      />
    </.section>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The present potential and current of the channel at `at` with their plots, a section."
  def cell(assigns) do
    role = &View.role(assigns.at, &1)

    assigns =
      View.derive(assigns, fn a ->
        %{
          queue: role.("queue"),
          plots_id: Widgets.dom_id(a.sys, [:cell_plots, role.("queue")]),
          potential: role.("potential_monitor"),
          current: role.("current_monitor"),
          recorded: {role.("potential"), role.("current")},
          channels: for({name, label} <- @channels, do: {role.(name), label})
        }
      end)

    ~H"""
    <.section title="Cell">
      <.field label="Potential">
        <.readout sys={@sys} role={@potential} param="value" digits={4} />
      </.field>
      <.field label="Current">
        <.readout sys={@sys} role={@current} param="value" digits={4} />
      </.field>
      <details phx-mounted={JS.ignore_attributes(["open"])} class="text-sm">
        <summary class="opacity-70 cursor-pointer">Latest recorded sample</summary>
        <.field :for={{role, label} <- @channels} :if={present?(@sys, role)} label={label}>
          <.readout sys={@sys} role={role} param="value" digits={4} />
        </.field>
      </details>
      <.live_component
        module={CellPlots}
        id={@plots_id}
        sys={@sys}
        queue={@queue}
        monitors={{@potential, @current}}
        recorded={@recorded}
      />
    </.section>
    """
  end
end
