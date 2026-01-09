defmodule Chorequest.Notifications.NotificationWorker do
  @moduledoc """
  GenServer that listens to PubSub events and sends push notifications.
  """

  use GenServer

  alias Chorequest.Notifications

  def start_link(_) do
    GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  end

  @impl true
  def init(_) do
    # Subscribe to all family topics
    Phoenix.PubSub.subscribe(Chorequest.PubSub, "notifications:*")
    {:ok, %{}}
  end

  @doc """
  Send a notification when a chore is completed (notify parents).
  """
  def notify_chore_completed(family_id, kid_name, chore_title) do
    Task.start(fn ->
      Notifications.notify_parents(
        family_id,
        "Chore Completed!",
        "#{kid_name} finished '#{chore_title}'",
        tag: "chore_completed",
        data: %{type: "chore_completed"}
      )
    end)
  end

  @doc """
  Send a notification when a chore is approved (notify the kid).
  """
  def notify_chore_approved(user_id, chore_title, points) do
    Task.start(fn ->
      Notifications.notify_user(
        user_id,
        "Great job!",
        "Your chore '#{chore_title}' was approved! +#{points} points",
        tag: "chore_approved",
        data: %{type: "chore_approved"}
      )
    end)
  end

  @doc """
  Send a notification when a chore is rejected (notify the kid).
  """
  def notify_chore_rejected(user_id, chore_title) do
    Task.start(fn ->
      Notifications.notify_user(
        user_id,
        "Try Again",
        "Your chore '#{chore_title}' needs another attempt",
        tag: "chore_rejected",
        data: %{type: "chore_rejected"}
      )
    end)
  end

  @doc """
  Send a notification when a reward is claimed (notify parents).
  """
  def notify_reward_claimed(family_id, kid_name, reward_title) do
    Task.start(fn ->
      Notifications.notify_parents(
        family_id,
        "Reward Request",
        "#{kid_name} wants to redeem '#{reward_title}'",
        tag: "reward_claimed",
        data: %{type: "reward_claimed"}
      )
    end)
  end

  @doc """
  Send a notification when a reward is approved (notify the kid).
  """
  def notify_reward_approved(user_id, reward_title) do
    Task.start(fn ->
      Notifications.notify_user(
        user_id,
        "Reward Ready!",
        "Your reward '#{reward_title}' has been approved!",
        tag: "reward_approved",
        data: %{type: "reward_approved"}
      )
    end)
  end

  @doc """
  Send a notification when a new chore is assigned (notify the kid).
  """
  def notify_chore_assigned(user_id, chore_title, points) do
    Task.start(fn ->
      Notifications.notify_user(
        user_id,
        "New Chore!",
        "'#{chore_title}' has been assigned to you (+#{points} pts)",
        tag: "new_chore",
        data: %{type: "new_chore"}
      )
    end)
  end

  @doc """
  Send a notification for overdue chores (notify parents).
  """
  def notify_overdue_chores(family_id, count) do
    Task.start(fn ->
      Notifications.notify_parents(
        family_id,
        "Overdue Chores",
        "#{count} #{if count == 1, do: "chore is", else: "chores are"} past due!",
        tag: "overdue_chores",
        data: %{type: "overdue_chores"}
      )
    end)
  end

  @doc """
  Send a notification when a timed reward expires (notify the kid and family).
  """
  def notify_timer_expired(user_id, reward_title) do
    Task.start(fn ->
      Notifications.notify_user(
        user_id,
        "Time's Up!",
        "Your '#{reward_title}' time has ended",
        tag: "timer_expired",
        data: %{type: "timer_expired"}
      )
    end)
  end

  @doc """
  Send a notification when a timed reward starts (notify family).
  """
  def notify_timer_started(family_id, kid_name, reward_title, duration_minutes) do
    Task.start(fn ->
      Notifications.notify_parents(
        family_id,
        "Timer Started",
        "#{kid_name} started #{duration_minutes} min of '#{reward_title}'",
        tag: "timer_started",
        data: %{type: "timer_started"}
      )
    end)
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end
end
