defmodule SecantSystems.LibRulesTest do
  @moduledoc """
  What the service cannot run from its definitions directory, caught in the
  sources of `lib/`: protocol implementations (the release consolidates its
  protocols, so they have no effect there) and `Mix` (not in a release).
  A breakpoint (`md:grid-cols-2`) sees the window, not the width the service
  lays a page out at, and Tailwind does not scan `lib/`.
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

    test "#{path} has no breakpoint classes" do
      assert breakpoints(File.read!(@path)) == []
    end
  end

  test "breakpoint classes are found, keywords are not" do
    assert breakpoints(~s(class="grid md:grid-cols-2 max-lg:hidden")) == ~w(md:g max-lg:h)
    assert breakpoints("min-[900px]:flex max-[640px]:hidden") == ~w(min-[900px]:f max-[640px]:h)
    assert breakpoints("[sm: 1, md: :a, lg: x]") == []
  end

  defp breakpoints(source) do
    ~r/(?<![\w-])(?:(?:min-|max-)?(?:sm|md|lg|xl|2xl)|(?:min|max)-\[[^\]\s]+\]):[a-z\[-]/
    |> Regex.scan(source)
    |> List.flatten()
  end
end
