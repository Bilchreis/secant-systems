defmodule SecantSystems.ViewCase.Body do
  @moduledoc false
  # Renders a view body, or all pages of a view with its tabs as the service
  # does, inside a live component, so live components in the body (the plot of
  # `sv_plot`) render too. The wrapping <div> gives the component the single
  # root tag it needs; the service renders them as function components, which
  # need none.
  use Phoenix.LiveComponent

  import SecantServiceWeb.SystemViewComponents.Pages

  def render(%{pages: _} = assigns) do
    ~H"""
    <div>
      <.page_tabs pages={@pages} sys={@sys} base="/view" />
      <.view_pages pages={@pages} sys={@sys} />
    </div>
    """
  end

  def render(assigns) do
    ~H"""
    <div>{@body.(SecantServiceWeb.SystemView.body_assigns(assigns))}</div>
    """
  end
end
