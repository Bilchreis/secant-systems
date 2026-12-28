defmodule HZB.Systems.GasMixture do
  @moduledoc """
  nodebook's `GasMixture:0`: a gas mixture made by a group of flow
  controllers, set as a composition and a total flow (`composition`), and
  optionally chosen from stored mixtures (`preset`).

  The preset's select (`preset_choice/1`) offers the presets that have been
  written (`_presets`), each with what it holds; the slots still at the
  node's default are left out.

  The panel shows the mixture's plot (the fractions stacked, the total flow
  below) above one form for the whole `target`: the composition table has
  one row per gas of the current `value`, and the fractions and the total
  flow are sent together with one Set button, since the node checks them
  together.
  """
  @behaviour SecantServiceWeb.SystemDefinition
  use Phoenix.Component

  import SecantServiceWeb.SystemView.Widgets
  import HZB.Systems.View, only: [section: 1, readout: 1, runs?: 3, status: 1]

  alias HZB.Systems.View

  def system, do: "GasMixture"
  def versions, do: [0]
  def roles(0), do: %{"composition" => HZB.Systems.GasMixture.Composition}
  def thumbnail(0), do: &HZB.Systems.Thumbnail.mixture/1
  def view(0), do: View.view(declarations(nil), &body/1)

  @doc "What the panel reads and runs, under the subsystem role path `at`."
  def declarations(at) do
    View.at(at, %{
      required: %{"composition" => ~w(value target status)},
      optional: %{"composition" => ~w(_gas_list), "preset" => ~w(value target status _presets)},
      commands: %{"composition" => ~w(stop), "preset" => ~w(stop)}
    })
  end

  def body(assigns), do: ~H"<View.root><.panel sys={@sys} /></View.root>"

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :title, :string, default: "Gas mixture"
  attr :plot, :boolean, default: true

  @doc "The gas mixture at `at` as a section: its plot above the form that sets it."
  def panel(assigns) do
    composition = View.role(assigns.at, "composition")

    assigns =
      View.derive(assigns, fn assigns ->
        %{
          composition: composition,
          preset: View.role(assigns.at, "preset"),
          gases: gas_count(assigns.sys, composition)
        }
      end)

    ~H"""
    <.section title={@title}>
      <:actions>
        <.status sys={@sys} role={@composition} />
        <.sv_command
          :if={runs?(@sys, @composition, "stop")}
          sys={@sys}
          role={@composition}
          command="stop"
        />
      </:actions>
      <%!-- one line however long the names are, so that the plots of groups
            beside each other start at the same height --%>
      <div :if={present?(@sys, @preset)} class="flex items-center gap-2 text-sm">
        <span class="mr-auto opacity-70">Preset</span>
        <span class="shrink-0 font-mono tabular-nums">
          <.sv_value sys={@sys} role={@preset} param="value" />
        </span>
        <.preset_choice sys={@sys} at={@at} class="min-w-0" />
      </div>
      <.sv_plot :if={@plot} sys={@sys} role={@composition} height={340} />
      <.sv_form sys={@sys} role={@composition} param="target" label="Set mixture">
        <div class="overflow-x-auto">
          <table class="table table-sm w-full text-sm">
            <thead>
              <tr>
                <th>Gas</th><th class="text-right">Now</th><th>New</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={index <- indexes(@gases)}>
                <td>
                  <.sv_value
                    sys={@sys}
                    role={@composition}
                    param="value"
                    path={"gas_list.#{index}"}
                  />
                </td>
                <td class="text-right font-mono tabular-nums">
                  <.readout
                    sys={@sys}
                    role={@composition}
                    param="value"
                    path={"composition.#{index}"}
                    digits={1}
                    width={7}
                  />
                </td>
                <td>
                  <.sv_field
                    sys={@sys}
                    role={@composition}
                    param="target"
                    path={"composition.#{index}"}
                  />
                </td>
              </tr>
              <tr>
                <td class="font-semibold">Total flow</td>
                <td class="text-right font-mono tabular-nums">
                  <.readout
                    sys={@sys}
                    role={@composition}
                    param="value"
                    path="total_flow"
                    digits={1}
                    width={12}
                  />
                </td>
                <td>
                  <.sv_field sys={@sys} role={@composition} param="target" path="total_flow" />
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </.sv_form>
    </.section>
    """
  end

  attr :sys, :map, required: true
  attr :at, :string, default: nil
  attr :key, :string, default: nil
  attr :class, :any, default: nil

  @doc """
  The select that sets the preset of the mixture at `at`: `undefined`,
  `no_flow` and one entry per preset that has been written, labelled with
  what it holds (`preset_options/2`). Choosing one writes it.
  """
  def preset_choice(assigns) do
    role = View.role(assigns.at, "preset")

    assigns =
      View.derive(assigns, fn assigns ->
        %{role: role, options: preset_options(assigns.sys, role)}
      end)

    ~H"""
    <.sv_choice
      sys={@sys}
      role={@role}
      param="target"
      key={@key}
      label="Preset"
      options={@options}
      class={@class}
    />
    """
  end

  # the name the node gives a preset nobody has written
  @unwritten "default preset name"

  # the members that are no slots to write to: always there to choose
  @always ~w(undefined no_flow)

  @doc """
  The presets of the role `preset` there are to choose, as `{member, label}`
  in the order of the enum: `undefined` and `no_flow` always, a preset slot
  only once it has been written. A slot still as the node starts it (its
  default name, no flow, all of the first gas) is left out.

  The label of a preset is its name, its total flow, its gases and the
  member, e.g. `"Reduction · 60 ml/min · N2 80 %, CO 20 % (preset_01)"`; a
  preset without a name of its own starts with the member. A member that
  holds nothing (`undefined`) is labelled as the node names it.

  Nil without `_presets`: then every member is offered, as the node names
  it.
  """
  def preset_options(sys, preset) do
    with true <- View.reads?(sys, preset, "_presets"),
         %{} = presets <- View.current(sys, preset, "_presets"),
         %{datainfo: %{"type" => "enum", "members" => %{} = members}} <-
           parameter(sys, preset, "target") do
      for {member, _number} <- Enum.sort_by(members, &elem(&1, 1)),
          held <- [presets[member]],
          member in @always or (is_map(held) and not unwritten?(held)) do
        {member, preset_label(sys, preset, member, held)}
      end
    else
      _ -> nil
    end
  end

  defp unwritten?(%{"name" => @unwritten, "total_flow" => flow, "composition" => [first | rest]}),
    do: flow == 0 and first == 100 and Enum.all?(rest, &(&1 == 0))

  defp unwritten?(_preset), do: false

  defp preset_label(sys, role, member, %{} = preset) do
    unit =
      get_in(
        View.member_info(sys, role, "_presets", member) || %{},
        ~w(members total_flow unit)
      )

    flow = preset["total_flow"]
    name = preset_name(preset["name"])

    label =
      [
        name || member,
        String.trim("#{number(flow)} #{unit}"),
        # without flow, the fractions say nothing
        if(flow != 0, do: gases(preset["gas_list"], preset["composition"]))
      ]
      |> Enum.reject(&(&1 in [nil, ""]))
      |> Enum.join(" · ")

    if name, do: "#{label} (#{member})", else: label
  end

  defp preset_label(_sys, _role, member, _none), do: member

  # the name a preset was given, nil for none
  defp preset_name(name) when is_binary(name) and name != @unwritten do
    case String.trim(name) do
      "" -> nil
      name -> name
    end
  end

  defp preset_name(_name), do: nil

  # the gases a preset lets flow, each with its fraction
  defp gases(names, fractions) when is_list(names) and is_list(fractions) do
    for {name, fraction} <- Enum.zip(names, fractions), is_binary(name), fraction != 0 do
      "#{name} #{number(fraction)} %"
    end
    |> Enum.join(", ")
  end

  defp gases(_names, _fractions), do: nil

  # a number as short as it goes: 60, 12.5
  defp number(value) when is_integer(value), do: Integer.to_string(value)

  defp number(value) when is_float(value) do
    value |> :erlang.float_to_binary([:compact, decimals: 2]) |> String.replace_suffix(".0", "")
  end

  defp number(_value), do: "?"

  @doc """
  The number of gases of the mixture in the role `composition`: those of its
  current `value`, else the fixed length of its `target`.
  """
  def gas_count(sys, composition) do
    case View.length_of(sys, composition, "value", "gas_list") do
      0 ->
        case View.member_info(sys, composition, "target", "gas_list") do
          %{"maxlen" => n, "minlen" => n} when is_integer(n) -> n
          _ -> 0
        end

      n ->
        n
    end
  end

  defp indexes(0), do: []
  defp indexes(n), do: Enum.to_list(0..(n - 1))
end
