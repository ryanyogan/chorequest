defmodule ChorequestWeb.Rewards.RewardListLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Rewards
  alias Chorequest.Accounts.User
  import ChorequestWeb.ChildLayout

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) and user.family_id do
      Rewards.subscribe(user.family_id)
    end

    {:ok,
     socket
     |> assign(:current_user, user)
     |> assign(:page_title, if(User.kid?(user), do: "Treasure Chest", else: "Rewards Store"))
     |> load_rewards()}
  end

  defp load_rewards(socket) do
    user = socket.assigns.current_user

    if user.family_id do
      rewards = Rewards.list_rewards(user.family_id)
      stream(socket, :rewards, rewards)
    else
      stream(socket, :rewards, [])
    end
  end

  @impl true
  def handle_event("claim_reward", %{"id" => id}, socket) do
    reward = Rewards.get_reward!(id)
    user = socket.assigns.current_user

    case Rewards.claim_reward(reward, user) do
      {:ok, _claim} ->
        # Reload user to get updated points
        updated_user = Chorequest.Accounts.get_user!(user.id)

        {:noreply,
         socket
         |> assign(:current_user, updated_user)
         |> put_flash(:info, "#{reward.title} added to your wallet!")}

      {:error, :insufficient_points} ->
        {:noreply, put_flash(socket, :error, "You don't have enough points yet!")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("delete_reward", %{"id" => id}, socket) do
    reward = Rewards.get_reward!(id)

    case Rewards.delete_reward(reward) do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:rewards, reward)
         |> put_flash(:info, "Reward deleted")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not delete reward")}
    end
  end

  # ============================================================================
  # PubSub Handlers - Real-time Updates
  # ============================================================================

  @impl true
  def handle_info({:reward_created, reward}, socket) do
    {:noreply, stream_insert(socket, :rewards, reward, at: 0)}
  end

  @impl true
  def handle_info({:reward_updated, reward}, socket) do
    {:noreply, stream_insert(socket, :rewards, reward)}
  end

  @impl true
  def handle_info({:reward_deleted, reward}, socket) do
    {:noreply, stream_delete(socket, :rewards, reward)}
  end

  @impl true
  def handle_info({:claim_approved, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      # Reload user to get updated points
      updated_user = Chorequest.Accounts.get_user!(user.id)
      {:noreply, assign(socket, :current_user, updated_user)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:completion_approved, completion}, socket) do
    user = socket.assigns.current_user

    if completion.completed_by_id == user.id do
      # Reload user to get updated points
      updated_user = Chorequest.Accounts.get_user!(user.id)
      {:noreply, assign(socket, :current_user, updated_user)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    is_kid = User.kid?(assigns.current_user)
    assigns = assign(assigns, :is_kid, is_kid)

    if is_kid do
      render_kid_view(assigns)
    else
      render_parent_view(assigns)
    end
  end

  defp render_kid_view(assigns) do
    ~H"""
    <.child_page current_user={@current_user} page_title="Treasure Chest" active_nav={:rewards}>
      <div class="space-y-6">
        <!-- Points Display -->
        <div class="rounded-2xl bg-gradient-to-r from-secondary/20 to-warning/20 p-4 border border-secondary/30">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <div class="w-12 h-12 rounded-xl bg-secondary/20 flex items-center justify-center">
                <.icon name="hero-star-solid" class="size-6 text-amber-500" />
              </div>
              <div>
                <p class="text-xs text-base-content/60">Your Points</p>
                <p class="text-3xl font-bold text-secondary">{@current_user.points}</p>
              </div>
            </div>
            <div class="text-right">
              <p class="text-xs text-base-content/60">Available to spend</p>
              <.link navigate={~p"/wallet"} class="btn btn-ghost btn-sm">
                <.icon name="hero-wallet" class="size-4" />
                My Wallet
              </.link>
            </div>
          </div>
        </div>

        <!-- Available Rewards -->
        <section>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-gift" class="size-5 text-accent" />
            Available Rewards
          </h2>

          <div id="rewards-list" phx-update="stream" class="grid grid-cols-2 gap-3">
            <div
              :for={{dom_id, reward} <- @streams.rewards}
              id={dom_id}
              class="flex flex-col p-4 rounded-xl border transition-all"
              style={if @current_user.points >= reward.point_cost, do: "", else: "opacity: 0.6"}
            >
              <div class="w-12 h-12 rounded-xl bg-accent/10 flex items-center justify-center mx-auto mb-3">
                <.icon name="hero-gift" class="size-6 text-accent" />
              </div>
              <p class="font-medium text-sm text-center truncate mb-1">{reward.title}</p>
              <p :if={reward.description} class="text-xs text-center text-base-content/50 line-clamp-2 mb-2">
                {reward.description}
              </p>

              <div class="flex items-center justify-center gap-1 text-sm font-semibold text-amber-500 mb-3">
                <.icon name="hero-star-solid" class="size-4" />
                {reward.point_cost}
              </div>

              <%= if @current_user.points >= reward.point_cost do %>
                <button
                  phx-click="claim_reward"
                  phx-value-id={reward.id}
                  phx-disable-with="Claiming..."
                  class="btn btn-accent btn-sm btn-block"
                >
                  <.icon name="hero-sparkles" class="size-4" />
                  Get It!
                </button>
              <% else %>
                <div class="space-y-1">
                  <p class="text-xs text-center text-base-content/50">
                    Need {reward.point_cost - @current_user.points} more points
                  </p>
                  <div class="h-1.5 bg-base-200 rounded-full overflow-hidden">
                    <div
                      class="h-full bg-accent transition-all"
                      style={"width: #{min(100, round(@current_user.points / reward.point_cost * 100))}%"}
                    />
                  </div>
                </div>
              <% end %>
            </div>
          </div>

          <div
            :if={Enum.empty?(@streams.rewards.inserts)}
            class="rounded-xl border-2 border-dashed border-base-300 p-8 text-center"
          >
            <div class="w-16 h-16 rounded-full bg-base-200 flex items-center justify-center mx-auto mb-4">
              <.icon name="hero-gift" class="size-8 text-base-content/30" />
            </div>
            <h3 class="font-semibold mb-2">No Rewards Yet</h3>
            <p class="text-sm text-base-content/60">Ask a parent to add some rewards!</p>
          </div>
        </section>

        <!-- How It Works -->
        <section class="rounded-xl bg-gradient-to-r from-info/10 to-primary/10 p-4 border border-info/20">
          <h3 class="font-semibold mb-2 flex items-center gap-2">
            <.icon name="hero-light-bulb" class="size-5 text-info" />
            How It Works
          </h3>
          <ol class="text-sm text-base-content/70 space-y-1 list-decimal list-inside">
            <li>Pick a reward you want</li>
            <li>Tap "Get It!" if you have enough points</li>
            <li>Points are spent and reward goes to your Wallet</li>
            <li>Use it from your Wallet anytime!</li>
          </ol>
        </section>
      </div>
    </.child_page>
    """
  end

  defp render_parent_view(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-b from-base-200 to-base-100">
      <header class="bg-base-100 border-b border-base-200 sticky top-0 z-40">
        <div class="max-w-4xl mx-auto px-4 py-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <.link navigate={~p"/dashboard"} class="btn btn-ghost btn-sm btn-circle">
                <.icon name="hero-arrow-left" class="size-5" />
              </.link>
              <h1 class="text-xl font-bold flex items-center gap-2">
                <.icon name="hero-gift" class="size-6" />
                Manage Rewards
              </h1>
            </div>
            <div class="flex items-center gap-2">
              <.theme_toggle />
              <.link navigate={~p"/rewards/new"} class="btn btn-primary btn-sm gap-1">
                <.icon name="hero-plus" class="size-4" /> Add Reward
              </.link>
            </div>
          </div>
        </div>
      </header>

      <main class="max-w-4xl mx-auto px-4 py-6">
        <!-- Rewards Grid -->
        <div id="rewards-list" phx-update="stream" class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          <div :for={{dom_id, reward} <- @streams.rewards} id={dom_id} class="animate-fade-in">
            <.reward_card reward={reward} user_points={0}>
              <:actions>
                <.link navigate={~p"/rewards/#{reward.id}/edit"} class="btn btn-ghost btn-sm">
                  <.icon name="hero-pencil" class="size-4" />
                </.link>
                <button
                  phx-click="delete_reward"
                  phx-value-id={reward.id}
                  data-confirm="Delete this reward?"
                  class="btn btn-ghost btn-sm text-error"
                >
                  <.icon name="hero-trash" class="size-4" />
                </button>
              </:actions>
            </.reward_card>
          </div>
        </div>

        <.empty_state
          :if={Enum.empty?(@streams.rewards.inserts)}
          icon="hero-gift"
          title="No rewards created"
        >
          Create rewards for your kids to earn with their points!
          <:action>
            <.link navigate={~p"/rewards/new"} class="btn btn-primary">
              <.icon name="hero-plus" class="size-4" /> Add First Reward
            </.link>
          </:action>
        </.empty_state>

        <!-- Reward Ideas -->
        <section :if={!Enum.empty?(@streams.rewards.inserts)} class="mt-8">
          <div class="card bg-gradient-to-r from-info/10 to-primary/10 border border-info/20">
            <div class="card-body p-4">
              <div class="flex items-start gap-3">
                <.icon name="hero-light-bulb" class="size-6 text-info" />
                <div>
                  <h3 class="font-bold">Reward Ideas</h3>
                  <p class="text-sm text-base-content/60 mb-2">
                    Mix low and high-cost rewards to keep kids motivated!
                  </p>
                  <div class="flex flex-wrap gap-2">
                    <span class="badge badge-ghost">30min Screen Time (25 pts)</span>
                    <span class="badge badge-ghost">Ice Cream (50 pts)</span>
                    <span class="badge badge-ghost">Movie Night (100 pts)</span>
                    <span class="badge badge-ghost">$5 Shopping (200 pts)</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>
      </main>
    </div>
    """
  end
end
