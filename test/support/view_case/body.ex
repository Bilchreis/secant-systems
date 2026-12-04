defmodule SecantSystems.ViewCase.Body do
  @moduledoc false
  # Renders a view body inside a live component, so live components in the
  # body (the plot of `sv_plot`) render too. The wrapping <div> gives the
  # component the single root tag it needs; the service renders the body as
  # a function component, which needs none.
  use Phoenix.LiveComponent

  def render(assigns) do
    ~H"""
    <div>{@body.(SecantServiceWeb.SystemView.body_assigns(assigns))}</div>
    """
  end
end
