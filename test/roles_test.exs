defmodule HZB.Systems.RolesTest do
  @moduledoc """
  The roles of `lib/` (dashboard cards and module plots) against the modules
  the sim nodes bind to them (`test/fixtures/nodes/`): each bound module has
  the role's required parameters, everything its card shows and every
  parameter its plot draws.
  """
  use SecantSystems.ViewCase, async: true

  alias SecantService.PlotDB.{ArrayPlot, LabelSource, LinesPlot}

  @nodes "test/fixtures/nodes/*.json" |> Path.wildcard() |> Enum.map(&Path.basename(&1, ".json"))

  defp bound_roles do
    for name <- @nodes,
        node = load_node(name),
        modules = Map.new(node.modules, &{&1.name, &1}),
        entry <- SecantService.Systems.entries(node),
        definition <- definitions(),
        definition.system() == entry.system and entry.version in definition.versions(),
        {role, role_module} <- definition.roles(entry.version),
        {^role, module_name} <- entry.roles,
        module = Map.get(modules, module_name),
        module != nil,
        do: {"#{name}/#{entry.local_name}.#{role}", role_module, module}
  end

  test "the sim nodes bind modules to the roles with cards or plots" do
    roles = bound_roles() |> Enum.map(&elem(&1, 1)) |> Enum.uniq()
    assert HZB.Systems.MassFlowController.Flow in roles
    assert HZB.Systems.MassSpectrometer.Spectrum in roles
  end

  test "each bound module has what its role requires, shows and plots" do
    for {where, role_module, module} <- bound_roles() do
      params = MapSet.new(module.parameters, & &1.name)

      for p <- role_module.required_parameters(),
          do: assert(p in params, "#{where}: requires #{p}")

      case role_module.card() do
        %{shown_parameters: shown} ->
          missing = Enum.reject(shown, &(&1 in params))
          # a card shows only what the module has; extra names are fine but
          # must at least exist on the sims they were written for
          assert missing == [], "#{where}: card shows #{inspect(missing)}"

        nil ->
          :ok
      end

      for p <- plot_params(role_module.plot()),
          do: assert(p in params, "#{where}: plot draws #{p}")
    end
  end

  defp plot_params(%LinesPlot{traces: traces}) do
    Enum.flat_map(traces, fn trace ->
      [trace.param | label_params(trace.label)]
    end)
  end

  defp plot_params(%ArrayPlot{labels: labels}), do: ["value" | label_params(labels)]
  defp plot_params(nil), do: []

  defp label_params(%LabelSource{param: p}) when is_binary(p), do: [p]
  defp label_params(_), do: []
end
