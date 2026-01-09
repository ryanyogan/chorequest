defmodule Chorequest.Repo.Migrations.AddWalletToRewardClaims do
  use Ecto.Migration

  def change do
    alter table(:reward_claims) do
      add :spent_at, :utc_datetime
    end

    # Update existing approved claims to be "in_wallet" status
    # This is handled in application code
  end
end
