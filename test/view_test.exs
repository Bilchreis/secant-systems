defmodule HZB.Systems.ViewTest do
  @moduledoc "The readout of `HZB.Systems.View`: fixed decimals, units, blanks."
  use SecantSystems.ViewCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias HZB.Systems.View

  test "numbers keep their decimals, large and small ones switch to exponents" do
    assert View.format_number(60.107241, 1) == "60.1"
    assert View.format_number(0.0, 1) == "0.0"
    assert View.format_number(1.0, 3) == "1.000"
    assert View.format_number(5.0e-7, 2) == "5.00e-7"
    assert View.format_number(42, 2) == "42"
    # no decimals asked for, an exponent still has one
    assert View.format_number(123_456.0, 0) == "1.2e+5"
    assert View.format_number(5.0e-7, 1) == "5.0e-7"
  end

  test "a readout shows the unit and keeps its width" do
    sys =
      view_context(SecantSystems.Samples.Sample, 0, %{"current" => current()},
        values: %{{"current", "value"} => 12.3456}
      )

    html = render_component(&View.readout/1, sys: sys, role: "current", param: "value", digits: 1)
    assert html =~ "12.3 A"
    assert html =~ "min-width: 10ch"
  end

  test "a readout and an sv_value of one target have ids of their own" do
    sys =
      view_context(SecantSystems.Samples.Sample, 0, %{"current" => current()},
        values: %{{"current", "value"} => 12.3456}
      )

    assigns = %{sys: sys}

    html =
      Phoenix.LiveViewTest.rendered_to_string(~H"""
      <View.readout sys={@sys} role="current" param="value" />
      <SecantServiceWeb.SystemView.Widgets.sv_value sys={@sys} role="current" param="value" />
      """)

    ids = Regex.scan(~r/id="([^"]+)"/, html, capture: :all_but_first)
    assert length(ids) == 2
    assert ids == Enum.uniq(ids)
  end

  test "an empty string shows as blank" do
    sys = %SecantServiceWeb.SystemView.Context{
      modules: %{"pos" => module("pos", parameters: %{"value" => string()})},
      reads: %{"pos" => ["value"]},
      values: %{{"pos", "value"} => %{data_report: ["", %{t: 1.0}], datainfo: string()}}
    }

    html =
      render_component(&View.readout/1,
        sys: sys,
        role: "pos",
        param: "value",
        blank: "empty slot"
      )

    assert html =~ "empty slot"
  end

  test "every body floats the widgets' feedback, with the kit's class" do
    node = load_node("rockit_reactor_cell")
    html = render_node_view(node, "reactor_cell_system")
    assert html =~ ~s(class="hzb-view sv-float-feedback")
    refute html =~ "<style"
  end

  defp current do
    module("magcur",
      parameters: %{
        "value" => double(unit: "A"),
        "target" => double(unit: "A", readonly: false),
        "status" => status()
      },
      commands: ["stop"]
    )
  end
end
