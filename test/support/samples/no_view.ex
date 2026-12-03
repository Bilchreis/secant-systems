defmodule SecantSystems.Samples.NoView do
  @moduledoc "A definition without the optional `view/1` callback."
  @behaviour SecantServiceWeb.SystemDefinition

  def system, do: "NoView"
  def versions, do: [0]
  def roles(0), do: %{}
end
