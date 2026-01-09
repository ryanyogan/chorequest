defmodule Chorequest.Repo.Migrations.AddCalendarTokenToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :calendar_token, :string
    end

    create unique_index(:users, [:calendar_token])
  end
end
