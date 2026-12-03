defmodule SecantSystems.Samples.Sample do
  @moduledoc """
  A small view for the helper's own tests: a current with a status, target and
  stop command, an optional voltage, and a spectrometer whose role gives a plot.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets

  def system, do: "Sample"
  def versions, do: [0, 1]
  def roles(_version), do: %{"spectrum" => SecantSystems.Samples.Spectrum}

  def view(0) do
    %SecantServiceWeb.SystemView{
      required: %{"current" => ["value", "target", "status"]},
      optional: %{"voltage" => ["value"], "spectrum" => ["status"]},
      commands: %{"current" => ["stop"]},
      body: &body/1
    }
  end

  # version 1 is listed but has no view
  def view(1), do: nil

  def body(assigns) do
    ~H"""
    <div>
      <.sv_status sys={@sys} role="current" />
      <span id="current"><.sv_value sys={@sys} role="current" param="value" /></span>
      <.sv_input sys={@sys} role="current" param="target" label="Set current" />
      <span id="voltage"><.sv_value sys={@sys} role="voltage" param="value" /></span>
      <.sv_command sys={@sys} role="current" command="stop" />
      <.sv_plot sys={@sys} role="current" />
      <.sv_plot :if={present?(@sys, "spectrum")} sys={@sys} role="spectrum" />
    </div>
    """
  end
end
