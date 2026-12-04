defmodule HZB.Systems.FlowCalibration do
  @moduledoc """
  nodebook's `FlowCalibration:0`: an automated calibration of flow
  controllers against a reference flow meter (`calibration`). `go` runs it
  with `_calibration_setting`, `value` holds the result.

  The settings are device specific: the panel offers each member of the
  module's `_calibration_setting` datainfo, as a select for an enum and a
  field otherwise. `value` holds the whole measurement array of the last
  run, so the view reads it whole at every update.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, field: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "FlowCalibration"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"calibration" => ~w(value status)},
      optional: %{"calibration" => ~w(_calibration_setting _calibrate_device_list)},
      commands: %{"calibration" => ~w(go stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Flow calibration"

  @doc "The flow calibration at `at` as a section."
  def panel(assigns) do
    role = View.role(assigns.at, "calibration")

    assigns =
      View.derive(assigns, fn assigns ->
        settings =
          for member <- View.struct_members(assigns.sys, role, "_calibration_setting"),
              do: {member, View.member_info(assigns.sys, role, "_calibration_setting", member)}

        %{role: role, settings: settings}
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command
          :for={command <- ~w(go stop)}
          :if={runs?(@sys, @role, command)}
          sys={@sys}
          role={@role}
          command={command}
        />
      </:actions>
      <.field :if={reads?(@sys, @role, "_calibrate_device_list")} label="Devices">
        <.sv_value sys={@sys} role={@role} param="_calibrate_device_list" />
      </.field>
      <details :if={@settings != []} phx-mounted={JS.ignore_attributes(["open"])} class="text-sm" open>
        <summary class="opacity-70">Settings of the next run</summary>
        <.field :for={{member, info} <- @settings} label={humanize(member)}>
          <.sv_choice
            :if={enum?(info)}
            sys={@sys}
            role={@role}
            param="_calibration_setting"
            path={member}
          />
          <.sv_input
            :if={not enum?(info)}
            sys={@sys}
            role={@role}
            param="_calibration_setting"
            path={member}
          />
        </.field>
      </details>
      <.field label="Inverse coefficients">
        <.sv_value sys={@sys} role={@role} param="value" path="inverse_calib_coeff" />
      </.field>
      <.field label="Forward coefficients">
        <.sv_value sys={@sys} role={@role} param="value" path="forward_calib_coeff" />
      </.field>
    </.section>
    """
  end

  defp enum?(%{"type" => "enum"}), do: true
  defp enum?(_), do: false

  defp humanize(name), do: name |> String.replace("_", " ") |> String.capitalize()
end
