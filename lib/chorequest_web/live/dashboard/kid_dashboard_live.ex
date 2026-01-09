defmodule ChorequestWeb.Dashboard.KidDashboardLive do
  use ChorequestWeb, :live_view

  alias Chorequest.{Chores, Rewards}
  alias Chorequest.Family.FamilyServer
  alias Chorequest.AI.ChoreAssistant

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
     |> assign(:page_title, "Dashboard")
     |> assign(:show_instructions_modal, false)
     |> assign(:show_help_modal, false)
     |> assign(:show_quest_detail, false)
     |> assign(:selected_chore, nil)
     |> assign(:ai_instructions, nil)
     |> assign(:loading_instructions, false)
     |> assign(:newly_unlocked_rewards, [])
     |> assign(:new_wallet_items, [])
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
      my_chores = Chores.list_user_chores(user.id)
      available_chores = Chores.list_available_chores(user.family_id)
      rewards = Rewards.list_rewards(user.family_id)
      upcoming_chores = Chores.list_upcoming_chores(user.id, 5)
      wallet_items = Rewards.list_wallet_items(user.id)
      wallet_stats = Rewards.get_wallet_stats(user.id)
      stats = Chores.get_user_stats(user.id)

      socket
      |> stream(:my_chores, my_chores)
      |> stream(:available_chores, available_chores)
      |> assign(:rewards, rewards)
      |> assign(:upcoming_chores, upcoming_chores)
      |> assign(:wallet_items, wallet_items)
      |> assign(:wallet_stats, wallet_stats)
      |> assign(:stats, stats)
      |> assign(:has_family, true)
    else
      socket
      |> stream(:my_chores, [])
      |> stream(:available_chores, [])
      |> assign(:rewards, [])
      |> assign(:upcoming_chores, [])
      |> assign(:wallet_items, [])
      |> assign(:wallet_stats, %{wallet_count: 0, spent_count: 0, pending_count: 0})
      |> assign(:stats, %{active_count: 0, completed_count: 0, pending_approval_count: 0, total_points_earned: 0})
      |> assign(:has_family, false)
    end
  end

  @impl true
  def handle_event("claim_chore", %{"id" => id}, socket) do
    chore = Chores.get_chore!(id)
    user = socket.assigns.current_user

    case Chores.claim_chore(chore, user) do
      {:ok, updated_chore} ->
        {:noreply,
         socket
         |> stream_delete(:available_chores, chore)
         |> stream_insert(:my_chores, updated_chore, at: 0)
         |> put_flash(:info, "Quest accepted!")}

      {:error, :already_claimed} ->
        {:noreply, put_flash(socket, :error, "Already claimed by someone else")}
    end
  end

  @impl true
  def handle_event("complete_chore", %{"id" => id}, socket) do
    chore = Chores.get_chore!(id)
    user = socket.assigns.current_user

    case Chores.submit_completion(chore, user) do
      {:ok, _completion} ->
        {:noreply,
         socket
         |> stream_insert(:my_chores, %{chore | status: "completed"})
         |> assign(:show_quest_detail, false)
         |> assign(:selected_chore, nil)
         |> put_flash(:info, "Submitted for approval!")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("view_quest", %{"id" => id}, socket) do
    chore = Chores.get_chore!(id)

    {:noreply,
     socket
     |> assign(:selected_chore, chore)
     |> assign(:show_quest_detail, true)}
  end

  @impl true
  def handle_event("close_quest_detail", _, socket) do
    {:noreply,
     socket
     |> assign(:show_quest_detail, false)
     |> assign(:selected_chore, nil)}
  end

  @impl true
  def handle_event("show_instructions", %{"id" => id}, socket) do
    chore = Chores.get_chore!(id)
    user_name = socket.assigns.current_user.name

    {:noreply,
     socket
     |> assign(:selected_chore, chore)
     |> assign(:show_instructions_modal, true)
     |> assign(:loading_instructions, true)
     |> start_async(:load_instructions, fn ->
       if chore.ai_instructions do
         {:ok, chore.ai_instructions}
       else
         ChoreAssistant.generate_instructions(chore.title, 8, user_name)
       end
     end)}
  end

  @impl true
  def handle_event("close_instructions", _, socket) do
    {:noreply,
     socket
     |> assign(:show_instructions_modal, false)
     |> assign(:ai_instructions, nil)}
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
  def handle_event("claim_reward", %{"id" => id}, socket) do
    reward = Rewards.get_reward!(id)
    user = socket.assigns.current_user

    case Rewards.claim_reward(reward, user) do
      {:ok, claim} ->
        # Reload user to get updated points
        updated_user = Chorequest.Accounts.get_user!(user.id)
        wallet_items = Rewards.list_wallet_items(user.id)
        wallet_stats = Rewards.get_wallet_stats(user.id)

        # Add to new_wallet_items for the banner
        new_wallet = [claim | socket.assigns.new_wallet_items]

        {:noreply,
         socket
         |> assign(:current_user, updated_user)
         |> assign(:wallet_items, wallet_items)
         |> assign(:wallet_stats, wallet_stats)
         |> assign(:new_wallet_items, new_wallet)
         |> put_flash(:info, "#{reward.title} added to wallet!")}

      {:error, :insufficient_points} ->
        {:noreply, put_flash(socket, :error, "Not enough points")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("dismiss_wallet_banner", _, socket) do
    {:noreply, assign(socket, :new_wallet_items, [])}
  end

  @impl true
  def handle_event("dismiss_unlocked_banner", _, socket) do
    {:noreply, assign(socket, :newly_unlocked_rewards, [])}
  end

  @impl true
  def handle_async(:load_instructions, {:ok, {:ok, instructions}}, socket) do
    {:noreply,
     socket
     |> assign(:ai_instructions, instructions)
     |> assign(:loading_instructions, false)}
  end

  @impl true
  def handle_async(:load_instructions, {:ok, {:error, _}}, socket) do
    {:noreply,
     socket
     |> assign(:ai_instructions, "Take your time and do your best!")
     |> assign(:loading_instructions, false)}
  end

  @impl true
  def handle_async(:load_instructions, {:exit, _reason}, socket) do
    {:noreply,
     socket
     |> assign(:loading_instructions, false)
     |> put_flash(:error, "Could not load instructions")}
  end

  # ============================================================================
  # PubSub Handlers
  # ============================================================================

  @impl true
  def handle_info({:chore_created, chore}, socket) do
    if is_nil(chore.assigned_to_id) do
      {:noreply, stream_insert(socket, :available_chores, chore, at: 0)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:chore_updated, chore}, socket) do
    user = socket.assigns.current_user

    cond do
      chore.assigned_to_id == user.id ->
        {:noreply, stream_insert(socket, :my_chores, chore)}

      is_nil(chore.assigned_to_id) ->
        {:noreply, stream_insert(socket, :available_chores, chore)}

      true ->
        {:noreply, stream_delete(socket, :available_chores, chore)}
    end
  end

  @impl true
  def handle_info({:chore_deleted, chore}, socket) do
    {:noreply,
     socket
     |> stream_delete(:my_chores, chore)
     |> stream_delete(:available_chores, chore)}
  end

  @impl true
  def handle_info({:chore_assigned, chore}, socket) do
    user = socket.assigns.current_user

    if chore.assigned_to_id == user.id do
      {:noreply,
       socket
       |> stream_delete(:available_chores, chore)
       |> stream_insert(:my_chores, chore, at: 0)}
    else
      {:noreply, stream_delete(socket, :available_chores, chore)}
    end
  end

  @impl true
  def handle_info({:completion_approved, completion}, socket) do
    user = socket.assigns.current_user

    if completion.completed_by_id == user.id do
      old_points = user.points
      total_points = completion.chore.points + (completion.bonus_points || 0)
      updated_user = Chorequest.Accounts.get_user!(user.id)
      new_points = updated_user.points

      # Find rewards that are now affordable but weren't before
      rewards = socket.assigns.rewards
      newly_unlocked = Enum.filter(rewards, fn reward ->
        reward.point_cost > old_points and reward.point_cost <= new_points
      end)

      {:noreply,
       socket
       |> assign(:current_user, updated_user)
       |> assign(:newly_unlocked_rewards, newly_unlocked ++ socket.assigns.newly_unlocked_rewards)
       |> stream_delete(:my_chores, completion.chore)
       |> put_flash(:info, "Approved! +#{total_points} points")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:completion_rejected, completion}, socket) do
    user = socket.assigns.current_user

    if completion.completed_by_id == user.id do
      chore = Chores.get_chore!(completion.chore_id)

      {:noreply,
       socket
       |> stream_insert(:my_chores, chore)
       |> put_flash(:error, "Try again!")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:reward_created, reward}, socket) do
    {:noreply, assign(socket, :rewards, [reward | socket.assigns.rewards])}
  end

  @impl true
  def handle_info({:reward_updated, reward}, socket) do
    rewards = Enum.map(socket.assigns.rewards, fn r ->
      if r.id == reward.id, do: reward, else: r
    end)
    {:noreply, assign(socket, :rewards, rewards)}
  end

  @impl true
  def handle_info({:reward_deleted, reward}, socket) do
    rewards = Enum.reject(socket.assigns.rewards, &(&1.id == reward.id))
    {:noreply, assign(socket, :rewards, rewards)}
  end

  @impl true
  def handle_info({:claim_approved, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      updated_user = Chorequest.Accounts.get_user!(user.id)
      wallet_items = Rewards.list_wallet_items(user.id)
      wallet_stats = Rewards.get_wallet_stats(user.id)

      {:noreply,
       socket
       |> assign(:current_user, updated_user)
       |> assign(:wallet_items, wallet_items)
       |> assign(:wallet_stats, wallet_stats)
       |> put_flash(:info, "Reward approved!")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claim_rejected, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply, put_flash(socket, :error, "Reward not approved")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:new_activity, _activity}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # ============================================================================
  # Helpers
  # ============================================================================

  defp calculate_level(points), do: max(1, div(points, 100) + 1)
  defp calculate_xp(points), do: rem(points, 100)

  defp chore_status_info(status) do
    case status do
      "pending" -> %{label: "Available", color: "ghost", icon: "hero-hand-raised"}
      "assigned" -> %{label: "In Progress", color: "info", icon: "hero-play"}
      "completed" -> %{label: "Pending Review", color: "warning", icon: "hero-clock"}
      "approved" -> %{label: "Complete", color: "success", icon: "hero-check-circle"}
      _ -> %{label: "Available", color: "ghost", icon: "hero-hand-raised"}
    end
  end

  defp format_due_date(nil), do: nil
  defp format_due_date(date) do
    now = DateTime.utc_now()
    diff = DateTime.diff(date, now, :day)

    cond do
      diff < 0 -> "Overdue"
      diff == 0 -> "Today"
      diff == 1 -> "Tomorrow"
      diff < 7 -> Calendar.strftime(date, "%A")
      true -> Calendar.strftime(date, "%b %d")
    end
  end

  @impl true
  def render(assigns) do
    level = calculate_level(assigns.current_user.points)
    xp = calculate_xp(assigns.current_user.points)

    assigns =
      assigns
      |> assign(:level, level)
      |> assign(:xp, xp)

    ~H"""
    <div class="min-h-screen bg-base-100 pb-20 md:pb-8 md:pl-20">
      <!-- Header -->
      <header class="sticky top-0 z-40 bg-base-100/95 backdrop-blur-sm border-b border-base-200">
        <div class="max-w-3xl mx-auto px-4 py-3">
          <div class="flex items-center justify-between">
            <!-- User Info -->
            <div class="flex items-center gap-3">
              <div class="relative">
                <div class="w-10 h-10 rounded-full bg-gradient-to-br from-primary to-secondary flex items-center justify-center text-white font-bold text-lg">
                  {String.first(@current_user.name)}
                </div>
                <div class="absolute -bottom-0.5 -right-0.5 w-5 h-5 rounded-full bg-base-100 flex items-center justify-center">
                  <span class="text-xs font-bold text-primary">{@level}</span>
                </div>
              </div>
              <div>
                <h1 class="font-semibold text-base-content leading-tight">{@current_user.name}</h1>
                <div class="flex items-center gap-1.5 text-xs text-base-content/60">
                  <.icon name="hero-star-solid" class="size-3 text-amber-500" />
                  <span>{@current_user.points} points</span>
                </div>
              </div>
            </div>

            <!-- Actions -->
            <div class="flex items-center gap-1">
              <button phx-click="show_help" class="btn btn-ghost btn-sm btn-square">
                <.icon name="hero-question-mark-circle" class="size-5" />
              </button>
              <.theme_toggle />
              <div class="dropdown dropdown-end">
                <div tabindex="0" role="button" class="btn btn-ghost btn-sm btn-square">
                  <.icon name="hero-ellipsis-vertical" class="size-5" />
                </div>
                <ul tabindex="0" class="dropdown-content menu bg-base-100 rounded-box z-50 w-48 p-2 shadow-xl border border-base-200">
                  <li><.link navigate={~p"/calendar"}><.icon name="hero-calendar" class="size-4" /> Calendar</.link></li>
                  <li><.link navigate={~p"/users/settings"}><.icon name="hero-cog-6-tooth" class="size-4" /> Settings</.link></li>
                  <li><.link href={~p"/users/log-out"} method="delete"><.icon name="hero-arrow-right-on-rectangle" class="size-4" /> Log out</.link></li>
                </ul>
              </div>
            </div>
          </div>

          <!-- XP Progress -->
          <div class="mt-3">
            <div class="flex items-center justify-between text-xs mb-1">
              <span class="text-base-content/60">Level {@level}</span>
              <span class="text-base-content/60">{@xp}/100 XP</span>
            </div>
            <div class="h-1.5 bg-base-200 rounded-full overflow-hidden">
              <div
                class="h-full bg-gradient-to-r from-primary to-secondary transition-all duration-500"
                style={"width: #{@xp}%"}
              />
            </div>
          </div>
        </div>
      </header>

      <main class="max-w-3xl mx-auto px-4 py-6 space-y-6">
        <!-- Notification Banners -->
        <section :if={@new_wallet_items != []} class="animate-fade-in">
          <div class="rounded-xl bg-gradient-to-r from-secondary/20 to-secondary/10 border border-secondary/30 p-4">
            <div class="flex items-start gap-3">
              <div class="w-10 h-10 rounded-lg bg-secondary/20 flex items-center justify-center shrink-0">
                <.icon name="hero-wallet" class="size-5 text-secondary" />
              </div>
              <div class="flex-1">
                <h3 class="font-semibold text-sm mb-1">New in your Wallet!</h3>
                <p class="text-sm text-base-content/70 mb-2">
                  {Enum.map_join(@new_wallet_items, ", ", fn item -> item.reward.title end)}
                </p>
                <.link navigate={~p"/wallet"} class="btn btn-secondary btn-sm">
                  <.icon name="hero-wallet" class="size-4" />
                  View Wallet
                </.link>
              </div>
              <button phx-click="dismiss_wallet_banner" class="btn btn-ghost btn-xs btn-square">
                <.icon name="hero-x-mark" class="size-4" />
              </button>
            </div>
          </div>
        </section>

        <section :if={@newly_unlocked_rewards != []} class="animate-fade-in">
          <div class="rounded-xl bg-gradient-to-r from-accent/20 to-accent/10 border border-accent/30 p-4">
            <div class="flex items-start gap-3">
              <div class="w-10 h-10 rounded-lg bg-accent/20 flex items-center justify-center shrink-0">
                <.icon name="hero-gift" class="size-5 text-accent" />
              </div>
              <div class="flex-1">
                <h3 class="font-semibold text-sm mb-1">New Rewards Unlocked!</h3>
                <p class="text-sm text-base-content/70 mb-2">
                  You can now afford: {Enum.map_join(@newly_unlocked_rewards, ", ", fn r -> r.title end)}
                </p>
                <.link navigate={~p"/rewards"} class="btn btn-accent btn-sm">
                  <.icon name="hero-gift" class="size-4" />
                  View Rewards
                </.link>
              </div>
              <button phx-click="dismiss_unlocked_banner" class="btn btn-ghost btn-xs btn-square">
                <.icon name="hero-x-mark" class="size-4" />
              </button>
            </div>
          </div>
        </section>

        <!-- No Family State -->
        <div :if={!@has_family} class="rounded-2xl border-2 border-dashed border-base-300 p-8 text-center">
          <div class="w-16 h-16 rounded-full bg-base-200 flex items-center justify-center mx-auto mb-4">
            <.icon name="hero-home" class="size-8 text-base-content/40" />
          </div>
          <h2 class="text-lg font-semibold mb-2">Join Your Family</h2>
          <p class="text-sm text-base-content/60 mb-4">Ask a parent for the family code to get started</p>
          <.link navigate={~p"/onboarding"} class="btn btn-primary btn-sm">
            Enter Code
          </.link>
        </div>

        <!-- Stats Overview -->
        <section :if={@has_family} class="grid grid-cols-4 gap-3">
          <.link
            navigate={~p"/chores"}
            class="rounded-xl bg-base-200/50 hover:bg-base-200 p-3 text-center transition-colors"
          >
            <div class="w-8 h-8 rounded-lg bg-info/10 flex items-center justify-center mx-auto mb-1.5">
              <.icon name="hero-clipboard-document-list" class="size-4 text-info" />
            </div>
            <p class="text-lg font-bold">{@stats.active_count}</p>
            <p class="text-xs text-base-content/60">Active</p>
          </.link>

          <div class="rounded-xl bg-base-200/50 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-warning/10 flex items-center justify-center mx-auto mb-1.5">
              <.icon name="hero-clock" class="size-4 text-warning" />
            </div>
            <p class="text-lg font-bold">{@stats.pending_approval_count}</p>
            <p class="text-xs text-base-content/60">Pending</p>
          </div>

          <.link
            navigate={~p"/wallet"}
            class="rounded-xl bg-base-200/50 hover:bg-base-200 p-3 text-center transition-colors"
          >
            <div class="w-8 h-8 rounded-lg bg-secondary/10 flex items-center justify-center mx-auto mb-1.5">
              <.icon name="hero-wallet" class="size-4 text-secondary" />
            </div>
            <p class="text-lg font-bold">{@wallet_stats.wallet_count}</p>
            <p class="text-xs text-base-content/60">Wallet</p>
          </.link>

          <div class="rounded-xl bg-base-200/50 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-success/10 flex items-center justify-center mx-auto mb-1.5">
              <.icon name="hero-check-badge" class="size-4 text-success" />
            </div>
            <p class="text-lg font-bold">{@stats.completed_count}</p>
            <p class="text-xs text-base-content/60">Done</p>
          </div>
        </section>

        <!-- My Quests -->
        <section :if={@has_family}>
          <div class="flex items-center justify-between mb-3">
            <h2 class="font-semibold text-base-content">My Quests</h2>
            <.link navigate={~p"/chores"} class="text-xs text-primary font-medium">
              View all
            </.link>
          </div>

          <div id="my-chores" phx-update="stream" class="space-y-2">
            <button
              :for={{dom_id, chore} <- @streams.my_chores}
              id={dom_id}
              phx-click="view_quest"
              phx-value-id={chore.id}
              class="w-full flex items-center gap-3 p-3 rounded-xl bg-base-200/30 hover:bg-base-200/60 transition-colors text-left"
            >
              <% status_info = chore_status_info(chore.status) %>
              <div class={"w-10 h-10 rounded-lg flex items-center justify-center shrink-0 bg-#{status_info.color}/10"}>
                <.icon name={status_info.icon} class={"size-5 text-#{status_info.color}"} />
              </div>
              <div class="flex-1 min-w-0">
                <p class="font-medium text-sm truncate">{chore.title}</p>
                <div class="flex items-center gap-2 text-xs text-base-content/60">
                  <span class={"badge badge-#{status_info.color} badge-xs"}>{status_info.label}</span>
                  <span :if={chore.due_date}>
                    {format_due_date(chore.due_date)}
                  </span>
                </div>
              </div>
              <div class="flex items-center gap-1 text-sm font-semibold text-amber-500">
                <.icon name="hero-star-solid" class="size-4" />
                {chore.points}
              </div>
              <.icon name="hero-chevron-right" class="size-4 text-base-content/40" />
            </button>
          </div>

          <div
            :if={Enum.empty?(@streams.my_chores.inserts)}
            class="rounded-xl border border-dashed border-base-300 p-6 text-center"
          >
            <.icon name="hero-clipboard-document-check" class="size-8 text-base-content/30 mx-auto mb-2" />
            <p class="text-sm text-base-content/60">No active quests</p>
            <p class="text-xs text-base-content/40">Accept a quest from below</p>
          </div>
        </section>

        <!-- Quest Board -->
        <section :if={@has_family}>
          <div class="flex items-center justify-between mb-3">
            <h2 class="font-semibold text-base-content">Quest Board</h2>
            <span class="badge badge-ghost badge-sm">{length(@streams.available_chores.inserts)} available</span>
          </div>

          <div id="available-chores" phx-update="stream" class="grid grid-cols-2 gap-2">
            <button
              :for={{dom_id, chore} <- @streams.available_chores}
              id={dom_id}
              phx-click="claim_chore"
              phx-value-id={chore.id}
              phx-disable-with="..."
              class="flex flex-col p-3 rounded-xl border border-base-300 hover:border-primary/40 hover:bg-primary/5 transition-all text-left group"
            >
              <div class="flex items-start justify-between mb-2">
                <div class="w-8 h-8 rounded-lg bg-base-200 flex items-center justify-center">
                  <.icon name="hero-hand-raised" class="size-4 text-base-content/60 group-hover:text-primary transition-colors" />
                </div>
                <div class="flex items-center gap-0.5 text-xs font-semibold text-amber-500">
                  <.icon name="hero-star-solid" class="size-3" />
                  {chore.points}
                </div>
              </div>
              <p class="font-medium text-sm line-clamp-2 mb-1">{chore.title}</p>
              <p :if={chore.due_date} class="text-xs text-base-content/50">
                Due {format_due_date(chore.due_date)}
              </p>
            </button>
          </div>

          <div
            :if={Enum.empty?(@streams.available_chores.inserts)}
            class="rounded-xl border border-dashed border-base-300 p-6 text-center"
          >
            <.icon name="hero-check-circle" class="size-8 text-success/50 mx-auto mb-2" />
            <p class="text-sm text-base-content/60">All quests claimed!</p>
          </div>
        </section>

        <!-- Upcoming -->
        <section :if={@has_family && @upcoming_chores != []}>
          <div class="flex items-center justify-between mb-3">
            <h2 class="font-semibold text-base-content">Upcoming</h2>
            <.link navigate={~p"/calendar"} class="text-xs text-primary font-medium">
              Calendar
            </.link>
          </div>

          <div class="flex gap-2 overflow-x-auto pb-2 -mx-4 px-4 scrollbar-hide">
            <div
              :for={chore <- @upcoming_chores}
              class="shrink-0 w-28 p-3 rounded-xl bg-base-200/30 text-center"
            >
              <.icon name="hero-calendar" class="size-5 text-base-content/40 mx-auto mb-1" />
              <p class="text-xs font-medium truncate">{chore.title}</p>
              <p class="text-xs text-base-content/50">{format_due_date(chore.due_date)}</p>
            </div>
          </div>
        </section>

        <!-- Treasure Chest (Available Rewards) -->
        <section :if={@has_family && @rewards != []}>
          <div class="flex items-center justify-between mb-3">
            <h2 class="font-semibold text-base-content flex items-center gap-2">
              <.icon name="hero-gift" class="size-5 text-accent" />
              Treasure Chest
            </h2>
            <.link navigate={~p"/rewards"} class="text-xs text-primary font-medium">
              Browse all
            </.link>
          </div>

          <div class="grid grid-cols-2 sm:grid-cols-3 gap-2">
            <div
              :for={reward <- Enum.take(@rewards, 6)}
              class={[
                "p-3 rounded-xl border text-center transition-all",
                if(@current_user.points >= reward.point_cost,
                  do: "border-secondary/30 bg-secondary/5 hover:border-secondary",
                  else: "border-base-300 bg-base-200/30 opacity-60"
                )
              ]}
            >
              <div class="w-10 h-10 rounded-lg bg-secondary/10 flex items-center justify-center mx-auto mb-2">
                <.icon name="hero-gift" class="size-5 text-secondary" />
              </div>
              <p class="text-xs font-medium truncate mb-1">{reward.title}</p>
              <div class="flex items-center justify-center gap-0.5 text-xs">
                <.icon name="hero-star-solid" class="size-3 text-amber-500" />
                <span class="font-semibold">{reward.point_cost}</span>
              </div>
              <button
                :if={@current_user.points >= reward.point_cost}
                phx-click="claim_reward"
                phx-value-id={reward.id}
                phx-disable-with="..."
                class="btn btn-secondary btn-xs btn-block mt-2"
              >
                Claim
              </button>
            </div>
          </div>
        </section>

        <!-- Wallet Preview -->
        <section :if={@has_family && @wallet_items != []}>
          <div class="flex items-center justify-between mb-3">
            <h2 class="font-semibold text-base-content flex items-center gap-2">
              <.icon name="hero-wallet" class="size-5 text-secondary" />
              My Wallet
            </h2>
            <.link navigate={~p"/wallet"} class="text-xs text-primary font-medium">
              View all
            </.link>
          </div>

          <div class="flex gap-2 overflow-x-auto pb-2 -mx-4 px-4 scrollbar-hide">
            <.link
              :for={item <- Enum.take(@wallet_items, 4)}
              navigate={~p"/wallet"}
              class="shrink-0 w-24 p-3 rounded-xl bg-gradient-to-br from-secondary/10 to-secondary/5 border border-secondary/20 text-center hover:border-secondary transition-colors"
            >
              <.icon name="hero-wallet" class="size-6 text-secondary mx-auto mb-1" />
              <p class="text-xs font-medium truncate">{item.reward.title}</p>
            </.link>
          </div>
        </section>
      </main>

      <!-- Quest Detail Sheet -->
      <.modal
        :if={@show_quest_detail && @selected_chore}
        id="quest-detail-modal"
        show={@show_quest_detail}
        on_cancel={JS.push("close_quest_detail")}
      >
        <:title>
          <span class="font-semibold">Quest Details</span>
        </:title>

        <div class="space-y-4">
          <% status_info = chore_status_info(@selected_chore.status) %>

          <div class="flex items-start gap-3">
            <div class={"w-12 h-12 rounded-xl flex items-center justify-center bg-#{status_info.color}/10"}>
              <.icon name={status_info.icon} class={"size-6 text-#{status_info.color}"} />
            </div>
            <div class="flex-1">
              <h3 class="font-semibold text-lg">{@selected_chore.title}</h3>
              <span class={"badge badge-#{status_info.color} badge-sm"}>{status_info.label}</span>
            </div>
            <div class="flex items-center gap-1 text-lg font-bold text-amber-500">
              <.icon name="hero-star-solid" class="size-5" />
              {@selected_chore.points}
            </div>
          </div>

          <p :if={@selected_chore.description} class="text-sm text-base-content/70">
            {@selected_chore.description}
          </p>

          <div :if={@selected_chore.due_date} class="flex items-center gap-2 text-sm text-base-content/60">
            <.icon name="hero-calendar" class="size-4" />
            Due {Calendar.strftime(@selected_chore.due_date, "%B %d at %I:%M %p")}
          </div>

          <div :if={@selected_chore.status == "assigned"} class="space-y-2 pt-2">
            <button
              phx-click="show_instructions"
              phx-value-id={@selected_chore.id}
              class="btn btn-ghost btn-block justify-start gap-2"
            >
              <.icon name="hero-light-bulb" class="size-5 text-warning" />
              Get Tips
            </button>
            <button
              phx-click="complete_chore"
              phx-value-id={@selected_chore.id}
              phx-disable-with="Submitting..."
              class="btn btn-success btn-block"
            >
              <.icon name="hero-check-circle" class="size-5" />
              Mark Complete
            </button>
          </div>

          <div :if={@selected_chore.status == "completed"} class="p-3 rounded-xl bg-warning/10 text-center">
            <.icon name="hero-clock" class="size-6 text-warning mx-auto mb-1" />
            <p class="text-sm font-medium">Waiting for approval</p>
          </div>
        </div>

        <:footer>
          <button phx-click="close_quest_detail" class="btn btn-ghost btn-block">
            Close
          </button>
        </:footer>
      </.modal>

      <!-- Instructions Modal -->
      <.modal
        :if={@show_instructions_modal}
        id="instructions-modal"
        show={@show_instructions_modal}
        on_cancel={JS.push("close_instructions")}
      >
        <:title>
          <span class="font-semibold">{@selected_chore && @selected_chore.title}</span>
        </:title>

        <div :if={@loading_instructions} class="py-8 text-center">
          <span class="loading loading-dots loading-md text-primary"></span>
          <p class="text-sm text-base-content/60 mt-2">Loading tips...</p>
        </div>

        <div :if={!@loading_instructions && @ai_instructions} class="space-y-4">
          <div class="p-4 rounded-xl bg-base-200/50 text-sm whitespace-pre-wrap leading-relaxed">
            {@ai_instructions}
          </div>
        </div>

        <:footer>
          <button phx-click="close_instructions" class="btn btn-primary btn-block">
            Got it!
          </button>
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
          <span class="font-semibold">How it Works</span>
        </:title>

        <div class="space-y-4 max-h-[60vh] overflow-y-auto">
          <div class="p-4 rounded-xl bg-base-200/50">
            <div class="flex items-center gap-3 mb-2">
              <div class="w-8 h-8 rounded-lg bg-info/10 flex items-center justify-center">
                <.icon name="hero-hand-raised" class="size-4 text-info" />
              </div>
              <h3 class="font-medium">Accept Quests</h3>
            </div>
            <p class="text-sm text-base-content/70">Tap quests on the Quest Board to accept them</p>
          </div>

          <div class="p-4 rounded-xl bg-base-200/50">
            <div class="flex items-center gap-3 mb-2">
              <div class="w-8 h-8 rounded-lg bg-success/10 flex items-center justify-center">
                <.icon name="hero-check-circle" class="size-4 text-success" />
              </div>
              <h3 class="font-medium">Complete Them</h3>
            </div>
            <p class="text-sm text-base-content/70">Do the task and mark it complete when done</p>
          </div>

          <div class="p-4 rounded-xl bg-base-200/50">
            <div class="flex items-center gap-3 mb-2">
              <div class="w-8 h-8 rounded-lg bg-amber-500/10 flex items-center justify-center">
                <.icon name="hero-star-solid" class="size-4 text-amber-500" />
              </div>
              <h3 class="font-medium">Earn Points</h3>
            </div>
            <p class="text-sm text-base-content/70">Get points when a parent approves your work</p>
          </div>

          <div class="p-4 rounded-xl bg-base-200/50">
            <div class="flex items-center gap-3 mb-2">
              <div class="w-8 h-8 rounded-lg bg-secondary/10 flex items-center justify-center">
                <.icon name="hero-gift" class="size-4 text-secondary" />
              </div>
              <h3 class="font-medium">Get Rewards</h3>
            </div>
            <p class="text-sm text-base-content/70">Spend points on rewards in the Rewards section</p>
          </div>

          <div class="p-4 rounded-xl bg-gradient-to-r from-primary/10 to-secondary/10">
            <p class="text-sm">
              <strong>Tip:</strong> Tap on a quest to see details and get tips!
            </p>
          </div>
        </div>

        <:footer>
          <button phx-click="close_help" class="btn btn-primary btn-block">
            Got it!
          </button>
        </:footer>
      </.modal>

      <!-- Bottom Navigation (Mobile) -->
      <nav class="btm-nav btm-nav-sm md:hidden bg-base-100 border-t border-base-200 z-50">
        <.link navigate={~p"/dashboard"} class="active text-primary">
          <.icon name="hero-home-solid" class="size-5" />
          <span class="btm-nav-label text-xs">Home</span>
        </.link>
        <.link navigate={~p"/chores"} class="text-base-content/60">
          <.icon name="hero-clipboard-document-list" class="size-5" />
          <span class="btm-nav-label text-xs">Quests</span>
        </.link>
        <.link navigate={~p"/rewards"} class="text-base-content/60">
          <.icon name="hero-gift" class="size-5" />
          <span class="btm-nav-label text-xs">Rewards</span>
        </.link>
        <.link navigate={~p"/wallet"} class="text-base-content/60">
          <.icon name="hero-wallet" class="size-5" />
          <span class="btm-nav-label text-xs">Wallet</span>
        </.link>
      </nav>

      <!-- Desktop Sidebar -->
      <aside class="hidden md:flex fixed left-0 top-0 h-full w-20 flex-col items-center py-6 gap-2 bg-base-100 border-r border-base-200 z-40">
        <div class="w-10 h-10 rounded-xl bg-gradient-to-br from-primary to-secondary flex items-center justify-center text-white font-bold mb-6">
          C
        </div>
        <nav class="flex flex-col gap-1 flex-1">
          <.link navigate={~p"/dashboard"} class="btn btn-ghost btn-square bg-primary/10 tooltip tooltip-right" data-tip="Home">
            <.icon name="hero-home-solid" class="size-5 text-primary" />
          </.link>
          <.link navigate={~p"/chores"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Quests">
            <.icon name="hero-clipboard-document-list" class="size-5" />
          </.link>
          <.link navigate={~p"/rewards"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Rewards">
            <.icon name="hero-gift" class="size-5" />
          </.link>
          <.link navigate={~p"/wallet"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Wallet">
            <.icon name="hero-wallet" class="size-5" />
          </.link>
          <.link navigate={~p"/calendar"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Calendar">
            <.icon name="hero-calendar" class="size-5" />
          </.link>
        </nav>
        <.link navigate={~p"/users/settings"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Settings">
          <.icon name="hero-cog-6-tooth" class="size-5" />
        </.link>
      </aside>
    </div>
    """
  end
end
