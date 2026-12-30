defmodule HZB.Systems.LogoTest do
  @moduledoc """
  Every system has a logo of its own that the service can draw in its lists
  (`thumbnail/1`).
  """
  use ExUnit.Case, async: true

  @definitions for path <- Path.wildcard("lib/**/*.ex"),
                   source = File.read!(path),
                   source =~ "@behaviour SecantServiceWeb.SystemDefinition",
                   [_, name] = Regex.run(~r/defmodule ([\w.]+)/, source),
                   do: Module.concat([name])

  for definition <- @definitions do
    test "#{inspect(definition)} has a logo" do
      for version <- unquote(definition).versions() do
        logo = draw(unquote(definition), version)
        shapes = LazyHTML.from_fragment("<svg>#{logo}</svg>")

        assert LazyHTML.query(shapes, "path, circle, ellipse, rect") |> Enum.any?()
        # a logo is on a page more than once
        assert LazyHTML.query(shapes, "[id]") |> Enum.empty?()
      end
    end
  end

  test "no two systems have the same logo" do
    logos = for definition <- @definitions, do: draw(definition, 0)
    assert length(logos) > 1
    assert logos == Enum.uniq(logos)
  end

  # as the service calls it: a function component without assigns
  defp draw(definition, version) do
    definition.thumbnail(version).(%{__changed__: nil})
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end
end
