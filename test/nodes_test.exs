defmodule HZB.Systems.NodesTest do
  @moduledoc """
  Every system the sim nodes of nodebook and ROCK-IT declare
  (`test/fixtures/nodes/`) matches a view of `lib/`, resolved as the service
  resolves it, and renders live and historical without values. In a view
  with pages, each module's status belongs to one of them.
  """
  use SecantSystems.ViewCase, async: true

  alias SecantServiceWeb.SystemView.Pages

  @nodes "test/fixtures/nodes/*.json" |> Path.wildcard() |> Enum.map(&Path.basename(&1, ".json"))

  for name <- Enum.sort(@nodes) do
    @name name
    test "#{name}: every system has a view that matches and renders" do
      node = load_node(@name)
      # a system of which the setup has no part, e.g. the gas analysis without
      # any analyzer, has nothing to view
      entries = node |> SecantService.Systems.entries() |> Enum.reject(&(&1.roles == []))
      assert entries != []

      for entry <- entries do
        assert {:ok, _definition, _match} = match_node_view(node, entry.local_name),
               "#{entry.local_name} (#{entry.system})"

        for mode <- [:live, :historical] do
          html = render_node_view(node, entry.local_name, mode: mode)

          refute html =~ ~r/>\s*missing\s*</,
                 "#{entry.local_name} (#{entry.system}, #{mode}) shows a missing widget"
        end
      end
    end

    test "#{name}: a fault marks a tab of every view with pages" do
      node = load_node(@name)

      for %{roles: [_ | _]} = entry <- SecantService.Systems.entries(node) do
        {:ok, definition, _match} = match_node_view(node, entry.local_name)
        view = definition.view(entry.version)
        sys = node_context(node, entry.local_name)

        for {role, params} <- sys.reads, view.pages != [], "status" in params do
          fault = %{stat_color: :error, stat_string: "broken"}
          faults = Pages.faults(Pages.of(view), %{sys | values: %{{role, "status"} => fault}})
          assert map_size(faults) == 1, "#{entry.local_name}: #{role} marks #{inspect(faults)}"
        end
      end
    end
  end
end
