defmodule ChorequestWeb.PushController do
  use ChorequestWeb, :controller

  alias Chorequest.Notifications

  @doc """
  Returns the VAPID public key for client-side subscription.
  """
  def vapid_key(conn, _params) do
    case Notifications.vapid_public_key() do
      nil ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{error: "Push notifications not configured"})

      key ->
        json(conn, %{vapid_public_key: key})
    end
  end

  @doc """
  Creates or updates a push subscription for the current user.
  """
  def subscribe(conn, %{"subscription" => subscription_data}) do
    user = conn.assigns.current_scope.user

    case Notifications.create_subscription(user.id, subscription_data) do
      {:ok, _subscription} ->
        json(conn, %{status: "subscribed"})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "Failed to subscribe", details: format_errors(changeset)})
    end
  end

  @doc """
  Removes a push subscription.
  """
  def unsubscribe(conn, %{"endpoint" => endpoint}) do
    Notifications.delete_subscription(endpoint)
    json(conn, %{status: "unsubscribed"})
  end

  defp format_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
