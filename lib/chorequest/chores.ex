defmodule Chorequest.Chores do
  @moduledoc """
  The Chores context - manages chore creation, assignment, and completion.
  """

  import Ecto.Query, warn: false
  alias Chorequest.Repo
  alias Chorequest.Chores.{Chore, ChoreCompletion}
  alias Chorequest.Accounts.User
  alias Chorequest.Notifications.NotificationWorker

  @topic inspect(__MODULE__)

  # ============================================================================
  # PubSub
  # ============================================================================

  @doc """
  Subscribe to chore updates for a family.
  """
  def subscribe(family_id) do
    Phoenix.PubSub.subscribe(Chorequest.PubSub, "#{@topic}:#{family_id}")
  end

  @doc """
  Broadcast chore updates.
  """
  def broadcast(family_id, event, payload) do
    Phoenix.PubSub.broadcast(Chorequest.PubSub, "#{@topic}:#{family_id}", {event, payload})
  end

  # ============================================================================
  # Chores
  # ============================================================================

  @doc """
  Lists all chores for a family.
  """
  def list_chores(family_id) do
    Chore
    |> where(family_id: ^family_id)
    |> order_by([c], [asc: c.due_date, desc: c.inserted_at])
    |> preload([:assigned_to, :created_by])
    |> Repo.all()
  end

  @doc """
  Lists pending chores for a family (not yet completed or approved).
  """
  def list_pending_chores(family_id) do
    Chore
    |> where(family_id: ^family_id)
    |> where([c], c.status in ["pending", "assigned"])
    |> order_by([c], [asc: c.due_date, desc: c.inserted_at])
    |> preload([:assigned_to, :created_by])
    |> Repo.all()
  end

  @doc """
  Lists chores assigned to a specific user.
  """
  def list_user_chores(user_id) do
    Chore
    |> where(assigned_to_id: ^user_id)
    |> where([c], c.status in ["assigned", "completed"])
    |> order_by([c], [asc: c.due_date, desc: c.inserted_at])
    |> preload([:created_by])
    |> Repo.all()
  end

  @doc """
  Lists active (assigned but not completed) chores for a user.
  """
  def list_active_chores(user_id) do
    Chore
    |> where(assigned_to_id: ^user_id, status: "assigned")
    |> order_by([c], [asc: c.due_date, desc: c.inserted_at])
    |> preload([:created_by])
    |> Repo.all()
  end

  @doc """
  Lists overdue chores for a family (past due date, not completed).
  """
  def list_overdue_chores(family_id) do
    now = DateTime.utc_now()

    Chore
    |> where(family_id: ^family_id)
    |> where([c], c.status in ["pending", "assigned"])
    |> where([c], not is_nil(c.due_date) and c.due_date < ^now)
    |> order_by([c], asc: c.due_date)
    |> preload([:assigned_to, :created_by])
    |> Repo.all()
  end

  @doc """
  Gets count of overdue chores for a family.
  """
  def count_overdue_chores(family_id) do
    now = DateTime.utc_now()

    Chore
    |> where(family_id: ^family_id)
    |> where([c], c.status in ["pending", "assigned"])
    |> where([c], not is_nil(c.due_date) and c.due_date < ^now)
    |> Repo.aggregate(:count)
  end

  @doc """
  Lists chores due today for a family.
  """
  def list_chores_due_today(family_id) do
    today_start = Date.utc_today() |> DateTime.new!(~T[00:00:00], "Etc/UTC")
    today_end = Date.utc_today() |> DateTime.new!(~T[23:59:59], "Etc/UTC")

    Chore
    |> where(family_id: ^family_id)
    |> where([c], c.status in ["pending", "assigned"])
    |> where([c], not is_nil(c.due_date))
    |> where([c], c.due_date >= ^today_start and c.due_date <= ^today_end)
    |> order_by([c], asc: c.due_date)
    |> preload([:assigned_to, :created_by])
    |> Repo.all()
  end

  @doc """
  Lists completed chores by a user (approved).
  """
  def list_completed_chores_by_user(user_id) do
    ChoreCompletion
    |> where(completed_by_id: ^user_id, status: "approved")
    |> order_by([cc], desc: cc.updated_at)
    |> preload([:chore, :approved_by])
    |> Repo.all()
  end

  @doc """
  Gets chore stats for a user.
  """
  def get_user_stats(user_id) do
    active_count =
      Chore
      |> where(assigned_to_id: ^user_id, status: "assigned")
      |> Repo.aggregate(:count)

    completed_count =
      ChoreCompletion
      |> where(completed_by_id: ^user_id, status: "approved")
      |> Repo.aggregate(:count)

    pending_approval_count =
      ChoreCompletion
      |> where(completed_by_id: ^user_id, status: "pending_approval")
      |> Repo.aggregate(:count)

    total_points_earned =
      ChoreCompletion
      |> join(:inner, [cc], c in Chore, on: cc.chore_id == c.id)
      |> where([cc, c], cc.completed_by_id == ^user_id and cc.status == "approved")
      |> select([cc, c], sum(c.points + coalesce(cc.bonus_points, 0)))
      |> Repo.one() || 0

    %{
      active_count: active_count,
      completed_count: completed_count,
      pending_approval_count: pending_approval_count,
      total_points_earned: total_points_earned
    }
  end

  @doc """
  Lists chores available for claiming (pending, not assigned).
  """
  def list_available_chores(family_id) do
    Chore
    |> where(family_id: ^family_id, status: "pending")
    |> where([c], is_nil(c.assigned_to_id))
    |> order_by([c], [asc: c.due_date, desc: c.inserted_at])
    |> preload([:created_by])
    |> Repo.all()
  end

  @doc """
  Lists chores for a user within a date range (for calendar view).
  """
  def list_user_chores_in_range(user_id, start_date, end_date) do
    start_datetime = DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC")
    end_datetime = DateTime.new!(end_date, ~T[23:59:59], "Etc/UTC")

    Chore
    |> where(assigned_to_id: ^user_id)
    |> where([c], not is_nil(c.due_date))
    |> where([c], c.due_date >= ^start_datetime and c.due_date <= ^end_datetime)
    |> order_by([c], asc: c.due_date)
    |> preload([:created_by, :assigned_to])
    |> Repo.all()
  end

  @doc """
  Lists all family chores within a date range (for parent calendar view).
  """
  def list_family_chores_in_range(family_id, start_date, end_date) do
    start_datetime = DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC")
    end_datetime = DateTime.new!(end_date, ~T[23:59:59], "Etc/UTC")

    Chore
    |> where(family_id: ^family_id)
    |> where([c], not is_nil(c.due_date))
    |> where([c], c.due_date >= ^start_datetime and c.due_date <= ^end_datetime)
    |> order_by([c], asc: c.due_date)
    |> preload([:created_by, :assigned_to])
    |> Repo.all()
  end

  @doc """
  Lists upcoming chores for a user (due in the future, not completed).
  """
  def list_upcoming_chores(user_id, limit \\ 5) do
    now = DateTime.utc_now()

    Chore
    |> where(assigned_to_id: ^user_id)
    |> where([c], c.status in ["pending", "assigned"])
    |> where([c], not is_nil(c.due_date) and c.due_date > ^now)
    |> order_by([c], asc: c.due_date)
    |> limit(^limit)
    |> preload([:created_by])
    |> Repo.all()
  end

  @doc """
  Gets a chore by ID.
  """
  def get_chore!(id) do
    Chore
    |> preload([:assigned_to, :created_by, :family, completions: [:completed_by, :approved_by]])
    |> Repo.get!(id)
  end

  @doc """
  Creates a new chore.
  """
  def create_chore(attrs \\ %{}) do
    %Chore{}
    |> Chore.changeset(attrs)
    |> Repo.insert()
    |> tap_broadcast(:chore_created)
  end

  @doc """
  Updates a chore.
  """
  def update_chore(%Chore{} = chore, attrs) do
    chore
    |> Chore.changeset(attrs)
    |> Repo.update()
    |> tap_broadcast(:chore_updated)
  end

  @doc """
  Deletes a chore.
  """
  def delete_chore(%Chore{} = chore) do
    family_id = chore.family_id

    result = Repo.delete(chore)

    case result do
      {:ok, _} -> broadcast(family_id, :chore_deleted, chore)
      _ -> nil
    end

    result
  end

  @doc """
  Assigns a chore to a user.
  """
  def assign_chore(%Chore{} = chore, %User{} = user) do
    chore
    |> Chore.assign_changeset(user.id)
    |> Repo.update()
    |> tap_broadcast(:chore_assigned)
  end

  @doc """
  Claims a chore for the current user (kid).
  """
  def claim_chore(%Chore{} = chore, %User{} = user) do
    if chore.status == "pending" and is_nil(chore.assigned_to_id) do
      assign_chore(chore, user)
    else
      {:error, :already_claimed}
    end
  end

  @doc """
  Returns a changeset for tracking chore changes.
  """
  def change_chore(%Chore{} = chore, attrs \\ %{}) do
    Chore.changeset(chore, attrs)
  end

  # ============================================================================
  # Chore Completions
  # ============================================================================

  @doc """
  Lists pending completions for approval.
  """
  def list_pending_completions(family_id) do
    ChoreCompletion
    |> join(:inner, [cc], c in Chore, on: cc.chore_id == c.id)
    |> where([cc, c], c.family_id == ^family_id and cc.status == "pending_approval")
    |> order_by([cc], desc: cc.inserted_at)
    |> preload([cc], [:chore, :completed_by])
    |> Repo.all()
  end

  @doc """
  Submits a chore completion.
  """
  def submit_completion(%Chore{} = chore, %User{} = user, attrs \\ %{}) do
    attrs =
      Map.merge(attrs, %{
        chore_id: chore.id,
        completed_by_id: user.id,
        status: "pending_approval"
      })

    result =
      %ChoreCompletion{}
      |> ChoreCompletion.changeset(attrs)
      |> Repo.insert()

    case result do
      {:ok, completion} ->
        # Update chore status to completed
        chore
        |> Chore.complete_changeset()
        |> Repo.update()

        completion = Repo.preload(completion, [:chore, :completed_by])
        broadcast(chore.family_id, :completion_submitted, completion)

        # Send push notification to parents
        NotificationWorker.notify_chore_completed(
          chore.family_id,
          user.name,
          chore.title
        )

        {:ok, completion}

      error ->
        error
    end
  end

  @doc """
  Approves a chore completion, awarding points to the kid.
  """
  def approve_completion(%ChoreCompletion{} = completion, %User{} = approver, bonus_points \\ 0) do
    completion = Repo.preload(completion, [:chore, :completed_by])
    chore = completion.chore
    kid = completion.completed_by

    Repo.transaction(fn ->
      # Approve the completion
      {:ok, updated_completion} =
        completion
        |> ChoreCompletion.approve_changeset(approver.id, bonus_points)
        |> Repo.update()

      # Update chore status
      {:ok, _chore} =
        chore
        |> Chore.approve_changeset()
        |> Repo.update()

      # Award points to the kid
      total_points = chore.points + bonus_points
      new_points = kid.points + total_points

      {:ok, _kid} =
        kid
        |> User.points_changeset(%{points: new_points, current_streak: kid.current_streak + 1})
        |> Repo.update()

      updated_completion
    end)
    |> case do
      {:ok, completion} ->
        completion = Repo.preload(completion, [:chore, :completed_by, :approved_by])
        broadcast(chore.family_id, :completion_approved, completion)

        # Send push notification to the kid
        total_points = chore.points + bonus_points
        NotificationWorker.notify_chore_approved(kid.id, chore.title, total_points)

        {:ok, completion}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Rejects a chore completion.
  """
  def reject_completion(%ChoreCompletion{} = completion, %User{} = approver, notes \\ nil) do
    completion = Repo.preload(completion, [:chore])
    chore = completion.chore

    result =
      completion
      |> ChoreCompletion.reject_changeset(approver.id, notes)
      |> Repo.update()

    case result do
      {:ok, updated_completion} ->
        # Reset chore status to assigned so kid can try again
        chore
        |> Ecto.Changeset.change(status: "assigned")
        |> Repo.update()

        updated_completion = Repo.preload(updated_completion, [:chore, :completed_by, :approved_by])
        broadcast(chore.family_id, :completion_rejected, updated_completion)

        # Send push notification to the kid
        NotificationWorker.notify_chore_rejected(updated_completion.completed_by_id, chore.title)

        {:ok, updated_completion}

      error ->
        error
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp tap_broadcast({:ok, chore} = _result, event) do
    chore = Repo.preload(chore, [:assigned_to, :created_by])
    broadcast(chore.family_id, event, chore)
    {:ok, chore}
  end

  defp tap_broadcast(error, _event), do: error
end
