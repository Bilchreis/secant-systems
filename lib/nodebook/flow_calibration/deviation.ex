defmodule HZB.Systems.FlowCalibration.Deviation do
  @moduledoc """
  The latest result of a calibration as a plot: by how much the reference
  read more or less than the target, at each target (points), and the fitted
  polynomial (line), so that a fit can be judged before it is applied to the
  device. The readings themselves would all lie on the diagonal.

  The line is `inverse_calib_coeff`, which turns what the device reads into
  what the reference measures, lowest order first.
  """
  use Phoenix.Component

  import HZB.Systems.View, only: [section: 1]

  alias HZB.Systems.View

  # the drawing, and the plot area in it
  @width 560
  @height 340
  @left 74
  @right 546
  @top 14
  @bottom 288
  # of the line
  @samples 60

  attr :sys, :map, required: true
  attr :role, :string, required: true, doc: "of the calibration's module"

  @doc "The plot of the calibration at `role` as a section."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn %{sys: sys, role: role} ->
        %{
          frame: frame(),
          plot:
            plot(
              View.current(sys, role, "value", "targets", []),
              View.current(sys, role, "value", "measurement", []),
              View.current(sys, role, "value", "inverse_calib_coeff", [])
            )
        }
      end)

    ~H"""
    <.section title="Deviation from the target">
      <p :if={!@plot} class="text-sm opacity-70">No result yet.</p>
      <div :if={@plot} class="flex flex-wrap gap-2 text-xs" style="column-gap: 1.25rem;">
        <span class="flex items-center gap-1">
          <svg width="12" height="12" aria-hidden="true">
            <circle cx="6" cy="6" r="4.5" fill="var(--color-info)" />
          </svg>
          Measured − target
        </span>
        <span class="flex items-center gap-1">
          <svg width="20" height="12" aria-hidden="true">
            <path d="M1 6H19" stroke="var(--color-warning)" stroke-width="2.5" />
          </svg>
          Fit
        </span>
      </div>
      <svg
        :if={@plot}
        viewBox={@frame.viewbox}
        role="img"
        aria-label="Deviation of the measurement from the target, by target"
        style="display: block; width: 100%; max-width: 900px;"
        font-size="13"
        fill="currentColor"
      >
        <g :for={{y, label} <- @plot.y_ticks}>
          <line
            x1={@frame.left}
            x2={@frame.right}
            y1={y}
            y2={y}
            stroke="currentColor"
            opacity={if(label == "0", do: "0.6", else: "0.15")}
          />
          <text x={@frame.left - 8} y={y + 4} text-anchor="end">{label}</text>
        </g>
        <g :for={{x, label} <- @plot.x_ticks}>
          <line
            x1={x}
            x2={x}
            y1={@frame.bottom}
            y2={@frame.bottom + 5}
            stroke="currentColor"
            opacity="0.6"
          />
          <text x={x} y={@frame.bottom + 20} text-anchor="middle">{label}</text>
        </g>
        <text x={(@frame.left + @frame.right) / 2} y={@frame.bottom + 44} text-anchor="middle">
          Target
        </text>
        <polyline
          :if={@plot.line}
          points={@plot.line}
          fill="none"
          stroke="var(--color-warning)"
          stroke-width="2.5"
          data-fit
        />
        <circle
          :for={{x, y, title} <- @plot.points}
          cx={x}
          cy={y}
          r="5"
          fill="var(--color-info)"
          stroke="var(--color-base-100)"
          stroke-width="1.5"
        >
          <title>{title}</title>
        </circle>
      </svg>
    </.section>
    """
  end

  defp frame do
    %{viewbox: "0 0 #{@width} #{@height}", left: @left, right: @right, bottom: @bottom}
  end

  @doc """
  What the plot draws, in its coordinates: `points` with their tooltips, the
  `line` of the fit, and the ticks of the axes. Nil without a measurement.
  """
  def plot([_ | _] = targets, [_ | _] = measurement, coefficients) do
    points =
      for {target, measured} <- Enum.zip(targets, measurement), do: {target, measured - target}

    {low, high} = targets |> Enum.min_max() |> widen()

    line =
      for n <- 0..@samples, coefficients != [] do
        target = low + (high - low) * n / @samples
        {target, polynomial(coefficients, target) - target}
      end

    # zero is always in sight: it is what the deviation is seen against
    {least, most} =
      (points ++ line) |> Enum.map(&elem(&1, 1)) |> then(&[0 | &1]) |> Enum.min_max()

    y_ticks = ticks(widen({least, most}))
    {{bottom, _}, {top, _}} = {hd(y_ticks), List.last(y_ticks)}
    # room for a point at either end
    margin = (high - low) * 0.04
    {left, right} = {low - margin, high + margin}

    x = &round1(@left + (&1 - left) / (right - left) * (@right - @left))
    y = &round1(@bottom - (&1 - bottom) / (top - bottom) * (@bottom - @top))

    %{
      points:
        for {target, deviation} <- points do
          {x.(target), y.(deviation),
           "Target #{View.format_number(target, nil)}: " <>
             "#{if(deviation > 0, do: "+")}#{View.format_number(deviation, 4)}"}
        end,
      line: if(line != [], do: Enum.map_join(line, " ", fn {t, d} -> "#{x.(t)},#{y.(d)}" end)),
      x_ticks:
        for(
          {value, label} <- ticks({low, high}),
          value >= left,
          value <= right,
          do: {x.(value), label}
        ),
      y_ticks: for({value, label} <- y_ticks, do: {y.(value), label})
    }
  end

  def plot(_targets, _measurement, _coefficients), do: nil

  defp polynomial(coefficients, x), do: List.foldr(coefficients, 0.0, &(&1 + x * &2))

  # a range that has an extent
  defp widen({same, same}), do: {same - 1, same + 1}
  defp widen(range), do: range

  # `{value, label}` at steps of 1, 2 or 5 times a power of ten, from at or
  # below the range to at or above it
  defp ticks({low, high}) do
    raw = (high - low) / 5
    power = raw |> :math.log10() |> Float.floor() |> trunc()
    magnitude = :math.pow(10, power)
    factor = Enum.find([1, 2, 5, 10], &(&1 * magnitude >= raw * 0.999)) || 10
    step = factor * magnitude
    decimals = max(0, if(factor == 10, do: -power - 1, else: -power))

    for n <- floor(low / step)..ceil(high / step) do
      {n * step, if(n == 0, do: "0", else: :erlang.float_to_binary(n * step, decimals: decimals))}
    end
  end

  defp round1(number), do: Float.round(number / 1, 1)
end
