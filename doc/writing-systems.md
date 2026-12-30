# Writing systems

This guide walks through adding a SECoP system to this repository: from the
schema a node declares to a definition with a view that is tested, checked
and loaded by a running service.

The contracts themselves are documented in secant-service:

  * [System definitions](https://bilchreis.github.io/secant-service/system-definitions.html):
    what a definition is, and how the service loads a directory of them;
  * [System views](https://bilchreis.github.io/secant-service/system-views.html):
    views, role paths, the widgets and the historical view.

## 1. Start from the schema

A node declares its systems in the `systems` node property: each entry names a
schema (`"FlowController:1"`) and binds its roles to modules, or to other
entries for subsystems. The schemas live with the nodes that implement them,
in the [schema YAML format](https://sampleenvironment.github.io/secop-site/specification/schemata.html).

From the schema, note:

  * the system name and version: they are `system/0` and `versions/0`;
  * the roles (the schema's *parts*), which are modules or subsystems, and
    which are optional;
  * for each role, the interface class and the parameters and commands you
    want to show or use. Parameters a schema adds carry a leading `_`
    (`_gastype`), as frappy exports them.

## 2. Write the definition

One file per schema under `lib/`, named after the system, in the
`HZB.Systems` namespace:

```elixir
# lib/flow_controller.ex
defmodule HZB.Systems.FlowController do
  @moduledoc "A flow controller: one Drivable flow module."
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Layout
  import SecantServiceWeb.SystemView.Widgets

  def system, do: "FlowController"
  def versions, do: [1]
  def roles(1), do: %{}

  def view(1) do
    %SecantServiceWeb.SystemView{
      required: %{"flow" => ["value", "target", "status"]},
      optional: %{"flow" => ["_gastype"]},
      commands: %{"flow" => ["stop"]},
      body: &body/1
    }
  end

  def body(assigns) do
    ~H"""
    <.sv_panel title="Flow">
      <:actions>
        <.sv_status sys={@sys} role="flow" />
        <.sv_command sys={@sys} role="flow" command="stop" />
      </:actions>
      <span class="text-2xl"><.sv_value sys={@sys} role="flow" param="value" /></span>
      <.sv_input sys={@sys} role="flow" param="target" label="Set flow" />
      <.sv_plot sys={@sys} role="flow" />
    </.sv_panel>
    """
  end
end
```

(`FlowController` is a made-up schema; the definitions in `lib/` are the
real ones.)

`roles/1` can also give each role a dashboard card and a module plot
(`SecantServiceWeb.SystemRole`); `view/1` is optional. A definition may give
either, or both.

### Systems of systems

A system whose roles are subsystems (a reactor cell made of a temperature
controller and pressure sensors) reaches their modules by role paths:
`"heating.temperature"` is role `temperature` of the subsystem in role
`heating`. The definitions here are written so that such systems reuse the
views of their parts: each device definition has

  * `declarations(at)`, what its panel reads and runs, with every role path
    under the subsystem path `at` (nil for the device's own view), and
  * `panel/1`, a component taking `sys` and `at`.

A system of systems merges its parts' declarations and renders their panels:

```elixir
def view(0) do
  View.view(
    View.merge([
      TemperatureController.declarations("heating"),
      PressureSensor.declarations("inlet_pressure")
    ]),
    &body/1
  )
end

def body(assigns) do
  ~H"""
  <View.grid>
    <TemperatureController.panel sys={@sys} at="heating" />
    <PressureSensor.panel sys={@sys} at="inlet_pressure" />
  </View.grid>
  """
end
```

`HZB.Systems.View` has these helpers and the layout components: `section`,
`grid` and `stack` are `sv_panel`, `sv_grid` and `sv_stack` of
`SecantServiceWeb.SystemView.Layout`, and `field` is a labelled line. What can
grow goes into `sv_scroll`. `HZB.Systems.ReactorCell` and
`HZB.Systems.RockitGasDosing` are complete examples.

### Make it look like the others

The service fits every page to the window, without scrolling, and fills it.
Follow the checklist under *Designing a view* in the
[system views guide](https://bilchreis.github.io/secant-service/system-views.html#designing-a-view).
The tests refuse breakpoint classes in `lib/`, and pages that have neither a
grid, a panel nor a fitted drawing.

### What `lib/` may use

The service compiles `lib/` on its own, without this mix project. Code there
may use other files in `lib/` and secant-service's modules, and nothing else:

  * nothing from `test/`, no test-only dependencies, no `Mix`;
  * no protocol implementations (`defimpl`): the service's release
    consolidates its protocols, so they have no effect there;
  * no application module, supervised processes, Ash resources or
    migrations;
  * for styling, only classes secant-service already uses, inline styles,
    the theme's CSS variables and `sv-shape`: Tailwind does not scan this
    repository.

`mix precommit` catches most of this: it compiles in prod (without
`test/support` and test-only dependencies), and `test/lib_rules_test.exs`
refuses `defimpl` and `Mix` in `lib/`.

### Keep views fast

  * Don't declare long arrays (spectra) in a view: the historical view reads
    every declared parameter whole at every chosen time. Show them with
    `sv_plot`, which loads the role plot's own parameters.
  * Pass `@sys` to widgets rather than reading it in the body: a value update
    then re-sends only the widgets whose values changed.

## 3. Test the view

Every view gets a test with `SecantSystems.ViewCase`. Describe the modules a
node would bind, keyed by role path, and render the body:

```elixir
# test/flow_controller_test.exs
defmodule HZB.Systems.FlowControllerTest do
  use SecantSystems.ViewCase, async: true

  alias HZB.Systems.FlowController

  defp flow do
    module("mfc1",
      parameters: %{
        "value" => double(unit: "ml/min"),
        "target" => double(unit: "ml/min", readonly: false),
        "status" => status()
      },
      commands: ["stop"]
    )
  end

  test "live" do
    html =
      render_view(FlowController, 1, %{"flow" => flow()},
        values: %{{"flow", "value"} => 12.5, {"flow", "status"} => [100, "ok"]}
      )

    assert html =~ "12.5 ml/min"
  end

  test "historical" do
    html = render_view(FlowController, 1, %{"flow" => flow()}, mode: :historical)
    assert html =~ "Set flow"
  end

  test "needs the flow role" do
    assert {:error, [{:missing_role, "flow"}]} = match_view(FlowController, 1, %{})
  end
end
```

Cover the live and the historical view, and for optional roles the view
without them.

Where a node implementing the schema exists, test against its description
instead: save it in `test/fixtures/nodes/` and use `load_node/1` with
`render_node_view/3`. Role paths are then resolved through the node's
`systems` property exactly as the service resolves them, subsystems included,
and `test/nodes_test.exs` checks that every system of every saved node
matches a view and renders without missing widgets:

```elixir
node = load_node("rockit_reactor_cell")

html =
  render_node_view(node, "reactor_cell_system",
    values: %{{"heating.temperature", "value"} => 251.5}
  )
```

`without_role/3` drops an optional part from a node's declaration. `render_view/4` fails the test when the view does not match the
modules or its body raises. Paths into subsystems are written as they are
(`"mfc_1.flow"`); pass the subsystems' definitions as `subsystems:` so their
role plots are found. The moduledoc of `SecantSystems.ViewCase` lists where it
can differ from the service.

## 4. Check and commit

```sh
mix precommit
```

compiles in test and prod with warnings as errors, syncs the agent rules,
formats and runs the tests. CI runs the same checks, and also loads `lib/`
with `check_systems` in the service image built from the secant-service
commit locked in `mix.lock`, failing on any warning.

## 5. Load it into a service

Point the service at `lib/` with `SECANT_SYSTEMS_DIR`. With Docker, mount the
parent read-only and name the subdirectory, e.g. a checkout of this
repository at `/systems` and `SECANT_SYSTEMS_DIR=/systems/lib`. The service
picks up changes within a few seconds, without a restart, and keeps the
previous definitions if a load fails. Replace the checkout in one step
(check out next to it, then switch a symbolic link), so a load never sees a
half-copied directory.

Once loaded, every system of that schema on any connected node opens in the
view, live at `/systems/<host:port>/<name>` and, for recorded sessions, in
the data browser.

## Following a newer service

`mix.lock` is secant-service's own lock plus the `secant_service` entry, so
the dependencies match the service image. To move to a newer service:

```sh
curl -sSfo mix.lock https://raw.githubusercontent.com/Bilchreis/secant-service/main/mix.lock
mix deps.get
mix precommit
```
