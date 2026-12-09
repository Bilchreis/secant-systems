defmodule HZB.Systems.PotentiostatChannel.Cycle do
  @moduledoc """
  Which cycle of the running item runs, as "cycle x / n": x from the `cycle`
  channel (0-based, shown from 1, at most n), n from the item's `cycles`
  parameter or, when the item leaves it out, its technique's default in
  `_item_schema`. A sample of an earlier run (the `sequence` channel behind
  the queue's `_current_sequence`) counts as the first cycle. Nothing for a
  technique without cycles or without the `cycle` channel.

  The queue editor shows it on the running item's row (`index/4`,
  `count/2`, `badge/1`); this LiveView component shows it elsewhere (the
  voltammogram's heading), given `sys` and the role paths `queue`, `cycle`
  and `sequence`. A component, so that `_queue` and `_item_schema` are
  parsed only when their text changed, not on every reading.
  """
  use Phoenix.LiveComponent

  alias HZB.Systems.PotentiostatChannel.ItemSchema
  alias SecantServiceWeb.SystemView.Widgets

  @impl true
  def update(%{sys: sys, queue: queue, id: id} = assigns, socket) do
    {:ok,
     socket
     |> assign(id: id, index: index(sys, queue, assigns[:cycle], assigns[:sequence]))
     |> assign_parsed(:queue_text, text(sys, queue, "_queue"), &assign(&1, :running, running(&2)))
     |> assign_parsed(:schema_text, text(sys, queue, "_item_schema"), &assign_techniques/2)
     |> then(
       &assign(&1, :count, &1.assigns.running && count(&1.assigns.running, &1.assigns.techniques))
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <span id={@id} class="contents">
      <.badge :if={@index && @count} id={@id <> "-badge"} index={@index} count={@count} />
    </span>
    """
  end

  attr :id, :string, required: true
  attr :index, :integer, required: true
  attr :count, :integer, required: true

  @doc "The badge: cycle `index + 1` (at most `count`) of `count`."
  def badge(assigns) do
    ~H"""
    <span id={@id} class="badge badge-sm shrink-0 font-mono">
      cycle {min(@index + 1, @count)} / {@count}
    </span>
    """
  end

  @doc """
  The running item's cycle, 0-based, from the channel at the role path
  `cycle`: nil without it. A sample of an earlier run (the channel at
  `sequence` differing from `_current_sequence` of `queue`) counts as 0.
  """
  def index(_sys, _queue, nil, _sequence), do: nil

  def index(sys, queue, cycle, sequence) do
    case integer(sys, cycle, "value") do
      :absent ->
        nil

      index ->
        run = integer(sys, queue, "_current_sequence")
        sampled = sequence && integer(sys, sequence, "value")
        earlier? = is_integer(run) and is_integer(sampled) and run != sampled
        if is_integer(index) and not earlier?, do: index, else: 0
    end
  end

  @doc """
  The number of cycles of an item (`technique`, `parameters` as name and
  value pairs): its `cycles` parameter, else the default of its technique's
  in `techniques` (`ItemSchema.parse/1`, or nil); nil for a technique
  without cycles.
  """
  def count(item, techniques) do
    technique = Enum.find(techniques || [], &(&1.name == item.technique))

    default =
      case technique && Enum.find(technique.fields, &(&1.name == "cycles")) do
        %{has_default: true, default: default} -> default
        _ -> nil
      end

    case List.keyfind(item.parameters, "cycles", 0, {"cycles", default}) do
      {_, n} when is_integer(n) and n > 0 -> n
      _ -> nil
    end
  end

  # the running (or held) item of `_queue`, nil without one
  defp running(text) when is_binary(text) do
    with {:ok, items} when is_list(items) <- Jason.decode(text),
         %{"technique" => technique} = item when is_binary(technique) <-
           Enum.find(items, &(is_map(&1) and &1["state"] in ~w(running held))) do
      parameters = if is_map(item["parameters"]), do: Map.to_list(item["parameters"]), else: []
      %{technique: technique, parameters: parameters}
    else
      _ -> nil
    end
  end

  defp running(_absent_or_unknown), do: nil

  defp assign_techniques(socket, text) do
    case ItemSchema.parse(text) do
      {:ok, techniques} -> assign(socket, :techniques, techniques)
      :error -> assign(socket, :techniques, nil)
    end
  end

  defp assign_parsed(socket, key, text, fun) do
    case socket.assigns do
      %{^key => ^text} -> socket
      _ -> socket |> assign(key, text) |> fun.(text)
    end
  end

  defp text(sys, role, param) do
    case Widgets.lookup(sys, role, param) do
      {:ok, value, _datainfo} when is_binary(value) -> value
      _ -> nil
    end
  end

  # an integer parameter's value: `:absent` without the parameter, nil
  # before its first value or on an error
  defp integer(sys, role, param) do
    case Widgets.lookup(sys, role, param) do
      {:ok, value, _datainfo} when is_integer(value) -> value
      :missing -> :absent
      _none_or_error -> nil
    end
  end
end
