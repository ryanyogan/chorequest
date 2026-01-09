defmodule Chorequest.Chores.ChoreCompletion do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(pending_approval approved rejected)

  schema "chore_completions" do
    field :photo_path, :string
    field :bonus_points, :integer, default: 0
    field :status, :string, default: "pending_approval"
    field :notes, :string

    belongs_to :chore, Chorequest.Chores.Chore
    belongs_to :completed_by, Chorequest.Accounts.User
    belongs_to :approved_by, Chorequest.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns all valid statuses.
  """
  def statuses, do: @statuses

  @doc """
  Creates a changeset for chore completion.
  """
  def changeset(completion, attrs) do
    completion
    |> cast(attrs, [:photo_path, :bonus_points, :status, :notes, :chore_id, :completed_by_id, :approved_by_id])
    |> validate_required([:chore_id, :completed_by_id])
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:bonus_points, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:chore_id)
    |> foreign_key_constraint(:completed_by_id)
    |> foreign_key_constraint(:approved_by_id)
  end

  @doc """
  Changeset for approving a completion.
  """
  def approve_changeset(completion, approver_id, bonus_points \\ 0) do
    completion
    |> change(status: "approved", approved_by_id: approver_id, bonus_points: bonus_points)
  end

  @doc """
  Changeset for rejecting a completion.
  """
  def reject_changeset(completion, approver_id, notes \\ nil) do
    completion
    |> change(status: "rejected", approved_by_id: approver_id, notes: notes)
  end
end
