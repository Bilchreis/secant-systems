defmodule SecantSystems.ViewCase.Body do
  @moduledoc false
  # Renders a view body inside a live component, so live components in the
  # body (the plot of `sv_plot`) render too.
  use Phoenix.LiveComponent

  def render(assigns), do: assigns.body.(SecantServiceWeb.SystemView.body_assigns(assigns))
end
