defmodule Chorequest.Family.Family do
  use Ecto.Schema
  import Ecto.Changeset

  schema "families" do
    field :name, :string
    field :join_code, :string

    has_many :members, Chorequest.Accounts.User
    has_many :chores, Chorequest.Chores.Chore
    has_many :rewards, Chorequest.Rewards.Reward

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for family creation.
  """
  def changeset(family, attrs) do
    family
    |> cast(attrs, [:name, :join_code])
    |> validate_required([:name])
    |> maybe_generate_join_code()
    |> unique_constraint(:join_code)
  end

  defp maybe_generate_join_code(changeset) do
    case get_field(changeset, :join_code) do
      nil -> put_change(changeset, :join_code, generate_join_code())
      _ -> changeset
    end
  end

  @doc """
  Generates a random 6-character alphanumeric join code.
  """
  def generate_join_code do
    :crypto.strong_rand_bytes(4)
    |> Base.encode32(case: :upper, padding: false)
    |> binary_part(0, 6)
  end
end
