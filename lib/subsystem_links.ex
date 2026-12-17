defmodule HZB.Systems.SubsystemLinks do
  @moduledoc """
  The addresses of the views of a system's subsystems, for an overview whose
  parts lead to the views of what they show: a slot of the battery hotel to
  the page of that slot.

  A view's context (`sys`) names the modules of its role paths but not the
  systems on the way to them, so the local name of the subsystem in a role
  is looked up in the node's `systems` property, read once from the stored
  session (`lookup/2`). That reads the database: call it once per page from
  a LiveView component, off the render (`start_async`), never from a body.
  A live view links to the live views of its subsystems, a historical one to
  their historical views of the same session.

  This stands in for what the service does not offer a view yet; once `sys`
  carries the subsystems of a view, the lookup goes.
  """
  alias SecantService.Systems
  alias SecantServiceWeb.SystemView.Context

  @typedoc "What `lookup/2` needs of a view's context."
  @type origin :: %{node: map(), system: map(), mode: :live | :historical}

  @doc "The part of `sys` the lookup needs: small enough to hand to a task."
  @spec origin(Context.t()) :: origin()
  def origin(%Context{node: node, system: system, mode: mode}),
    do: %{node: node, system: system, mode: mode}

  @doc """
  The address of the view of the subsystem in each of `roles` (role paths of
  the system of `origin`), as `%{role => path}`. A role is left out when it
  leads to no system or to one without a view; all are when the session
  cannot be read.
  """
  @spec lookup(origin(), [String.t()]) :: %{String.t() => String.t()}
  def lookup(origin, roles) do
    case SecantService.SecNodes.get_sec_node(origin.node.uuid) do
      {:ok, node} when not is_nil(node) ->
        paths(node, origin, roles, &(SecantServiceWeb.Systems.view(node, &1) != nil))

      _ ->
        %{}
    end
  end

  @doc """
  As `lookup/2`, for the description `node` in hand; `view?` says whether
  the system of a local name has a view.
  """
  @spec paths(map(), origin(), [String.t()], (String.t() -> boolean())) ::
          %{String.t() => String.t()}
  def paths(node, origin, roles, view?) do
    for role <- roles,
        {:system, local_name} <- [Systems.resolve(node, origin.system.local_name, role)],
        view?.(local_name),
        into: %{},
        do: {role, path(origin, local_name)}
  end

  defp path(%{mode: :historical, node: %{uuid: uuid}}, local_name),
    do: "/browse/node/#{segment(uuid)}/systems/#{segment(local_name)}"

  defp path(%{node: %{host: host, port: port}}, local_name),
    do: "/systems/#{segment("#{host}:#{port}")}/#{segment(local_name)}"

  defp segment(text), do: URI.encode(to_string(text), &URI.char_unreserved?/1)

  @doc """
  The query that keeps the time a historical view shows (`sys.at`, Unix ms)
  when following a link from it: `"?at=…"`, or `""` for a live view.
  """
  @spec at_query(:live | :historical, integer() | nil) :: String.t()
  def at_query(:historical, at) when is_integer(at) do
    "?" <>
      URI.encode_query(at: at |> DateTime.from_unix!(:millisecond) |> DateTime.to_iso8601())
  end

  def at_query(_mode, _at), do: ""
end
