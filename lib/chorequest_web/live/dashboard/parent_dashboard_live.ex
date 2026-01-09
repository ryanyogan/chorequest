defmodule ChorequestWeb.Dashboard.ParentDashboardLive do
  use ChorequestWeb, :live_view

  alias Chorequest.{Chores, Rewards, Family}
  alias Chorequest.Family.FamilyServer

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) and user.family_id do
      Chores.subscribe(user.family_id)
      Rewards.subscribe(user.family_id)
      FamilyServer.join(user.family_id, user.id)
      Phoenix.PubSub.subscribe(Chorequest.PubSub, "family_activity:#{user.family_id}")
    end

    {:ok,
     socket
     |> assign(:current_user, user)
     |> assign(:page_title, "Family Dashboard")
     |> assign(:show_approval_modal, false)
     |> assign(:show_help_modal, false)
     |> assign(:selected_completion, nil)
     |> assign(:bonus_points, 0)
     |> load_data()}
  end

  @impl true
  def terminate(_reason, socket) do
    user = socket.assigns.current_user

    if user.family_id do
      FamilyServer.leave(user.family_id, user.id)
    end

    :ok
  end

  defp load_data(socket) do
    user = socket.assigns.current_user

    if user.family_id do
      pending_completions = Chores.list_pending_completions(user.family_id)
      pending_claims = Rewards.list_pending_claims(user.family_id)
      active_chores = Chores.list_pending_chores(user.family_id)
      overdue_chores = Chores.list_overdue_chores(user.family_id)
      chores_due_today = Chores.list_chores_due_today(user.family_id)
      family_members = Family.list_family_members(user.family_id)
      family = Family.get_family!(user.family_id)

      kids = Enum.filter(family_members, &(&1.role == "kid"))

      socket
      |> stream(:pending_completions, pending_completions)
      |> stream(:pending_claims, pending_claims)
      |> assign(:active_chores, Enum.take(active_chores, 5))
      |> assign(:overdue_chores, overdue_chores)
      |> assign(:chores_due_today, chores_due_today)
      |> assign(:family_kids, kids)
      |> assign(:family, family)
      |> assign(:has_family, true)
      |> assign(:pending_count, length(pending_completions) + length(pending_claims))
      |> assign(:overdue_count, length(overdue_chores))
    else
      socket
      |> stream(:pending_completions, [])
      |> stream(:pending_claims, [])
      |> assign(:active_chores, [])
      |> assign(:overdue_chores, [])
      |> assign(:chores_due_today, [])
      |> assign(:family_kids, [])
      |> assign(:family, nil)
      |> assign(:has_family, false)
      |> assign(:pending_count, 0)
      |> assign(:overdue_count, 0)
    end
  end

  @impl true
  def handle_event("show_approval", %{"id" => id}, socket) do
    completion =
      socket.assigns.current_user.family_id
      |> Chores.list_pending_completions()
      |> Enum.find(&(to_string(&1.id) == id))

    {:noreply,
     socket
     |> assign(:selected_completion, completion)
     |> assign(:show_approval_modal, true)
     |> assign(:bonus_points, 0)}
  end

  @impl true
  def handle_event("close_approval", _, socket) do
    {:noreply,
     socket
     |> assign(:show_approval_modal, false)
     |> assign(:selected_completion, nil)}
  end

  @impl true
  def handle_event("show_help", _, socket) do
    {:noreply, assign(socket, :show_help_modal, true)}
  end

  @impl true
  def handle_event("close_help", _, socket) do
    {:noreply, assign(socket, :show_help_modal, false)}
  end

  @impl true
  def handle_event("update_bonus", %{"bonus" => bonus}, socket) do
    {:noreply, assign(socket, :bonus_points, String.to_integer(bonus))}
  end

  @impl true
  def handle_event("approve_completion", %{"id" => id}, socket) do
    completion =
      socket.assigns.current_user.family_id
      |> Chores.list_pending_completions()
      |> Enum.find(&(to_string(&1.id) == id))

    user = socket.assigns.current_user
    bonus = socket.assigns.bonus_points

    case Chores.approve_completion(completion, user, bonus) do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:pending_completions, completion)
         |> assign(:show_approval_modal, false)
         |> assign(:selected_completion, nil)
         |> update(:pending_count, &max(&1 - 1, 0))
         |> put_flash(:info, "Chore approved!")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not approve chore")}
    end
  end

  @impl true
  def handle_event("reject_completion", %{"id" => id}, socket) do
    completion =
      socket.assigns.current_user.family_id
      |> Chores.list_pending_completions()
      |> Enum.find(&(to_string(&1.id) == id))

    user = socket.assigns.current_user

    case Chores.reject_completion(completion, user, "Please try again") do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:pending_completions, completion)
         |> assign(:show_approval_modal, false)
         |> assign(:selected_completion, nil)
         |> update(:pending_count, &max(&1 - 1, 0))
         |> put_flash(:info, "Sent back for another try")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("approve_claim", %{"id" => id}, socket) do
    claim =
      socket.assigns.current_user.family_id
      |> Rewards.list_pending_claims()
      |> Enum.find(&(to_string(&1.id) == id))

    user = socket.assigns.current_user

    case Rewards.approve_claim(claim, user) do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:pending_claims, claim)
         |> update(:pending_count, &max(&1 - 1, 0))
         |> put_flash(:info, "Reward approved!")}

      {:error, :insufficient_points} ->
        {:noreply, put_flash(socket, :error, "They don't have enough points anymore")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("reject_claim", %{"id" => id}, socket) do
    claim =
      socket.assigns.current_user.family_id
      |> Rewards.list_pending_claims()
      |> Enum.find(&(to_string(&1.id) == id))

    user = socket.assigns.current_user

    case Rewards.reject_claim(claim, user) do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:pending_claims, claim)
         |> update(:pending_count, &max(&1 - 1, 0))
         |> put_flash(:info, "Reward request denied")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  # ============================================================================
  # PubSub Handlers - Real-time Updates
  # ============================================================================

  @impl true
  def handle_info({:chore_created, chore}, socket) do
    # Add to active chores list
    active_chores = [chore | socket.assigns.active_chores]
    {:noreply, assign(socket, :active_chores, active_chores)}
  end

  @impl true
  def handle_info({:chore_updated, chore}, socket) do
    active_chores = Enum.map(socket.assigns.active_chores, fn c ->
      if c.id == chore.id, do: chore, else: c
    end)
    {:noreply, assign(socket, :active_chores, active_chores)}
  end

  @impl true
  def handle_info({:chore_deleted, chore}, socket) do
    active_chores = Enum.reject(socket.assigns.active_chores, &(&1.id == chore.id))
    {:noreply, assign(socket, :active_chores, active_chores)}
  end

  @impl true
  def handle_info({:chore_assigned, chore}, socket) do
    # Update the chore in active list with assignment info
    active_chores = Enum.map(socket.assigns.active_chores, fn c ->
      if c.id == chore.id, do: chore, else: c
    end)
    {:noreply, assign(socket, :active_chores, active_chores)}
  end

  @impl true
  def handle_info({:completion_submitted, completion}, socket) do
    {:noreply,
     socket
     |> stream_insert(:pending_completions, completion, at: 0)
     |> update(:pending_count, &(&1 + 1))
     |> put_flash(:info, "#{completion.completed_by.name} completed a chore!")}
  end

  @impl true
  def handle_info({:completion_approved, completion}, socket) do
    # Reload family kids to update their points display
    family_kids = Family.list_family_kids(socket.assigns.current_user.family_id)

    # Remove from active chores if it was there
    active_chores = Enum.reject(socket.assigns.active_chores, &(&1.id == completion.chore_id))

    {:noreply,
     socket
     |> assign(:family_kids, family_kids)
     |> assign(:active_chores, active_chores)}
  end

  @impl true
  def handle_info({:completion_rejected, _completion}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:reward_created, _reward}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:reward_updated, _reward}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:reward_deleted, _reward}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:reward_claimed, claim}, socket) do
    {:noreply,
     socket
     |> stream_insert(:pending_claims, claim, at: 0)
     |> update(:pending_count, &(&1 + 1))
     |> put_flash(:info, "#{claim.claimed_by.name} wants a reward!")}
  end

  @impl true
  def handle_info({:claim_approved, claim}, socket) do
    # Reload family kids to update their points display
    family_kids = Family.list_family_kids(socket.assigns.current_user.family_id)

    {:noreply,
     socket
     |> assign(:family_kids, family_kids)
     |> stream_delete(:pending_claims, claim)}
  end

  @impl true
  def handle_info({:claim_rejected, _claim}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:new_activity, _activity}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-b from-base-200 to-base-100 pb-20 md:pb-6">
      <!-- Header -->
      <header class="bg-base-100 border-b border-base-200 sticky top-0 z-40">
        <div class="max-w-6xl mx-auto px-4 py-3 safe-top">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <div class="text-2xl">🏠</div>
              <div>
                <h1 class="text-lg font-bold text-primary">ChoreQuest</h1>
                <p :if={@has_family} class="text-xs text-base-content/60">{@family.name}</p>
              </div>
            </div>
            <div class="flex items-center gap-2">
              <button
                phx-click="show_help"
                class="btn btn-ghost btn-circle btn-sm tooltip tooltip-bottom"
                data-tip="Help"
              >
                <.icon name="hero-question-mark-circle" class="size-5 text-base-content/70" />
              </button>
              <.theme_toggle />
              <.link navigate={~p"/chores/new"} class="btn btn-primary btn-sm gap-1 hidden sm:flex">
                <.icon name="hero-plus" class="size-4" /> Add Chore
              </.link>
              <div class="dropdown dropdown-end">
                <div tabindex="0" role="button" class="btn btn-ghost btn-circle">
                  <.avatar emoji={@current_user.avatar_emoji} size="sm" />
                </div>
                <ul tabindex="0" class="dropdown-content menu bg-base-100 rounded-box z-[1] w-52 p-2 shadow-lg border border-base-200">
                  <li class="menu-title text-xs">
                    <span>{@current_user.name}</span>
                  </li>
                  <li><.link navigate={~p"/users/settings"}><.icon name="hero-cog-6-tooth" class="size-4" /> Settings</.link></li>
                  <li><.link href={~p"/users/log-out"} method="delete"><.icon name="hero-arrow-right-on-rectangle" class="size-4" /> Log out</.link></li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </header>

      <main class="max-w-6xl mx-auto px-4 py-6">
        <!-- No Family State -->
        <div :if={!@has_family} class="card bg-base-100 shadow-xl border-2 border-dashed border-primary/30 p-8 text-center">
          <div class="text-6xl mb-4">🏰</div>
          <h2 class="text-xl font-bold mb-2">Create Your Family</h2>
          <p class="text-base-content/60 mb-4">Set up your family to start tracking chores and rewards!</p>
          <.link navigate={~p"/onboarding"} class="btn btn-primary">
            <.icon name="hero-home" class="size-5" /> Get Started
          </.link>
        </div>

        <div :if={@has_family} class="space-y-6">
          <!-- Stats Row - Mobile optimized -->
          <div class="grid grid-cols-2 md:grid-cols-4 gap-3">
            <div class="card bg-gradient-to-br from-warning/20 to-warning/5 border border-warning/20">
              <div class="card-body p-3 text-center">
                <span class="text-xl">📋</span>
                <p class="text-xs text-base-content/60">Pending</p>
                <p class={["text-xl font-bold", @pending_count > 0 && "text-warning"]}>
                  {@pending_count}
                </p>
              </div>
            </div>
            <div class="card bg-gradient-to-br from-primary/20 to-primary/5 border border-primary/20">
              <div class="card-body p-3 text-center">
                <span class="text-xl">✨</span>
                <p class="text-xs text-base-content/60">Active</p>
                <p class="text-xl font-bold text-primary">{length(@active_chores)}</p>
              </div>
            </div>
            <div class="card bg-gradient-to-br from-success/20 to-success/5 border border-success/20">
              <div class="card-body p-3 text-center">
                <span class="text-xl">👨‍👩‍👧‍👦</span>
                <p class="text-xs text-base-content/60">Family</p>
                <p class="text-xl font-bold text-success">{length(@family_kids) + 1}</p>
              </div>
            </div>
            <div class="card bg-gradient-to-br from-info/20 to-info/5 border border-info/20 cursor-pointer hover:border-info/40 transition-colors"
                 onclick={"navigator.clipboard.writeText('#{@family.join_code}')"}>
              <div class="card-body p-3 text-center">
                <span class="text-xl">🔑</span>
                <p class="text-xs text-base-content/60">Join Code</p>
                <p class="text-xl font-bold text-info font-mono">{@family.join_code}</p>
              </div>
            </div>
          </div>

          <!-- Pending Approvals Alert -->
          <div :if={@pending_count > 0} class="alert alert-warning">
            <.icon name="hero-bell-alert" class="size-5" />
            <span>You have <strong>{@pending_count}</strong> pending {if @pending_count == 1, do: "approval", else: "approvals"}</span>
          </div>

          <!-- Overdue Chores Alert -->
          <div :if={@overdue_count > 0} class="alert alert-error">
            <.icon name="hero-exclamation-circle" class="size-5" />
            <span>
              <strong>{@overdue_count}</strong> {if @overdue_count == 1, do: "chore is", else: "chores are"} overdue!
            </span>
          </div>

          <!-- Overdue Chores Section -->
          <section :if={@overdue_chores != []} class="card bg-error/10 border-2 border-error/30 shadow-lg">
            <div class="card-body p-4">
              <h2 class="card-title text-lg flex items-center gap-2 text-error">
                <span class="text-xl">⚠️</span> Overdue Chores
                <span class="badge badge-error badge-sm">{@overdue_count}</span>
              </h2>

              <div class="space-y-2 mt-3">
                <div
                  :for={chore <- @overdue_chores}
                  class="flex items-center justify-between p-3 bg-base-100 rounded-lg border border-error/20"
                >
                  <div class="flex items-center gap-3">
                    <span class="text-xl">{chore.emoji}</span>
                    <div>
                      <p class="font-medium text-sm">{chore.title}</p>
                      <p class="text-xs text-error">
                        Due: {Calendar.strftime(chore.due_date, "%b %d at %I:%M %p")}
                        <span :if={chore.assigned_to}>
                          - Assigned to {chore.assigned_to.name}
                        </span>
                        <span :if={is_nil(chore.assigned_to)} class="text-base-content/60">
                          - Unassigned
                        </span>
                      </p>
                    </div>
                  </div>
                  <div class="flex items-center gap-2">
                    <.point_badge points={chore.points} size="sm" />
                    <.link navigate={~p"/chores/#{chore.id}/edit"} class="btn btn-ghost btn-xs btn-circle">
                      <.icon name="hero-pencil" class="size-3" />
                    </.link>
                  </div>
                </div>
              </div>
            </div>
          </section>

          <!-- Chores Due Today Section -->
          <section :if={@chores_due_today != []} class="card bg-warning/10 border border-warning/30 shadow-lg">
            <div class="card-body p-4">
              <h2 class="card-title text-lg flex items-center gap-2 text-warning">
                <span class="text-xl">📅</span> Due Today
                <span class="badge badge-warning badge-sm">{length(@chores_due_today)}</span>
              </h2>

              <div class="space-y-2 mt-3">
                <div
                  :for={chore <- @chores_due_today}
                  class="flex items-center justify-between p-3 bg-base-100 rounded-lg border border-warning/20"
                >
                  <div class="flex items-center gap-3">
                    <span class="text-xl">{chore.emoji}</span>
                    <div>
                      <p class="font-medium text-sm">{chore.title}</p>
                      <p class="text-xs text-base-content/60">
                        Due at {Calendar.strftime(chore.due_date, "%I:%M %p")}
                        <span :if={chore.assigned_to}>
                          - {chore.assigned_to.name}
                        </span>
                        <span :if={is_nil(chore.assigned_to)}>
                          - Unassigned
                        </span>
                      </p>
                    </div>
                  </div>
                  <.point_badge points={chore.points} size="sm" />
                </div>
              </div>
            </div>
          </section>

          <div class="grid lg:grid-cols-3 gap-6">
            <!-- Main Content Column -->
            <div class="lg:col-span-2 space-y-6">
              <!-- Chore Completions -->
              <section class="card bg-base-100 shadow-lg border border-base-200">
                <div class="card-body p-4">
                  <h2 class="card-title text-lg flex items-center gap-2">
                    <span class="text-xl">✅</span> Chore Completions
                    <span :if={!Enum.empty?(@streams.pending_completions.inserts)} class="badge badge-warning badge-sm">
                      {length(@streams.pending_completions.inserts)}
                    </span>
                  </h2>

                  <div id="pending-completions" phx-update="stream" class="space-y-3 mt-4">
                    <div
                      :for={{dom_id, completion} <- @streams.pending_completions}
                      id={dom_id}
                      class="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-3 bg-base-200/50 rounded-lg animate-fade-in"
                    >
                      <div class="flex items-center gap-3">
                        <.avatar emoji={completion.completed_by.avatar_emoji} size="sm" />
                        <div>
                          <p class="font-semibold text-sm">
                            {completion.completed_by.name}
                          </p>
                          <p class="text-sm text-primary">
                            {completion.chore.emoji} {completion.chore.title}
                          </p>
                        </div>
                      </div>
                      <div class="flex items-center gap-2 ml-auto sm:ml-0">
                        <.point_badge points={completion.chore.points} size="sm" />
                        <button
                          phx-click="show_approval"
                          phx-value-id={completion.id}
                          class="btn btn-ghost btn-xs"
                        >
                          <.icon name="hero-eye" class="size-4" />
                        </button>
                        <button
                          phx-click="reject_completion"
                          phx-value-id={completion.id}
                          phx-disable-with="..."
                          class="btn btn-ghost btn-xs text-error"
                        >
                          <.icon name="hero-x-mark" class="size-4" />
                        </button>
                        <button
                          phx-click="approve_completion"
                          phx-value-id={completion.id}
                          phx-disable-with="..."
                          class="btn btn-success btn-xs gap-1"
                        >
                          <.icon name="hero-check" class="size-4" />
                        </button>
                      </div>
                    </div>
                  </div>

                  <div
                    :if={Enum.empty?(@streams.pending_completions.inserts)}
                    class="text-center py-6 text-base-content/60"
                  >
                    <div class="text-3xl mb-2">🎉</div>
                    <p class="font-medium">All caught up!</p>
                    <p class="text-sm">No chores waiting for approval</p>
                  </div>
                </div>
              </section>

              <!-- Reward Claims -->
              <section class="card bg-base-100 shadow-lg border border-base-200">
                <div class="card-body p-4">
                  <h2 class="card-title text-lg flex items-center gap-2">
                    <span class="text-xl">🎁</span> Reward Requests
                    <span :if={!Enum.empty?(@streams.pending_claims.inserts)} class="badge badge-accent badge-sm">
                      {length(@streams.pending_claims.inserts)}
                    </span>
                  </h2>

                  <div id="pending-claims" phx-update="stream" class="space-y-3 mt-4">
                    <div
                      :for={{dom_id, claim} <- @streams.pending_claims}
                      id={dom_id}
                      class="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-3 bg-accent/5 rounded-lg border border-accent/20 animate-fade-in"
                    >
                      <div class="flex items-center gap-3">
                        <.avatar emoji={claim.claimed_by.avatar_emoji} size="sm" />
                        <div>
                          <p class="font-semibold text-sm">
                            {claim.claimed_by.name} <span class="font-normal text-base-content/60">wants</span>
                          </p>
                          <p class="text-sm text-accent font-medium">
                            {claim.reward.emoji} {claim.reward.title}
                          </p>
                        </div>
                      </div>
                      <div class="flex items-center gap-2 ml-auto sm:ml-0">
                        <div class="badge badge-secondary badge-outline">
                          {claim.reward.point_cost} pts
                        </div>
                        <button
                          phx-click="reject_claim"
                          phx-value-id={claim.id}
                          phx-disable-with="..."
                          class="btn btn-ghost btn-xs text-error"
                        >
                          <.icon name="hero-x-mark" class="size-4" />
                        </button>
                        <button
                          phx-click="approve_claim"
                          phx-value-id={claim.id}
                          phx-disable-with="..."
                          class="btn btn-success btn-xs gap-1"
                        >
                          <.icon name="hero-check" class="size-4" />
                        </button>
                      </div>
                    </div>
                  </div>

                  <div
                    :if={Enum.empty?(@streams.pending_claims.inserts)}
                    class="text-center py-6 text-base-content/60"
                  >
                    <div class="text-3xl mb-2">🎁</div>
                    <p class="text-sm">No reward requests pending</p>
                  </div>
                </div>
              </section>
            </div>

            <!-- Sidebar -->
            <aside class="space-y-4">
              <!-- Kids Leaderboard -->
              <section class="card bg-base-100 shadow-lg border border-base-200">
                <div class="card-body p-4">
                  <h3 class="font-bold flex items-center gap-2">
                    <span>🏆</span> Kids Leaderboard
                  </h3>
                  <div class="space-y-2 mt-3">
                    <.link
                      :for={{kid, index} <- Enum.with_index(Enum.sort_by(@family_kids, & &1.points, :desc))}
                      navigate={~p"/dashboard/child/#{kid.id}"}
                      class="flex items-center justify-between p-2 rounded-lg bg-base-200/50 hover:bg-base-200 transition-colors cursor-pointer"
                    >
                      <div class="flex items-center gap-2">
                        <span class="text-lg">{if(index == 0, do: "🥇", else: if(index == 1, do: "🥈", else: "🥉"))}</span>
                        <.avatar emoji={kid.avatar_emoji} size="sm" />
                        <span class="font-medium text-sm">{kid.name}</span>
                      </div>
                      <div class="flex items-center gap-2">
                        <.point_badge points={kid.points} size="sm" />
                        <.icon name="hero-chevron-right" class="size-4 text-base-content/40" />
                      </div>
                    </.link>
                    <div
                      :if={@family_kids == []}
                      class="text-center py-4 text-base-content/60"
                    >
                      <div class="text-2xl mb-1">👶</div>
                      <p class="text-sm">No kids yet</p>
                      <p class="text-xs">Share code: <strong class="font-mono">{@family.join_code}</strong></p>
                    </div>
                  </div>
                </div>
              </section>

              <!-- Quick Actions -->
              <section class="card bg-base-100 shadow-lg border border-base-200">
                <div class="card-body p-4">
                  <h3 class="font-bold mb-3">Quick Actions</h3>
                  <div class="grid grid-cols-2 gap-2">
                    <.link navigate={~p"/chores/new"} class="btn btn-primary btn-sm gap-1">
                      <.icon name="hero-plus" class="size-4" /> Chore
                    </.link>
                    <.link navigate={~p"/rewards/new"} class="btn btn-secondary btn-sm gap-1">
                      <.icon name="hero-gift" class="size-4" /> Reward
                    </.link>
                    <.link navigate={~p"/chores"} class="btn btn-ghost btn-sm gap-1">
                      <.icon name="hero-clipboard-document-list" class="size-4" /> Chores
                    </.link>
                    <.link navigate={~p"/rewards"} class="btn btn-ghost btn-sm gap-1">
                      <.icon name="hero-gift" class="size-4" /> Rewards
                    </.link>
                  </div>
                </div>
              </section>

              <!-- Active Chores Preview -->
              <section class="card bg-base-100 shadow-lg border border-base-200">
                <div class="card-body p-4">
                  <h3 class="font-bold flex items-center justify-between">
                    <span>Active Chores</span>
                    <.link navigate={~p"/chores"} class="text-xs text-primary">
                      View all
                    </.link>
                  </h3>
                  <div class="space-y-2 mt-3">
                    <div
                      :for={chore <- @active_chores}
                      class="flex items-center justify-between text-sm p-2 rounded bg-base-200/30"
                    >
                      <div class="flex items-center gap-2 min-w-0">
                        <span class="shrink-0">{chore.emoji}</span>
                        <span class="truncate">{chore.title}</span>
                      </div>
                      <div class="flex items-center gap-1 shrink-0">
                        <span :if={chore.assigned_to} class="text-xs opacity-70">
                          {chore.assigned_to.avatar_emoji}
                        </span>
                        <span class="badge badge-ghost badge-xs">{chore.points}</span>
                      </div>
                    </div>
                    <div
                      :if={@active_chores == []}
                      class="text-center py-4 text-base-content/60"
                    >
                      <p class="text-sm">No active chores</p>
                      <.link navigate={~p"/chores/new"} class="btn btn-primary btn-xs mt-2">
                        Create one
                      </.link>
                    </div>
                  </div>
                </div>
              </section>
            </aside>
          </div>
        </div>
      </main>

      <!-- Approval Modal with Bonus -->
      <.modal
        :if={@show_approval_modal && @selected_completion}
        id="approval-modal"
        show={@show_approval_modal}
        on_cancel={JS.push("close_approval")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <span class="text-2xl">✅</span>
            Review Completion
          </div>
        </:title>

        <div class="space-y-4">
          <div class="flex items-center gap-3 p-4 bg-base-200 rounded-xl">
            <.avatar emoji={@selected_completion.completed_by.avatar_emoji} size="md" />
            <div>
              <p class="font-semibold">{@selected_completion.completed_by.name}</p>
              <p class="text-sm text-base-content/60">completed a chore!</p>
            </div>
          </div>

          <div class="flex items-center gap-3 p-4 bg-primary/10 rounded-xl">
            <span class="text-4xl">{@selected_completion.chore.emoji}</span>
            <div>
              <p class="font-bold text-lg">{@selected_completion.chore.title}</p>
              <p class="text-sm text-base-content/60">
                Base points: <span class="text-secondary font-bold">{@selected_completion.chore.points}</span>
              </p>
            </div>
          </div>

          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">Bonus Points (for extra effort!)</span>
            </label>
            <input
              type="range"
              min="0"
              max="20"
              value={@bonus_points}
              phx-change="update_bonus"
              name="bonus"
              class="range range-secondary"
            />
            <div class="flex justify-between text-xs px-2 mt-1">
              <span>0</span>
              <span class="font-bold text-secondary">+{@bonus_points}</span>
              <span>20</span>
            </div>
          </div>

          <div class="text-center p-4 bg-success/10 rounded-xl border border-success/20">
            <p class="text-sm text-base-content/60">Total points to award</p>
            <p class="text-4xl font-bold text-success">
              {@selected_completion.chore.points + @bonus_points}
            </p>
          </div>
        </div>

        <:footer>
          <div class="flex gap-2 w-full">
            <button phx-click="close_approval" class="btn btn-ghost flex-1">
              Cancel
            </button>
            <button
              phx-click="reject_completion"
              phx-value-id={@selected_completion.id}
              class="btn btn-error btn-outline"
            >
              Try Again
            </button>
            <button
              phx-click="approve_completion"
              phx-value-id={@selected_completion.id}
              class="btn btn-success flex-1"
            >
              <.icon name="hero-check" class="size-5" /> Approve!
            </button>
          </div>
        </:footer>
      </.modal>

      <!-- Help Modal -->
      <.modal
        :if={@show_help_modal}
        id="help-modal"
        show={@show_help_modal}
        on_cancel={JS.push("close_help")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <span class="text-2xl">📚</span>
            How to Use ChoreQuest
          </div>
        </:title>

        <div class="space-y-6 max-h-[60vh] overflow-y-auto pr-2">
          <!-- Getting Started -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">🚀</span> Getting Started
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <p class="text-sm">ChoreQuest turns household chores into an adventure! Here's how it works:</p>
              <ol class="list-decimal list-inside text-sm space-y-1 text-base-content/80">
                <li>Create chores and assign point values</li>
                <li>Kids complete chores and earn points</li>
                <li>You review and approve completions</li>
                <li>Kids redeem points for rewards you set up</li>
              </ol>
            </div>
          </div>

          <!-- Family Setup -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">👨‍👩‍👧‍👦</span> Adding Family Members
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <p class="text-sm">Share your family's <strong>Join Code</strong> with kids:</p>
              <div class="flex items-center gap-2 bg-base-100 rounded p-2 border border-base-300">
                <span class="text-sm text-base-content/60">Your code:</span>
                <span class="font-mono font-bold text-primary">{@family && @family.join_code}</span>
              </div>
              <p class="text-xs text-base-content/60">Kids enter this code when they register to join your family.</p>
            </div>
          </div>

          <!-- Creating Chores -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">📋</span> Creating Chores
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <ul class="text-sm space-y-2">
                <li class="flex items-start gap-2">
                  <span class="text-success">✓</span>
                  <span><strong>Points:</strong> Higher points for harder chores (5-50 typical)</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-success">✓</span>
                  <span><strong>Recurring:</strong> Daily/weekly chores auto-reset</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-success">✓</span>
                  <span><strong>Assignment:</strong> Assign to specific kid or leave open</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-success">✓</span>
                  <span><strong>Due dates:</strong> Optional deadlines for time-sensitive chores</span>
                </li>
              </ul>
            </div>
          </div>

          <!-- Approving Work -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">✅</span> Approving Completed Chores
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <p class="text-sm">When kids complete chores:</p>
              <ul class="text-sm space-y-1 text-base-content/80">
                <li>• You'll see them in <strong>Chore Completions</strong></li>
                <li>• Click to review and add <strong>bonus points</strong></li>
                <li>• Approve to award points, or send back to try again</li>
              </ul>
            </div>
          </div>

          <!-- Rewards -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">🎁</span> Setting Up Rewards
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <p class="text-sm">Create rewards kids can redeem with their points:</p>
              <ul class="text-sm space-y-1 text-base-content/80">
                <li>• <strong>Screen time:</strong> 30 min = 100 points</li>
                <li>• <strong>Treats:</strong> Ice cream = 150 points</li>
                <li>• <strong>Allowance:</strong> $5 = 200 points</li>
                <li>• <strong>Special activities:</strong> Movie night = 300 points</li>
              </ul>
              <p class="text-xs text-base-content/60 mt-2">Rewards go to their wallet after approval, ready to use!</p>
            </div>
          </div>

          <!-- Dashboard Guide -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">📊</span> Understanding Your Dashboard
            </h3>
            <div class="bg-base-200/50 rounded-lg p-4 space-y-2">
              <div class="grid grid-cols-2 gap-2 text-sm">
                <div class="flex items-center gap-2">
                  <span class="badge badge-warning badge-sm">Pending</span>
                  <span class="text-xs">Awaiting your review</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="badge badge-primary badge-sm">Active</span>
                  <span class="text-xs">Chores in progress</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="badge badge-success badge-sm">Family</span>
                  <span class="text-xs">Members count</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="badge badge-info badge-sm">Code</span>
                  <span class="text-xs">Tap to copy</span>
                </div>
              </div>
            </div>
          </div>

          <!-- Tips -->
          <div class="space-y-3">
            <h3 class="font-bold text-lg flex items-center gap-2">
              <span class="text-xl">💡</span> Pro Tips
            </h3>
            <div class="bg-gradient-to-r from-primary/10 to-accent/10 rounded-lg p-4">
              <ul class="text-sm space-y-2">
                <li class="flex items-start gap-2">
                  <span>🎯</span>
                  <span>Start with 5-10 simple chores to build the habit</span>
                </li>
                <li class="flex items-start gap-2">
                  <span>⭐</span>
                  <span>Use bonus points to recognize extra effort</span>
                </li>
                <li class="flex items-start gap-2">
                  <span>🔄</span>
                  <span>Recurring chores save time and build routine</span>
                </li>
                <li class="flex items-start gap-2">
                  <span>🎁</span>
                  <span>Mix affordable & aspirational rewards</span>
                </li>
              </ul>
            </div>
          </div>
        </div>

        <:footer>
          <button phx-click="close_help" class="btn btn-primary btn-block">
            Got it!
          </button>
        </:footer>
      </.modal>

      <!-- Bottom Navigation (Mobile) -->
      <nav class="btm-nav btm-nav-sm md:hidden safe-bottom bg-base-100/95 backdrop-blur-sm border-t border-base-200 z-50">
        <.link navigate={~p"/dashboard"} class="active text-primary">
          <.icon name="hero-home-solid" class="size-5" />
          <span class="btm-nav-label text-xs">Home</span>
        </.link>
        <.link navigate={~p"/chores"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-clipboard-document-list" class="size-5" />
          <span class="btm-nav-label text-xs">Chores</span>
        </.link>
        <.link navigate={~p"/chores/new"} class="text-primary">
          <div class="bg-primary text-primary-content rounded-full p-2 -mt-4">
            <.icon name="hero-plus" class="size-5" />
          </div>
        </.link>
        <.link navigate={~p"/rewards"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-gift" class="size-5" />
          <span class="btm-nav-label text-xs">Rewards</span>
        </.link>
        <.link navigate={~p"/users/settings"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-cog-6-tooth" class="size-5" />
          <span class="btm-nav-label text-xs">Settings</span>
        </.link>
      </nav>
    </div>
    """
  end
end
