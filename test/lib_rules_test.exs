defmodule SecantSystems.LibRulesTest do
  @moduledoc """
  What the service cannot run from its definitions directory, caught in the
  sources of `lib/`: protocol implementations (the release consolidates its
  protocols, so they have no effect there) and `Mix` (not in a release).
  Calls to modules the service lacks are caught by compiling in prod, see
  `mix precommit`.
  """
  use ExUnit.Case, async: true

  @sources Path.wildcard("lib/**/*.ex")

  for path <- @sources do
    @path path
    test "#{path} implements no protocol and calls no Mix" do
      ast = @path |> File.read!() |> Code.string_to_quoted!()

      {_, found} =
        Macro.prewalk(ast, [], fn
          {:defimpl, meta, _} = node, acc -> {node, [{:defimpl, meta[:line]} | acc]}
          {:__aliases__, meta, [:Mix | _]} = node, acc -> {node, [{:mix, meta[:line]} | acc]}
          node, acc -> {node, acc}
        end)

      assert found == [], "#{@path}: #{inspect(Enum.reverse(found))}"
    end
  end
end
