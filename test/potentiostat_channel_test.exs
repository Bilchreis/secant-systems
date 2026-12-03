defmodule HZB.Systems.PotentiostatChannelTest do
  @moduledoc """
  The view of nodebook's `PotentiostatChannel`, against sample modules built
  from its schema: no node declares the system yet.
  """
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.PotentiostatChannel

  defp channel(unit),
    do: module("ch", parameters: %{"value" => double(unit: unit), "status" => status()})

  defp modules do
    %{
      "queue" =>
        module("queue",
          parameters: %{
            "status" => status(),
            "_queue" => string(),
            "_queue_length" => int(),
            "_current_technique" => string()
          },
          commands: %{
            "go" => nil,
            "stop" => nil,
            "_clear" => nil,
            "_submit" => struct_of(%{"items" => string(), "position" => int()})
          }
        ),
      "t" => channel("s"),
      "potential" => channel("V"),
      "current" => channel("A"),
      "cycle" => module("cycle", parameters: %{"value" => int(), "status" => status()}),
      "sequence" => module("sequence", parameters: %{"value" => int(), "status" => status()}),
      "potential_monitor" => module("pm", parameters: %{"value" => double(unit: "V")}),
      "current_monitor" => module("cm", parameters: %{"value" => double(unit: "A")})
    }
  end

  test "shows the queue and the cell, live and recorded" do
    values = %{
      {"queue", "_queue_length"} => 2,
      {"queue", "_current_technique"} => "CV",
      {"potential_monitor", "value"} => 0.45
    }

    for mode <- [:live, :historical] do
      html = render_view(PotentiostatChannel, 0, modules(), values: values, mode: mode)
      assert html =~ "CV"
      assert html =~ "0.4500 V"
      assert html =~ "Submit"
      assert html =~ "Pending items"
    end
  end

  test "leaves out the optional frequency" do
    html = render_view(PotentiostatChannel, 0, modules())
    refute html =~ "Frequency"
    refute html =~ ~r/>\s*missing\s*</
  end

  test "needs both monitors" do
    assert {:error, [{:missing_role, "current_monitor"}]} =
             match_view(PotentiostatChannel, 0, Map.delete(modules(), "current_monitor"))
  end
end
