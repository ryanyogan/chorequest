defmodule Chorequest.Rewards.Reward do
  use Ecto.Schema
  import Ecto.Changeset

  @reward_types ~w(instant timed)

  schema "rewards" do
    field :title, :string
    field :description, :string
    field :emoji, :string, default: "🎁"
    field :point_cost, :integer
    # Type of reward: "instant" or "timed"
    field :reward_type, :string, default: "instant"
    # Duration in minutes for timed rewards (e.g., 30 for "30 min screen time")
    field :duration_minutes, :integer

    belongs_to :family, Chorequest.Family.Family
    belongs_to :created_by, Chorequest.Accounts.User
    has_many :claims, Chorequest.Rewards.RewardClaim

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns all valid reward types.
  """
  def reward_types, do: @reward_types

  @doc """
  Creates a changeset for reward creation/update.
  """
  def changeset(reward, attrs) do
    reward
    |> cast(attrs, [:title, :description, :emoji, :point_cost, :reward_type, :duration_minutes, :family_id, :created_by_id])
    |> validate_required([:title, :point_cost, :family_id, :created_by_id])
    |> validate_number(:point_cost, greater_than: 0, less_than_or_equal_to: 10000)
    |> validate_length(:title, min: 1, max: 100)
    |> validate_inclusion(:reward_type, @reward_types)
    |> validate_duration()
    |> foreign_key_constraint(:family_id)
    |> foreign_key_constraint(:created_by_id)
  end

  # Validate that timed rewards have a duration
  defp validate_duration(changeset) do
    reward_type = get_field(changeset, :reward_type)
    duration = get_field(changeset, :duration_minutes)

    if reward_type == "timed" and (is_nil(duration) or duration <= 0) do
      add_error(changeset, :duration_minutes, "is required for timed rewards and must be greater than 0")
    else
      changeset
    end
  end

  @doc """
  Returns true if this is a timed reward.
  """
  def timed?(%__MODULE__{reward_type: "timed"}), do: true
  def timed?(_), do: false
end
