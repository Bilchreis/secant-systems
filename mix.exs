defmodule SecantSystems.MixProject do
  # Development tooling only: editor support, compile checks, formatting and
  # tests. The service never reads this file; it loads `lib/` by itself
  # (SECANT_SYSTEMS_DIR), so code in `lib/` may use only other files in
  # `lib/` and the service's own modules.
  use Mix.Project

  def project do
    [
      app: :secant_systems,
      version: "0.1.0",
      elixir: "~> 1.20.1",
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      aliases: aliases(),
      usage_rules: usage_rules(),
      name: "Secant Systems",
      source_url: "https://github.com/Bilchreis/secant-systems",
      homepage_url: "https://bilchreis.github.io/secant-systems/",
      docs: docs(),
      hex: [
        # the same advisory secant-service ignores, for the same reason (a
        # Sign in with Apple flaw in a strategy it doesn't use); see its mix.exs
        ignore_advisories: ["EEF-CVE-2026-117656"]
      ]
    ]
  end

  # docs in test, so the API reference includes the test helpers
  def cli, do: [preferred_envs: [precommit: :test, docs: :test]]

  # no application callback: nothing here is started, here or in the service
  def application, do: [extra_applications: [:logger]]

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # compiled for its modules (behaviours, widgets, structs), never started:
      # no database, endpoint or node connections. Override with
      # SECANT_SERVICE_PATH=../secant-service while changing both at once.
      secant_service(),
      # already there through secant_service; listed so usage_rules finds
      # their rules, versions left to the service's lock
      {:phoenix, ">= 0.0.0", runtime: false},
      {:phoenix_live_view, ">= 0.0.0", runtime: false},
      {:lazy_html, ">= 0.0.0", only: :test},
      # test too: `mix precommit` (test env) runs usage_rules.sync
      {:usage_rules, "~> 1.3", only: [:dev, :test], runtime: false},
      # already required by secant_service; listed for `mix docs`
      {:ex_doc, "~> 0.40", runtime: false}
    ]
  end

  defp aliases do
    [
      # Run before committing. CI runs the same checks in check-only mode.
      precommit: [
        "compile --warnings-as-errors",
        # without test/support and test-only deps, as the service sees lib/
        "cmd env MIX_ENV=prod mix compile --warnings-as-errors",
        "usage_rules.sync --yes",
        "format",
        "test"
      ]
    ]
  end

  # The documentation, built by `mix docs` (in the test environment, for
  # SecantSystems.ViewCase) and published to GitHub Pages by
  # .github/workflows/docs.yml.
  defp docs do
    [
      main: "readme",
      logo: "assets/logo.svg",
      # the README shows assets/secant-systems.svg by this same path
      assets: %{"assets" => "assets"},
      source_ref: "main",
      extras: [
        "README.md": [title: "Overview"],
        "guides/writing-systems.md": [title: "Writing systems"]
      ],
      groups_for_extras: [Guides: ~r"guides/"],
      # links to secant-service modules (behaviours, widgets, structs) go to
      # its own documentation
      deps: [secant_service: "https://bilchreis.github.io/secant-service"],
      # the helpers' own sample definitions are test fixtures, not API
      filter_modules: fn module, _meta ->
        not String.starts_with?(inspect(module), "SecantSystems.Samples")
      end,
      groups_for_modules: [
        # by the repository whose schemas they implement
        "nodebook systems": [
          HZB.Systems.MassFlowController,
          HZB.Systems.GasFlowCalibrator,
          HZB.Systems.PressureController,
          HZB.Systems.PressureSensor,
          HZB.Systems.TemperatureController,
          HZB.Systems.TemperatureSensor,
          HZB.Systems.ValveManifold,
          HZB.Systems.MassSpectrometer,
          HZB.Systems.GasChromatograph,
          HZB.Systems.FTIRGasAnalyzer,
          HZB.Systems.SampleChanger,
          HZB.Systems.GasMixture,
          HZB.Systems.GasRouting,
          HZB.Systems.FlowCalibration,
          HZB.Systems.PotentiostatChannel
        ],
        "ROCK-IT systems": [~r/^HZB\.Systems\.(Rockit|ReactorCell)/],
        "SOTEX systems": [~r/^HZB\.Systems\.BatteryHotel/],
        "Building blocks": [
          HZB.Systems.View,
          HZB.Systems.Regulated,
          HZB.Systems.Sensor,
          HZB.Systems.SubsystemLinks,
          HZB.Systems.Compounds
        ],
        Roles: [~r/^HZB\.Systems\.\w+\.\w+$/],
        Testing: [SecantSystems.ViewCase]
      ]
    ]
  end

  # Agent rules synced from deps by `mix usage_rules.sync` into AGENTS.md,
  # as in secant-service minus what doesn't apply to definitions: the
  # ash-framework and use-sobelow skills (no resources, controllers or SQL
  # here) and phoenix:phoenix (routers, controllers, contexts).
  defp usage_rules do
    [
      file: "AGENTS.md",
      usage_rules: [
        :usage_rules,
        "phoenix:elixir",
        "phoenix:html",
        "phoenix:liveview"
      ]
    ]
  end

  defp secant_service do
    case System.get_env("SECANT_SERVICE_PATH") do
      nil -> {:secant_service, github: "Bilchreis/secant-service", branch: "main", runtime: false}
      path -> {:secant_service, path: path, runtime: false}
    end
  end
end
