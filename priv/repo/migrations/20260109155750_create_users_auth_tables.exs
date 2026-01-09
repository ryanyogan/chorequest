defmodule Chorequest.Repo.Migrations.CreateUsersAuthTables do
  use Ecto.Migration

  def change do
    # Create families table first (users reference it)
    create table(:families) do
      add :name, :string, null: false
      add :join_code, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:families, [:join_code])

    # Create users table with ChoreQuest fields
    create table(:users) do
      add :email, :string, null: false, collate: :nocase
      add :hashed_password, :string
      add :confirmed_at, :utc_datetime

      # ChoreQuest specific fields
      add :name, :string, null: false
      add :role, :string, null: false, default: "parent"
      add :avatar_emoji, :string, default: "👤"
      add :points, :integer, default: 0
      add :current_streak, :integer, default: 0
      add :family_id, references(:families, on_delete: :delete_all)

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])
    create index(:users, [:family_id])

    # Create users_tokens table for auth
    create table(:users_tokens) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :token, :binary, null: false, size: 32
      add :context, :string, null: false
      add :sent_to, :string
      add :authenticated_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:users_tokens, [:user_id])
    create unique_index(:users_tokens, [:context, :token])

    # Create chores table
    create table(:chores) do
      add :title, :string, null: false
      add :description, :text
      add :emoji, :string, default: "✨"
      add :points, :integer, null: false, default: 10
      add :ai_instructions, :text
      add :recurring, :string, default: "none"
      add :due_date, :utc_datetime
      add :status, :string, default: "pending"
      add :assigned_to_id, references(:users, on_delete: :nilify_all)
      add :created_by_id, references(:users, on_delete: :delete_all), null: false
      add :family_id, references(:families, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:chores, [:family_id])
    create index(:chores, [:assigned_to_id])
    create index(:chores, [:status])

    # Create chore_completions table
    create table(:chore_completions) do
      add :chore_id, references(:chores, on_delete: :delete_all), null: false
      add :completed_by_id, references(:users, on_delete: :delete_all), null: false
      add :approved_by_id, references(:users, on_delete: :nilify_all)
      add :photo_path, :string
      add :bonus_points, :integer, default: 0
      add :status, :string, default: "pending_approval"
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    create index(:chore_completions, [:chore_id])
    create index(:chore_completions, [:completed_by_id])
    create index(:chore_completions, [:status])

    # Create rewards table
    create table(:rewards) do
      add :title, :string, null: false
      add :description, :text
      add :emoji, :string, default: "🎁"
      add :point_cost, :integer, null: false
      add :family_id, references(:families, on_delete: :delete_all), null: false
      add :created_by_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:rewards, [:family_id])

    # Create reward_claims table
    create table(:reward_claims) do
      add :reward_id, references(:rewards, on_delete: :delete_all), null: false
      add :claimed_by_id, references(:users, on_delete: :delete_all), null: false
      add :approved_by_id, references(:users, on_delete: :nilify_all)
      add :status, :string, default: "pending"

      timestamps(type: :utc_datetime)
    end

    create index(:reward_claims, [:reward_id])
    create index(:reward_claims, [:claimed_by_id])
    create index(:reward_claims, [:status])
  end
end
