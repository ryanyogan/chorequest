defmodule ChorequestWeb.Dashboard.DashboardLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Accounts.User

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    cond do
      # User has no family - redirect to onboarding
      is_nil(user.family_id) ->
        {:ok, push_navigate(socket, to: ~p"/onboarding")}

      # Kid user - go to kid dashboard
      User.kid?(user) ->
        {:ok, push_navigate(socket, to: ~p"/dashboard/kid")}

      # Parent user - go to parent dashboard
      true ->
        {:ok, push_navigate(socket, to: ~p"/dashboard/parent")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex items-center justify-center min-h-screen">
      <span class="loading loading-spinner loading-lg text-primary"></span>
    </div>
    """
  end
end
