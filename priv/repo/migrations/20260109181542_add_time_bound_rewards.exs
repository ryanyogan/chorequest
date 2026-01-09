defmodule Chorequest.Repo.Migrations.AddTimeBoundRewards do
  use Ecto.Migration

  def change do
    # Add fields to rewards for time-bound rewards
    alter table(:rewards) do
      # Type of reward: "instant" (use immediately) or "timed" (has duration)
      add :reward_type, :string, default: "instant"
      # Duration in minutes for timed rewards (e.g., 30 for "30 min screen time")
      add :duration_minutes, :integer
    end

    # Add fields to reward_claims for tracking active timed rewards
    alter table(:reward_claims) do
      # When the timed reward was activated (started using)
      add :started_at, :utc_datetime
      # When the timed reward expires
      add :expires_at, :utc_datetime
    end

    # Create index for finding active timed rewards efficiently
    create index(:reward_claims, [:expires_at], where: "status = 'active'")
  end
end
