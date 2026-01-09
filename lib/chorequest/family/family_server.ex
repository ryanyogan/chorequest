defmodule Chorequest.Family.FamilyServer do
  @moduledoc """
  GenServer that manages real-time family state including:
  - Connected members (presence)
  - Recent activity feed
  - Pending approval counts
  - Streak tracking
  """

  use GenServer
  require Logger

  alias Chorequest.{Chores, Rewards}

  @activity_limit 50
  @timeout :timer.minutes(30)

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the FamilyServer for a given family.
  """
  def start_link(family_id) do
    GenServer.start_link(__MODULE__, family_id, name: via_tuple(family_id))
  end

  @doc """
  Gets the via tuple for registry lookup.
  """
  def via_tuple(family_id) do
    {:via, Registry, {Chorequest.FamilyRegistry, family_id}}
  end

  @doc """
  Ensures a FamilyServer is running for the given family.
  """
  def ensure_started(family_id) do
    case Registry.lookup(Chorequest.FamilyRegistry, family_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> start_supervised(family_id)
    end
  end

  defp start_supervised(family_id) do
    DynamicSupervisor.start_child(
      Chorequest.FamilySupervisor,
      {__MODULE__, family_id}
    )
  end

  @doc """
  Gets the current state of the family server.
  """
  def get_state(family_id) do
    case ensure_started(family_id) do
      {:ok, _pid} -> GenServer.call(via_tuple(family_id), :get_state)
      error -> error
    end
  end

  @doc """
  Registers a user as connected to the family.
  """
  def join(family_id, user_id) do
    case ensure_started(family_id) do
      {:ok, _pid} -> GenServer.cast(via_tuple(family_id), {:join, user_id})
      error -> error
    end
  end

  @doc """
  Unregisters a user from the family.
  """
  def leave(family_id, user_id) do
    case Registry.lookup(Chorequest.FamilyRegistry, family_id) do
      [{_pid, _}] -> GenServer.cast(via_tuple(family_id), {:leave, user_id})
      [] -> :ok
    end
  end

  @doc """
  Adds an activity to the family's activity feed.
  """
  def add_activity(family_id, activity) do
    case ensure_started(family_id) do
      {:ok, _pid} -> GenServer.cast(via_tuple(family_id), {:add_activity, activity})
      error -> error
    end
  end

  @doc """
  Refreshes the pending counts (chores and rewards).
  """
  def refresh_pending_counts(family_id) do
    case ensure_started(family_id) do
      {:ok, _pid} -> GenServer.cast(via_tuple(family_id), :refresh_pending_counts)
      error -> error
    end
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(family_id) do
    Logger.info("Starting FamilyServer for family #{family_id}")

    # Subscribe to chores and rewards updates
    Chores.subscribe(family_id)
    Rewards.subscribe(family_id)

    state = %{
      family_id: family_id,
      connected_members: MapSet.new(),
      recent_activity: [],
      pending_chore_approvals: 0,
      pending_reward_claims: 0,
      last_activity_at: DateTime.utc_now()
    }

    # Load initial counts
    {:ok, load_pending_counts(state), @timeout}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state, @timeout}
  end

  @impl true
  def handle_cast({:join, user_id}, state) do
    new_members = MapSet.put(state.connected_members, user_id)
    broadcast_presence(state.family_id, :user_joined, user_id)
    {:noreply, %{state | connected_members: new_members}, @timeout}
  end

  @impl true
  def handle_cast({:leave, user_id}, state) do
    new_members = MapSet.delete(state.connected_members, user_id)
    broadcast_presence(state.family_id, :user_left, user_id)
    {:noreply, %{state | connected_members: new_members}, @timeout}
  end

  @impl true
  def handle_cast({:add_activity, activity}, state) do
    activity = Map.put(activity, :timestamp, DateTime.utc_now())

    new_activity =
      [activity | state.recent_activity]
      |> Enum.take(@activity_limit)

    broadcast_activity(state.family_id, activity)

    {:noreply, %{state | recent_activity: new_activity, last_activity_at: DateTime.utc_now()}, @timeout}
  end

  @impl true
  def handle_cast(:refresh_pending_counts, state) do
    {:noreply, load_pending_counts(state), @timeout}
  end

  # Handle PubSub messages from Chores context
  @impl true
  def handle_info({:chore_created, chore}, state) do
    activity = %{
      type: :chore_created,
      message: "New chore: #{chore.title}",
      emoji: chore.emoji,
      user_name: chore.created_by.name
    }

    {:noreply, add_activity_to_state(state, activity), @timeout}
  end

  @impl true
  def handle_info({:chore_assigned, chore}, state) do
    activity = %{
      type: :chore_assigned,
      message: "#{chore.assigned_to.name} took on: #{chore.title}",
      emoji: chore.emoji,
      user_name: chore.assigned_to.name
    }

    {:noreply, add_activity_to_state(state, activity), @timeout}
  end

  @impl true
  def handle_info({:completion_submitted, completion}, state) do
    activity = %{
      type: :completion_submitted,
      message: "#{completion.completed_by.name} completed: #{completion.chore.title}",
      emoji: "✅",
      user_name: completion.completed_by.name
    }

    new_state =
      state
      |> add_activity_to_state(activity)
      |> Map.update!(:pending_chore_approvals, &(&1 + 1))

    {:noreply, new_state, @timeout}
  end

  @impl true
  def handle_info({:completion_approved, completion}, state) do
    total_points = completion.chore.points + completion.bonus_points

    activity = %{
      type: :completion_approved,
      message: "#{completion.completed_by.name} earned #{total_points} points!",
      emoji: "⭐",
      user_name: completion.completed_by.name,
      points: total_points
    }

    new_state =
      state
      |> add_activity_to_state(activity)
      |> Map.update!(:pending_chore_approvals, &max(&1 - 1, 0))

    {:noreply, new_state, @timeout}
  end

  @impl true
  def handle_info({:reward_claimed, claim}, state) do
    activity = %{
      type: :reward_claimed,
      message: "#{claim.claimed_by.name} wants: #{claim.reward.title}",
      emoji: claim.reward.emoji,
      user_name: claim.claimed_by.name
    }

    new_state =
      state
      |> add_activity_to_state(activity)
      |> Map.update!(:pending_reward_claims, &(&1 + 1))

    {:noreply, new_state, @timeout}
  end

  @impl true
  def handle_info({:claim_approved, claim}, state) do
    activity = %{
      type: :claim_approved,
      message: "#{claim.claimed_by.name} got: #{claim.reward.title}!",
      emoji: "🎉",
      user_name: claim.claimed_by.name
    }

    new_state =
      state
      |> add_activity_to_state(activity)
      |> Map.update!(:pending_reward_claims, &max(&1 - 1, 0))

    {:noreply, new_state, @timeout}
  end

  @impl true
  def handle_info(:timeout, state) do
    if MapSet.size(state.connected_members) == 0 do
      Logger.info("FamilyServer for family #{state.family_id} shutting down due to inactivity")
      {:stop, :normal, state}
    else
      {:noreply, state, @timeout}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state, @timeout}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp load_pending_counts(state) do
    pending_chores = length(Chores.list_pending_completions(state.family_id))
    pending_rewards = length(Rewards.list_pending_claims(state.family_id))

    %{state | pending_chore_approvals: pending_chores, pending_reward_claims: pending_rewards}
  end

  defp add_activity_to_state(state, activity) do
    activity = Map.put(activity, :timestamp, DateTime.utc_now())

    new_activity =
      [activity | state.recent_activity]
      |> Enum.take(@activity_limit)

    broadcast_activity(state.family_id, activity)

    %{state | recent_activity: new_activity, last_activity_at: DateTime.utc_now()}
  end

  defp broadcast_presence(family_id, event, user_id) do
    Phoenix.PubSub.broadcast(
      Chorequest.PubSub,
      "family_presence:#{family_id}",
      {event, user_id}
    )
  end

  defp broadcast_activity(family_id, activity) do
    Phoenix.PubSub.broadcast(
      Chorequest.PubSub,
      "family_activity:#{family_id}",
      {:new_activity, activity}
    )
  end
end
