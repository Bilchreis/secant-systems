defmodule HZB.Systems.BatteryHotelSlot do
  @moduledoc """
  SOTEX's `BatteryHotelSlot:0`: one slot of the battery hotel, a system of
  systems: the potentiostat channel of the cell in it (`potentiostat`), and
  the control of the pressure on the cell and of its temperature, each with
  a controller (`pressure_control`, `temperature_control`) and a separate
  sensor at the cell (`pressure`, `temperature`).

  The view is the channel's own (`HZB.Systems.PotentiostatChannel`) with a
  drawing of the slot (`HZB.Systems.BatteryHotelSlot.Synoptic`) over its
  voltammogram, in half the page, that shows the cell's pressure,
  temperature, potential and current at a glance and sets the two targets. The controllers and sensors follow in full, with
  their ramps, tolerances and plots.

  Only the potentiostat channel is required: the parts of a slot without
  pressure or temperature control are left out. `summary/1` is the slot as
  the hotel's overview shows it (`HZB.Systems.BatteryHotel`).
  The simulated battery hotel declares the system
  (`test/fixtures/nodes/sotex_hotel.json`).
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [grid: 1, readout: 1, reads?: 3]

  alias HZB.Systems.BatteryHotelSlot.Synoptic

  alias HZB.Systems.{
    PotentiostatChannel,
    PressureController,
    PressureSensor,
    TemperatureController,
    TemperatureSensor,
    View
  }

  # the environment of the cell: the role of each part and of its module
  @environment [
    {"pressure_control", PressureController, "pressure"},
    {"temperature_control", TemperatureController, "temperature"},
    {"pressure", PressureSensor, "pressure"},
    {"temperature", TemperatureSensor, "temperature"}
  ]

  # what `summary/1` shows of it: label, sensor, controller, decimals
  @summary_environment [
    {"Pressure", "pressure.pressure", "pressure_control.pressure", 2},
    {"Temperature", "temperature.temperature", "temperature_control.temperature", 1}
  ]

  def system, do: "BatteryHotelSlot"
  def versions, do: [0]
  def roles(0), do: %{}
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.merge([
      PotentiostatChannel.declarations(View.role(at, "potentiostat"))
      | for {role, definition, _module_role} <- @environment do
          View.optional(definition.declarations(View.role(at, role)))
        end
    ])
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The slot at `at`: the potentiostat channel with the slot's drawing, then the cell's environment."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn a ->
        parts = Map.new(@environment, fn {role, _, _} -> {role, View.role(a.at, role)} end)

        %{
          potentiostat: View.role(a.at, "potentiostat"),
          parts: parts,
          has:
            Map.new(@environment, fn {role, _definition, module_role} ->
              {role, present?(a.sys, View.role(parts[role], module_role))}
            end)
        }
      end)

    ~H"""
    <div class="flex flex-col gap-3">
      <.grid>
        <PotentiostatChannel.queue sys={@sys} at={@potentiostat} />
        <div class="flex flex-col gap-3 min-w-0">
          <Synoptic.figure sys={@sys} at={@at} />
          <PotentiostatChannel.plots sys={@sys} at={@potentiostat} />
        </div>
      </.grid>
      <.grid :if={Enum.any?(@has, &elem(&1, 1))}>
        <PressureController.panel
          :if={@has["pressure_control"]}
          sys={@sys}
          at={@parts["pressure_control"]}
          title="Pressure control"
        />
        <TemperatureController.panel
          :if={@has["temperature_control"]}
          sys={@sys}
          at={@parts["temperature_control"]}
          title="Temperature control"
        />
        <PressureSensor.panel
          :if={@has["pressure"]}
          sys={@sys}
          at={@parts["pressure"]}
          title="Cell pressure"
        />
        <TemperatureSensor.panel
          :if={@has["temperature"]}
          sys={@sys}
          at={@parts["temperature"]}
          title="Cell temperature"
        />
      </.grid>
    </div>
    """
  end

  ## The slot in an overview

  @doc """
  What `summary/1` reads, under the role path `at` of the slot. Everything
  is optional: a slot shows what it has.
  """
  def summary_declarations(at) do
    View.at(at, %{
      required: %{},
      optional: %{
        "potentiostat.queue" => ~w(status _current_technique _queue_length),
        "potentiostat.potential_monitor" => ~w(value),
        "potentiostat.current_monitor" => ~w(value),
        "pressure.pressure" => ~w(value),
        "pressure_control.pressure" => ~w(value target),
        "temperature.temperature" => ~w(value),
        "temperature_control.temperature" => ~w(value target)
      },
      commands: %{}
    })
  end

  @doc "Whether the slot at the role path `at` binds anything `summary/1` shows."
  def summary?(sys, at) do
    summary_declarations(at).optional |> Map.keys() |> Enum.any?(&present?(sys, &1))
  end

  attr :sys, :map, required: true
  attr :at, :string, required: true, doc: "the role path of the slot"

  @doc """
  The slot at `at` at a glance, read-only: what its queue does, the cell's
  potential and current, each over its trend, and its pressure and
  temperature with the targets they are regulated to. A pressure or
  temperature is the sensor's at the cell, or the controller's own in a slot
  without that sensor.
  """
  def summary(assigns) do
    assigns =
      View.derive(assigns, fn a ->
        role = &View.role(a.at, &1)
        first = fn paths -> Enum.find(paths, &present?(a.sys, role.(&1))) end

        %{
          queue: role.("potentiostat.queue"),
          cell: [
            {"Potential", role.("potentiostat.potential_monitor")},
            {"Current", role.("potentiostat.current_monitor")}
          ],
          environment:
            for(
              {label, sensor, control, digits} <- @summary_environment,
              shown = first.([sensor, control]),
              do: {label, role.(shown), role.(control), digits}
            )
        }
      end)

    ~H"""
    <div class="flex flex-col gap-1 text-sm">
      <div
        :if={present?(@sys, @queue)}
        class="flex flex-wrap items-baseline justify-between gap-x-2"
      >
        <span class="opacity-70">Runs</span>
        <span class="font-semibold">
          <.sv_value
            :if={reads?(@sys, @queue, "_current_technique")}
            sys={@sys}
            role={@queue}
            param="_current_technique"
            blank="nothing"
          />
          <span :if={reads?(@sys, @queue, "_queue_length")} class="font-normal opacity-70">
            · <.sv_value sys={@sys} role={@queue} param="_queue_length" /> waiting
          </span>
        </span>
      </div>
      <div :for={{label, role} <- @cell} :if={present?(@sys, role)} class="flex flex-col">
        <div class="flex flex-wrap items-baseline justify-between gap-x-2">
          <span class="opacity-70">{label}</span>
          <span class="text-base font-semibold font-mono tabular-nums">
            <.readout sys={@sys} role={role} param="value" digits={4} width={12} />
          </span>
        </div>
        <.sv_sparkline sys={@sys} role={role} height={28} />
      </div>
      <div
        :for={{label, shown, control, digits} <- @environment}
        class="flex flex-wrap items-baseline justify-between gap-x-2"
      >
        <span class="opacity-70">{label}</span>
        <span class="font-mono tabular-nums">
          <.readout sys={@sys} role={shown} param="value" digits={digits} width={8} />
          <span :if={reads?(@sys, control, "target")} class="opacity-70">
            →
            <.readout
              sys={@sys}
              role={control}
              param="target"
              digits={digits}
              width={9}
              align={:left}
            />
          </span>
        </span>
      </div>
    </div>
    """
  end
end
