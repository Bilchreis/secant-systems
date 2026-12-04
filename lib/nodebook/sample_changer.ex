defmodule HZB.Systems.SampleChanger do
  @moduledoc """
  nodebook's `SampleChanger:0`: a storage of numbered slots (`storage`), the
  measurement position (`position`, mounted by setting `target` to a sample
  ID) and, optionally, the robot that moves the samples (`robot`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  import HZB.Systems.View,
    only: [section: 1, field: 1, grid: 1, reads?: 3, runs?: 3, status: 1, readout: 1]

  alias HZB.Systems.View

  def system, do: "SampleChanger"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"storage" => ~w(value status), "position" => ~w(value target status)},
      optional: %{
        "robot" => ~w(value status _robotmode _safetystatus _program_running _powerstate)
      },
      commands: %{
        "storage" => ~w(_load _unload _scan),
        "position" => ~w(_next stop),
        "robot" => ~w(stop)
      }
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The sample changer at `at`: position, storage and robot sections."
  def panel(assigns) do
    storage = View.role(assigns.at, "storage")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          storage: storage,
          position: View.role(assigns.at, "position"),
          robot: View.role(assigns.at, "robot"),
          slots: View.length_of(assigns.sys, storage, "value")
        }
      end)

    ~H"""
    <.grid>
      <.section title="Measurement position">
        <:actions>
          <.status sys={@sys} role={@position} />
          <.sv_command
            :if={runs?(@sys, @position, "_next")}
            sys={@sys}
            role={@position}
            command="_next"
            label="Next sample"
          />
          <.sv_command
            :if={runs?(@sys, @position, "stop")}
            sys={@sys}
            role={@position}
            command="stop"
          />
        </:actions>
        <.field label="Mounted">
          <.readout sys={@sys} role={@position} param="value" blank="nothing mounted" />
        </.field>
        <.sv_input sys={@sys} role={@position} param="target" label="Mount" />
      </.section>
      <.section title="Storage">
        <:actions>
          <.status sys={@sys} role={@storage} />
          <.sv_command
            :for={{command, label} <- [{"_load", "Load"}, {"_scan", "Scan"}]}
            :if={runs?(@sys, @storage, command)}
            sys={@sys}
            role={@storage}
            command={command}
            label={label}
          />
        </:actions>
        <.field :for={slot <- slot_indexes(@slots)} label={"Slot #{slot + 1}"}>
          <.readout sys={@sys} role={@storage} param="value" path={"#{slot}"} />
        </.field>
        <.sv_command
          :if={runs?(@sys, @storage, "_unload")}
          sys={@sys}
          role={@storage}
          command="_unload"
          label="Unload"
        />
      </.section>
      <.section :if={present?(@sys, @robot)} title="Robot">
        <:actions>
          <.status sys={@sys} role={@robot} />
          <.sv_command :if={runs?(@sys, @robot, "stop")} sys={@sys} role={@robot} command="stop" />
        </:actions>
        <.field label="State"><.sv_value sys={@sys} role={@robot} param="value" /></.field>
        <.field
          :for={
            {param, label} <- [
              {"_robotmode", "Mode"},
              {"_safetystatus", "Safety"},
              {"_program_running", "Program running"},
              {"_powerstate", "Power"}
            ]
          }
          :if={reads?(@sys, @robot, param)}
          label={label}
        >
          <.sv_value sys={@sys} role={@robot} param={param} />
        </.field>
      </.section>
    </.grid>
    """
  end

  defp slot_indexes(0), do: []
  defp slot_indexes(n), do: Enum.to_list(0..(n - 1))
end
