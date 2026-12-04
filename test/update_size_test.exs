defmodule HZB.Systems.UpdateSizeTest do
  @moduledoc """
  A value update re-sends only what changed: every view of the sim nodes
  (`test/fixtures/nodes/`) is rendered through LiveView's diff engine as the
  page renders it, and once more with one value changed. A component between
  a body and its widgets that marks its assigns changed on every render
  (`assign/3`, see `HZB.Systems.View.derive/2`) makes every widget below it
  re-send everything, which this catches.
  """
  use SecantSystems.ViewCase, async: true

  alias Phoenix.LiveView.Diff
  alias SecantServiceWeb.SystemView

  @nodes "test/fixtures/nodes/*.json" |> Path.wildcard() |> Enum.map(&Path.basename(&1, ".json"))

  defmodule Page do
    use Phoenix.Component

    def page(assigns) do
      ~H"""
      <section><.body_of body={@body} sys={@sys} /></section>
      """
    end

    def body_of(assigns) do
      ~H"""
      {@body.(SecantServiceWeb.SystemView.body_assigns(assigns))}
      """
    end
  end

  for name <- Enum.sort(@nodes) do
    @name name
    test "#{name}: one value changing re-sends only that value" do
      node = load_node(@name)

      for entry <- SecantService.Systems.entries(node) do
        {:ok, definition, _match} = match_node_view(node, entry.local_name)
        %SystemView{body: body} = definition.view(entry.version)
        old = node_context(node, entry.local_name)

        for {slot, value} <- numbers(old) |> Enum.take(3) do
          new = %{old | values: Map.put(old.values, slot, value)}
          {first, update} = render_twice(body, old, new)

          assert update < 1_500,
                 "#{entry.local_name}: #{inspect(slot)} changed, #{update} B re-sent " <>
                   "(first render #{first} B)"
        end
      end
    end
  end

  # a few double values the view reads, each with a reading
  defp numbers(sys) do
    for {role, params} <- Enum.sort(sys.reads),
        param <- params,
        %{datainfo: %{"type" => "double"} = info} <-
          [SecantServiceWeb.SystemView.Widgets.parameter(sys, role, param)],
        do: {{role, param}, %{data_report: [12.345, %{t: 2.0}], datainfo: info}}
  end

  defp render_twice(body, old, new) do
    socket = %Phoenix.LiveView.Socket{}

    {first, prints, components} =
      Diff.render(
        socket,
        Page.page(%{__changed__: nil, body: body, sys: old}),
        Diff.new_fingerprints(),
        Diff.new_components()
      )

    # as the page renders: the body again, sys changed with the old kept
    {update, _prints, _components} =
      Diff.render(
        socket,
        Page.page(%{__changed__: %{sys: old, body: true}, body: body, sys: new}),
        prints,
        components
      )

    {byte_size(Jason.encode!(first)), byte_size(Jason.encode!(update))}
  end
end
