defmodule HZB.Systems.RockitGasRouting do
  @moduledoc """
  ROCK-IT's `RockitGasRouting:0`: nodebook's `GasRouting` with the domains
  of the ROCK-IT piping fixed. The modes of each domain follow the module's
  datainfo.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  alias HZB.Systems.{GasRouting, View}

  @domains ~w(gas_source_selection experiment dilution_ftir dilution_ms_sample_chg
              exhaust_and_analytics setup_commissioning)

  def system, do: "RockitGasRouting"
  def versions, do: [0]
  def roles(0), do: %{}
  def thumbnail(0), do: &HZB.Systems.Logo.rockit_gas_routing/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "The domains, in the order shown."
  def domains, do: @domains

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at), do: GasRouting.declarations(at)

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil

  @doc "The operation modes at `at`."
  def panel(assigns) do
    assigns = View.derive(assigns, fn _assigns -> %{domains: @domains} end)

    ~H"""
    <GasRouting.panel sys={@sys} at={@at} title="Gas operation" domains={@domains} />
    """
  end
end
