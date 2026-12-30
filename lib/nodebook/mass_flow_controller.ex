defmodule HZB.Systems.MassFlowController do
  @moduledoc """
  nodebook's `MassFlowController:0`: one regulated gas flow (`flow`), with
  its gas (`_gastype`, selected by `_gastype_select`) and control valve.
  The role (`HZB.Systems.MassFlowController.Flow`) gives the flow module a
  dashboard card with its gas and a plot with the valve opening.

  Besides the system's own view, `row/1` shows one controller as a table row,
  for systems of systems with many of them (`RockitGasDosing`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [field: 1, readout: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.{Regulated, View}

  def system, do: "MassFlowController"
  def versions, do: [0]
  def roles(0), do: %{"flow" => HZB.Systems.MassFlowController.Flow}
  def thumbnail(0), do: &HZB.Systems.Logo.mass_flow_controller/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel and the row read and run, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, Regulated.declarations("flow", ~w(_gastype _gastype_select _valveposition)))
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Mass flow controller"
  attr :plot, :boolean, default: true

  @doc "The controller at `at` as a section."
  def panel(assigns) do
    assigns = View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "flow")} end)

    ~H"""
    <Regulated.panel
      sys={@sys}
      role={@role}
      title={@title}
      target_label="Set flow"
      plot={@plot}
      digits={1}
    >
      <.field
        :if={reads?(@sys, @role, "_gastype") or reads?(@sys, @role, "_gastype_select")}
        label="Gas"
      >
        <.gas sys={@sys} role={@role} name={@title} />
      </.field>
      <.field :if={reads?(@sys, @role, "_valveposition")} label="Valve">
        <.readout sys={@sys} role={@role} param="_valveposition" digits={1} width={7} />
      </.field>
    </Regulated.panel>
    """
  end

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :name, :string, required: true, doc: "of the controller"

  # The gas as a coloured select that sets it (`_gastype_select`), once the user
  # has confirmed it: a flow is only right for the gas it is set to. What the
  # controller reports (`_gastype`) is beside it only where it is another one
  # or an error, or there is no select.
  defp gas(assigns) do
    assigns =
      View.derive(assigns, fn %{sys: sys, role: role} ->
        select? = reads?(sys, role, "_gastype_select")

        %{
          select?: select?,
          reported?:
            reads?(sys, role, "_gastype") and
              (not select? or differs?(lookup(sys, role, "_gastype", nil), sys, role))
        }
      end)

    ~H"""
    <div class="flex items-center gap-2">
      <.sv_choice
        :if={@select?}
        sys={@sys}
        role={@role}
        param="_gastype_select"
        label={@name <> ": gas"}
        confirm={"Set the gas of #{@name} to %{option}?"}
        coloured
        class="w-24 shrink-0"
      />
      <span :if={@reported?} class={@select? && "text-warning"}>
        <.sv_value sys={@sys} role={@role} param="_gastype" />
      </span>
    </div>
    """
  end

  defp differs?({:ok, gas, _info}, sys, role),
    do: gas != View.enum_name(sys, role, "_gastype_select")

  defp differs?({:error, _class, _message}, _sys, _role), do: true
  defp differs?(_no_value, _sys, _role), do: false

  attr :sys, :map, required: true
  attr :at, :string, required: true
  attr :label, :string, required: true

  @doc "The controller at `at` as a table row: name, gas, flow, setpoint, target, status."
  def row(assigns) do
    assigns = View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "flow")} end)

    ~H"""
    <tr>
      <td class="whitespace-nowrap font-semibold">{@label}</td>
      <td>
        <.gas sys={@sys} role={@role} name={@label} />
      </td>
      <td class="text-right font-mono tabular-nums">
        <.readout sys={@sys} role={@role} param="value" digits={1} width={13} />
      </td>
      <td class="text-right font-mono tabular-nums">
        <.readout
          :if={reads?(@sys, @role, "setpoint")}
          sys={@sys}
          role={@role}
          param="setpoint"
          digits={1}
          width={13}
        />
      </td>
      <td style="width: 13rem;"><.sv_input sys={@sys} role={@role} param="target" label="Set" /></td>
      <%!-- in view however narrow the table, except on phones: it has the stop button --%>
      <td class="sv-keep">
        <div class="flex items-center justify-end gap-2 whitespace-nowrap">
          <.status sys={@sys} role={@role} width={12} />
          <.sv_command :if={runs?(@sys, @role, "stop")} sys={@sys} role={@role} command="stop" />
        </div>
      </td>
    </tr>
    """
  end
end
