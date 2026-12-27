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
  as `[code, text]`), as `{:error, class, message}` for an error report, or
  as `{:error, class, message, value}` for an error after a reading. Name the
  members of a struct value with strings: a live view gets them as atoms, the
  way the service's client decodes a reading, and a historical view as
  strings, the way readings are stored, so a body that reads a struct by
  itself is tested with both.

  ## Against a node description

  `load_node/1` reads a node description (`test/fixtures/nodes/`), with its
  `systems` property. `match_node_view/2`, `node_context/3` and
  `render_node_view/3` then pick the definition of a system entry from
  `definitions/0` and resolve its role paths with the service's own
  `SecantService.Systems.resolve/3`, subsystems included, so the test sees
  the modules a real node binds:

      node = load_node("rockit_reactor_cell")
      html = render_node_view(node, "reactor_cell_system", values: %{...})

  ## Where this differs from the service

  With sample modules (`render_view/4`), role paths are plain keys, so a
  path into a subsystem is only as right as the test that names it; prefer
  a node description where there is one. The plot of a role comes from the
  view's own definition, or for a subsystem path from the definition given in
  the `subsystems` option (from `definitions/0` with a node). A view that
  matches here can still fail to load in the service; `check_systems` is the
  final check.
  """

  use ExUnit.CaseTemplate

  require Phoenix.LiveViewTest

  alias SecantService.SecNodes.{Command, Module, Parameter}
  alias SecantServiceWeb.SystemView
  alias SecantServiceWeb.SystemView.Context

  # its cards are links to the slots, not panels
  @own_layout [HZB.Systems.BatteryHotel]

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
        %Parameter{id: pname, name: pname, datainfo: info, readonly: readonly, description: pname}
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
  context gets, or `{:error, reason}`: `:version_not_handled` (not in
  `versions/0`), `:no_view` (no `view/1`, or nil for the version), or a list
  of missing required roles and parameters.
  """
  def match_view(definition, version, modules) do
    cond do
      version not in definition.versions() -> {:error, :version_not_handled}
      not view?(definition) -> {:error, :no_view}
      true -> resolve(definition.view(version), modules)
    end
  end

  defp view?(definition),
    do: Code.ensure_loaded?(definition) and function_exported?(definition, :view, 1)

  defp resolve(nil, _modules), do: {:error, :no_view}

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

  ## Node descriptions

  @fixtures Path.expand("../fixtures/nodes", __DIR__)

  @doc """
  The node described in `test/fixtures/nodes/<name>.json`, as the service
  holds it: its modules and its `systems` property.
  """
  def load_node(name) do
    @fixtures
    |> Path.join(name <> ".json")
    |> File.read!()
    |> Jason.decode!()
    |> node_from_description()
  end

  @doc "A node from a decoded SECoP description (string keys)."
  def node_from_description(%{"modules" => modules} = description) do
    %{
      modules: Enum.map(modules, fn {name, module} -> node_module(name, module) end),
      custom_properties: %{"systems" => Map.get(description, "systems", %{})}
    }
  end

  defp node_module(name, %{"accessibles" => accessibles}) do
    {commands, parameters} =
      Enum.split_with(accessibles, fn {_name, a} -> a["datainfo"]["type"] == "command" end)

    %Module{
      name: name,
      parameters:
        for {pname, a} <- parameters do
          %Parameter{
            id: pname,
            name: pname,
            datainfo: a["datainfo"],
            readonly: Map.get(a, "readonly", true),
            description: a["description"]
          }
        end,
      commands:
        for {cname, a} <- commands do
          %Command{
            name: cname,
            datainfo: a["datainfo"],
            argument: a["datainfo"]["argument"],
            result: a["datainfo"]["result"],
            description: a["description"]
          }
        end
    }
  end

  @doc """
  `node` without the role `role` of its system entry `local_name`, as a node
  without that optional part declares it.
  """
  def without_role(node, local_name, role) do
    update_in(node, [:custom_properties, "systems", local_name, "modules"], &Map.delete(&1, role))
  end

  @doc """
  The system definitions in `lib/`, as the service would find them in its
  definitions directory.
  """
  def definitions do
    {:ok, modules} = :application.get_key(:secant_systems, :modules)

    modules
    |> Enum.filter(&definition?/1)
    |> Enum.sort()
  end

  defp definition?(module) do
    behaviours =
      if Code.ensure_loaded?(module),
        do: module.module_info(:attributes) |> Keyword.get_values(:behaviour) |> List.flatten(),
        else: []

    String.starts_with?(inspect(module), "HZB.") and
      SecantServiceWeb.SystemDefinition in behaviours
  end

  @doc """
  The view match of the system entry `local_name` of `node` (`load_node/1`):
  `{:ok, definition, match}`, or `{:error, reason}` when no definition in
  `definitions/0` gives a view for its system and version, or the view does
  not match.
  """
  def match_node_view(node, local_name) do
    with {:ok, entry} <- entry(node, local_name),
         {:ok, definition} <- definition_for(entry),
         {:ok, match} <-
           match_view(
             definition,
             entry.version,
             resolved_modules(node, local_name, definition, entry)
           ) do
      {:ok, definition, match}
    end
  end

  @doc """
  The context `render_node_view/3` renders with; options as for
  `render_view/4`, without `subsystems` (found on the node).
  """
  def node_context(node, local_name, opts \\ []) do
    {definition, entry} =
      with {:ok, entry} <- entry(node, local_name),
           {:ok, definition} <- definition_for(entry) do
        {definition, entry}
      else
        {:error, reason} -> flunk("#{local_name}: #{inspect(reason)}")
      end

    modules = resolved_modules(node, local_name, definition, entry)

    opts =
      opts
      |> Keyword.put_new(:local_name, local_name)
      |> Keyword.put(:subsystems, subsystems(node, local_name, Map.keys(modules)))

    view_context(definition, entry.version, modules, opts)
  end

  @doc """
  Renders the view of the system entry `local_name` of `node` and returns the
  HTML; fails the test when it does not match. Options as for `render_view/4`.
  """
  def render_node_view(node, local_name, opts \\ []) do
    sys = node_context(node, local_name, opts)
    {:ok, definition} = node |> entry(local_name) |> then(fn {:ok, e} -> definition_for(e) end)
    render_body(definition, sys.system.version, sys)
  end

  defp entry(node, local_name) do
    case Enum.find(SecantService.Systems.entries(node), &(&1.local_name == local_name)) do
      nil -> {:error, {:no_entry, local_name}}
      entry -> {:ok, entry}
    end
  end

  defp definition_for(entry) do
    case Enum.find(definitions(), fn definition ->
           definition.system() == entry.system and entry.version in definition.versions() and
             view?(definition)
         end) do
      nil -> {:error, {:no_definition, entry.system, entry.version}}
      definition -> {:ok, definition}
    end
  end

  # every role path the view declares, resolved on the node
  defp resolved_modules(node, local_name, definition, entry) do
    by_name = Map.new(node.modules, &{&1.name, &1})

    case definition.view(entry.version) do
      %SystemView{} = view ->
        for paths <- [view.required, view.optional, view.commands],
            path <- Map.keys(paths),
            {:module, name} <- [SecantService.Systems.resolve(node, local_name, path)],
            into: %{},
            do: {path, Map.fetch!(by_name, name)}

      _ ->
        %{}
    end
  end

  # the definition and version of the subsystem each role path's prefix
  # leads to, for role plots
  defp subsystems(node, local_name, role_paths) do
    entries = Map.new(SecantService.Systems.entries(node), &{&1.local_name, &1})

    for path <- role_paths,
        {prefix, [_role]} = path |> SystemView.split_role_path() |> Enum.split(-1),
        prefix != [],
        prefix = Enum.join(prefix, "."),
        {:system, name} <- [SecantService.Systems.resolve(node, local_name, prefix)],
        entry = Map.fetch!(entries, name),
        {:ok, definition} <- [definition_for_roles(entry)],
        into: %{},
        do: {prefix, {definition, entry.version}}
  end

  defp definition_for_roles(entry) do
    case Enum.find(
           definitions(),
           &(&1.system() == entry.system and entry.version in &1.versions())
         ) do
      nil -> :error
      definition -> {:ok, definition}
    end
  end

  @doc """
  Renders the view body of `definition` for `version` against `modules` and
  returns the HTML. Fails the test when the view does not match.

  Options:
    * `values`: `%{{role_path, parameter} => value}`;
    * `mode`: `:live` (default) or `:historical`;
    * `at`: the time shown in a historical view (Unix ms);
    * `writable?`: whether writes can be sent (default: true when live);
    * `system`: the system name shown (default: the definition's);
    * `subsystems`: `%{role_path => {definition, version}}`, the definitions
      of the subsystems that role paths lead into, for their role plots;
    * `plots`: `%{role_path => plot}`, overriding the role plots.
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
      plots: plots(definition, version, match.modules, opts),
      values: values(Keyword.get(opts, :values, %{}), match, mode),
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
    pages = version |> definition.view() |> SystemView.Pages.of()

    html =
      Phoenix.LiveViewTest.render_component(SecantSystems.ViewCase.Body, %{
        id: "body",
        pages: pages,
        sys: sys
      })

    if definition in definitions() and definition not in @own_layout, do: check_layout!(html)
    html
  end

  @doc """
  Fails the test when a page of the rendered view `html`, on screen or not, has
  neither a grid, a panel nor a fitted drawing: the service cannot lay it out
  to fill the window then. `render_view/4` and `render_node_view/3` check every
  view of `lib/`.
  """
  def check_layout!(html) do
    for page <- html |> LazyHTML.from_fragment() |> LazyHTML.query(".sv-body"),
        page |> LazyHTML.query(".sv-grid, .sv-panel, .sv-fit") |> Enum.empty?() do
      flunk("""
      a page has neither a grid, a panel nor a fitted drawing: \
      #{inspect(LazyHTML.attribute(page, "id"))}. Lay it out with \
      SecantServiceWeb.SystemView.Layout, see "Fitting the window" in the \
      system views guide.
      """)
    end

    :ok
  end

  # The plot of each role as the service picks it: the role definition the
  # last role of the path names in its owner's definition, when the module
  # has the role's required parameters.
  defp plots(definition, version, modules, opts) do
    subsystems = Keyword.get(opts, :subsystems, %{})

    modules
    |> Map.new(fn {role_path, module} ->
      {prefix, [role]} = role_path |> SystemView.split_role_path() |> Enum.split(-1)

      owner =
        case prefix do
          [] -> {definition, version}
          _ -> Map.get(subsystems, Enum.join(prefix, "."))
        end

      {role_path, role_plot(owner, role, module)}
    end)
    |> Map.merge(Keyword.get(opts, :plots, %{}))
  end

  defp role_plot({definition, version}, role, module) do
    with true <- version in definition.versions(),
         role_module when role_module != nil <- Map.get(definition.roles(version), role),
         true <- Enum.all?(role_module.required_parameters(), &(&1 in param_names(module))) do
      role_module.plot()
    else
      _ -> nil
    end
  end

  defp role_plot(nil, _role, _module), do: nil

  # Only declared parameters the module has get values, as in the service.
  defp values(values, match, mode) do
    Map.new(values, fn {{role, param} = key, value} ->
      datainfo = datainfo_of(match, role, param)
      value = if mode == :live, do: as_decoded(value), else: value

      processed =
        case value do
          {:error, class, message} ->
            error(param, class, message, datainfo)

          {:error, class, message, last} ->
            param
            |> reading(last, datainfo)
            |> Map.merge(error(param, class, message, datainfo))

          value ->
            reading(param, value, datainfo)
        end

      {key, processed}
    end)
  end

  # a live reading as the client decodes it: struct members named by atoms
  defp as_decoded({:error, class, message, last}), do: {:error, class, message, as_decoded(last)}
  defp as_decoded({:error, _class, _message} = error), do: error

  defp as_decoded(%{} = struct),
    do: Map.new(struct, fn {member, value} -> {String.to_atom(member), as_decoded(value)} end)

  defp as_decoded(list) when is_list(list), do: Enum.map(list, &as_decoded/1)
  defp as_decoded(value), do: value

  defp reading(param, value, datainfo),
    do: SecantService.NodeValues.process_data_report(param, [value, %{t: 1.0}], datainfo)

  defp error(param, class, message, datainfo) do
    SecantService.NodeValues.process_data_report(
      param,
      {:error_report, [class, message, %{}]},
      datainfo
    )
  end

  defp datainfo_of(match, role, param) do
    with true <- param in Map.get(match.reads, role, []),
         %{parameters: params} <- Map.get(match.modules, role),
         %{datainfo: info} <- Enum.find(params, &(&1.name == param)) do
      info
    else
      _ -> flunk("value given for #{role}.#{param}, which the view does not read")
    end
  end
end
