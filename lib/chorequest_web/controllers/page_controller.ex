defmodule ChorequestWeb.PageController do
  use ChorequestWeb, :controller

  def home(conn, _params) do
    # Redirect logged-in users to dashboard
    if conn.assigns[:current_user] do
      redirect(conn, to: ~p"/dashboard")
    else
      conn
      |> put_root_layout(false)
      |> render(:home, layout: false)
    end
  end
end
