defmodule Chorequest.Rewards.TimedRewardServer do
  @moduledoc """
  GenServer for managing timed reward countdowns.

  Tracks active timed rewards and broadcasts when they expire.
  Allows starting, stopping, and checking status of timed rewards.
  """
  use GenServer

  alias Chorequest.Rewards
  alias Chorequest.Rewards.{Reward, RewardClaim}
  alias Chorequest.Repo

  require Logger

  @topic "timed_rewards"

  # ============================================================================
  # Public API
  # ============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a timed reward countdown.
  Returns {:ok, claim} or {:error, reason}.
  """
  def start_timer(claim_id) do
    GenServer.call(__MODULE__, {:start_timer, claim_id})
  end

  @doc """
  Stops a timed reward early (e.g., parent stops screen time).
  """
  def stop_timer(claim_id) do
    GenServer.call(__MODULE__, {:stop_timer, claim_id})
  end

  @doc """
  Gets the remaining seconds for an active timed reward.
  Returns 0 if not active.
  """
  def remaining_seconds(claim_id) do
    GenServer.call(__MODULE__, {:remaining_seconds, claim_id})
  end

  @doc """
  Lists all active timed rewards for a family.
  """
  def list_active_for_family(family_id) do
    GenServer.call(__MODULE__, {:list_active_for_family, family_id})
  end

  @doc """
  Subscribe to timed reward events for a family.
  """
  def subscribe(family_id) do
    Phoenix.PubSub.subscribe(Chorequest.PubSub, "#{@topic}:#{family_id}")
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    # State: %{claim_id => %{timer_ref: ref, expires_at: datetime, family_id: id}}
    state = %{timers: %{}}

    # Recover any active timers from the database on startup
    state = recover_active_timers(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:start_timer, claim_id}, _from, state) do
    claim = Rewards.get_claim!(claim_id) |> Repo.preload([:reward])
    reward = claim.reward

    if claim.status != "in_wallet" do
      {:reply, {:error, :not_in_wallet}, state}
    else
      if reward.reward_type != "timed" or is_nil(reward.duration_minutes) do
        {:reply, {:error, :not_timed_reward}, state}
      else
        # Activate the claim
        case activate_claim(claim, reward.duration_minutes) do
          {:ok, updated_claim} ->
            # Schedule the expiration timer
            timer_ref = schedule_expiration(claim_id, reward.duration_minutes * 60 * 1000)

            # Update state
            timer_info = %{
              timer_ref: timer_ref,
              expires_at: updated_claim.expires_at,
              family_id: reward.family_id,
              user_id: claim.claimed_by_id
            }

            new_state = put_in(state, [:timers, claim_id], timer_info)

            # Broadcast that a timer started
            broadcast(reward.family_id, {:timer_started, updated_claim})

            {:reply, {:ok, updated_claim}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
      end
    end
  end

  @impl true
  def handle_call({:stop_timer, claim_id}, _from, state) do
    case get_in(state, [:timers, claim_id]) do
      nil ->
        {:reply, {:error, :not_active}, state}

      timer_info ->
        # Cancel the timer
        Process.cancel_timer(timer_info.timer_ref)

        # Complete the claim early
        claim = Rewards.get_claim!(claim_id) |> Repo.preload([:reward])

        case complete_claim(claim) do
          {:ok, updated_claim} ->
            # Remove from state
            {_, new_state} = pop_in(state, [:timers, claim_id])

            # Broadcast that timer was stopped
            broadcast(timer_info.family_id, {:timer_stopped, updated_claim})

            {:reply, {:ok, updated_claim}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:remaining_seconds, claim_id}, _from, state) do
    case get_in(state, [:timers, claim_id]) do
      nil ->
        {:reply, 0, state}

      %{expires_at: expires_at} ->
        remaining = DateTime.diff(expires_at, DateTime.utc_now(), :second)
        {:reply, max(0, remaining), state}
    end
  end

  @impl true
  def handle_call({:list_active_for_family, family_id}, _from, state) do
    active_claims =
      state.timers
      |> Enum.filter(fn {_id, info} -> info.family_id == family_id end)
      |> Enum.map(fn {claim_id, info} ->
        claim = Rewards.get_claim!(claim_id) |> Repo.preload([:reward, :claimed_by])
        remaining = DateTime.diff(info.expires_at, DateTime.utc_now(), :second)
        %{claim: claim, remaining_seconds: max(0, remaining)}
      end)

    {:reply, active_claims, state}
  end

  @impl true
  def handle_info({:timer_expired, claim_id}, state) do
    case get_in(state, [:timers, claim_id]) do
      nil ->
        {:noreply, state}

      timer_info ->
        # Complete the claim
        claim = Rewards.get_claim!(claim_id) |> Repo.preload([:reward, :claimed_by])

        case complete_claim(claim) do
          {:ok, updated_claim} ->
            # Remove from state
            {_, new_state} = pop_in(state, [:timers, claim_id])

            # Broadcast that timer expired
            broadcast(timer_info.family_id, {:timer_expired, updated_claim})

            # Send push notification
            Chorequest.Notifications.NotificationWorker.notify_timer_expired(
              claim.claimed_by_id,
              claim.reward.title
            )

            Logger.info("Timed reward expired: #{claim.reward.title} for user #{claim.claimed_by_id}")

            {:noreply, new_state}

          {:error, reason} ->
            Logger.error("Failed to complete timed reward #{claim_id}: #{inspect(reason)}")
            {:noreply, state}
        end
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp activate_claim(claim, duration_minutes) do
    claim
    |> RewardClaim.activate_changeset(duration_minutes)
    |> Repo.update()
  end

  defp complete_claim(claim) do
    claim
    |> RewardClaim.complete_changeset()
    |> Repo.update()
  end

  defp schedule_expiration(claim_id, milliseconds) do
    Process.send_after(self(), {:timer_expired, claim_id}, milliseconds)
  end

  defp broadcast(family_id, message) do
    Phoenix.PubSub.broadcast(Chorequest.PubSub, "#{@topic}:#{family_id}", message)
  end

  defp recover_active_timers(state) do
    # Find all claims with status "active" and reschedule their timers
    import Ecto.Query

    active_claims =
      RewardClaim
      |> where(status: "active")
      |> where([c], not is_nil(c.expires_at))
      |> Repo.all()
      |> Repo.preload([:reward])

    Enum.reduce(active_claims, state, fn claim, acc ->
      remaining_ms = DateTime.diff(claim.expires_at, DateTime.utc_now(), :millisecond)

      if remaining_ms > 0 do
        # Schedule the timer
        timer_ref = schedule_expiration(claim.id, remaining_ms)

        timer_info = %{
          timer_ref: timer_ref,
          expires_at: claim.expires_at,
          family_id: claim.reward.family_id,
          user_id: claim.claimed_by_id
        }

        put_in(acc, [:timers, claim.id], timer_info)
      else
        # Already expired, complete it
        complete_claim(claim)
        acc
      end
    end)
  end
end
