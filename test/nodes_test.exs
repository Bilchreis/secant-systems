defmodule HZB.Systems.NodesTest do
  @moduledoc """
  Every system the sim nodes of nodebook and ROCK-IT declare
  (`test/fixtures/nodes/`) matches a view of `lib/`, resolved as the service
  resolves it, and renders live and historical without values.
  """
  use SecantSystems.ViewCase, async: true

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
  end
end
