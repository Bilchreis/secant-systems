# ![secant-systems](assets/secant-systems.svg)

SECoP system definitions and system views for
[secant-service](https://github.com/Bilchreis/secant-service).

Each definition tells the service what to do with one SECoP system schema
(`"PowerSupply:0"`, …) that nodes declare in their `systems` property:
dashboard cards and plots per role, and a live and historical view of the
whole system.

Documentation: <https://bilchreis.github.io/secant-systems/>, with the
[Writing systems](https://bilchreis.github.io/secant-systems/writing-systems.html)
guide and the API reference of the definitions here and of the test helpers
(`mix docs` builds it locally into `doc/`).

How definitions and views are written is documented in secant-service:

- [System definitions](https://github.com/Bilchreis/secant-service/blob/main/guides/system-definitions.md)
- [System views](https://github.com/Bilchreis/secant-service/blob/main/guides/system-views.md)

## Layout

```
lib/
  view.ex, regulated.ex,    building blocks shared by the definitions
  sensor.ex
  logo.ex                   the systems' logos, for the service's lists
  nodebook/<system>.ex      nodebook's device systems (one file per schema)
  nodebook/<system>/<role>  their role definitions (dashboard plots)
  rockit/<system>.ex        ROCK-IT's systems, built from nodebook's
  sotex/<system>.ex         the SOTEX battery hotel's, built from nodebook's
test/
  fixtures/nodes/           descriptions of the sim nodes the views are tested against
```

Only `lib/` is loaded by the service. Every `.ex` file below it is compiled;
files and directories starting with a dot are skipped. Modules live under
the `HZB.Systems` namespace (any name the service does not use itself works).

### Systems

| Repository | Systems |
|---|---|
| [nodebook](https://codebase.helmholtz.cloud/hzb/secop/nodebook/-/tree/main/schema) | `MassFlowController`, `GasFlowCalibrator`, `PressureController`, `PressureSensor`, `TemperatureController`, `TemperatureSensor`, `ValveManifold`, `MassSpectrometer`, `GasChromatograph`, `FTIRGasAnalyzer`, `SampleChanger`, `GasMixture`, `GasRouting`, `FlowCalibration`, `PotentiostatChannel` |
| [rock-it](https://codebase.helmholtz.cloud/hzb/secop/se-deployments/rock-it/-/tree/main/schema) | `RockitHardware`, `RockitAbstractionLayer`, `RockitGasDosing`, `ReactorCell`, `RockitGasAnalysis`, `RockitGasRouting`, `RockitValveManifold`, `RockitFlowCalibration` |
| [sotex-potentiostats](https://codebase.helmholtz.cloud/hzb/secop/se-deployments/sotex-potentiostats/-/tree/main/schema) | `BatteryHotel`, `BatteryHotelSlot` |

Each device definition exposes `declarations(at)` and a `panel/1` component
taking the role path `at` of a subsystem, so systems of systems reuse the
panels of their parts (see `HZB.Systems.View`).

## Using it

Point the service at `lib/` with `SECANT_SYSTEMS_DIR`. With Docker, mount
the parent read-only and name the subdirectory, e.g. this repository at
`/systems` and `SECANT_SYSTEMS_DIR=/systems/lib`. Changes are picked up
within a few seconds, without a restart.

## Development

This is a mix project for tooling only: editor support, compile checks,
formatting and tests. It depends on secant-service for its modules
(behaviours, widgets, structs) but never starts it, so no database or node is
needed. The service itself only ever reads `lib/`; `mix.exs`, `config/` and
`test/` never reach it.

Erlang and Elixir come from asdf, pinned in `.tool-versions` to the same
versions as secant-service:

```sh
asdf install
mix deps.get
mix test
mix precommit   # before committing: compile (test and prod), rules sync, format, test
```

The first compile builds secant-service and its dependencies and takes a
couple of minutes.

Rules for `lib/`, because the service compiles it on its own:

- use only other files in `lib/` and secant-service's modules, never
  anything from `test/`, `Mix`, or a dependency the service doesn't have.
  `mix precommit` compiles in prod, without `test/support` and test-only
  dependencies, to catch this;
- no protocol implementations (`defimpl`): the service's release consolidates
  its protocols, so an implementation from `lib/` has no effect there, though
  it works in a local `mix test`. `test/lib_rules_test.exs` refuses them;
- no application module, supervised processes, Ash resources or migrations.

`mix.lock` starts as secant-service's own lock plus the `secant_service`
entry, so the dependencies match the service image. To follow a newer
service:

```sh
curl -sSfo mix.lock https://raw.githubusercontent.com/Bilchreis/secant-service/main/mix.lock
mix deps.get
```

To work on both repositories at once, use a local checkout instead:
`SECANT_SERVICE_PATH=../secant-service mix test`.

### Testing views

`SecantSystems.ViewCase` (in `test/support/`) matches a view against
sample modules the way the service matches a node, and renders its body
live or historical:

```elixir
use SecantSystems.ViewCase, async: true

test "shows the current" do
  modules = %{
    "current" =>
      module("magcur",
        parameters: %{"value" => double(unit: "A"), "target" => double(readonly: false), "status" => status()},
        commands: ["stop"]
      )
  }

  html = render_view(HZB.Systems.PowerSupply, 0, modules, values: %{{"current", "value"} => 1.5})
  assert html =~ "1.5 A"
end
```

A body that raises fails the test, which `check_systems` alone would not
catch: it checks that `view/1` returns a well-formed view, not that the body
renders. Role plots come from the definition's roles; for role paths into
subsystems, pass their definitions as `subsystems:`. Role paths are plain
keys here, not resolved through a node's `systems` property, so the
moduledoc of `SecantSystems.ViewCase` lists where it can differ from the
service.

## Checking

CI runs the tests above and also loads `lib/` the way the service does, in
the service image built from the secant-service commit locked in `mix.lock`
(tag `sha-<first 7 characters>`):

```sh
docker run --rm -v "$PWD/lib:/systems:ro" ghcr.io/bilchreis/secant-service:sha-55e2d7e /app/bin/check_systems /systems
```

`check_systems` exits with status 0 when every definition loads and keeps
its contract, but also when the compiler only warned: calls to modules the
service doesn't have and protocol implementations it ignores are warnings
that fail at run time. CI therefore also fails on any `warning:` in its
output. A manual run of the workflow can name another image tag, e.g. the
one a deployment runs.
