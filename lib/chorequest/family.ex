defmodule Chorequest.Family do
  @moduledoc """
  The Family context - manages family creation, membership, and settings.
  """

  import Ecto.Query, warn: false
  alias Chorequest.Repo
  alias Chorequest.Family.Family
  alias Chorequest.Accounts.User

  @topic inspect(__MODULE__)

  @doc """
  Subscribe to family updates.
  """
  def subscribe(family_id) do
    Phoenix.PubSub.subscribe(Chorequest.PubSub, "#{@topic}:#{family_id}")
  end

  @doc """
  Broadcast family updates.
  """
  def broadcast(family_id, event, payload) do
    Phoenix.PubSub.broadcast(Chorequest.PubSub, "#{@topic}:#{family_id}", {event, payload})
  end

  @doc """
  Gets a family by ID.
  """
  def get_family!(id), do: Repo.get!(Family, id)

  @doc """
  Gets a family by join code.
  """
  def get_family_by_join_code(code) do
    Repo.get_by(Family, join_code: String.upcase(code))
  end

  @doc """
  Creates a new family.
  """
  def create_family(attrs \\ %{}) do
    %Family{}
    |> Family.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a family.
  """
  def update_family(%Family{} = family, attrs) do
    family
    |> Family.changeset(attrs)
    |> Repo.update()
    |> tap_broadcast(:family_updated)
  end

  @doc """
  Deletes a family.
  """
  def delete_family(%Family{} = family) do
    Repo.delete(family)
  end

  @doc """
  Gets all members of a family.
  """
  def list_family_members(family_id) do
    User
    |> where(family_id: ^family_id)
    |> order_by([u], [asc: u.role, asc: u.name])
    |> Repo.all()
  end

  @doc """
  Gets all kids in a family.
  """
  def list_family_kids(family_id) do
    User
    |> where(family_id: ^family_id, role: "kid")
    |> order_by(:name)
    |> Repo.all()
  end

  @doc """
  Gets all parents in a family.
  """
  def list_family_parents(family_id) do
    User
    |> where(family_id: ^family_id, role: "parent")
    |> order_by(:name)
    |> Repo.all()
  end

  @doc """
  Adds a user to a family.
  """
  def add_member_to_family(%User{} = user, %Family{} = family) do
    user
    |> Ecto.Changeset.change(family_id: family.id)
    |> Repo.update()
    |> tap_broadcast_with_family(family.id, :member_joined)
  end

  @doc """
  Removes a user from a family.
  """
  def remove_member_from_family(%User{} = user) do
    family_id = user.family_id

    result =
      user
      |> Ecto.Changeset.change(family_id: nil)
      |> Repo.update()

    if family_id, do: broadcast(family_id, :member_left, user)
    result
  end

  @doc """
  Returns a changeset for tracking family changes.
  """
  def change_family(%Family{} = family, attrs \\ %{}) do
    Family.changeset(family, attrs)
  end

  # Private helpers

  defp tap_broadcast({:ok, family} = result, event) do
    broadcast(family.id, event, family)
    result
  end

  defp tap_broadcast(error, _event), do: error

  defp tap_broadcast_with_family({:ok, user} = result, family_id, event) do
    broadcast(family_id, event, user)
    result
  end

  defp tap_broadcast_with_family(error, _family_id, _event), do: error
end
