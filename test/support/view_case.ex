defmodule SecantSystems.ViewCase do
  @moduledoc """
  Tests for system views: match a view against sample modules the way the
  service does, and render its body, live or historical, without a node or a
  database.

      use SecantSystems.ViewCase

      @modules %{
        "current" =>
          module("magcur",
            parameters: %{
              "value" => double(unit: "A"),
              "target" => double(unit: "A", readonly: false),
              "status" => status()
            },
            commands: ["stop"]
          )
      }

      test "shows the current" do
        html = render_view(HZB.Systems.PowerSupply, 0, @modules, values: %{{"current", "value"} => 1.5})
        assert html =~ "1.5 A"
      end

  A module is keyed by its role path (`"current"`, `"mfc_1.flow"`). Values
  are keyed by `{role_path, parameter}` and given as plain values (a status
  as `[code, text]`) or as `{:error, class, message}` for an error report.
  """

  use ExUnit.CaseTemplate

  require Phoenix.LiveViewTest

  alias SecantService.SecNodes.{Command, Module, Parameter}
  alias SecantServiceWeb.SystemView
  alias SecantServiceWeb.SystemView.Context

  using do
    quote do
      import SecantSystems.ViewCase
      import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
    end
  end

  @doc """
  A sample module. `parameters` maps names to datainfo (see `double/1` and
  friends); `commands` is a list of names, or a map of names to the argument's
  datainfo (nil for none).
  """
  def module(name, opts \\ []) do
    parameters =
      for {pname, info} <- Keyword.get(opts, :parameters, %{}) do
        {readonly, info} = Map.pop(info, "readonly", true)
        %Parameter{name: pname, datainfo: info, readonly: readonly, description: pname}
      end

    commands =
      for {cname, argument} <- normalize_commands(Keyword.get(opts, :commands, [])) do
        %Command{
          name: cname,
          argument: argument,
          datainfo: %{"type" => "command", "argument" => argument},
          description: cname
        }
      end

    %Module{name: name, parameters: parameters, commands: commands}
  end

  defp normalize_commands(names) when is_list(names), do: Enum.map(names, &{&1, nil})
  defp normalize_commands(map) when is_map(map), do: map

  @doc "A double datainfo; `readonly: false` makes it writable. Other options go into the datainfo (`unit`, `min`, `max`)."
  def double(opts \\ []), do: datainfo("double", opts)

  def int(opts \\ []), do: datainfo("int", opts)
  def bool(opts \\ []), do: datainfo("bool", opts)
  def string(opts \\ []), do: datainfo("string", opts)

  @doc "An enum datainfo from `%{\"name\" => code}`."
  def enum(members, opts \\ []), do: datainfo("enum", [{:members, members} | opts])

  @doc "A struct datainfo from `%{\"member\" => datainfo}`; `optional: [names]`."
  def struct_of(members, opts \\ []), do: datainfo("struct", [{:members, members} | opts])

  @doc "An array datainfo of `members`; `minlen`, `maxlen`."
  def array_of(members, opts \\ []), do: datainfo("array", [{:members, members} | opts])

  @doc "The standard SECoP status datainfo (IDLE, WARN, BUSY, ERROR and more)."
  def status(extra \\ %{}) do
    codes =
      Map.merge(
        %{"DISABLED" => 0, "IDLE" => 100, "WARN" => 200, "BUSY" => 300, "ERROR" => 400},
        extra
      )

    %{
      "type" => "tuple",
      "members" => [%{"type" => "enum", "members" => codes}, %{"type" => "string"}]
    }
  end

  defp datainfo(type, opts) do
    Enum.reduce(opts, %{"type" => type}, fn
      {:readonly, readonly}, acc -> Map.put(acc, "readonly", readonly)
      {key, value}, acc -> Map.put(acc, to_string(key), value)
    end)
  end

  @doc """
  The view `definition` gives for `version`, matched against `modules` like
  the service matches a node: `{:ok, match}` with the reads and commands the
  context gets, or `{:error, reason}` when a required role or parameter is
  missing.
  """
  def match_view(definition, version, modules) do
    case definition.view(version) do
      %SystemView{} = view -> resolve(view, modules)
      nil -> {:error, :no_view}
    end
  end

  defp resolve(view, modules) do
    missing =
      for {role, params} <- view.required,
          reason = missing(Map.get(modules, role), role, params),
          reason != nil,
          do: reason

    if missing != [] do
      {:error, missing}
    else
      reads =
        Map.merge(
          filter_present(view.optional, modules, &param_names/1),
          view.required,
          fn _role, opt, req -> Enum.uniq(req ++ opt) end
        )

      commands = filter_present(view.commands, modules, &command_names/1)
      used = Map.keys(reads) ++ Map.keys(commands)

      {:ok,
       %{
         view: view,
         modules: Map.take(modules, used),
         reads: reads,
         commands: commands
       }}
    end
  end

  defp missing(nil, role, _params), do: {:missing_role, role}

  defp missing(module, role, params) do
    case params -- param_names(module) do
      [] -> nil
      absent -> {:missing_parameters, role, absent}
    end
  end

  defp filter_present(declared, modules, names) do
    for {role, wanted} <- declared,
        module = Map.get(modules, role),
        module != nil,
        into: %{},
        do: {role, Enum.filter(wanted, &(&1 in names.(module)))}
  end

  defp param_names(module), do: Enum.map(module.parameters, & &1.name)
  defp command_names(module), do: Enum.map(module.commands, & &1.name)

  @doc """
  Renders the view body of `definition` for `version` against `modules` and
  returns the HTML. Fails the test when the view does not match.

  Options:
    * `values`: `%{{role_path, parameter} => value}`;
    * `mode`: `:live` (default) or `:historical`;
    * `at`: the time shown in a historical view (Unix ms);
    * `writable?`: whether writes can be sent (default: true when live);
    * `system`: the system name shown (default: the definition's).
  """
  def render_view(definition, version, modules, opts \\ []) do
    definition
    |> view_context(version, modules, opts)
    |> then(&render_body(definition, version, &1))
  end

  @doc "The `SecantServiceWeb.SystemView.Context` `render_view/4` renders with."
  def view_context(definition, version, modules, opts \\ []) do
    match =
      case match_view(definition, version, modules) do
        {:ok, match} ->
          match

        {:error, reason} ->
          flunk("#{inspect(definition)} view #{version} does not match: #{inspect(reason)}")
      end

    mode = Keyword.get(opts, :mode, :live)
    at = Keyword.get(opts, :at, if(mode == :historical, do: 1_000))

    %Context{
      system: %{
        local_name: Keyword.get(opts, :local_name, "sys1"),
        system: Keyword.get(opts, :system, definition.system()),
        version: version,
        description: nil
      },
      modules: match.modules,
      reads: match.reads,
      commands: match.commands,
      plots: Map.new(match.modules, fn {role, _} -> {role, nil} end),
      values: values(Keyword.get(opts, :values, %{}), match.modules),
      mode: mode,
      at: at,
      span: if(mode == :historical, do: {0, max(at, 1) * 2}),
      writable?: Keyword.get(opts, :writable?, mode == :live),
      node: %{host: "localhost", port: 10_767, uuid: "test"},
      location: Context.location("test", Keyword.get(opts, :local_name, "sys1"))
    }
  end

  # rendered as a live component, so live components inside the body (the
  # plot of `sv_plot`) render too
  defp render_body(definition, version, sys) do
    %SystemView{body: body} = definition.view(version)

    Phoenix.LiveViewTest.render_component(SecantSystems.ViewCase.Body, %{
      id: "body",
      body: body,
      sys: sys
    })
  end

  defp values(values, modules) do
    Map.new(values, fn {{role, param} = key, value} ->
      datainfo = datainfo_of(modules, role, param)

      report =
        case value do
          {:error, class, message} ->
            {:error_report, [class, message, %{}]}

          value ->
            [value, %{t: 1.0}]
        end

      {key, SecantService.NodeValues.process_data_report(param, report, datainfo)}
    end)
  end

  defp datainfo_of(modules, role, param) do
    with %{parameters: params} <- Map.get(modules, role),
         %{datainfo: info} <- Enum.find(params, &(&1.name == param)) do
      info
    else
      _ -> flunk("value given for #{role}.#{param}, which the view does not read")
    end
  end
end
