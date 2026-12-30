# `SecantSystems.ViewCase`
[🔗](https://github.com/Bilchreis/secant-systems/blob/main/test/support/view_case.ex#L1)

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

# `array_of`

An array datainfo of `members`; `minlen`, `maxlen`.

# `bool`

# `check_layout!`

Fails the test when a page of the rendered view `html`, on screen or not, has
neither a grid, a panel nor a fitted drawing: the service cannot lay it out
to fill the window then. `render_view/4` and `render_node_view/3` check every
view of `lib/`.

# `definitions`

The system definitions in `lib/`, as the service would find them in its
definitions directory.

# `double`

A double datainfo; `readonly: false` makes it writable. Other options go into the datainfo (`unit`, `min`, `max`).

# `enum`

An enum datainfo from `%{"name" => code}`.

# `int`

# `load_node`

The node described in `test/fixtures/nodes/<name>.json`, as the service
holds it: its modules and its `systems` property.

# `match_node_view`

The view match of the system entry `local_name` of `node` (`load_node/1`):
`{:ok, definition, match}`, or `{:error, reason}` when no definition in
`definitions/0` gives a view for its system and version, or the view does
not match.

# `match_view`

The view `definition` gives for `version`, matched against `modules` like
the service matches a node: `{:ok, match}` with the reads and commands the
context gets, or `{:error, reason}`: `:version_not_handled` (not in
`versions/0`), `:no_view` (no `view/1`, or nil for the version), or a list
of missing required roles and parameters.

# `module`

A sample module. `parameters` maps names to datainfo (see `double/1` and
friends); `commands` is a list of names, or a map of names to the argument's
datainfo (nil for none).

# `node_context`

The context `render_node_view/3` renders with; options as for
`render_view/4`, without `subsystems` (found on the node).

# `node_from_description`

A node from a decoded SECoP description (string keys).

# `render_node_view`

Renders the view of the system entry `local_name` of `node` and returns the
HTML; fails the test when it does not match. Options as for `render_view/4`.

# `render_view`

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

# `status`

The standard SECoP status datainfo (IDLE, WARN, BUSY, ERROR and more).

# `string`

# `struct_of`

A struct datainfo from `%{"member" => datainfo}`; `optional: [names]`.

# `view_context`

The `SecantServiceWeb.SystemView.Context` `render_view/4` renders with.

# `without_role`

`node` without the role `role` of its system entry `local_name`, as a node
without that optional part declares it.

---

*Consult [api-reference.md](api-reference.md) for complete listing*
