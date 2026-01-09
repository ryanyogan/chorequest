defmodule ChorequestWeb.Chores.ChoreListLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Chores
  alias Chorequest.Accounts.User
  import ChorequestWeb.ChildLayout

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) and user.family_id do
      Chores.subscribe(user.family_id)
    end

    {:ok,
     socket
     |> assign(:current_user, user)
     |> assign(:page_title, "All Chores")
     |> assign(:filter, "all")
     |> assign(:show_quest_detail, false)
     |> assign(:selected_chore, nil)
     |> load_chores()}
  end

  defp load_chores(socket) do
    user = socket.assigns.current_user

    if user.family_id do
      if User.kid?(user) do
        # For kids, show their assigned chores and available chores
        my_chores = Chores.list_user_chores(user.id)
        available_chores = Chores.list_available_chores(user.family_id)

        socket
        |> stream(:my_chores, my_chores)
        |> stream(:available_chores, available_chores)
        |> stream(:chores, [])
      else
        # For parents, show all family chores
        chores = Chores.list_chores(user.family_id)

        socket
        |> stream(:chores, chores)
        |> stream(:my_chores, [])
        |> stream(:available_chores, [])
      end
    else
      socket
      |> stream(:chores, [])
      |> stream(:my_chores, [])
      |> stream(:available_chores, [])
    end
  end

  @impl true
  def handle_event("filter", %{"status" => status}, socket) do
    user = socket.assigns.current_user
    all_chores = Chores.list_chores(user.family_id)

    filtered =
      case status do
        "all" -> all_chores
        "pending" -> Enum.filter(all_chores, &(&1.status in ["pending", "assigned"]))
        "completed" -> Enum.filter(all_chores, &(&1.status in ["completed", "approved"]))
        _ -> all_chores
      end

    {:noreply,
     socket
     |> assign(:filter, status)
     |> stream(:chores, filtered, reset: true)}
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
        {:noreply, put_flash(socket, :error, "Already claimed")}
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
  def handle_event("delete_chore", %{"id" => id}, socket) do
    chore = Chores.get_chore!(id)

    case Chores.delete_chore(chore) do
      {:ok, _} ->
        {:noreply,
         socket
         |> stream_delete(:chores, chore)
         |> put_flash(:info, "Chore deleted")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not delete chore")}
    end
  end

  # ============================================================================
  # PubSub Handlers - Real-time Updates
  # ============================================================================

  @impl true
  def handle_info({:chore_created, chore}, socket) do
    user = socket.assigns.current_user

    if User.kid?(user) do
      if is_nil(chore.assigned_to_id) do
        {:noreply, stream_insert(socket, :available_chores, chore, at: 0)}
      else
        {:noreply, socket}
      end
    else
      {:noreply, stream_insert(socket, :chores, chore, at: 0)}
    end
  end

  @impl true
  def handle_info({:chore_updated, chore}, socket) do
    user = socket.assigns.current_user

    if User.kid?(user) do
      cond do
        chore.assigned_to_id == user.id ->
          {:noreply, stream_insert(socket, :my_chores, chore)}

        is_nil(chore.assigned_to_id) ->
          {:noreply, stream_insert(socket, :available_chores, chore)}

        true ->
          {:noreply, stream_delete(socket, :available_chores, chore)}
      end
    else
      {:noreply, stream_insert(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info({:chore_deleted, chore}, socket) do
    user = socket.assigns.current_user

    if User.kid?(user) do
      {:noreply,
       socket
       |> stream_delete(:my_chores, chore)
       |> stream_delete(:available_chores, chore)}
    else
      {:noreply, stream_delete(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info({:chore_assigned, chore}, socket) do
    user = socket.assigns.current_user

    if User.kid?(user) do
      if chore.assigned_to_id == user.id do
        {:noreply,
         socket
         |> stream_delete(:available_chores, chore)
         |> stream_insert(:my_chores, chore, at: 0)}
      else
        {:noreply, stream_delete(socket, :available_chores, chore)}
      end
    else
      {:noreply, stream_insert(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info({:completion_submitted, completion}, socket) do
    chore = Chores.get_chore!(completion.chore_id)
    user = socket.assigns.current_user

    if User.kid?(user) do
      {:noreply, stream_insert(socket, :my_chores, chore)}
    else
      {:noreply, stream_insert(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info({:completion_approved, completion}, socket) do
    chore = Chores.get_chore!(completion.chore_id)
    user = socket.assigns.current_user

    if User.kid?(user) do
      if completion.completed_by_id == user.id do
        {:noreply, stream_delete(socket, :my_chores, chore)}
      else
        {:noreply, socket}
      end
    else
      {:noreply, stream_insert(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info({:completion_rejected, completion}, socket) do
    chore = Chores.get_chore!(completion.chore_id)
    user = socket.assigns.current_user

    if User.kid?(user) do
      {:noreply, stream_insert(socket, :my_chores, chore)}
    else
      {:noreply, stream_insert(socket, :chores, chore)}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # ============================================================================
  # Helpers
  # ============================================================================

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
    <.child_page current_user={@current_user} page_title="Quests" active_nav={:quests}>
      <div class="space-y-6">
        <!-- My Quests -->
        <section>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-clipboard-document-list" class="size-5 text-info" />
            My Quests
          </h2>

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
                  <span :if={chore.due_date}>{format_due_date(chore.due_date)}</span>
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

        <!-- Quest Board (Available) -->
        <section>
          <h2 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-hand-raised" class="size-5 text-accent" />
            Quest Board
            <span class="badge badge-ghost badge-sm">{length(@streams.available_chores.inserts)} available</span>
          </h2>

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
      </div>

      <!-- Quest Detail Modal -->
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

          <div :if={@selected_chore.status == "assigned"} class="pt-2">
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
              <h1 class="text-xl font-bold">Chores</h1>
            </div>
            <.link navigate={~p"/chores/new"} class="btn btn-primary btn-sm">
              <.icon name="hero-plus" class="size-4" /> New Chore
            </.link>
          </div>
        </div>
      </header>

      <main class="max-w-4xl mx-auto px-4 py-6">
        <!-- Filter Tabs -->
        <div class="tabs tabs-box mb-6">
          <button
            phx-click="filter"
            phx-value-status="all"
            class={["tab", @filter == "all" && "tab-active"]}
          >
            All
          </button>
          <button
            phx-click="filter"
            phx-value-status="pending"
            class={["tab", @filter == "pending" && "tab-active"]}
          >
            Active
          </button>
          <button
            phx-click="filter"
            phx-value-status="completed"
            class={["tab", @filter == "completed" && "tab-active"]}
          >
            Completed
          </button>
        </div>

        <!-- Chores List -->
        <div id="chores-list" phx-update="stream" class="space-y-4">
          <div :for={{dom_id, chore} <- @streams.chores} id={dom_id} class="animate-fade-in">
            <.chore_card chore={chore}>
              <:actions>
                <.link navigate={~p"/chores/#{chore.id}/edit"} class="btn btn-ghost btn-sm">
                  <.icon name="hero-pencil" class="size-4" />
                </.link>
                <button
                  phx-click="delete_chore"
                  phx-value-id={chore.id}
                  data-confirm="Are you sure you want to delete this chore?"
                  class="btn btn-ghost btn-sm text-error"
                >
                  <.icon name="hero-trash" class="size-4" />
                </button>
              </:actions>
            </.chore_card>
          </div>
        </div>

        <.empty_state
          :if={Enum.empty?(@streams.chores.inserts)}
          icon="hero-clipboard-document-list"
          title="No chores yet"
        >
          <:action>
            <.link navigate={~p"/chores/new"} class="btn btn-primary">
              Create Your First Chore
            </.link>
          </:action>
        </.empty_state>
      </main>
    </div>
    """
  end
end
