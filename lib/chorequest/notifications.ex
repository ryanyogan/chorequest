defmodule Chorequest.Notifications do
  @moduledoc """
  Context for managing push notifications and subscriptions.
  """

  import Ecto.Query, warn: false
  alias Chorequest.Repo
  alias Chorequest.Notifications.PushSubscription

  @doc """
  Creates a push subscription for a user.
  """
  def create_subscription(user_id, subscription_data) do
    attrs = %{
      user_id: user_id,
      endpoint: subscription_data["endpoint"],
      p256dh: get_in(subscription_data, ["keys", "p256dh"]),
      auth: get_in(subscription_data, ["keys", "auth"]),
      device_name: subscription_data["device_name"]
    }

    %PushSubscription{}
    |> PushSubscription.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:p256dh, :auth, :device_name, :active, :updated_at]},
      conflict_target: :endpoint
    )
  end

  @doc """
  Deletes a push subscription by endpoint.
  """
  def delete_subscription(endpoint) do
    PushSubscription
    |> where(endpoint: ^endpoint)
    |> Repo.delete_all()
  end

  @doc """
  Lists all active subscriptions for a user.
  """
  def list_user_subscriptions(user_id) do
    PushSubscription
    |> where(user_id: ^user_id, active: true)
    |> Repo.all()
  end

  @doc """
  Lists all active subscriptions for a family.
  """
  def list_family_subscriptions(family_id) do
    PushSubscription
    |> join(:inner, [ps], u in assoc(ps, :user))
    |> where([ps, u], u.family_id == ^family_id and ps.active == true)
    |> preload(:user)
    |> Repo.all()
  end

  @doc """
  Sends a push notification to a single subscription.
  """
  def send_notification(subscription, title, body, opts \\ []) do
    payload = %{
      "title" => title,
      "body" => body,
      "icon" => Keyword.get(opts, :icon, "/images/logo.svg"),
      "badge" => Keyword.get(opts, :badge, "/images/badge.png"),
      "tag" => Keyword.get(opts, :tag),
      "data" => Keyword.get(opts, :data, %{})
    }

    web_push_subscription = %{
      keys: %{
        p256dh: subscription.p256dh,
        auth: subscription.auth
      },
      endpoint: subscription.endpoint
    }

    case WebPushElixir.send_notification(web_push_subscription, Jason.encode!(payload)) do
      {:ok, _response} ->
        :ok

      {:error, %{status_code: 410}} ->
        # Subscription expired, remove it
        delete_subscription(subscription.endpoint)
        {:error, :expired}

      {:error, %{status_code: 404}} ->
        # Subscription not found, remove it
        delete_subscription(subscription.endpoint)
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Sends a push notification to all of a user's devices.
  """
  def notify_user(user_id, title, body, opts \\ []) do
    subscriptions = list_user_subscriptions(user_id)

    results =
      Enum.map(subscriptions, fn sub ->
        send_notification(sub, title, body, opts)
      end)

    {:ok, results}
  end

  @doc """
  Sends a push notification to all family members except specified user.
  """
  def notify_family(family_id, title, body, opts \\ []) do
    exclude_user_id = Keyword.get(opts, :exclude_user_id)

    subscriptions =
      list_family_subscriptions(family_id)
      |> Enum.reject(fn sub ->
        exclude_user_id && sub.user_id == exclude_user_id
      end)

    results =
      Enum.map(subscriptions, fn sub ->
        send_notification(sub, title, body, opts)
      end)

    {:ok, results}
  end

  @doc """
  Notifies parents in a family about a specific event.
  """
  def notify_parents(family_id, title, body, opts \\ []) do
    subscriptions =
      list_family_subscriptions(family_id)
      |> Enum.filter(fn sub -> sub.user.role == "parent" end)

    results =
      Enum.map(subscriptions, fn sub ->
        send_notification(sub, title, body, opts)
      end)

    {:ok, results}
  end

  @doc """
  Notifies kids in a family about a specific event.
  """
  def notify_kids(family_id, title, body, opts \\ []) do
    exclude_user_id = Keyword.get(opts, :exclude_user_id)

    subscriptions =
      list_family_subscriptions(family_id)
      |> Enum.filter(fn sub -> sub.user.role == "kid" end)
      |> Enum.reject(fn sub ->
        exclude_user_id && sub.user_id == exclude_user_id
      end)

    results =
      Enum.map(subscriptions, fn sub ->
        send_notification(sub, title, body, opts)
      end)

    {:ok, results}
  end

  @doc """
  Gets the VAPID public key for client-side configuration.
  """
  def vapid_public_key do
    Application.get_env(:web_push_elixir, :vapid_public_key)
  end
end
