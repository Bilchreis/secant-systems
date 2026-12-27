defmodule SecantSystems.ViewCaseTest do
  @moduledoc """
  The test helper itself, against `SecantSystems.Samples.Sample`: matching,
  rendering live and historical values, errors, role plots and missing roles.
  """
  use SecantSystems.ViewCase, async: true

  alias SecantService.PlotDB.ArrayPlot
  alias SecantSystems.Samples.{NoView, Sample}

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

  defp spectrometer(params \\ ["intensity", "_mass"]) do
    all = %{
      "intensity" => array_of(double(), maxlen: 1000),
      "_mass" => array_of(double(), maxlen: 1000),
      "status" => status()
    }

    module("ms1", parameters: Map.take(all, ["status" | params]))
  end

  test "a page without a grid, a panel or a fitted drawing is refused" do
    page = fn content -> ~s(<section id="p" class="sv-body" hidden>#{content}</section>) end
    laid_out = page.(~s(<div class="sv-grid"></div>))
    assert check_layout!(laid_out) == :ok
    assert check_layout!(page.(~s(<div class="sv-fit"></div>))) == :ok

    assert_raise ExUnit.AssertionError, ~r/fitted drawing/, fn ->
      check_layout!(laid_out <> page.("<p>1 K</p>"))
    end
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

  test "an error after a reading keeps the reading next to the error" do
    sys =
      view_context(Sample, 0, %{"current" => current()},
        values: %{{"current", "value"} => {:error, "HardwareError", "sensor broken", 1.5}}
      )

    assert %{data_report: [1.5, _], error_report: ["HardwareError" | _]} =
             sys.values[{"current", "value"}]
  end

  test "does not match without a required parameter, a view or the version" do
    modules = %{"current" => module("magcur", parameters: %{"value" => double()})}

    assert {:error, [{:missing_parameters, "current", missing}]} =
             match_view(Sample, 0, modules)

    assert Enum.sort(missing) == ["status", "target"]
    assert {:error, [{:missing_role, "current"}]} = match_view(Sample, 0, %{})
    assert {:error, :no_view} = match_view(Sample, 1, %{"current" => current()})
    assert {:error, :version_not_handled} = match_view(Sample, 7, %{"current" => current()})
    assert {:error, :no_view} = match_view(NoView, 0, %{})
  end

  test "reads only what the view declares and the modules have" do
    voltage = module("magvolt", parameters: %{"value" => double(unit: "V"), "extra" => double()})

    assert {:ok, match} = match_view(Sample, 0, %{"current" => current(), "voltage" => voltage})
    assert match.reads["voltage"] == ["value"]
    assert match.commands == %{"current" => ["stop"]}
  end

  test "refuses values for parameters the view does not read" do
    voltage = module("magvolt", parameters: %{"value" => double(), "extra" => double()})
    modules = %{"current" => current(), "voltage" => voltage}

    assert_raise ExUnit.AssertionError, ~r/voltage.extra/, fn ->
      view_context(Sample, 0, modules, values: %{{"voltage", "extra"} => 1.0})
    end
  end

  test "takes a role's plot from its role definition when the module has its parameters" do
    with_plot = %{"current" => current(), "spectrum" => spectrometer()}
    assert %ArrayPlot{} = view_context(Sample, 0, with_plot).plots["spectrum"]
    assert view_context(Sample, 0, with_plot).plots["current"] == nil

    without = %{"current" => current(), "spectrum" => spectrometer(["intensity"])}
    assert view_context(Sample, 0, without).plots["spectrum"] == nil

    overridden = view_context(Sample, 0, without, plots: %{"spectrum" => :mine})
    assert overridden.plots["spectrum"] == :mine
  end
end
