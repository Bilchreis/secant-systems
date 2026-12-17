defmodule HZB.Systems.BatteryHotelSlot.Synoptic do
  @moduledoc """
  The drawing of one slot of the SOTEX battery hotel: the cell between the
  press above it and the heater under it, and beside each of the three a
  box for what acts there. It is narrow, for one column of a view.

    * **Pressure** and **Temperature**: the reading at the cell with its
      trend, the controller's own reading, and the field that sets its
      target.
    * **Potentiostat**: the queue's status, the cell's present potential and
      current with their trends, and what the queue runs and has waiting.
      The queue itself is operated in the channel's panel beside the drawing.

  A box, and what it draws at the cell, is left out when the slot has
  neither its controller nor its sensor; a row when it lacks that module.
  """
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [drawing: 1, drawing_box: 1, readout: 1, reads?: 3]

  alias HZB.Systems.View

  @pressure_colour "var(--color-info)"
  @temperature_colour "var(--color-warning)"

  # label | reading | trend or field
  @rows "display: grid; grid-template-columns: max-content max-content minmax(0, 1fr); " <>
          "gap: 3px 6px; align-items: center; width: 100%;"

  attr :sys, :map, required: true
  attr :at, :string, default: nil, doc: "the role path of the slot (nil: the system itself)"

  @doc "The slot at `at` as a drawing."
  def figure(assigns) do
    assigns =
      View.derive(assigns, fn a ->
        role = &View.role(a.at, &1)

        r = %{
          queue: role.("potentiostat.queue"),
          potential: role.("potentiostat.potential_monitor"),
          current: role.("potentiostat.current_monitor"),
          press: role.("pressure_control.pressure"),
          pressure: role.("pressure.pressure"),
          heater: role.("temperature_control.temperature"),
          temperature: role.("temperature.temperature")
        }

        %{
          r: r,
          has: Map.new(r, fn {name, path} -> {name, present?(a.sys, path)} end),
          rows: @rows,
          pressure_colour: @pressure_colour,
          temperature_colour: @temperature_colour
        }
      end)

    ~H"""
    <.drawing viewbox="0 0 540 312" min_width={460} max_width={620}>
      <%!-- the slot, and the cell in it --%>
      <rect
        x="20"
        y="20"
        width="180"
        height="272"
        rx="12"
        fill="none"
        stroke="currentColor"
        stroke-width="2"
        opacity="0.5"
      />
      <rect
        x="60"
        y="112"
        width="110"
        height="96"
        rx="6"
        fill="var(--color-base-200)"
        stroke="currentColor"
        stroke-width="2"
      />
      <g stroke="currentColor" stroke-width="1" opacity="0.5">
        <line x1="60" y1="142" x2="170" y2="142" />
        <line x1="60" y1="178" x2="170" y2="178" />
      </g>
      <g fill="currentColor" text-anchor="middle">
        <text x="76" y="133" font-size="18">+</text>
        <text x="76" y="200" font-size="18">−</text>
        <text x="115" y="165" font-size="14" opacity="0.7">Cell</text>
      </g>

      <%!-- the press on the cell --%>
      <g :if={@has.press or @has.pressure}>
        <polyline
          points="125,48 240,48"
          fill="none"
          stroke={@pressure_colour}
          stroke-width="2"
          stroke-dasharray="6 4"
        />
        <g fill={@pressure_colour} fill-opacity="0.35" stroke="currentColor" stroke-width="2">
          <rect x="105" y="6" width="20" height="88" />
          <rect x="50" y="94" width="130" height="14" rx="3" />
        </g>
      </g>

      <%!-- the heater under it, and the sensor at the cell --%>
      <g :if={@has.heater or @has.temperature}>
        <polyline
          :if={@has.heater}
          points="170,250 210,250 210,280 240,280"
          fill="none"
          stroke={@temperature_colour}
          stroke-width="2"
          stroke-dasharray="6 4"
        />
        <g :if={@has.temperature}>
          <polyline
            points="179,202 222,202 222,256 240,256"
            fill="none"
            stroke={@temperature_colour}
            stroke-width="2"
            stroke-dasharray="6 4"
          />
          <circle cx="174" cy="202" r="5" fill={@temperature_colour} stroke="currentColor" />
        </g>
        <rect
          x="50"
          y="212"
          width="130"
          height="14"
          rx="3"
          fill={@temperature_colour}
          fill-opacity="0.35"
          stroke="currentColor"
          stroke-width="2"
        />
        <polyline
          points="60,250 70,238 88,262 106,238 124,262 142,238 160,262 170,250"
          fill="none"
          stroke="currentColor"
          stroke-width="2"
        />
      </g>

      <%!-- the potentiostat's leads --%>
      <g stroke="currentColor" stroke-width="2">
        <line x1="170" y1="127" x2="240" y2="127" />
        <line x1="170" y1="188" x2="240" y2="188" />
      </g>

      <foreignObject
        :if={@has.press or @has.pressure}
        overflow="visible"
        x="240"
        y="8"
        width="290"
        height="80"
      >
        <.drawing_box title="Pressure" tint={@pressure_colour}>
          <:status :if={@has.press}>
            <.sv_status sys={@sys} role={@r.press} key="drawing" />
          </:status>
          <div style={@rows}>
            <.reading :if={@has.pressure} sys={@sys} role={@r.pressure} label="Cell" digits={3} />
            <.control :if={@has.press} sys={@sys} role={@r.press} digits={3} />
          </div>
        </.drawing_box>
      </foreignObject>

      <foreignObject
        :if={@has.heater or @has.temperature}
        overflow="visible"
        x="240"
        y="224"
        width="290"
        height="80"
      >
        <.drawing_box title="Temperature" tint={@temperature_colour}>
          <:status :if={@has.heater}>
            <.sv_status sys={@sys} role={@r.heater} key="drawing" />
          </:status>
          <div style={@rows}>
            <.reading
              :if={@has.temperature}
              sys={@sys}
              role={@r.temperature}
              label="Cell"
              digits={1}
            />
            <.control :if={@has.heater} sys={@sys} role={@r.heater} digits={1} />
          </div>
        </.drawing_box>
      </foreignObject>

      <foreignObject overflow="visible" x="240" y="100" width="290" height="112">
        <.drawing_box title="Potentiostat">
          <:status><.sv_status sys={@sys} role={@r.queue} key="drawing" /></:status>
          <div style={@rows}>
            <.reading sys={@sys} role={@r.potential} label="Potential" digits={4} />
            <.reading sys={@sys} role={@r.current} label="Current" digits={4} />
            <div :if={reads?(@sys, @r.queue, "_current_technique")} style="display: contents;">
              <span>Runs</span>
              <b style="grid-column: 2 / 4;">
                <.sv_value
                  sys={@sys}
                  role={@r.queue}
                  param="_current_technique"
                  key="drawing"
                  blank="nothing"
                />
              </b>
            </div>
            <div :if={reads?(@sys, @r.queue, "_queue_length")} style="display: contents;">
              <span>Waiting</span>
              <span style="grid-column: 2 / 4;">
                <.sv_value sys={@sys} role={@r.queue} param="_queue_length" key="drawing" />
              </span>
            </div>
          </div>
        </.drawing_box>
      </foreignObject>
    </.drawing>
    """
  end

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :label, :string, required: true
  attr :digits, :integer, required: true

  # a reading with its trend
  defp reading(assigns) do
    ~H"""
    <div style="display: contents;">
      <span>{@label}</span>
      <b>
        <.readout
          sys={@sys}
          role={@role}
          param="value"
          key="drawing"
          digits={@digits}
          width={11}
        />
      </b>
      <.sv_sparkline sys={@sys} role={@role} height={16} />
    </div>
    """
  end

  attr :sys, :map, required: true
  attr :role, :string, required: true
  attr :digits, :integer, required: true

  # a controller's own reading, and the field that sets its target
  defp control(assigns) do
    ~H"""
    <div style="display: contents;">
      <span>Control</span>
      <.readout sys={@sys} role={@role} param="value" key="drawing" digits={@digits} width={11} />
      <.sv_input sys={@sys} role={@role} param="target" key="drawing" />
    </div>
    """
  end
end
