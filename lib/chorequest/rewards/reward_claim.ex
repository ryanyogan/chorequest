defmodule Chorequest.Rewards.RewardClaim do
  use Ecto.Schema
  import Ecto.Changeset

  # Statuses:
  # - pending: waiting for parent approval
  # - in_wallet: approved, ready to use
  # - active: timed reward is currently in use (countdown running)
  # - spent: instant reward used, or timed reward completed
  # - rejected: parent rejected the claim
  @statuses ~w(pending in_wallet active spent rejected)

  schema "reward_claims" do
    field :status, :string, default: "pending"
    field :spent_at, :utc_datetime
    # For timed rewards: when the timer started
    field :started_at, :utc_datetime
    # For timed rewards: when the timer expires
    field :expires_at, :utc_datetime

    belongs_to :reward, Chorequest.Rewards.Reward
    belongs_to :claimed_by, Chorequest.Accounts.User
    belongs_to :approved_by, Chorequest.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns all valid statuses.
  """
  def statuses, do: @statuses

  @doc """
  Creates a changeset for reward claim.
  """
  def changeset(claim, attrs) do
    claim
    |> cast(attrs, [:status, :reward_id, :claimed_by_id, :approved_by_id, :spent_at, :started_at, :expires_at])
    |> validate_required([:reward_id, :claimed_by_id])
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:reward_id)
    |> foreign_key_constraint(:claimed_by_id)
    |> foreign_key_constraint(:approved_by_id)
  end

  @doc """
  Changeset for approving a claim (adds to wallet).
  """
  def approve_changeset(claim, approver_id) do
    change(claim, status: "in_wallet", approved_by_id: approver_id)
  end

  @doc """
  Changeset for rejecting a claim.
  """
  def reject_changeset(claim, approver_id) do
    change(claim, status: "rejected", approved_by_id: approver_id)
  end

  @doc """
  Changeset for marking an instant wallet item as spent.
  """
  def spend_changeset(claim) do
    change(claim, status: "spent", spent_at: DateTime.utc_now())
  end

  @doc """
  Changeset for starting a timed reward (activating the timer).
  """
  def activate_changeset(claim, duration_minutes) do
    now = DateTime.utc_now()
    expires_at = DateTime.add(now, duration_minutes * 60, :second)

    change(claim,
      status: "active",
      started_at: now,
      expires_at: expires_at
    )
  end

  @doc """
  Changeset for completing/expiring a timed reward.
  """
  def complete_changeset(claim) do
    change(claim, status: "spent", spent_at: DateTime.utc_now())
  end

  @doc """
  Returns true if the claim is currently active (timed reward running).
  """
  def active?(%__MODULE__{status: "active"}), do: true
  def active?(_), do: false

  @doc """
  Returns true if the timed reward has expired.
  """
  def expired?(%__MODULE__{status: "active", expires_at: expires_at}) when not is_nil(expires_at) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :gt
  end
  def expired?(_), do: false

  @doc """
  Returns the remaining seconds for an active timed reward.
  """
  def remaining_seconds(%__MODULE__{status: "active", expires_at: expires_at}) when not is_nil(expires_at) do
    diff = DateTime.diff(expires_at, DateTime.utc_now(), :second)
    max(0, diff)
  end
  def remaining_seconds(_), do: 0
end
