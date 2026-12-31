defmodule HZB.Systems.Logo do
  @moduledoc """
  The logos of the systems: the small drawing that stands for a system in the
  service's lists (the optional `thumbnail/1` of a definition), one
  function component per system, named like it.

  They are shapes on a view box of `0 0 48 36`, shown about that many pixels
  large. The service sets round line ends, no fill and a stroke of 1.5 in the
  colour of the text. What holds the thing (housings, pipes, axes) keeps that
  colour, so it follows the light and the dark theme; what the system is
  about is in a colour of its own (`colour/1`), the same for the same
  quantity in every logo. These colours are not the theme's: each has to show
  on a light and on a dark background.

  The systems of a project are in the colours of its logo. The top systems
  carry the logo itself, redrawn for this size: ROCK-IT's lettering with its
  blue O (`RockitHardware`, `RockitAbstractionLayer`), and SOTEX as the sign
  of a hotel (`BatteryHotel`).

  Keep the top right corner free, where the service puts the dot of the
  connection. Use no `id`s (gradients, clip paths): a logo is on a page more
  than once.
  """
  use Phoenix.Component

  @colours %{
    # quantities
    flow: "#0ea5c9",
    pressure: "#8b5cf6",
    temperature: "#ef4e3a",
    # potential and current
    cell: "#10a37f",
    sample: "#f0a020",
    open: "#22a95a",
    # the analyzers' signals
    ions: "#a855f7",
    peaks: "#e0791b",
    infrared: "#e5386d",
    # ROCK-IT's logo
    rockit_blue: "#1769ff",
    rockit_orange: "#ff6a00",
    rockit_green: "#6fd400",
    # SoTeXS' logo
    sotexs_red: "#e0301e",
    sotexs_orange: "#f58a1f"
  }

  @doc "The colours of the logos, by what they stand for."
  def colour(name), do: Map.fetch!(@colours, name)

  ## nodebook: sensors and controllers. A controller is its sensor with what
  ## it acts with: a heater, a valve.

  @doc "A thermometer."
  def temperature_sensor(assigns) do
    ~H"""
    <.thermometer x={24} />
    <path d="M33 8H38M33 13H36M33 18H38" />
    """
  end

  @doc "A thermometer beside a heating coil."
  def temperature_controller(assigns) do
    ~H"""
    <.thermometer x={14} />
    <path
      d="M25 30V27H40V22H25V17H40V12H25V7"
      stroke={colour(:temperature)}
      stroke-width="2.5"
    />
    """
  end

  attr :x, :integer, required: true

  defp thermometer(assigns) do
    ~H"""
    <g transform={"translate(#{@x} 0)"}>
      <path d="M-4 22V7.5a4 4 0 0 1 8 0V22a6 6 0 1 1-8 0Z" />
      <path d="M0 26V13" stroke={colour(:temperature)} stroke-width="3" />
      <circle cy="26.5" r="3.5" fill={colour(:temperature)} stroke="none" />
    </g>
    """
  end

  @doc "A pressure gauge."
  def pressure_sensor(assigns) do
    ~H"""
    <circle cx="24" cy="16" r="13" />
    <path d="M17 21.5a9 9 0 1 1 14 0" stroke={colour(:pressure)} stroke-width="3" />
    <path d="M24 17L28.5 11.5" stroke-width="2" />
    <circle cx="24" cy="17" r="1.8" fill="currentColor" stroke="none" />
    <path d="M24 29V33M19 33H29" stroke-width="2" />
    """
  end

  @doc "A pressure gauge on a valve."
  def pressure_controller(assigns) do
    ~H"""
    <circle cx="24" cy="11.5" r="9" />
    <path d="M19.7 14.5a5.2 5.2 0 1 1 8.6 0" stroke={colour(:pressure)} stroke-width="2.5" />
    <path d="M24 12L26.5 9" />
    <path d="M24 20.5V28M4 28H15M33 28H44" />
    <path d="M15 23V33L33 23V33Z" fill={colour(:pressure)} stroke="none" />
    """
  end

  @doc "A flow controller on its pipe: its electronics on the block the gas streams through."
  def mass_flow_controller(assigns) do
    ~H"""
    <path d="M3 27H11M37 27H45M11 22H37V32H11Z" />
    <path d="M16 22V7H32V22M21 7V3H27V7" />
    <rect x="19.5" y="10.5" width="9" height="5" rx="1" fill={colour(:flow)} stroke="none" />
    <path d="M15 27H32M29 24L32.5 27L29 30" stroke={colour(:flow)} stroke-width="2.5" />
    """
  end

  @doc "A flow meter with a float, and a tick: the reference."
  def gas_flow_calibrator(assigns) do
    ~H"""
    <path d="M12 4H26L22.5 32H15.5Z" />
    <path d="M15.3 13H22.7L19 19.5Z" fill={colour(:flow)} stroke={colour(:flow)} />
    <path d="M19 28V24" stroke={colour(:flow)} stroke-width="2.5" />
    <path d="M30 21L34.5 26L42 15" stroke={colour(:open)} stroke-width="3" />
    """
  end

  @doc "Measured points and the line fitted to them."
  def flow_calibration(assigns) do
    ~H"""
    <path d="M8 4V31H42" />
    <path d="M11 28L38 8" stroke={colour(:sample)} stroke-width="2.5" />
    <g fill={colour(:flow)} stroke="none">
      <circle cx="15" cy="22" r="2.8" />
      <circle cx="22" cy="22.5" r="2.8" />
      <circle cx="28" cy="13" r="2.8" />
      <circle cx="36" cy="12.5" r="2.8" />
    </g>
    """
  end

  ## nodebook: gas

  @doc "Three gases that become one mixture."
  def gas_mixture(assigns) do
    ~H"""
    <g stroke-width="2.5">
      <path d="M3 7H9L17 13" stroke={colour(:flow)} />
      <path d="M3 18H14" stroke={colour(:sample)} />
      <path d="M3 29H9L17 23" stroke={colour(:infrared)} />
    </g>
    <path d="M35 18H45M41.5 14.5L45 18L41.5 21.5" stroke-width="2" />
    <g stroke="none">
      <path d="M25 18V8A10 10 0 0 1 33.66 23Z" fill={colour(:flow)} />
      <path d="M25 18L33.66 23A10 10 0 0 1 16.34 23Z" fill={colour(:infrared)} />
      <path d="M25 18L16.34 23A10 10 0 0 1 25 8Z" fill={colour(:sample)} />
    </g>
    """
  end

  @doc "A way that could go three ways, and goes one."
  def gas_routing(assigns) do
    ~H"""
    <path d="M15 18H37M15 18C24 18 22 30 31 30H37" />
    <path
      d="M4 18H13C23 18 21 7 31 7H40M36 3L40.5 7L36 11"
      stroke={colour(:flow)}
      stroke-width="3"
    />
    <circle cx="40" cy="18" r="2" />
    <circle cx="40" cy="30" r="2" />
    """
  end

  @doc "Valves side by side on one line, some of them open."
  def valve_manifold(assigns) do
    ~H"""
    <path d="M4 31H44M11 31V25M24 31V25M37 31V25M11 11V6M24 11V6M37 11V6" />
    <path d="M6.5 11H15.5L6.5 25H15.5Z" fill={colour(:open)} stroke={colour(:open)} />
    <path d="M19.5 11H28.5L19.5 25H28.5Z" />
    <path d="M32.5 11H41.5L32.5 25H41.5Z" fill={colour(:open)} stroke={colour(:open)} />
    """
  end

  ## nodebook: analyzers, each by the shape of its signal

  @doc "The lines of a mass spectrum."
  def mass_spectrometer(assigns) do
    ~H"""
    <path d="M5 31H43" />
    <path
      d="M10 30V24M15.5 30V13M21 30V20M26.5 30V5M32 30V17M37.5 30V25"
      stroke={colour(:ions)}
      stroke-width="3"
      stroke-linecap="butt"
    />
    """
  end

  @doc "A coiled column, and the peaks that leave it."
  def gas_chromatograph(assigns) do
    ~H"""
    <ellipse cx="11" cy="11" rx="4" ry="7.5" />
    <ellipse cx="16" cy="11" rx="4" ry="7.5" />
    <ellipse cx="21" cy="11" rx="4" ry="7.5" />
    <path
      d="M4 31H9C12 31 12 23 14 23S16 31 19 31C23 31 23.5 9 27 9S31 31 34 31C36.5 31 36.5 20 38.5 20S40.5 31 44 31"
      stroke={colour(:peaks)}
      stroke-width="2.5"
    />
    """
  end

  @doc "An infrared spectrum: what the gas takes out of the light."
  def ftir_gas_analyzer(assigns) do
    ~H"""
    <path d="M5 4V32H43" />
    <path
      d="M9 9H12C15 9 14.5 24 16.5 24S18 9 21 9H23C26 9 25.5 28 27.5 28S29 14 31 14S32.5 20 34 20S35.5 9 38 9H42"
      stroke={colour(:infrared)}
      stroke-width="2.5"
    />
    """
  end

  ## nodebook: sample changer and potentiostat

  @doc "A robot arm that takes a sample from its rack."
  def sample_changer(assigns) do
    ~H"""
    <path d="M4 32H18M11 32V26" stroke-width="2" />
    <path d="M11 24L15 9L26 13" stroke-width="3" />
    <circle cx="11" cy="24" r="2.5" fill="currentColor" />
    <circle cx="15" cy="9" r="2.5" fill="currentColor" />
    <path d="M26 9.5V16.5" stroke-width="2" />
    <rect x="27.5" y="10" width="13" height="6" rx="1.5" fill={colour(:sample)} stroke="none" />
    <path d="M25 19.5V32H43V19.5M25 25.5H43" />
    <rect x="28" y="27.5" width="12" height="3" rx="1" fill={colour(:sample)} stroke="none" />
    """
  end

  @doc "A cyclic voltammogram."
  def potentiostat_channel(assigns) do
    ~H"""
    <path d="M5 18H43M24 4V32" opacity="0.6" />
    <path
      d="M8 25C16 22 20 20 24 13C27 7 29 5 31 8C33 11 36 12 40 11C33 15 28 17 24 23C21 29 19 31 17 28C15 25 12 25 8 25Z"
      stroke={colour(:cell)}
      stroke-width="2.5"
    />
    """
  end

  ## ROCK-IT: the colours and the rings of its logo

  @doc "ROCK-IT's logo, with the network of its devices."
  def rockit_hardware(assigns) do
    ~H"""
    <.rockit />
    <g stroke={colour(:rockit_blue)} stroke-width="1.2">
      <path d="M5 28L13 32.5L20 28.5L28.5 33M20 28.5L17 25M33 26L39 31" />
    </g>
    <.ring x={5} y={28} colour={:rockit_green} />
    <.ring x={13} y={32.5} colour={:rockit_blue} />
    <.ring x={20} y={28.5} colour={:rockit_orange} />
    <.ring x={28.5} y={33} colour={:rockit_blue} />
    <.ring x={39} y={31} colour={:rockit_green} />
    """
  end

  @doc "ROCK-IT's logo over the layers of its abstraction."
  def rockit_abstraction_layer(assigns) do
    ~H"""
    <.rockit />
    <path d="M10 30.5L24 35L38 30.5" stroke={colour(:rockit_green)} stroke-width="2" />
    <path d="M10 26.5L24 31L38 26.5" stroke={colour(:rockit_orange)} stroke-width="2" />
    """
  end

  # The lettering, with the traces that leave its O
  defp rockit(assigns) do
    ~H"""
    <g stroke-width="2">
      <path d="M2 23V14H4a2.6 2.6 0 0 1 0 5.2H2M4.5 19.2L6.5 23" />
      <path d="M26.3 15.7a4 4 0 1 0 0 5.6M30 14V23M35 14L30.5 18.7L35 23" />
      <path d="M37.3 18.7H38.2M41 14V23M43.2 14H47M45.1 14V23" />
    </g>
    <circle cx="13" cy="18.5" r="3.8" stroke={colour(:rockit_blue)} stroke-width="2.5" />
    <path
      d="M10.5 11.5V8.5L8.5 6M13 11.5V7.5L16.5 3.5M15.5 11.5V9L21.5 4"
      stroke={colour(:rockit_blue)}
    />
    <.ring x={7.5} y={4.5} r={1.6} colour={:rockit_green} />
    <.ring x={17.5} y={2.5} r={1.6} colour={:rockit_orange} />
    <.ring x={22.8} y={3} r={1.6} colour={:rockit_orange} />
    """
  end

  attr :x, :any, required: true
  attr :y, :any, required: true
  attr :colour, :atom, required: true
  attr :r, :any, default: 2

  # A node of the logo's network
  defp ring(assigns) do
    ~H"""
    <circle cx={@x} cy={@y} r={@r} fill="var(--color-base-100)" stroke={colour(@colour)} />
    """
  end

  @doc "Gas bottles that feed one line."
  def rockit_gas_dosing(assigns) do
    ~H"""
    <path d="M11 9V5H44M24 9V5M37 9V5" />
    <.bottle x={11} colour={:rockit_blue} />
    <.bottle x={24} colour={:rockit_orange} />
    <.bottle x={37} colour={:rockit_green} />
    """
  end

  attr :x, :integer, required: true
  attr :colour, :atom, required: true

  defp bottle(assigns) do
    ~H"""
    <path
      transform={"translate(#{@x} 0)"}
      d="M-1.5 9H1.5V11.5C4 12.5 4.5 14 4.5 16V31a1.5 1.5 0 0 1-1.5 1.5H-3a1.5 1.5 0 0 1-1.5-1.5V16C-4.5 14-4 12.5-1.5 11.5Z"
      fill={colour(@colour)}
      stroke="none"
    />
    """
  end

  @doc "A heated tube with the sample in the gas stream."
  def reactor_cell(assigns) do
    ~H"""
    <path d="M3 18H9M39 18H45M9 12H39V24H9Z" />
    <g fill={colour(:rockit_blue)} stroke="none">
      <circle cx="20" cy="15.5" r="2" />
      <circle cx="20" cy="20.5" r="2" />
      <circle cx="24" cy="18" r="2" />
      <circle cx="28" cy="15.5" r="2" />
      <circle cx="28" cy="20.5" r="2" />
    </g>
    <path
      d="M10 7L13.5 3.5L17 7L20.5 3.5L24 7L27.5 3.5L31 7L34.5 3.5L38 7M10 29L13.5 32.5L17 29L20.5 32.5L24 29L27.5 32.5L31 29L34.5 32.5L38 29"
      stroke={colour(:rockit_orange)}
      stroke-width="2.5"
    />
    """
  end

  @doc "A gas molecule under a magnifier, which is the logo's O."
  def rockit_gas_analysis(assigns) do
    ~H"""
    <path d="M30 24L39 32" stroke-width="4" />
    <circle cx="21" cy="15.5" r="11.5" stroke={colour(:rockit_blue)} stroke-width="3.5" />
    <path d="M16 18L21 13.5L26 18" />
    <circle cx="21" cy="13" r="3" fill={colour(:rockit_orange)} stroke="none" />
    <circle cx="15.8" cy="18" r="2.3" fill={colour(:rockit_green)} stroke="none" />
    <circle cx="26.2" cy="18" r="2.3" fill={colour(:rockit_green)} stroke="none" />
    """
  end

  @doc "`gas_routing/1` as the traces of ROCK-IT's logo."
  def rockit_gas_routing(assigns) do
    ~H"""
    <g stroke={colour(:rockit_blue)} stroke-width="2.5">
      <path d="M4 18H36M14 18L23 7H36M14 18L23 29H36" />
    </g>
    <.ring x={38} y={7} r={3} colour={:rockit_orange} />
    <.ring x={38} y={18} r={3} colour={:rockit_orange} />
    <.ring x={38} y={29} r={3} colour={:rockit_green} />
    """
  end

  @doc "`flow_calibration/1` with the rings of ROCK-IT's logo."
  def rockit_flow_calibration(assigns) do
    ~H"""
    <path d="M8 4V31H42" />
    <path d="M11 28L38 8" stroke={colour(:rockit_blue)} stroke-width="2.5" />
    <g stroke-width="2">
      <.ring x={15} y={21.5} r={2.5} colour={:rockit_green} />
      <.ring x={23} y={22.5} r={2.5} colour={:rockit_orange} />
      <.ring x={28} y={12.5} r={2.5} colour={:rockit_orange} />
      <.ring x={36} y={13} r={2.5} colour={:rockit_green} />
    </g>
    """
  end

  @doc "`valve_manifold/1` with the rings of ROCK-IT's logo."
  def rockit_valve_manifold(assigns) do
    ~H"""
    <path d="M4 32H44M11 32V27M24 32V27M37 32V27M11 14V9M24 14V9M37 14V9" />
    <g fill={colour(:rockit_blue)} stroke={colour(:rockit_blue)}>
      <path d="M6.5 14H15.5L6.5 27H15.5Z" />
      <path d="M19.5 14H28.5L19.5 27H28.5Z" fill="none" />
      <path d="M32.5 14H41.5L32.5 27H41.5Z" />
    </g>
    <g stroke-width="2">
      <.ring x={11} y={6.5} r={2.5} colour={:rockit_green} />
      <.ring x={24} y={6.5} r={2.5} colour={:rockit_orange} />
      <.ring x={37} y={6.5} r={2.5} colour={:rockit_green} />
    </g>
    """
  end

  ## SOTEX: the colours of SoTeXS' logo

  @doc "A hotel with SOTEX as the sign on its roof, and its six cells as windows."
  def battery_hotel(assigns) do
    ~H"""
    <g stroke={colour(:sotexs_red)} stroke-width="2">
      <path d="M10.6 4A2.4 2 0 0 0 8.3 2.5C6.8 2.5 6 3.3 6 4.3C6 7.2 10.6 5.3 10.6 8.2C10.6 9.3 9.7 10 8.3 10A2.5 2 0 0 1 6 8.5" />
      <rect x="12.8" y="2.5" width="4.6" height="7.5" rx="2.3" />
      <path d="M19.6 2.5H24.2M21.9 2.5V10M31 2.5H26.6V10H31M26.6 6.2H30.2" />
    </g>
    <path d="M33.4 2.5L38 10M38 2.5L33.4 10" stroke={colour(:sotexs_orange)} stroke-width="2" />
    <path d="M12 12.5V15M32 12.5V15M4 34H40M7 34V15H37V34M19.5 34V30H24.5V34" />
    <g fill={colour(:cell)} stroke="none">
      <%= for x <- [10.5, 18.5, 26.5], y <- [18, 24] do %>
        <rect x={x} y={y} width="6" height="4" rx="0.8" />
        <rect x={x + 6} y={y + 1.2} width="1" height="1.6" />
      <% end %>
    </g>
    """
  end

  @doc "A cell in its slot, pressed from above and heated from below."
  def battery_hotel_slot(assigns) do
    ~H"""
    <path d="M7 4V32H41V4" />
    <path d="M24 3V9M20.5 6.5L24 10L27.5 6.5" stroke={colour(:pressure)} stroke-width="2.5" />
    <rect x="13" y="14" width="22" height="9" rx="2" fill={colour(:cell)} stroke="none" />
    <path
      d="M12 28.5Q14 26 16 28.5T20 28.5T24 28.5T28 28.5T32 28.5T36 28.5"
      stroke={colour(:temperature)}
      stroke-width="2"
    />
    """
  end
end
