defmodule HZB.Systems.PotentiostatChannel.ItemSchema do
  @moduledoc """
  Reads the JSON Schema of a queue item that nodebook's potentiostat queue
  publishes in `_item_schema`, as far as the technique form needs it: the
  techniques, and for each the fields of its parameters.

  Not a JSON Schema implementation. It reads the shapes Pydantic emits for
  the queue's item models: several techniques as `oneOf` of references into
  `$defs`, one technique as the item object itself; an item has
  `technique` (a `const`) and `parameters` (a reference to an object whose
  properties are the fields). A variant of another shape is skipped.

  A field can itself be an object of plain values, as gamry's potentials
  are (`{"value": 0.5, "versus": "eoc"}`, a reference into `$defs`): it is
  then of kind `:object` and its values are its `members`, fields named
  `<field>.<member>`. `inputs/1` lists what the form has a control for:
  every plain field and every member.

  The form keeps what the user typed as text per input (*entries*);
  `cast/2` turns an entry into the value to send, and the node remains the
  authority on what it accepts.
  """

  @typedoc """
  A parameter of a technique. `kind` decides its control: `:json` is
  anything the form has no control for, entered as JSON text. `unit` is
  the unit a description ends with in brackets ("Potential of step 1 [V]"),
  which is then left out of `description`. `enabled_by` names the boolean
  field that switches this one on: `current_limit_enable` for
  `current_limit`, `potential_limit_enable` for `potential_limit_low`.

  A field of kind `:object` has `members`; a member is a field whose `name`
  is `<field>.<member>` (the key of its entry) and whose `member` is its
  name in the object. A member's `default` is its value in the default of
  its object, and it has none where the schema gives the object none: the
  node then knows the default and the form does not, so the member starts
  empty.
  """
  @type field :: %{
          name: String.t(),
          title: String.t(),
          description: String.t() | nil,
          unit: String.t() | nil,
          enabled_by: String.t() | nil,
          kind: :number | :integer | :boolean | :enum | :string | :json | :object,
          members: [field()],
          member: String.t() | nil,
          default: term(),
          has_default: boolean(),
          minimum: number() | nil,
          maximum: number() | nil,
          options: [String.t()]
        }

  @type technique :: %{name: String.t(), description: String.t() | nil, fields: [field()]}

  @type entries :: %{String.t() => String.t()}

  @doc """
  The techniques of a schema, in the schema's order with their fields in
  the schema's order (but a switch before what it switches, see `t:field/0`),
  or `:error` when it is not JSON or lists none.
  """
  @spec parse(term()) :: {:ok, [technique()]} | :error
  def parse(json) when is_binary(json) do
    with {:ok, %Jason.OrderedObject{} = root} <- Jason.decode(json, objects: :ordered_objects),
         [_ | _] = techniques <- techniques(root) do
      {:ok, techniques}
    else
      _ -> :error
    end
  end

  def parse(_other), do: :error

  defp techniques(root) do
    variants =
      case root["oneOf"] || root["anyOf"] do
        list when is_list(list) -> list
        _ -> [root]
      end

    variants
    |> Enum.flat_map(&List.wrap(technique(resolve(&1, root), root)))
    |> Enum.uniq_by(& &1.name)
  end

  defp technique(%Jason.OrderedObject{} = item, root) do
    with %Jason.OrderedObject{} = properties <- item["properties"],
         %Jason.OrderedObject{} = technique <- properties["technique"],
         name when is_binary(name) <- technique["const"],
         %Jason.OrderedObject{} = parameters <- resolve(properties["parameters"], root),
         %Jason.OrderedObject{values: fields} <- parameters["properties"] do
      %{
        name: name,
        description: text(parameters["description"]),
        fields:
          switched(
            for({field, %Jason.OrderedObject{} = info} <- fields, do: field(field, info, root))
          )
      }
    else
      _ -> nil
    end
  end

  defp technique(_other, _root), do: nil

  # What a `{"$ref": "#/$defs/Name"}` refers to (also inside a one-member
  # `allOf`, as older Pydantic versions wrap it); anything else is itself.
  defp resolve(%Jason.OrderedObject{} = object, root) do
    case {object["$ref"], object["allOf"]} do
      {"#/$defs/" <> name, _} -> root["$defs"] && root["$defs"][name]
      {nil, [%Jason.OrderedObject{} = only]} -> resolve(only, root)
      _ -> object
    end
  end

  defp resolve(other, _root), do: other

  # Each field with the switch (`<base>_enable`) of the base its name
  # starts with, and each switch moved up to before the first field it
  # switches: the form then reads "enable, then what is enabled".
  defp switched(fields) do
    switches =
      for %{kind: :boolean, name: name} <- fields,
          String.ends_with?(name, "_enable"),
          do: {String.replace_suffix(name, "_enable", ""), name}

    fields =
      Enum.map(fields, fn field ->
        switch =
          Enum.find_value(switches, fn {base, switch} ->
            if field.name == base or String.starts_with?(field.name, base <> "_"),
              do: switch != field.name && switch
          end)

        %{field | enabled_by: switch || nil}
      end)

    Enum.reduce(switches, fields, fn {_base, name}, fields ->
      switch = Enum.find(fields, &(&1.name == name))
      rest = List.delete(fields, switch)

      case Enum.find_index(rest, &(&1.enabled_by == name)) do
        nil -> fields
        index -> List.insert_at(rest, index, switch)
      end
    end)
  end

  defp field(name, info, root) do
    case members(name, info, root) do
      [_ | _] = members -> %{plain(name, info) | kind: :object, members: members}
      [] -> plain(name, info)
    end
  end

  defp plain(name, info) do
    {kind, options} = kind(info)
    {description, unit} = unit(text(info["description"]))

    %{
      name: name,
      title: text(info["title"]) || titled(name),
      description: description,
      unit: unit,
      enabled_by: nil,
      kind: kind,
      members: [],
      member: nil,
      default: info["default"],
      has_default: Enum.any?(info.values, &match?({"default", _}, &1)),
      minimum: number(info["minimum"]),
      maximum: number(info["maximum"]),
      options: options
    }
  end

  # The members of a field that is an object of plain values only, each at
  # its value in the field's default; `[]` for any other field.
  defp members(name, info, root) do
    with nil <- info["enum"],
         %Jason.OrderedObject{} = object <- resolve(info, root),
         "object" <- object["type"],
         %Jason.OrderedObject{values: [_ | _] = properties} <- object["properties"],
         members =
           for({member, %Jason.OrderedObject{} = i} <- properties, do: {member, plain(member, i)}),
         true <- length(members) == length(properties),
         true <- Enum.all?(members, fn {_member, field} -> field.kind != :json end) do
      default = default_of(info)

      for {member, field} <- members do
        %{
          field
          | name: name <> "." <> member,
            member: member,
            has_default: is_map(default) and is_map_key(default, member),
            default: is_map(default) && default[member]
        }
      end
    else
      _ -> []
    end
  end

  defp default_of(info) do
    case info["default"] do
      %Jason.OrderedObject{values: values} -> Map.new(values)
      _ -> nil
    end
  end

  # a name as Pydantic titles it: "scan_limit_1" is "Scan Limit 1"
  defp titled(name),
    do: name |> String.split("_", trim: true) |> Enum.map_join(" ", &String.capitalize/1)

  # a description's unit: what it ends with in brackets
  defp unit(nil), do: {nil, nil}

  defp unit(description) do
    case Regex.run(~r/^(.*\S)\s*\[([^\[\]]{1,12})\]\s*$/s, description) do
      [_, rest, unit] -> {rest, unit}
      _ -> {description, nil}
    end
  end

  @doc """
  Whether the form's entries switch `field` on: true unless the field has a
  switch (`enabled_by`) that is off.
  """
  @spec enabled?(field(), entries()) :: boolean()
  def enabled?(%{enabled_by: nil}, _entries), do: true
  def enabled?(%{enabled_by: switch}, entries), do: Map.get(entries, switch) != "false"

  defp kind(info) do
    case {info["enum"], info["type"]} do
      {[_ | _] = options, _} ->
        if Enum.all?(options, &is_binary/1), do: {:enum, options}, else: {:json, []}

      {_, "number"} ->
        {:number, []}

      {_, "integer"} ->
        {:integer, []}

      {_, "boolean"} ->
        {:boolean, []}

      {_, "string"} ->
        {:string, []}

      _ ->
        {:json, []}
    end
  end

  defp text(value) when is_binary(value), do: value
  defp text(_other), do: nil

  defp number(value) when is_number(value), do: value
  defp number(_other), do: nil

  ## Entries

  @doc """
  What the form of `technique` has a control for, in its order: every plain
  field, and of an object its members.
  """
  @spec inputs(technique()) :: [field()]
  def inputs(technique), do: Enum.flat_map(technique.fields, &inputs_of/1)

  defp inputs_of(%{kind: :object, members: members}), do: members
  defp inputs_of(field), do: [field]

  @doc "The entries a form of `technique` starts with: every input at its default."
  @spec defaults(technique()) :: entries()
  def defaults(technique) do
    Map.new(inputs(technique), fn field ->
      {field.name, if(field.has_default, do: entry(field, field.default), else: "")}
    end)
  end

  @doc """
  The entries of a form for an item with `parameters`: each input at the
  item's value, at its default where the item has none.
  """
  @spec entries(technique(), %{String.t() => term()}) :: entries()
  def entries(technique, parameters) do
    Map.merge(
      defaults(technique),
      for(
        field <- technique.fields,
        input <- inputs_of(field),
        {:ok, value} <- [present(parameters, field, input)],
        into: %{},
        do: {input.name, entry(input, value)}
      )
    )
  end

  # the value an item has for an input: of an object, its member
  defp present(parameters, %{kind: :object, name: name}, %{member: member}) do
    case parameters do
      %{^name => %{^member => value}} -> {:ok, value}
      _ -> :error
    end
  end

  defp present(parameters, %{name: name}, _input), do: Map.fetch(parameters, name)

  @doc "A value as the text of its field."
  @spec entry(field(), term()) :: String.t()
  def entry(%{kind: kind}, value) when kind in [:string, :enum] and is_binary(value), do: value
  def entry(_field, value), do: show(value)

  @doc "A value of a parameter as text, for a list or a summary."
  @spec show(term()) :: String.t()
  def show(value) when is_binary(value), do: value
  def show(value), do: Jason.encode!(value)

  @doc """
  The value of an entry: `{:ok, value}`, `:empty` for a field left empty
  (the parameter is then not sent, and the node uses its default), or
  `{:error, message}` when the text does not fit the field's type or range.
  """
  @spec cast(field(), String.t()) :: {:ok, term()} | :empty | {:error, String.t()}
  def cast(%{kind: :string, has_default: true}, text) when is_binary(text), do: {:ok, text}

  def cast(field, text) when is_binary(text) do
    case String.trim(text) do
      "" -> :empty
      trimmed -> cast_filled(field, trimmed)
    end
  end

  defp cast_filled(%{kind: :number} = field, text) do
    case {Integer.parse(text), Float.parse(text)} do
      {{value, ""}, _} -> in_range(field, value)
      {_, {value, ""}} -> in_range(field, value)
      _ -> {:error, "a number is needed"}
    end
  end

  defp cast_filled(%{kind: :integer} = field, text) do
    case Integer.parse(text) do
      {value, ""} -> in_range(field, value)
      _ -> {:error, "a whole number is needed"}
    end
  end

  defp cast_filled(%{kind: :boolean}, "true"), do: {:ok, true}
  defp cast_filled(%{kind: :boolean}, "false"), do: {:ok, false}
  defp cast_filled(%{kind: :boolean}, _text), do: {:error, "true or false is needed"}

  defp cast_filled(%{kind: :enum, options: options}, text) do
    if text in options, do: {:ok, text}, else: {:error, "one of #{Enum.join(options, ", ")}"}
  end

  defp cast_filled(%{kind: :string}, text), do: {:ok, text}

  defp cast_filled(%{kind: :json}, text) do
    case Jason.decode(text) do
      {:ok, value} -> {:ok, value}
      {:error, _} -> {:error, "valid JSON is needed"}
    end
  end

  defp in_range(%{minimum: minimum}, value) when is_number(minimum) and value < minimum,
    do: {:error, "at least #{show(minimum)}"}

  defp in_range(%{maximum: maximum}, value) when is_number(maximum) and value > maximum,
    do: {:error, "at most #{show(maximum)}"}

  defp in_range(_field, value), do: {:ok, value}

  @doc "What is wrong with the entries of a form, per input name; empty when nothing is."
  @spec errors(technique(), entries()) :: %{String.t() => String.t()}
  def errors(technique, entries) do
    for field <- inputs(technique),
        {:error, message} <- [cast(field, Map.get(entries, field.name, ""))],
        into: %{},
        do: {field.name, message}
  end

  @doc """
  The queue item of `technique` with the form's entries, as `_submit` takes
  it, or the errors of the entries. A field left empty is left out, and so
  is an object with every member left empty; an object with some members
  filled is sent with those, and the node sets the others.
  """
  @spec item(technique(), entries()) ::
          {:ok, %{String.t() => term()}} | {:error, %{String.t() => String.t()}}
  def item(technique, entries) do
    with {:ok, parameters} <- values(technique, entries) do
      {:ok, %{"technique" => technique.name, "parameters" => parameters}}
    end
  end

  @doc """
  The entries that differ from an item's present `parameters`, as `_edit`
  merges them into the item, or the errors of the entries. Empty when the
  user changed nothing; a field left empty changes nothing, and a parameter
  the item does not list counts as being at its default. A changed object
  is sent whole, with the members the user left as the item has them.
  """
  @spec changes(technique(), entries(), %{String.t() => term()}) ::
          {:ok, %{String.t() => term()}} | {:error, %{String.t() => String.t()}}
  def changes(technique, entries, parameters) do
    with {:ok, values} <- values(technique, entries) do
      fields = Map.new(technique.fields, &{&1.name, &1})

      changed =
        for {name, typed} <- values,
            value <- [whole(parameters, fields[name], typed)],
            not same?(parameters, fields[name], value),
            into: %{},
            do: {name, value}

      {:ok, changed}
    end
  end

  # an object as it is after the change: the item's, with the members typed
  defp whole(parameters, %{kind: :object, name: name}, value) do
    case parameters do
      %{^name => %{} = present} -> Map.merge(present, value)
      _ -> value
    end
  end

  defp whole(_parameters, _field, value), do: value

  # 1 and 1.0 are the same setting
  defp same?(parameters, field, value) do
    case Map.fetch(parameters, field.name) do
      {:ok, present} -> present == value
      :error -> field.has_default and default_value(field) == value
    end
  end

  defp default_value(%{default: %Jason.OrderedObject{values: values}}), do: Map.new(values)
  defp default_value(%{default: default}), do: default

  defp values(technique, entries) do
    case errors(technique, entries) do
      errors when map_size(errors) == 0 ->
        values =
          for field <- technique.fields,
              {:ok, value} <- [value(field, entries)],
              into: %{},
              do: {field.name, value}

        {:ok, values}

      errors ->
        {:error, errors}
    end
  end

  defp value(%{kind: :object, members: members}, entries) do
    filled =
      for member <- members,
          {:ok, value} <- [cast(member, Map.get(entries, member.name, ""))],
          into: %{},
          do: {member.member, value}

    if map_size(filled) == 0, do: :empty, else: {:ok, filled}
  end

  defp value(field, entries), do: cast(field, Map.get(entries, field.name, ""))
end
