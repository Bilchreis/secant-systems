defmodule HZB.Systems.Thumbnail do
  @moduledoc """
  The small drawings that stand for the systems of this repository where they
  are listed: what the callback `thumbnail` of a definition returns.

  Each is a function component of the shapes on a view box of `0 0 48 36`,
  drawn as outlines in the colour of the text; `sv-thumb-fill` fills what the
  system is about in the accent colour, `sv-thumb-soft` tints it. They are
  seen at 48 × 36 pixels, so: a few large shapes, nothing thinner than the
  line and no text.
  """
  use Phoenix.Component

  @doc "A rack of six slots, one with a cell in it."
  def hotel(assigns) do
    ~H"""
    <rect x="8" y="4" width="32" height="28" rx="3" />
    <path d="M8 18H40M18.7 4V32M29.3 4V32" />
    <rect x="21.5" y="8" width="5" height="6.5" rx="1" class="sv-thumb-fill" />
    <rect x="11" y="22" width="5" height="6.5" rx="1" class="sv-thumb-fill" />
    <rect x="32.2" y="22" width="5" height="6.5" rx="1" class="sv-thumb-fill" />
    """
  end

  @doc "A battery cell between its two contacts."
  def slot(assigns) do
    ~H"""
    <rect x="15" y="9" width="18" height="22" rx="3" class="sv-thumb-soft" />
    <path d="M21 9V5.5H27V9M7 16V24M7 20H15M41 16V24M41 20H33" />
    <path d="M25.5 13L20.5 21H24L22.5 27L27.5 19H24Z" class="sv-thumb-fill" />
    """
  end

  @doc "The setup's piping: supplies, the cell and an outlet."
  def piping(assigns) do
    ~H"""
    <circle cx="7" cy="8" r="3" />
    <circle cx="7" cy="28" r="3" />
    <path d="M10 8H16V18H19M10 28H16V18M31 18H38" />
    <rect x="19" y="11" width="12" height="14" rx="2.5" class="sv-thumb-soft" />
    <circle cx="25" cy="18" r="2.5" class="sv-thumb-fill" />
    <rect x="38" y="13" width="6" height="10" rx="1.5" />
    """
  end

  @doc "Layers, one on top of the other."
  def layers(assigns) do
    ~H"""
    <path d="M24 4L41 11.5L24 19L7 11.5Z" class="sv-thumb-soft" />
    <path d="M7 18L24 25.5L41 18M7 24.5L24 32L41 24.5" />
    """
  end

  @doc "Several gases joined into one flow."
  def dosing(assigns) do
    ~H"""
    <path d="M5 7H16C22 7 22 18 28 18H43M5 18H28M5 29H16C22 29 22 18 28 18" />
    <circle cx="11" cy="7" r="3" class="sv-thumb-fill" />
    <circle cx="11" cy="18" r="3" class="sv-thumb-fill" />
    <circle cx="11" cy="29" r="3" class="sv-thumb-fill" />
    <path d="M39 14L43 18L39 22" />
    """
  end

  @doc "The peaks of an analysis."
  def peaks(assigns) do
    ~H"""
    <path
      d="M7 29H11C14 29 14 15 16 15S18 29 21 29C24 29 24 6 27 6S30 29 33 29C35 29 35 21 37 21S39 29 41 29"
      class="sv-thumb-soft"
    />
    <path d="M6 4V32H43" />
    """
  end

  @doc "The lines of a mass spectrum."
  def spectrum(assigns) do
    ~H"""
    <path d="M6 4V32H43" />
    <rect x="11" y="20" width="3" height="10.5" class="sv-thumb-fill" />
    <rect x="18" y="7" width="3" height="23.5" class="sv-thumb-fill" />
    <rect x="25" y="24" width="3" height="6.5" class="sv-thumb-fill" />
    <rect x="32" y="14" width="3" height="16.5" class="sv-thumb-fill" />
    """
  end

  @doc "The dips of an absorption spectrum."
  def absorption(assigns) do
    ~H"""
    <path d="M6 4V32H43" />
    <path d="M9 9H14C16 9 16 26 18 26S20 9 23 9H26C28 9 28 18 30 18S32 9 34 9H42" />
    <circle cx="18" cy="26" r="2.5" class="sv-thumb-fill" />
    """
  end

  @doc "A heated flow cell."
  def reactor(assigns) do
    ~H"""
    <rect x="13" y="7" width="22" height="16" rx="3" class="sv-thumb-soft" />
    <path d="M4 15H13M35 15H44" />
    <circle cx="24" cy="15" r="3.5" class="sv-thumb-fill" />
    <path d="M15 31C15 28.5 18 29.5 18 27M23 31C23 28.5 26 29.5 26 27M31 31C31 28.5 34 29.5 34 27" />
    """
  end

  @doc "A magazine of samples and the one that is taken."
  def changer(assigns) do
    ~H"""
    <circle cx="24" cy="18" r="14" />
    <circle cx="24" cy="18" r="2" />
    <circle cx="24" cy="9" r="3" class="sv-thumb-fill" />
    <circle cx="32" cy="14" r="2.5" />
    <circle cx="30" cy="25" r="2.5" />
    <circle cx="18" cy="25" r="2.5" />
    <circle cx="16" cy="14" r="2.5" />
    """
  end

  @doc "A valve between two pipes."
  def valve(assigns) do
    ~H"""
    <path d="M14 13L34 27V13L14 27Z" class="sv-thumb-soft" />
    <path d="M4 20H14M34 20H44M24 20V8M18 8H30" />
    """
  end

  @doc "One way that parts into two."
  def routing(assigns) do
    ~H"""
    <path d="M5 18H20L28 8H42M20 18L28 28H42" />
    <circle cx="20" cy="18" r="4" class="sv-thumb-fill" />
    <path d="M38 4L42 8L38 12M38 24L42 28L38 32" />
    """
  end

  @doc "A flow through a pipe with a controller on it."
  def flow(assigns) do
    ~H"""
    <rect x="14" y="6" width="20" height="14" rx="2.5" class="sv-thumb-soft" />
    <path d="M4 27H44M20 20V27M28 20V27M39 23L43.5 27L39 31" />
    <circle cx="24" cy="13" r="2.5" class="sv-thumb-fill" />
    """
  end

  @doc "A measured flow against a reference."
  def calibration(assigns) do
    ~H"""
    <path d="M6 4V32H43M9 29L40 7" />
    <circle cx="16" cy="25" r="2.5" class="sv-thumb-fill" />
    <circle cx="25" cy="16.5" r="2.5" class="sv-thumb-fill" />
    <circle cx="34" cy="12.5" r="2.5" class="sv-thumb-fill" />
    """
  end

  @doc "The parts of a mixture."
  def mixture(assigns) do
    ~H"""
    <circle cx="24" cy="18" r="14" />
    <path d="M24 18V4A14 14 0 0 1 36.1 25Z" class="sv-thumb-fill" />
    <path d="M24 18L11.9 25" />
    """
  end

  @doc "A thermometer."
  def thermometer(assigns) do
    ~H"""
    <path d="M20 21V7.5A4 4 0 0 1 28 7.5V21A6.5 6.5 0 1 1 20 21Z" />
    <circle cx="24" cy="26" r="3.5" class="sv-thumb-fill" />
    <path d="M24 26V13M33 8H37M33 13H37M33 18H37" />
    """
  end

  @doc "A pressure gauge."
  def gauge(assigns) do
    ~H"""
    <circle cx="24" cy="16" r="12" class="sv-thumb-soft" />
    <path d="M24 28V33M18 33H30M24 16L30 10" />
    <circle cx="24" cy="16" r="2.5" class="sv-thumb-fill" />
    """
  end

  @doc "A voltammogram."
  def voltammogram(assigns) do
    ~H"""
    <path d="M6 4V32H43" />
    <path
      d="M11 24C20 24 22 21 25 10C27 5 30 9 38 9C30 14 29 16 26 25C23 31 20 25 11 24Z"
      class="sv-thumb-soft"
    />
    """
  end
end
