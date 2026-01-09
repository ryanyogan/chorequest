defmodule ChorequestWeb.Wallet.WalletLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Rewards
  alias Chorequest.Rewards.Reward
  import ChorequestWeb.ChildLayout

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) and user.family_id do
      Rewards.subscribe(user.family_id)
      Rewards.subscribe_timed_rewards(user.family_id)

      # Start ticker for countdown updates
      :timer.send_interval(1000, self(), :tick)
    end

    {:ok,
     socket
     |> assign(:current_user, user)
     |> assign(:page_title, "My Wallet")
     |> assign(:show_spend_modal, false)
     |> assign(:show_start_timer_modal, false)
     |> assign(:selected_item, nil)
     |> load_wallet()}
  end

  defp load_wallet(socket) do
    user = socket.assigns.current_user

    if user.family_id do
      wallet_items = Rewards.list_wallet_items(user.id)
      active_rewards = Rewards.list_user_active_rewards(user.id)
      spent_items = Rewards.list_spent_rewards(user.id)
      wallet_stats = Rewards.get_wallet_stats(user.id)
      pending_claims = Rewards.list_user_claims(user.id)
      |> Enum.filter(&(&1.status == "pending"))

      socket
      |> stream(:wallet_items, wallet_items)
      |> stream(:active_rewards, active_rewards)
      |> stream(:spent_items, spent_items)
      |> assign(:pending_claims, pending_claims)
      |> assign(:wallet_stats, wallet_stats)
      |> assign(:active_count, length(active_rewards))
    else
      socket
      |> stream(:wallet_items, [])
      |> stream(:active_rewards, [])
      |> stream(:spent_items, [])
      |> assign(:pending_claims, [])
      |> assign(:wallet_stats, %{wallet_count: 0, spent_count: 0, pending_count: 0})
      |> assign(:active_count, 0)
    end
  end

  @impl true
  def handle_event("use_reward", %{"id" => id}, socket) do
    claim = Rewards.get_claim!(id)

    if claim.reward.reward_type == "timed" do
      # Show the timer start confirmation modal
      {:noreply,
       socket
       |> assign(:selected_item, claim)
       |> assign(:show_start_timer_modal, true)}
    else
      # Show the spend confirmation modal for instant rewards
      {:noreply,
       socket
       |> assign(:selected_item, claim)
       |> assign(:show_spend_modal, true)}
    end
  end

  @impl true
  def handle_event("confirm_spend", %{"id" => id}, socket) do
    claim = Rewards.get_claim!(id)

    case Rewards.spend_wallet_item(claim) do
      {:ok, updated_claim} ->
        {:noreply,
         socket
         |> stream_delete(:wallet_items, claim)
         |> stream_insert(:spent_items, updated_claim, at: 0)
         |> assign(:show_spend_modal, false)
         |> assign(:selected_item, nil)
         |> assign(:wallet_stats, Rewards.get_wallet_stats(socket.assigns.current_user.id))
         |> put_flash(:info, "Reward used!")}

      {:error, _} ->
        {:noreply,
         socket
         |> assign(:show_spend_modal, false)
         |> put_flash(:error, "Something went wrong")}
    end
  end

  @impl true
  def handle_event("start_timer", %{"id" => id}, socket) do
    case Rewards.start_timed_reward(id) do
      {:ok, updated_claim} ->
        claim = Rewards.get_claim!(id)

        {:noreply,
         socket
         |> stream_delete(:wallet_items, claim)
         |> stream_insert(:active_rewards, updated_claim, at: 0)
         |> assign(:show_start_timer_modal, false)
         |> assign(:selected_item, nil)
         |> assign(:active_count, socket.assigns.active_count + 1)
         |> put_flash(:info, "Timer started!")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:show_start_timer_modal, false)
         |> put_flash(:error, "Could not start timer: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("stop_timer", %{"id" => id}, socket) do
    case Rewards.stop_timed_reward(id) do
      {:ok, _updated_claim} ->
        {:noreply,
         socket
         |> load_wallet()
         |> put_flash(:info, "Timer stopped early")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not stop timer")}
    end
  end

  @impl true
  def handle_event("close_spend_modal", _, socket) do
    {:noreply,
     socket
     |> assign(:show_spend_modal, false)
     |> assign(:selected_item, nil)}
  end

  @impl true
  def handle_event("close_timer_modal", _, socket) do
    {:noreply,
     socket
     |> assign(:show_start_timer_modal, false)
     |> assign(:selected_item, nil)}
  end

  # Tick handler for updating countdown displays
  @impl true
  def handle_info(:tick, socket) do
    # Force re-render to update countdown displays
    {:noreply, assign(socket, :tick, System.system_time(:second))}
  end

  # PubSub handlers
  @impl true
  def handle_info({:claim_approved, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply,
       socket
       |> stream_insert(:wallet_items, claim, at: 0)
       |> assign(:wallet_stats, Rewards.get_wallet_stats(user.id))
       |> put_flash(:info, "New reward in your wallet!")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:wallet_item_spent, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply,
       socket
       |> stream_delete(:wallet_items, claim)
       |> stream_insert(:spent_items, claim, at: 0)
       |> assign(:wallet_stats, Rewards.get_wallet_stats(user.id))}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:timer_started, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply,
       socket
       |> stream_delete(:wallet_items, claim)
       |> stream_insert(:active_rewards, claim, at: 0)
       |> assign(:active_count, socket.assigns.active_count + 1)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:timer_expired, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply,
       socket
       |> stream_delete(:active_rewards, claim)
       |> stream_insert(:spent_items, claim, at: 0)
       |> assign(:active_count, max(0, socket.assigns.active_count - 1))
       |> put_flash(:info, "Time's up for #{claim.reward.title}!")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:timer_stopped, claim}, socket) do
    user = socket.assigns.current_user

    if claim.claimed_by_id == user.id do
      {:noreply,
       socket
       |> stream_delete(:active_rewards, claim)
       |> stream_insert(:spent_items, claim, at: 0)
       |> assign(:active_count, max(0, socket.assigns.active_count - 1))}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp format_countdown(nil), do: "0:00"
  defp format_countdown(expires_at) do
    remaining = DateTime.diff(expires_at, DateTime.utc_now(), :second)
    remaining = max(0, remaining)

    hours = div(remaining, 3600)
    minutes = div(rem(remaining, 3600), 60)
    seconds = rem(remaining, 60)

    if hours > 0 do
      "#{hours}:#{String.pad_leading("#{minutes}", 2, "0")}:#{String.pad_leading("#{seconds}", 2, "0")}"
    else
      "#{minutes}:#{String.pad_leading("#{seconds}", 2, "0")}"
    end
  end

  defp format_time_ago(nil), do: "recently"
  defp format_time_ago(datetime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)} min ago"
      diff < 86400 -> "#{div(diff, 3600)} hours ago"
      diff < 604800 -> "#{div(diff, 86400)} days ago"
      true -> Calendar.strftime(datetime, "%b %d")
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.child_page current_user={@current_user} page_title="My Wallet" active_nav={:wallet}>
      <div class="space-y-6">
        <!-- Wallet Stats -->
        <div class="grid grid-cols-4 gap-2">
          <div class="rounded-xl bg-secondary/10 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-secondary/20 flex items-center justify-center mx-auto mb-1">
              <.icon name="hero-wallet" class="size-4 text-secondary" />
            </div>
            <p class="text-lg font-bold text-secondary">{@wallet_stats.wallet_count}</p>
            <p class="text-xs text-base-content/60">Ready</p>
          </div>

          <div class="rounded-xl bg-accent/10 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-accent/20 flex items-center justify-center mx-auto mb-1">
              <.icon name="hero-play" class="size-4 text-accent" />
            </div>
            <p class="text-lg font-bold text-accent">{@active_count}</p>
            <p class="text-xs text-base-content/60">Active</p>
          </div>

          <div class="rounded-xl bg-warning/10 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-warning/20 flex items-center justify-center mx-auto mb-1">
              <.icon name="hero-clock" class="size-4 text-warning" />
            </div>
            <p class="text-lg font-bold text-warning">{@wallet_stats.pending_count}</p>
            <p class="text-xs text-base-content/60">Pending</p>
          </div>

          <div class="rounded-xl bg-success/10 p-3 text-center">
            <div class="w-8 h-8 rounded-lg bg-success/20 flex items-center justify-center mx-auto mb-1">
              <.icon name="hero-check-circle" class="size-4 text-success" />
            </div>
            <p class="text-lg font-bold text-success">{@wallet_stats.spent_count}</p>
            <p class="text-xs text-base-content/60">Used</p>
          </div>
        </div>

        <!-- Active Timed Rewards (Countdown) -->
        <section :if={@active_count > 0}>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-play-circle" class="size-5 text-accent animate-pulse" />
            Active Now
          </h2>

          <div id="active-rewards" phx-update="stream" class="space-y-3">
            <div
              :for={{dom_id, item} <- @streams.active_rewards}
              id={dom_id}
              class="rounded-xl bg-gradient-to-r from-accent/20 to-accent/10 border-2 border-accent/40 p-4"
            >
              <div class="flex items-center justify-between mb-3">
                <div class="flex items-center gap-3">
                  <div class="w-12 h-12 rounded-xl bg-accent/20 flex items-center justify-center">
                    <.icon name="hero-clock" class="size-6 text-accent" />
                  </div>
                  <div>
                    <p class="font-semibold">{item.reward.title}</p>
                    <p class="text-xs text-base-content/60">
                      {item.reward.duration_minutes} minutes
                    </p>
                  </div>
                </div>
                <button
                  phx-click="stop_timer"
                  phx-value-id={item.id}
                  class="btn btn-ghost btn-sm text-error"
                >
                  <.icon name="hero-stop" class="size-4" />
                  Stop
                </button>
              </div>

              <!-- Countdown Display -->
              <div class="bg-base-100 rounded-lg p-4 text-center">
                <div class="text-4xl font-mono font-bold text-accent">
                  {format_countdown(item.expires_at)}
                </div>
                <p class="text-xs text-base-content/60 mt-1">Time Remaining</p>
              </div>

              <!-- Progress Bar -->
              <div class="mt-3">
                <% total_seconds = item.reward.duration_minutes * 60 %>
                <% remaining = DateTime.diff(item.expires_at, DateTime.utc_now(), :second) %>
                <% progress = max(0, min(100, (remaining / total_seconds) * 100)) %>
                <div class="h-2 bg-base-200 rounded-full overflow-hidden">
                  <div
                    class="h-full bg-accent transition-all duration-1000"
                    style={"width: #{progress}%"}
                  />
                </div>
              </div>
            </div>
          </div>
        </section>

        <!-- Pending Requests -->
        <section :if={@pending_claims != []}>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-clock" class="size-5 text-warning" />
            Waiting for Approval
          </h2>
          <div class="space-y-2">
            <div
              :for={claim <- @pending_claims}
              class="flex items-center gap-3 p-3 rounded-xl bg-warning/5 border border-warning/20"
            >
              <div class="w-10 h-10 rounded-lg bg-warning/10 flex items-center justify-center">
                <.icon name="hero-gift" class="size-5 text-warning" />
              </div>
              <div class="flex-1">
                <p class="font-medium text-sm">{claim.reward.title}</p>
                <p class="text-xs text-base-content/60">Requested {format_time_ago(claim.inserted_at)}</p>
              </div>
              <span class="badge badge-warning badge-sm">Pending</span>
            </div>
          </div>
        </section>

        <!-- Wallet Items (Ready to Use) -->
        <section>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-wallet" class="size-5 text-secondary" />
            Ready to Use
          </h2>

          <div id="wallet-items" phx-update="stream" class="grid grid-cols-2 gap-3">
            <div
              :for={{dom_id, item} <- @streams.wallet_items}
              id={dom_id}
              class="relative"
            >
              <button
                phx-click="use_reward"
                phx-value-id={item.id}
                class="w-full p-4 rounded-xl bg-gradient-to-br from-secondary/10 to-secondary/5 border border-secondary/30 hover:border-secondary transition-all text-left group"
              >
                <div class="w-12 h-12 rounded-xl bg-secondary/20 flex items-center justify-center mx-auto mb-3 group-hover:scale-110 transition-transform">
                  <%= if Reward.timed?(item.reward) do %>
                    <.icon name="hero-clock" class="size-6 text-secondary" />
                  <% else %>
                    <.icon name="hero-gift" class="size-6 text-secondary" />
                  <% end %>
                </div>
                <p class="font-medium text-sm text-center truncate">{item.reward.title}</p>
                <%= if Reward.timed?(item.reward) do %>
                  <p class="text-xs text-center text-accent mt-1">
                    {item.reward.duration_minutes} min
                  </p>
                <% else %>
                  <p class="text-xs text-center text-base-content/60 mt-1">Tap to use</p>
                <% end %>
              </button>
              <div
                :if={Reward.timed?(item.reward)}
                class="absolute -top-1 -right-1 badge badge-accent badge-sm"
              >
                <.icon name="hero-clock" class="size-3" />
              </div>
            </div>
          </div>

          <div
            :if={Enum.empty?(@streams.wallet_items.inserts) && @active_count == 0}
            class="rounded-xl border-2 border-dashed border-base-300 p-8 text-center"
          >
            <div class="w-16 h-16 rounded-full bg-base-200 flex items-center justify-center mx-auto mb-4">
              <.icon name="hero-wallet" class="size-8 text-base-content/30" />
            </div>
            <h3 class="font-semibold mb-2">Your Wallet is Empty</h3>
            <p class="text-sm text-base-content/60 mb-4">Claim rewards from the treasure chest!</p>
            <.link navigate={~p"/rewards"} class="btn btn-secondary btn-sm">
              <.icon name="hero-gift" class="size-4" />
              Browse Rewards
            </.link>
          </div>
        </section>

        <!-- History (Spent Items) -->
        <section :if={!Enum.empty?(@streams.spent_items.inserts)}>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-check-circle" class="size-5 text-success" />
            Used Rewards
          </h2>

          <div id="spent-items" phx-update="stream" class="space-y-2">
            <div
              :for={{dom_id, item} <- @streams.spent_items}
              id={dom_id}
              class="flex items-center gap-3 p-3 rounded-xl bg-base-200/50"
            >
              <div class="w-10 h-10 rounded-lg bg-success/10 flex items-center justify-center">
                <.icon name="hero-check-circle" class="size-5 text-success" />
              </div>
              <div class="flex-1">
                <p class="font-medium text-sm text-base-content/70 line-through">{item.reward.title}</p>
                <p class="text-xs text-base-content/50">Used {format_time_ago(item.spent_at)}</p>
              </div>
            </div>
          </div>
        </section>
      </div>

      <!-- Spend Confirmation Modal (Instant Rewards) -->
      <.modal
        :if={@show_spend_modal && @selected_item}
        id="spend-modal"
        show={@show_spend_modal}
        on_cancel={JS.push("close_spend_modal")}
      >
        <:title>
          <span class="font-semibold">Use This Reward?</span>
        </:title>

        <div class="text-center py-4">
          <div class="w-20 h-20 rounded-xl bg-secondary/10 flex items-center justify-center mx-auto mb-4">
            <.icon name="hero-gift" class="size-10 text-secondary" />
          </div>
          <h3 class="text-xl font-bold mb-2">{@selected_item.reward.title}</h3>
          <p :if={@selected_item.reward.description} class="text-sm text-base-content/60 mb-4">
            {@selected_item.reward.description}
          </p>
          <div class="alert alert-info text-sm">
            <.icon name="hero-information-circle" class="size-4" />
            <span>Once used, this reward will be marked as spent.</span>
          </div>
        </div>

        <:footer>
          <div class="flex gap-2 w-full">
            <button phx-click="close_spend_modal" class="btn btn-ghost flex-1">
              Not Yet
            </button>
            <button
              phx-click="confirm_spend"
              phx-value-id={@selected_item.id}
              class="btn btn-secondary flex-1"
            >
              <.icon name="hero-check" class="size-4" />
              Use It!
            </button>
          </div>
        </:footer>
      </.modal>

      <!-- Start Timer Modal (Timed Rewards) -->
      <.modal
        :if={@show_start_timer_modal && @selected_item}
        id="timer-modal"
        show={@show_start_timer_modal}
        on_cancel={JS.push("close_timer_modal")}
      >
        <:title>
          <span class="font-semibold">Start Timer?</span>
        </:title>

        <div class="text-center py-4">
          <div class="w-20 h-20 rounded-xl bg-accent/10 flex items-center justify-center mx-auto mb-4">
            <.icon name="hero-clock" class="size-10 text-accent" />
          </div>
          <h3 class="text-xl font-bold mb-2">{@selected_item.reward.title}</h3>
          <p class="text-sm text-base-content/60 mb-4">
            {@selected_item.reward.description}
          </p>
          <div class="p-4 rounded-xl bg-accent/10 mb-4">
            <p class="text-3xl font-bold text-accent">{@selected_item.reward.duration_minutes}</p>
            <p class="text-sm text-base-content/60">minutes</p>
          </div>
          <div class="alert alert-warning text-sm">
            <.icon name="hero-exclamation-triangle" class="size-4" />
            <span>Timer starts immediately and can't be paused!</span>
          </div>
        </div>

        <:footer>
          <div class="flex gap-2 w-full">
            <button phx-click="close_timer_modal" class="btn btn-ghost flex-1">
              Not Now
            </button>
            <button
              phx-click="start_timer"
              phx-value-id={@selected_item.id}
              class="btn btn-accent flex-1"
            >
              <.icon name="hero-play" class="size-4" />
              Start Timer!
            </button>
          </div>
        </:footer>
      </.modal>
    </.child_page>
    """
  end
end
