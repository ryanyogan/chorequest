defmodule ChorequestWeb.Dashboard.ChildDetailLive do
  use ChorequestWeb, :live_view

  alias Chorequest.{Accounts, Chores, Rewards}

  @impl true
  def mount(%{"id" => child_id}, _session, socket) do
    user = socket.assigns.current_scope.user

    # Ensure user is a parent and has access to this child
    child = Accounts.get_user!(child_id)

    if user.role != "parent" or user.family_id != child.family_id do
      {:ok, socket |> put_flash(:error, "Access denied") |> redirect(to: ~p"/dashboard")}
    else
      if connected?(socket) do
        Chores.subscribe(user.family_id)
        Rewards.subscribe(user.family_id)
      end

      {:ok,
       socket
       |> assign(:current_user, user)
       |> assign(:child, child)
       |> assign(:page_title, "#{child.name}'s Profile")
       |> assign(:show_points_modal, false)
       |> assign(:show_edit_modal, false)
       |> assign(:show_remove_modal, false)
       |> assign(:points_form, to_form(%{"points" => child.points}))
       |> assign(:edit_form, to_form(%{"name" => child.name, "avatar_emoji" => child.avatar_emoji}))
       |> load_child_data()}
    end
  end

  defp load_child_data(socket) do
    child = socket.assigns.child

    # Get chore stats and data
    chore_stats = Chores.get_user_stats(child.id)
    active_chores = Chores.list_active_chores(child.id)
    completed_chores = Chores.list_completed_chores_by_user(child.id)

    # Get reward/wallet data
    wallet_stats = Rewards.get_wallet_stats(child.id)
    wallet_items = Rewards.list_wallet_items(child.id)
    spent_rewards = Rewards.list_spent_rewards(child.id)

    socket
    |> assign(:chore_stats, chore_stats)
    |> assign(:active_chores, active_chores)
    |> assign(:completed_chores, Enum.take(completed_chores, 10))
    |> assign(:wallet_stats, wallet_stats)
    |> stream(:wallet_items, wallet_items)
    |> assign(:spent_rewards, Enum.take(spent_rewards, 10))
  end

  # ============================================================================
  # Management Event Handlers
  # ============================================================================

  @impl true
  def handle_event("show_points_modal", _, socket) do
    {:noreply,
     socket
     |> assign(:show_points_modal, true)
     |> assign(:points_form, to_form(%{"points" => socket.assigns.child.points}))}
  end

  @impl true
  def handle_event("close_points_modal", _, socket) do
    {:noreply, assign(socket, :show_points_modal, false)}
  end

  @impl true
  def handle_event("update_points", %{"points" => points_str}, socket) do
    case Integer.parse(points_str) do
      {points, ""} when points >= 0 ->
        child = socket.assigns.child

        case Accounts.set_user_points(child, points) do
          {:ok, updated_child} ->
            {:noreply,
             socket
             |> assign(:child, updated_child)
             |> assign(:show_points_modal, false)
             |> put_flash(:info, "Points updated to #{points}")}

          {:error, _} ->
            {:noreply, put_flash(socket, :error, "Failed to update points")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "Please enter a valid number")}
    end
  end

  @impl true
  def handle_event("show_edit_modal", _, socket) do
    child = socket.assigns.child

    {:noreply,
     socket
     |> assign(:show_edit_modal, true)
     |> assign(:edit_form, to_form(%{"name" => child.name, "avatar_emoji" => child.avatar_emoji}))}
  end

  @impl true
  def handle_event("close_edit_modal", _, socket) do
    {:noreply, assign(socket, :show_edit_modal, false)}
  end

  @impl true
  def handle_event("update_profile", %{"name" => name, "avatar_emoji" => avatar}, socket) do
    child = socket.assigns.child

    case Accounts.update_user_profile(child, %{name: name, avatar_emoji: avatar}) do
      {:ok, updated_child} ->
        {:noreply,
         socket
         |> assign(:child, updated_child)
         |> assign(:show_edit_modal, false)
         |> put_flash(:info, "Profile updated!")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to update profile")}
    end
  end

  @impl true
  def handle_event("show_remove_modal", _, socket) do
    {:noreply, assign(socket, :show_remove_modal, true)}
  end

  @impl true
  def handle_event("close_remove_modal", _, socket) do
    {:noreply, assign(socket, :show_remove_modal, false)}
  end

  @impl true
  def handle_event("confirm_remove", _, socket) do
    child = socket.assigns.child

    case Accounts.remove_from_family(child) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "#{child.name} has been removed from the family")
         |> push_navigate(to: ~p"/dashboard/parent")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to remove from family")}
    end
  end

  # ============================================================================
  # Wallet Event Handlers
  # ============================================================================

  @impl true
  def handle_event("spend_wallet_item", %{"id" => id}, socket) do
    claim = Rewards.get_claim!(id)

    # Verify this claim belongs to the child we're viewing
    if claim.claimed_by_id == socket.assigns.child.id do
      case Rewards.spend_wallet_item(claim) do
        {:ok, updated_claim} ->
          {:noreply,
           socket
           |> stream_delete(:wallet_items, claim)
           |> update(:wallet_stats, fn stats ->
             %{stats | wallet_count: stats.wallet_count - 1, spent_count: stats.spent_count + 1}
           end)
           |> update(:spent_rewards, fn rewards -> [updated_claim | Enum.take(rewards, 9)] end)
           |> put_flash(:info, "Marked as spent!")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Could not mark as spent")}
      end
    else
      {:noreply, put_flash(socket, :error, "Invalid request")}
    end
  end

  # PubSub handlers for real-time updates
  @impl true
  def handle_info({:completion_approved, completion}, socket) do
    if completion.completed_by_id == socket.assigns.child.id do
      # Reload the child to get updated points
      child = Accounts.get_user!(socket.assigns.child.id)

      {:noreply,
       socket
       |> assign(:child, child)
       |> load_child_data()}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claim_approved, claim}, socket) do
    if claim.claimed_by_id == socket.assigns.child.id do
      {:noreply,
       socket
       |> stream_insert(:wallet_items, claim, at: 0)
       |> update(:wallet_stats, fn stats ->
         %{stats | wallet_count: stats.wallet_count + 1, pending_count: max(0, stats.pending_count - 1)}
       end)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:wallet_item_spent, claim}, socket) do
    if claim.claimed_by_id == socket.assigns.child.id do
      {:noreply,
       socket
       |> stream_delete(:wallet_items, claim)
       |> update(:wallet_stats, fn stats ->
         %{stats | wallet_count: stats.wallet_count - 1, spent_count: stats.spent_count + 1}
       end)
       |> update(:spent_rewards, fn rewards -> [claim | Enum.take(rewards, 9)] end)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp calculate_level(points), do: max(1, div(points, 100) + 1)
  defp calculate_xp(points), do: rem(points, 100)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-base-200 pb-20 md:pb-6">
      <!-- Header -->
      <header class="bg-base-100 border-b border-base-200 sticky top-0 z-40">
        <div class="max-w-4xl mx-auto px-4 py-3 safe-top">
          <div class="flex items-center gap-4">
            <.link navigate={~p"/dashboard/parent"} class="btn btn-ghost btn-sm btn-circle">
              <.icon name="hero-arrow-left" class="size-5" />
            </.link>
            <div class="flex items-center gap-3">
              <.avatar emoji={@child.avatar_emoji} size="md" />
              <div>
                <h1 class="text-lg font-bold">{@child.name}</h1>
                <div class="flex items-center gap-2 text-sm text-base-content/60">
                  <span>Level {calculate_level(@child.points)}</span>
                  <span>•</span>
                  <span class="text-secondary font-medium">{@child.points} pts</span>
                </div>
              </div>
            </div>
            <div class="ml-auto flex items-center gap-2">
              <.theme_toggle />
              <div class="dropdown dropdown-end">
                <label tabindex="0" class="btn btn-ghost btn-sm btn-circle">
                  <.icon name="hero-ellipsis-vertical" class="size-5" />
                </label>
                <ul tabindex="0" class="dropdown-content z-50 menu p-2 shadow-lg bg-base-100 rounded-box w-52 border border-base-200">
                  <li>
                    <button phx-click="show_edit_modal" class="gap-2">
                      <.icon name="hero-pencil" class="size-4" /> Edit Profile
                    </button>
                  </li>
                  <li>
                    <button phx-click="show_points_modal" class="gap-2">
                      <.icon name="hero-star" class="size-4" /> Adjust Points
                    </button>
                  </li>
                  <li class="border-t border-base-200 mt-2 pt-2">
                    <button phx-click="show_remove_modal" class="gap-2 text-error">
                      <.icon name="hero-user-minus" class="size-4" /> Remove from Family
                    </button>
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </header>

      <main class="max-w-4xl mx-auto px-4 py-6 space-y-6">
        <!-- XP Progress -->
        <div class="card bg-base-100 shadow-lg">
          <div class="card-body p-4">
            <div class="flex items-center justify-between mb-2">
              <span class="text-sm font-medium">Level {calculate_level(@child.points)}</span>
              <span class="text-sm text-base-content/60">{calculate_xp(@child.points)}/100 XP</span>
            </div>
            <progress class="progress progress-primary w-full" value={calculate_xp(@child.points)} max="100"></progress>
          </div>
        </div>

        <!-- Stats Grid -->
        <div class="grid grid-cols-2 md:grid-cols-4 gap-3">
          <div class="card bg-base-100 shadow">
            <div class="card-body p-3 text-center">
              <span class="text-2xl">⭐</span>
              <p class="text-xs text-base-content/60">Total Earned</p>
              <p class="text-lg font-bold text-secondary">{@chore_stats.total_points_earned}</p>
            </div>
          </div>
          <div class="card bg-base-100 shadow">
            <div class="card-body p-3 text-center">
              <span class="text-2xl">✅</span>
              <p class="text-xs text-base-content/60">Completed</p>
              <p class="text-lg font-bold text-success">{@chore_stats.completed_count}</p>
            </div>
          </div>
          <div class="card bg-base-100 shadow">
            <div class="card-body p-3 text-center">
              <span class="text-2xl">🎒</span>
              <p class="text-xs text-base-content/60">In Wallet</p>
              <p class="text-lg font-bold text-accent">{@wallet_stats.wallet_count}</p>
            </div>
          </div>
          <div class="card bg-base-100 shadow">
            <div class="card-body p-3 text-center">
              <span class="text-2xl">🎁</span>
              <p class="text-xs text-base-content/60">Used Rewards</p>
              <p class="text-lg font-bold">{@wallet_stats.spent_count}</p>
            </div>
          </div>
        </div>

        <!-- Wallet Section -->
        <section class="card bg-base-100 shadow-lg">
          <div class="card-body p-4">
            <h2 class="card-title text-lg flex items-center gap-2">
              <span class="text-xl">🎒</span>
              Reward Wallet
              <span :if={@wallet_stats.wallet_count > 0} class="badge badge-accent badge-sm">
                {@wallet_stats.wallet_count}
              </span>
            </h2>

            <div id="wallet-items" phx-update="stream" class="space-y-3 mt-4">
              <div
                :for={{dom_id, item} <- @streams.wallet_items}
                id={dom_id}
                class="flex items-center justify-between p-3 bg-gradient-to-r from-accent/10 to-transparent rounded-lg border border-accent/20"
              >
                <div class="flex items-center gap-3">
                  <span class="text-2xl">{item.reward.emoji}</span>
                  <div>
                    <p class="font-semibold">{item.reward.title}</p>
                    <p class="text-xs text-base-content/60">
                      Added {Calendar.strftime(item.updated_at, "%b %d")}
                    </p>
                  </div>
                </div>
                <button
                  phx-click="spend_wallet_item"
                  phx-value-id={item.id}
                  phx-disable-with="..."
                  class="btn btn-accent btn-sm gap-1"
                >
                  <.icon name="hero-check" class="size-4" />
                  Mark Spent
                </button>
              </div>
            </div>

            <div
              :if={@wallet_stats.wallet_count == 0}
              class="text-center py-8 text-base-content/60"
            >
              <div class="text-4xl mb-2">🎒</div>
              <p class="font-medium">Wallet is empty</p>
              <p class="text-sm">Approved rewards will appear here</p>
            </div>
          </div>
        </section>

        <!-- Two Column Layout for Active Chores and History -->
        <div class="grid md:grid-cols-2 gap-6">
          <!-- Active Chores -->
          <section class="card bg-base-100 shadow-lg">
            <div class="card-body p-4">
              <h2 class="card-title text-lg flex items-center gap-2">
                <span class="text-xl">📋</span>
                Active Chores
                <span :if={length(@active_chores) > 0} class="badge badge-primary badge-sm">
                  {length(@active_chores)}
                </span>
              </h2>

              <div class="space-y-2 mt-4">
                <div
                  :for={chore <- @active_chores}
                  class="flex items-center justify-between p-2 bg-base-200/50 rounded-lg"
                >
                  <div class="flex items-center gap-2">
                    <span>{chore.emoji}</span>
                    <span class="text-sm font-medium">{chore.title}</span>
                  </div>
                  <.point_badge points={chore.points} size="sm" />
                </div>
              </div>

              <div
                :if={@active_chores == []}
                class="text-center py-6 text-base-content/60"
              >
                <div class="text-3xl mb-2">🎉</div>
                <p class="text-sm">No active chores</p>
              </div>
            </div>
          </section>

          <!-- Completed Chores -->
          <section class="card bg-base-100 shadow-lg">
            <div class="card-body p-4">
              <h2 class="card-title text-lg flex items-center gap-2">
                <span class="text-xl">✅</span>
                Recently Completed
              </h2>

              <div class="space-y-2 mt-4">
                <div
                  :for={completion <- @completed_chores}
                  class="flex items-center justify-between p-2 bg-success/5 rounded-lg"
                >
                  <div class="flex items-center gap-2">
                    <span>{completion.chore.emoji}</span>
                    <div>
                      <p class="text-sm font-medium">{completion.chore.title}</p>
                      <p class="text-xs text-base-content/60">
                        {Calendar.strftime(completion.updated_at, "%b %d")}
                      </p>
                    </div>
                  </div>
                  <div class="flex items-center gap-1">
                    <.point_badge points={completion.chore.points + (completion.bonus_points || 0)} size="sm" />
                    <span :if={completion.bonus_points && completion.bonus_points > 0} class="text-xs text-success">
                      +{completion.bonus_points}
                    </span>
                  </div>
                </div>
              </div>

              <div
                :if={@completed_chores == []}
                class="text-center py-6 text-base-content/60"
              >
                <div class="text-3xl mb-2">📋</div>
                <p class="text-sm">No completed chores yet</p>
              </div>
            </div>
          </section>
        </div>

        <!-- Spent Rewards History -->
        <section class="card bg-base-100 shadow-lg">
          <div class="card-body p-4">
            <h2 class="card-title text-lg flex items-center gap-2">
              <span class="text-xl">🎁</span>
              Used Rewards History
            </h2>

            <div class="space-y-2 mt-4">
              <div
                :for={item <- @spent_rewards}
                class="flex items-center justify-between p-2 bg-base-200/30 rounded-lg"
              >
                <div class="flex items-center gap-2">
                  <span class="text-lg opacity-60">{item.reward.emoji}</span>
                  <div>
                    <p class="text-sm">{item.reward.title}</p>
                    <p class="text-xs text-base-content/60">
                      Used {Calendar.strftime(item.spent_at, "%b %d, %Y")}
                    </p>
                  </div>
                </div>
                <span class="badge badge-ghost badge-sm">{item.reward.point_cost} pts</span>
              </div>
            </div>

            <div
              :if={@spent_rewards == []}
              class="text-center py-6 text-base-content/60"
            >
              <div class="text-3xl mb-2">🎁</div>
              <p class="text-sm">No rewards used yet</p>
            </div>
          </div>
        </section>
      </main>

      <!-- Adjust Points Modal -->
      <.modal
        :if={@show_points_modal}
        id="points-modal"
        show={@show_points_modal}
        on_cancel={JS.push("close_points_modal")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <span class="text-2xl">⭐</span>
            Adjust {@child.name}'s Points
          </div>
        </:title>

        <form phx-submit="update_points" class="space-y-4">
          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">Current Points</span>
            </label>
            <div class="text-3xl font-bold text-secondary">{@child.points}</div>
          </div>

          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">New Points Value</span>
            </label>
            <input
              type="number"
              name="points"
              value={@child.points}
              min="0"
              class="input input-bordered input-lg w-full"
              required
            />
            <label class="label">
              <span class="label-text-alt text-base-content/60">
                Enter the new total points for this child
              </span>
            </label>
          </div>

          <div class="flex gap-3 pt-4">
            <button type="button" phx-click="close_points_modal" class="btn btn-ghost flex-1">
              Cancel
            </button>
            <button type="submit" class="btn btn-primary flex-1">
              Update Points
            </button>
          </div>
        </form>
      </.modal>

      <!-- Edit Profile Modal -->
      <.modal
        :if={@show_edit_modal}
        id="edit-modal"
        show={@show_edit_modal}
        on_cancel={JS.push("close_edit_modal")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <span class="text-2xl">✏️</span>
            Edit {@child.name}'s Profile
          </div>
        </:title>

        <form phx-submit="update_profile" class="space-y-4">
          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">Name</span>
            </label>
            <input
              type="text"
              name="name"
              value={@child.name}
              class="input input-bordered input-lg w-full"
              required
            />
          </div>

          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">Avatar Emoji</span>
            </label>
            <input
              type="text"
              name="avatar_emoji"
              value={@child.avatar_emoji}
              class="input input-bordered input-lg w-full text-center text-3xl"
              maxlength="2"
            />
            <label class="label">
              <span class="label-text-alt text-base-content/60">
                Pick an emoji that represents this child
              </span>
            </label>
          </div>

          <div class="grid grid-cols-8 gap-2 p-3 bg-base-200 rounded-lg">
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='😊'">😊</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🦄'">🦄</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🦖'">🦖</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🐱'">🐱</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🐶'">🐶</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🦊'">🦊</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🐼'">🐼</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🦁'">🦁</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='⚽'">⚽</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🎮'">🎮</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🎨'">🎨</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🎸'">🎸</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🏀'">🏀</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🌟'">🌟</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='🚀'">🚀</button>
            <button type="button" class="text-2xl hover:bg-base-300 rounded p-1" onclick="document.querySelector('[name=avatar_emoji]').value='👑'">👑</button>
          </div>

          <div class="flex gap-3 pt-4">
            <button type="button" phx-click="close_edit_modal" class="btn btn-ghost flex-1">
              Cancel
            </button>
            <button type="submit" class="btn btn-primary flex-1">
              Save Changes
            </button>
          </div>
        </form>
      </.modal>

      <!-- Remove from Family Modal -->
      <.modal
        :if={@show_remove_modal}
        id="remove-modal"
        show={@show_remove_modal}
        on_cancel={JS.push("close_remove_modal")}
      >
        <:title>
          <div class="flex items-center gap-2 text-error">
            <span class="text-2xl">⚠️</span>
            Remove from Family
          </div>
        </:title>

        <div class="space-y-4">
          <div class="alert alert-warning">
            <.icon name="hero-exclamation-triangle" class="size-5" />
            <span>This action cannot be undone!</span>
          </div>

          <p class="text-base-content/80">
            Are you sure you want to remove <strong>{@child.name}</strong> from your family?
          </p>

          <ul class="text-sm text-base-content/60 space-y-1 ml-4 list-disc">
            <li>They will no longer see family chores</li>
            <li>Their points and history will be preserved</li>
            <li>They can rejoin using the family code</li>
          </ul>

          <div class="flex gap-3 pt-4">
            <button type="button" phx-click="close_remove_modal" class="btn btn-ghost flex-1">
              Cancel
            </button>
            <button
              type="button"
              phx-click="confirm_remove"
              phx-disable-with="Removing..."
              class="btn btn-error flex-1"
            >
              Remove {@child.name}
            </button>
          </div>
        </div>
      </.modal>

      <!-- Bottom Navigation (Mobile) -->
      <nav class="btm-nav btm-nav-sm md:hidden safe-bottom bg-base-100/95 backdrop-blur-sm border-t border-base-200 z-50">
        <.link navigate={~p"/dashboard/parent"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-home" class="size-5" />
          <span class="btm-nav-label text-xs">Home</span>
        </.link>
        <.link navigate={~p"/chores"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-clipboard-document-list" class="size-5" />
          <span class="btm-nav-label text-xs">Chores</span>
        </.link>
        <.link navigate={~p"/rewards"} class="text-base-content/60 hover:text-primary">
          <.icon name="hero-gift" class="size-5" />
          <span class="btm-nav-label text-xs">Rewards</span>
        </.link>
      </nav>
    </div>
    """
  end
end
