defmodule HZB.Systems.GasChromatograph do
  @moduledoc """
  nodebook's `GasChromatograph:0`: a (micro) gas chromatograph whose
  acquisition (`concentration`) yields one concentration per compound of
  `_peak_list` per run.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, field: 1, reads?: 3, runs?: 3, status: 1]

  alias HZB.Systems.{Compounds, View}

  def system, do: "GasChromatograph"
  def versions, do: [0]
  def roles(0), do: %{"concentration" => HZB.Systems.GasChromatograph.Concentration}
  def thumbnail(0), do: &HZB.Systems.Logo.gas_chromatograph/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"concentration" => ~w(value status)},
      optional: %{"concentration" => ~w(_peak_list _run_number mode)},
      commands: %{"concentration" => ~w(go hold stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Gas chromatograph"
  attr :plot, :boolean, default: true

  @doc "The gas chromatograph at `at` as a section."
  def panel(assigns) do
    assigns =
      View.derive(assigns, fn assigns -> %{role: View.role(assigns.at, "concentration")} end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@role} />
        <.sv_command
          :for={command <- ~w(go hold stop)}
          :if={runs?(@sys, @role, command)}
          sys={@sys}
          role={@role}
          command={command}
        />
      </:actions>
      <.field :if={reads?(@sys, @role, "_run_number")} label="Run">
        <.sv_value sys={@sys} role={@role} param="_run_number" />
      </.field>
      <.field :if={reads?(@sys, @role, "mode")} label="Mode">
        <.sv_choice sys={@sys} role={@role} param="mode" />
      </.field>
      <Compounds.table
        :if={reads?(@sys, @role, "_peak_list")}
        sys={@sys}
        role={@role}
        names="_peak_list"
      />
      <.sv_plot :if={@plot} sys={@sys} role={@role} height={200} />
    </.section>
    """
  end
end
