defmodule HZB.Systems.PotentiostatChannel.Controls do
  @moduledoc """
  Starting, pausing and stopping the queue of a potentiostat channel: the
  queue's `go`, `hold` and `stop` as buttons that say what they do, with a
  line beside them saying what the queue waits for.

  A button is disabled only where the queue's status says the node would
  refuse or ignore the command (`phase/2`): Start while a technique runs or
  with nothing queued, Pause unless one runs, Stop while idle. Start reads
  "Resume" on a paused queue. Stop asks first: it ends the running
  measurement. With a status the view does not know, every button works.
  Each button's tooltip names the SECoP command it runs.

  A LiveView component, given `sys` and the queue's role path as `role`: it
  runs the commands with `SecantServiceWeb.SystemView.run_command/4`.
  Nothing is shown in a historical view.
  """
  use Phoenix.LiveComponent

  alias SecantServiceWeb.SystemView
  alias SecantServiceWeb.SystemView.Widgets

  @commands ~w(go hold stop)

  # nodebook's AcquisitionController: PREPARED 150, HELD 151 (paused),
  # PREPARING 340 (loading the device), STOP_FAILED 402
  @held 151
  @preparing 340
  @stop_failed 402

  @typedoc "What the queue does, from its status code; `:unknown` without one."
  @type phase ::
          :idle | :prepared | :held | :running | :preparing | :stop_failed | :error | :unknown

  @doc "The phase of the queue at the role path `role`, from its `status`."
  @spec phase(map(), String.t()) :: phase()
  def phase(sys, role) do
    case Widgets.lookup(sys, role, "status") do
      {:ok, [code | _], _datainfo} when is_integer(code) -> phase_of(code)
      {:ok, {code, _text}, _datainfo} when is_integer(code) -> phase_of(code)
      _none_or_error -> :unknown
    end
  end

  defp phase_of(@held), do: :held
  defp phase_of(@stop_failed), do: :stop_failed
  defp phase_of(code) when code in 100..149, do: :idle
  defp phase_of(code) when code in 150..199, do: :prepared
  defp phase_of(code) when code in @preparing..349, do: :preparing
  defp phase_of(code) when code in 300..399, do: :running
  defp phase_of(code) when code in 400..499, do: :error
  defp phase_of(_code), do: :unknown

  @doc "Whether a technique records: the queue runs, as opposed to paused or loading."
  @spec recording?(phase()) :: boolean()
  def recording?(phase), do: phase == :running

  @impl true
  def update(%{id: id, sys: sys, role: role}, socket) do
    {:ok,
     socket
     |> assign(id: id, sys: sys, role: role)
     |> assign(:live?, sys.mode == :live)
     |> assign(:can_act?, sys.mode == :live and sys.writable?)
     |> assign(:phase, phase(sys, role))
     |> assign(:empty?, empty?(sys, role))
     |> assign(:commands, for(c <- @commands, Widgets.command(sys, role, c), do: c))
     |> assign(:runs, Map.new(@commands, &{&1, sys.writes[Widgets.command_target(role, &1)]}))
     |> then(&assign(&1, :enabled, for(c <- @commands, enabled?(c, &1.assigns), do: c)))}
  end

  # nothing waits and nothing runs, as far as the queue says
  defp empty?(sys, role) do
    case {Widgets.lookup(sys, role, "_queue"), Widgets.lookup(sys, role, "_queue_length")} do
      {{:ok, text, _}, _} when is_binary(text) -> String.trim(text) == "[]"
      {_, {:ok, 0, _}} -> true
      _unknown -> false
    end
  end

  @impl true
  def handle_event("run", %{"command" => command}, socket) when command in @commands do
    %{sys: sys, role: role, can_act?: can_act?, commands: commands} = socket.assigns

    if can_act? and command in commands and command in socket.assigns.enabled do
      :ok = SystemView.run_command(sys, role, command, nil)
    end

    {:noreply, socket}
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="contents">
      <div
        :if={@live? and @commands != []}
        class="flex flex-wrap items-center justify-between gap-2 min-w-0"
        data-phase={@phase}
      >
        <p id={@id <> "-hint"} class="text-xs min-w-0 flex-1" title={failure(@runs)}>
          <span :if={failure(@runs)} class="text-error">{friendly(failure(@runs))}</span>
          <span :if={!failure(@runs)} class="opacity-70">{hint(@phase, @empty?)}</span>
        </p>
        <div class="flex items-center gap-2 shrink-0">
          <button
            :for={command <- @commands}
            type="button"
            id={@id <> "-" <> command}
            class={["btn btn-sm btn-outline", tone(command)]}
            title={tooltip(command, @phase, @role)}
            phx-click="run"
            phx-value-command={command}
            phx-target={@myself}
            data-confirm={confirm(command, @phase)}
            disabled={
              not @can_act? or command not in @enabled or
                (command != "stop" and pending?(@runs[command]))
            }
          >
            <span :if={pending?(@runs[command])} class="loading loading-spinner loading-xs"></span>
            {label(command, @phase)}
          </button>
        </div>
      </div>
    </div>
    """
  end

  # A button is off only where the node would refuse or ignore the command.
  defp enabled?("go", %{phase: phase, empty?: empty?}) do
    case phase do
      :running -> false
      :stop_failed -> false
      :held -> true
      :preparing -> true
      _idle_or_unknown -> not empty?
    end
  end

  defp enabled?("hold", %{phase: phase}), do: phase in [:running, :unknown]
  defp enabled?("stop", %{phase: phase}), do: phase not in [:idle, :preparing]

  defp pending?({:pending, _ref}), do: true
  defp pending?(_run), do: false

  defp label("go", :held), do: "Resume"
  defp label("go", _phase), do: "Start"
  defp label("hold", _phase), do: "Pause"
  defp label("stop", _phase), do: "Stop"

  defp tone("go"), do: "btn-success"
  defp tone("stop"), do: "btn-error"
  defp tone(_command), do: "btn-primary"

  defp tooltip(command, phase, role), do: "#{what(command, phase)} (#{role}:#{command})"

  defp what("go", :held), do: "Continue the paused measurement"
  defp what("go", _phase), do: "Run the queue from the top"
  defp what("hold", _phase), do: "Pause the running measurement; Resume continues it"

  defp what("stop", _phase),
    do: "End the running measurement; its data is kept and the waiting ones stay queued"

  defp confirm("stop", phase) when phase in [:running, :held],
    do:
      "Stop the running measurement? Its data is kept, and the waiting measurements stay queued."

  defp confirm(_command, _phase), do: nil

  # what the queue waits for, where that is not plain from its status
  defp hint(:stop_failed, _empty?),
    do: "The device did not confirm the stop and may still be running: press Stop again."

  defp hint(:held, _empty?), do: "Paused: Resume continues the measurement, Stop ends it."
  defp hint(:preparing, _empty?), do: "Loading the queue onto the device…"
  defp hint(:running, _empty?), do: nil
  defp hint(_phase, true), do: "Nothing is queued: add a measurement below, then press Start."
  defp hint(:prepared, false), do: "The queue is loaded: Start runs it."
  defp hint(:idle, false), do: "Ready: Start runs the queue from the top."
  defp hint(_phase, _empty?), do: nil

  # the node's message of the last command that failed
  defp failure(runs), do: Enum.find_value(@commands, &error_message(runs[&1]))

  defp error_message({:error, message}) when is_binary(message), do: message
  defp error_message(_run), do: nil

  @doc """
  A node's error message without the name of its SECoP error class in
  front ("IsBusy: The queue is empty" reads "The queue is empty").
  """
  @spec friendly(String.t()) :: String.t()
  def friendly(message) when is_binary(message),
    do: String.replace(message, ~r/^[A-Z][A-Za-z]*(Error)?:\s+/, "")
end
