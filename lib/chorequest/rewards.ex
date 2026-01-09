defmodule Chorequest.Rewards do
  @moduledoc """
  The Rewards context - manages reward creation and claiming.
  """

  import Ecto.Query, warn: false
  alias Chorequest.Repo
  alias Chorequest.Rewards.{Reward, RewardClaim}
  alias Chorequest.Accounts.User
  alias Chorequest.Notifications.NotificationWorker

  @topic inspect(__MODULE__)

  # ============================================================================
  # PubSub
  # ============================================================================

  @doc """
  Subscribe to reward updates for a family.
  """
  def subscribe(family_id) do
    Phoenix.PubSub.subscribe(Chorequest.PubSub, "#{@topic}:#{family_id}")
  end

  @doc """
  Broadcast reward updates.
  """
  def broadcast(family_id, event, payload) do
    Phoenix.PubSub.broadcast(Chorequest.PubSub, "#{@topic}:#{family_id}", {event, payload})
  end

  # ============================================================================
  # Rewards
  # ============================================================================

  @doc """
  Lists all rewards for a family.
  """
  def list_rewards(family_id) do
    Reward
    |> where(family_id: ^family_id)
    |> order_by(:point_cost)
    |> preload([:created_by])
    |> Repo.all()
  end

  @doc """
  Gets a reward by ID.
  """
  def get_reward!(id) do
    Reward
    |> preload([:created_by, :family, claims: [:claimed_by, :approved_by]])
    |> Repo.get!(id)
  end

  @doc """
  Creates a new reward.
  """
  def create_reward(attrs \\ %{}) do
    %Reward{}
    |> Reward.changeset(attrs)
    |> Repo.insert()
    |> tap_broadcast(:reward_created)
  end

  @doc """
  Updates a reward.
  """
  def update_reward(%Reward{} = reward, attrs) do
    reward
    |> Reward.changeset(attrs)
    |> Repo.update()
    |> tap_broadcast(:reward_updated)
  end

  @doc """
  Deletes a reward.
  """
  def delete_reward(%Reward{} = reward) do
    family_id = reward.family_id

    result = Repo.delete(reward)

    case result do
      {:ok, _} -> broadcast(family_id, :reward_deleted, reward)
      _ -> nil
    end

    result
  end

  @doc """
  Returns a changeset for tracking reward changes.
  """
  def change_reward(%Reward{} = reward, attrs \\ %{}) do
    Reward.changeset(reward, attrs)
  end

  # ============================================================================
  # Reward Claims
  # ============================================================================

  @doc """
  Lists pending claims for approval.
  """
  def list_pending_claims(family_id) do
    RewardClaim
    |> join(:inner, [rc], r in Reward, on: rc.reward_id == r.id)
    |> where([rc, r], r.family_id == ^family_id and rc.status == "pending")
    |> order_by([rc], desc: rc.inserted_at)
    |> preload([rc], [:reward, :claimed_by])
    |> Repo.all()
  end

  @doc """
  Lists claims by a user.
  """
  def list_user_claims(user_id) do
    RewardClaim
    |> where(claimed_by_id: ^user_id)
    |> order_by([rc], desc: rc.inserted_at)
    |> preload([:reward, :approved_by])
    |> Repo.all()
  end

  # ============================================================================
  # Wallet Functions
  # ============================================================================

  @doc """
  Lists all wallet items (approved but not spent) for a user.
  """
  def list_wallet_items(user_id) do
    RewardClaim
    |> where(claimed_by_id: ^user_id, status: "in_wallet")
    |> order_by([rc], desc: rc.updated_at)
    |> preload([:reward, :approved_by])
    |> Repo.all()
  end

  @doc """
  Lists spent rewards for a user.
  """
  def list_spent_rewards(user_id) do
    RewardClaim
    |> where(claimed_by_id: ^user_id, status: "spent")
    |> order_by([rc], desc: rc.spent_at)
    |> preload([:reward, :approved_by])
    |> Repo.all()
  end

  @doc """
  Gets wallet stats for a user.
  """
  def get_wallet_stats(user_id) do
    wallet_count =
      RewardClaim
      |> where(claimed_by_id: ^user_id, status: "in_wallet")
      |> Repo.aggregate(:count)

    spent_count =
      RewardClaim
      |> where(claimed_by_id: ^user_id, status: "spent")
      |> Repo.aggregate(:count)

    pending_count =
      RewardClaim
      |> where(claimed_by_id: ^user_id, status: "pending")
      |> Repo.aggregate(:count)

    %{
      wallet_count: wallet_count,
      spent_count: spent_count,
      pending_count: pending_count
    }
  end

  @doc """
  Marks a wallet item as spent (for instant rewards).
  For timed rewards, use start_timed_reward/1 instead.
  """
  def spend_wallet_item(%RewardClaim{} = claim) do
    claim = Repo.preload(claim, [:reward])

    if claim.status != "in_wallet" do
      {:error, :not_in_wallet}
    else
      # Check if this is a timed reward
      if claim.reward.reward_type == "timed" do
        {:error, :use_start_timed_reward}
      else
        result =
          claim
          |> RewardClaim.spend_changeset()
          |> Repo.update()

        case result do
          {:ok, updated_claim} ->
            updated_claim = Repo.preload(updated_claim, [:reward, :claimed_by, :approved_by])
            broadcast(claim.reward.family_id, :wallet_item_spent, updated_claim)
            {:ok, updated_claim}

          error ->
            error
        end
      end
    end
  end

  @doc """
  Starts a timed reward countdown.
  Delegates to the TimedRewardServer.
  """
  def start_timed_reward(claim_id) do
    Chorequest.Rewards.TimedRewardServer.start_timer(claim_id)
  end

  @doc """
  Stops a timed reward early.
  Delegates to the TimedRewardServer.
  """
  def stop_timed_reward(claim_id) do
    Chorequest.Rewards.TimedRewardServer.stop_timer(claim_id)
  end

  @doc """
  Lists all active timed rewards for a family.
  """
  def list_active_timed_rewards(family_id) do
    Chorequest.Rewards.TimedRewardServer.list_active_for_family(family_id)
  end

  @doc """
  Lists active timed rewards for a specific user.
  """
  def list_user_active_rewards(user_id) do
    RewardClaim
    |> where(claimed_by_id: ^user_id, status: "active")
    |> order_by([rc], asc: rc.expires_at)
    |> preload([:reward, :approved_by])
    |> Repo.all()
  end

  @doc """
  Subscribe to timed reward events for a family.
  """
  def subscribe_timed_rewards(family_id) do
    Chorequest.Rewards.TimedRewardServer.subscribe(family_id)
  end

  @doc """
  Gets a claim by ID.
  """
  def get_claim!(id) do
    RewardClaim
    |> preload([:reward, :claimed_by, :approved_by])
    |> Repo.get!(id)
  end

  @doc """
  Lists all wallet items in a family (for parents to see all kids' wallets).
  """
  def list_family_wallet_items(family_id) do
    RewardClaim
    |> join(:inner, [rc], r in Reward, on: rc.reward_id == r.id)
    |> where([rc, r], r.family_id == ^family_id and rc.status == "in_wallet")
    |> order_by([rc], desc: rc.updated_at)
    |> preload([rc], [:reward, :claimed_by, :approved_by])
    |> Repo.all()
  end

  @doc """
  Claims a reward for a user.
  Deducts points immediately and adds the reward to their wallet.
  Returns {:error, :insufficient_points} if user doesn't have enough points.
  """
  def claim_reward(%Reward{} = reward, %User{} = user) do
    if user.points < reward.point_cost do
      {:error, :insufficient_points}
    else
      Repo.transaction(fn ->
        # Deduct points from user
        new_points = user.points - reward.point_cost

        {:ok, updated_user} =
          user
          |> User.points_changeset(%{points: new_points})
          |> Repo.update()

        # Create claim with status "in_wallet" (skip pending approval)
        attrs = %{
          reward_id: reward.id,
          claimed_by_id: user.id,
          status: "in_wallet"
        }

        {:ok, claim} =
          %RewardClaim{}
          |> RewardClaim.changeset(attrs)
          |> Repo.insert()

        {claim, updated_user}
      end)
      |> case do
        {:ok, {claim, _updated_user}} ->
          claim = Repo.preload(claim, [:reward, :claimed_by])
          broadcast(reward.family_id, :reward_claimed, claim)

          # Notify parents that reward was claimed
          NotificationWorker.notify_reward_claimed(
            reward.family_id,
            user.name,
            reward.title
          )

          {:ok, claim}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Approves a reward claim, deducting points from the kid.
  """
  def approve_claim(%RewardClaim{} = claim, %User{} = approver) do
    claim = Repo.preload(claim, [:reward, :claimed_by])
    reward = claim.reward
    kid = claim.claimed_by

    # Check if kid still has enough points
    if kid.points < reward.point_cost do
      {:error, :insufficient_points}
    else
      Repo.transaction(fn ->
        # Approve the claim
        {:ok, updated_claim} =
          claim
          |> RewardClaim.approve_changeset(approver.id)
          |> Repo.update()

        # Deduct points from kid
        new_points = kid.points - reward.point_cost

        {:ok, _kid} =
          kid
          |> User.points_changeset(%{points: new_points})
          |> Repo.update()

        updated_claim
      end)
      |> case do
        {:ok, claim} ->
          claim = Repo.preload(claim, [:reward, :claimed_by, :approved_by])
          broadcast(reward.family_id, :claim_approved, claim)

          # Send push notification to the kid
          NotificationWorker.notify_reward_approved(kid.id, reward.title)

          {:ok, claim}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Rejects a reward claim.
  """
  def reject_claim(%RewardClaim{} = claim, %User{} = approver) do
    claim = Repo.preload(claim, [:reward])
    reward = claim.reward

    result =
      claim
      |> RewardClaim.reject_changeset(approver.id)
      |> Repo.update()

    case result do
      {:ok, updated_claim} ->
        updated_claim = Repo.preload(updated_claim, [:reward, :claimed_by, :approved_by])
        broadcast(reward.family_id, :claim_rejected, updated_claim)
        {:ok, updated_claim}

      error ->
        error
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp tap_broadcast({:ok, reward} = _result, event) do
    reward = Repo.preload(reward, [:created_by])
    broadcast(reward.family_id, event, reward)
    {:ok, reward}
  end

  defp tap_broadcast(error, _event), do: error
end
