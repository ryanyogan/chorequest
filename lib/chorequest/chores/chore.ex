defmodule Chorequest.Chores.Chore do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(pending assigned completed approved)
  @recurring_options ~w(none daily weekly)

  schema "chores" do
    field :title, :string
    field :description, :string
    field :emoji, :string, default: "✨"
    field :points, :integer, default: 10
    field :ai_instructions, :string
    field :recurring, :string, default: "none"
    field :due_date, :utc_datetime
    field :status, :string, default: "pending"

    belongs_to :assigned_to, Chorequest.Accounts.User
    belongs_to :created_by, Chorequest.Accounts.User
    belongs_to :family, Chorequest.Family.Family
    has_many :completions, Chorequest.Chores.ChoreCompletion

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns all valid statuses.
  """
  def statuses, do: @statuses

  @doc """
  Returns all recurring options.
  """
  def recurring_options, do: @recurring_options

  @doc """
  Creates a changeset for chore creation/update.
  """
  def changeset(chore, attrs) do
    chore
    |> cast(attrs, [
      :title,
      :description,
      :emoji,
      :points,
      :ai_instructions,
      :recurring,
      :due_date,
      :status,
      :assigned_to_id,
      :created_by_id,
      :family_id
    ])
    |> validate_required([:title, :points, :family_id, :created_by_id])
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:recurring, @recurring_options)
    |> validate_number(:points, greater_than: 0, less_than_or_equal_to: 1000)
    |> validate_length(:title, min: 1, max: 100)
    |> foreign_key_constraint(:family_id)
    |> foreign_key_constraint(:created_by_id)
    |> foreign_key_constraint(:assigned_to_id)
  end

  @doc """
  Changeset for assigning a chore to a user.
  """
  def assign_changeset(chore, user_id) do
    chore
    |> change(assigned_to_id: user_id, status: "assigned")
    |> foreign_key_constraint(:assigned_to_id)
  end

  @doc """
  Changeset for marking a chore as completed.
  """
  def complete_changeset(chore) do
    change(chore, status: "completed")
  end

  @doc """
  Changeset for approving a completed chore.
  """
  def approve_changeset(chore) do
    change(chore, status: "approved")
  end
end
