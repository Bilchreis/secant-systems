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

      # not a system of which the setup has no part (NodesTest)
      for %{roles: [_ | _]} = entry <- SecantService.Systems.entries(node) do
        {:ok, definition, _match} = match_node_view(node, entry.local_name)
        %SystemView{body: body} = definition.view(entry.version)
        old = node_context(node, entry.local_name)

        changes = changes(old)
        assert changes != [], "#{entry.local_name}: reads nothing"

        for {slot, value} <- Enum.take(changes, 3) do
          new = %{old | values: Map.put(old.values, slot, value)}
          {first, update} = render_twice(body, old, new)

          assert update < budget(entry.system),
                 "#{entry.local_name}: #{inspect(slot)} changed, #{update} B re-sent " <>
                   "(first render #{first} B)"
        end
      end
    end
  end

  test "potentiostat channel: a reading re-sends nothing of the queue editor" do
    alias HZB.Systems.PotentiostatChannel
    alias SecantSystems.Samples.Potentiostat

    queue = Potentiostat.queue([{"a", "CV", "running"}, {"b", "CA", "queued"}])

    for schema <- [Potentiostat.schema(), "{}"] do
      old =
        view_context(PotentiostatChannel, 0, Potentiostat.modules(),
          values: %{{"queue", "_item_schema"} => schema, {"queue", "_queue"} => queue}
        )

      %SystemView{body: body} = PotentiostatChannel.view(0)

      info =
        SecantServiceWeb.SystemView.Widgets.parameter(old, "potential_monitor", "value").datainfo

      new = %{old | values: Map.put(old.values, {"potential_monitor", "value"}, number(info))}

      {first, update} = render_twice(body, old, new)
      assert first > 2_000
      # the reading with its time and freshness marks, far below the editor's size
      assert update < 600, "#{update} B re-sent (first render #{first} B)"
    end
  end

  # the bytes one value change may re-send. A loop that reads `@sys` re-sends
  # its loop-variable parts on every update (a few bytes per row; the ROCK-IT
  # drawing's MFC boxes, their places and titles); a panel re-sent whole
  # costs kilobytes.
  defp budget("RockitHardware"), do: 1_500
  defp budget(_system), do: 1_000

  # new readings of what the view reads: a number for each double, else an
  # error the node reports of a parameter that is not a struct or array
  defp changes(sys) do
    slots =
      for {role, params} <- Enum.sort(sys.reads),
          param <- params,
          %{datainfo: info} <- [SecantServiceWeb.SystemView.Widgets.parameter(sys, role, param)],
          do: {{role, param}, info}

    case for({slot, %{"type" => "double"} = info} <- slots, do: {slot, number(info)}) do
      # an error of a struct or array is every member's: not a single change
      [] ->
        for {slot, %{"type" => type} = info} <- slots,
            type not in ~w(struct array),
            do: {slot, error(info)}

      numbers ->
        numbers
    end
  end

  defp number(info), do: %{data_report: [12.345, %{t: 2.0}], datainfo: info}
  defp error(info), do: %{error_report: ["HardwareError", "broken", %{t: 2.0}], datainfo: info}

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
