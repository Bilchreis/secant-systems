defmodule SecantSystems.ViewCaseTest do
  @moduledoc """
  The test helper itself, against a small view defined here: matching,
  rendering live and historical values, errors and missing roles.
  """
  use SecantSystems.ViewCase, async: true

  defmodule Sample do
    @behaviour SecantServiceWeb.SystemDefinition
    use Phoenix.Component

    import SecantServiceWeb.SystemView.Widgets

    def system, do: "Sample"
    def versions, do: [0]
    def roles(0), do: %{}

    def view(0) do
      %SecantServiceWeb.SystemView{
        required: %{"current" => ["value", "target", "status"]},
        optional: %{"voltage" => ["value"]},
        commands: %{"current" => ["stop"]},
        body: &body/1
      }
    end

    def body(assigns) do
      ~H"""
      <div>
        <.sv_status sys={@sys} role="current" />
        <span id="current"><.sv_value sys={@sys} role="current" param="value" /></span>
        <.sv_input sys={@sys} role="current" param="target" label="Set current" />
        <span id="voltage"><.sv_value sys={@sys} role="voltage" param="value" /></span>
        <.sv_command sys={@sys} role="current" command="stop" />
        <.sv_plot sys={@sys} role="current" />
      </div>
      """
    end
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

  test "renders live values, status and an absent optional role" do
    html =
      render_view(Sample, 0, %{"current" => current()},
        values: %{{"current", "value"} => 1.5, {"current", "status"} => [300, "ramping"]}
      )

    assert html =~ "1.5 A"
    assert html =~ "ramping"
    assert html =~ "Set current"
    assert html =~ "missing"
  end

  test "renders a historical view with an error report" do
    html =
      render_view(Sample, 0, %{"current" => current()},
        mode: :historical,
        values: %{{"current", "value"} => {:error, "HardwareError", "sensor broken"}}
      )

    assert html =~ "HardwareError: sensor broken"
  end

  test "does not match without a required parameter" do
    modules = %{"current" => module("magcur", parameters: %{"value" => double()})}

    assert {:error, [{:missing_parameters, "current", missing}]} =
             match_view(Sample, 0, modules)

    assert Enum.sort(missing) == ["status", "target"]
    assert {:error, [{:missing_role, "current"}]} = match_view(Sample, 0, %{})
  end

  test "reads only what the view declares and the modules have" do
    voltage = module("magvolt", parameters: %{"value" => double(unit: "V"), "extra" => double()})

    assert {:ok, match} = match_view(Sample, 0, %{"current" => current(), "voltage" => voltage})
    assert match.reads["voltage"] == ["value"]
    assert match.commands == %{"current" => ["stop"]}
  end
end
