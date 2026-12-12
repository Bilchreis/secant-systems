defmodule HZB.Systems.PotentiostatChannel do
  @moduledoc """
  nodebook's `PotentiostatChannel:0`: one channel of a potentiostat. A
  queue of techniques (`queue`, an `AcquisitionController`) records the
  channels `t`, `potential`, `current`, `cycle`, `sequence` and optionally
  `frequency`; two monitors show the present potential and current.
  The cell's plots show the monitors or, switched over, the recorded
  potential and current (`HZB.Systems.PotentiostatChannel.CellPlots`): on
  some potentiostats the monitors do not read all the time while a
  technique runs.

  The queue has one column and the voltammogram, with the cell under it, the
  other. The queue's counters (`_queue_length` and the running item's id,
  technique and run number) are a line of small type: the list shows the
  same better.

  The queue's items (`_queue`) are shown as a list that can be reordered
  (dragged, or moved with buttons), edited (click an item) and pruned, and a
  new item is entered in a form generated from the queue's `_item_schema`.
  The finished runs (`_history`) are listed below, and one dragged into the
  queue runs again. All of it is in `HZB.Systems.PotentiostatChannel.QueueEditor`. A node
  without `_item_schema` takes the item as JSON in the `_submit` field.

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
    only: [section: 1, field: 1, grid: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.PotentiostatChannel.CellPlots
  alias HZB.Systems.PotentiostatChannel.Cycle
  alias HZB.Systems.PotentiostatChannel.QueueEditor
  alias HZB.Systems.View

  # the queue's state in a line of small type: the list below shows it better
  @queue_info [
    {"_queue_length", "Pending"},
    {"_current_sequence", "Run"},
    {"_current_technique", "Technique"},
    {"_current_item", "Item"}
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
    role = &View.role(assigns.at, &1)

    assigns =
      View.derive(assigns, fn a ->
        %{
          queue: role.("queue"),
          editor_id: Widgets.dom_id(a.sys, [:queue_editor, role.("queue")]),
          cycle_id: Widgets.dom_id(a.sys, [:cycle, role.("queue")]),
          plots_id: Widgets.dom_id(a.sys, [:cell_plots, role.("queue")]),
          potential: role.("potential_monitor"),
          current: role.("current_monitor"),
          xy: Map.new(~w(potential current cycle), &{&1, role.(&1)}),
          sequence: role.("sequence"),
          queue_info: @queue_info,
          channels: for({name, label} <- @channels, do: {role.(name), label})
        }
      end)

    ~H"""
    <.grid>
      <.section title={@title} subtitle="Technique queue">
        <:actions>
          <.status sys={@sys} role={@queue} />
          <.sv_command
            :for={command <- ~w(go hold stop)}
            :if={runs?(@sys, @queue, command)}
            sys={@sys}
            role={@queue}
            command={command}
          />
        </:actions>
        <p
          :if={Enum.any?(@queue_info, fn {param, _} -> reads?(@sys, @queue, param) end)}
          class="flex flex-wrap gap-x-3 text-xs opacity-60"
        >
          <span :for={{param, label} <- @queue_info} :if={reads?(@sys, @queue, param)}>
            {label} <.sv_value sys={@sys} role={@queue} param={param} />
          </span>
        </p>
        <.live_component
          module={QueueEditor}
          id={@editor_id}
          sys={@sys}
          role={@queue}
          cycle={@xy["cycle"]}
          sequence={@sequence}
        />
      </.section>
      <div class="flex flex-col gap-3 min-w-0">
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
        <.section title="Cell">
          <.field label="Potential">
            <.readout sys={@sys} role={@potential} param="value" digits={4} />
          </.field>
          <.field label="Current">
            <.readout sys={@sys} role={@current} param="value" digits={4} />
          </.field>
          <details phx-mounted={JS.ignore_attributes(["open"])} class="text-sm">
            <summary class="opacity-70">Last sample</summary>
            <.field :for={{role, label} <- @channels} :if={present?(@sys, role)} label={label}>
              <.readout sys={@sys} role={role} param="value" digits={4} />
            </.field>
          </details>
          <.live_component
            module={CellPlots}
            id={@plots_id}
            sys={@sys}
            monitors={{@potential, @current}}
            recorded={{@xy["potential"], @xy["current"]}}
          />
        </.section>
      </div>
    </.grid>
    """
  end
end
