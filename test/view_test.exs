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

  test "an enum reads as the name of its member, nothing without a value" do
    mode = enum(%{"Closed" => 1, "Reactor_line" => 2})
    info = struct_of(%{"experiment" => mode})

    sys = %SecantServiceWeb.SystemView.Context{
      modules: %{"operation" => module("op", parameters: %{"value" => info, "target" => info})},
      reads: %{"operation" => ["value", "target"]},
      values: %{
        {"operation", "value"} => %{
          data_report: [%{"experiment" => 2}, %{t: 1.0}],
          datainfo: info
        }
      }
    }

    assert View.enum_name(sys, "operation", "value", "experiment") == "Reactor_line"
    assert View.enum_name(sys, "operation", "target", "experiment") == nil
    assert View.enum_name(sys, "absent", "value", "experiment") == nil
  end

  test "a drawing scrolls below its least width, and its pipes are thick when open" do
    assigns = %{}

    html =
      Phoenix.LiveViewTest.rendered_to_string(~H"""
      <View.drawing viewbox="0 0 200 100" min_width={900}>
        <path d="M0 50 H200" {View.pipe_style(true)} />
        <path d="M0 80 H200" {View.pipe_style(false, true)} />
        <foreignObject x="10" y="10" width="80" height="30">
          <View.drawing_box title="Device">reading</View.drawing_box>
        </foreignObject>
      </View.drawing>
      """)

    doc = LazyHTML.from_fragment(html)
    svg = LazyHTML.query(doc, ~s(div.overflow-x-auto > svg[viewBox="0 0 200 100"]))
    assert LazyHTML.attribute(svg, "style") == ["min-width: 900px; width: 100%;"]

    assert [open, closed] = svg |> LazyHTML.query("path") |> Enum.to_list()
    assert LazyHTML.attribute(open, "stroke-width") == ["5"]
    assert LazyHTML.attribute(open, "stroke-dasharray") == []
    assert LazyHTML.attribute(closed, "stroke-width") == ["2"]
    assert LazyHTML.attribute(closed, "stroke-dasharray") == ["6 4"]
    assert svg |> LazyHTML.query("foreignObject .hzb-box") |> LazyHTML.text() =~ "Device"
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
