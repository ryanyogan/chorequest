defmodule ChorequestWeb.Calendar.CalendarLive do
  use ChorequestWeb, :live_view

  alias Chorequest.{Accounts, Chores}
  alias Chorequest.Accounts.User
  import ChorequestWeb.ChildLayout

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    today = Date.utc_today()

    if connected?(socket) and user.family_id do
      Chores.subscribe(user.family_id)
    end

    {:ok,
     socket
     |> assign(:current_user, user)
     |> assign(:today, today)
     |> assign(:current_month, today)
     |> assign(:page_title, "My Calendar")
     |> assign(:show_subscribe_modal, false)
     |> assign(:calendar_url, nil)
     |> load_chores()}
  end

  defp load_chores(socket) do
    user = socket.assigns.current_user
    current_month = socket.assigns.current_month

    # Get start and end of the calendar view (including surrounding days)
    {start_date, end_date} = month_range(current_month)

    # Get assigned chores for this user within the date range
    chores =
      if user.role == "kid" do
        Chores.list_user_chores_in_range(user.id, start_date, end_date)
      else
        # Parents see all family chores
        Chores.list_family_chores_in_range(user.family_id, start_date, end_date)
      end

    # Group chores by date
    chores_by_date = group_chores_by_date(chores)

    socket
    |> assign(:chores, chores)
    |> assign(:chores_by_date, chores_by_date)
    |> assign(:calendar_days, build_calendar_days(current_month))
  end

  defp month_range(date) do
    first_of_month = Date.beginning_of_month(date)
    last_of_month = Date.end_of_month(date)

    # Extend to include full weeks
    start_date = Date.add(first_of_month, -Date.day_of_week(first_of_month, :monday) + 1)
    days_to_end = 7 - Date.day_of_week(last_of_month, :monday)
    end_date = Date.add(last_of_month, days_to_end)

    {start_date, end_date}
  end

  defp build_calendar_days(current_month) do
    {start_date, end_date} = month_range(current_month)

    Date.range(start_date, end_date)
    |> Enum.to_list()
  end

  defp group_chores_by_date(chores) do
    chores
    |> Enum.reduce(%{}, fn chore, acc ->
      case chore.due_date do
        nil ->
          acc

        datetime ->
          date = DateTime.to_date(datetime)
          Map.update(acc, date, [chore], &[chore | &1])
      end
    end)
    |> Map.new(fn {date, chores} -> {date, Enum.reverse(chores)} end)
  end

  @impl true
  def handle_event("prev_month", _, socket) do
    new_month = Date.add(socket.assigns.current_month, -30)

    {:noreply,
     socket
     |> assign(:current_month, Date.beginning_of_month(new_month))
     |> load_chores()}
  end

  @impl true
  def handle_event("next_month", _, socket) do
    new_month = Date.add(socket.assigns.current_month, 30)

    {:noreply,
     socket
     |> assign(:current_month, Date.beginning_of_month(new_month))
     |> load_chores()}
  end

  @impl true
  def handle_event("today", _, socket) do
    {:noreply,
     socket
     |> assign(:current_month, socket.assigns.today)
     |> load_chores()}
  end

  @impl true
  def handle_event("show_subscribe", _, socket) do
    user = socket.assigns.current_user

    case Accounts.ensure_calendar_token(user) do
      {:ok, updated_user} ->
        base_url = ChorequestWeb.Endpoint.url()
        calendar_url = "#{base_url}/calendar/feed/#{updated_user.calendar_token}"

        {:noreply,
         socket
         |> assign(:current_user, updated_user)
         |> assign(:calendar_url, calendar_url)
         |> assign(:show_subscribe_modal, true)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not generate calendar link")}
    end
  end

  @impl true
  def handle_event("close_subscribe", _, socket) do
    {:noreply, assign(socket, :show_subscribe_modal, false)}
  end

  @impl true
  def handle_event("regenerate_token", _, socket) do
    user = socket.assigns.current_user

    case Accounts.regenerate_calendar_token(user) do
      {:ok, updated_user} ->
        base_url = ChorequestWeb.Endpoint.url()
        calendar_url = "#{base_url}/calendar/feed/#{updated_user.calendar_token}"

        {:noreply,
         socket
         |> assign(:current_user, updated_user)
         |> assign(:calendar_url, calendar_url)
         |> put_flash(:info, "Calendar link regenerated")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not regenerate link")}
    end
  end

  # PubSub handlers
  @impl true
  def handle_info({:chore_created, _chore}, socket), do: {:noreply, load_chores(socket)}

  @impl true
  def handle_info({:chore_updated, _chore}, socket), do: {:noreply, load_chores(socket)}

  @impl true
  def handle_info({:chore_deleted, _chore}, socket), do: {:noreply, load_chores(socket)}

  @impl true
  def handle_info({:chore_assigned, _chore}, socket), do: {:noreply, load_chores(socket)}

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp is_current_month?(date, current_month) do
    date.month == current_month.month && date.year == current_month.year
  end

  defp is_today?(date, today), do: Date.compare(date, today) == :eq

  defp is_past?(date, today), do: Date.compare(date, today) == :lt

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
    <.child_page current_user={@current_user} page_title="Calendar" active_nav={:calendar}>
      <div class="space-y-6">
        <!-- Calendar Navigation -->
        <div class="flex items-center justify-between">
          <button phx-click="prev_month" class="btn btn-ghost btn-sm btn-circle">
            <.icon name="hero-chevron-left" class="size-5" />
          </button>

          <div class="text-center">
            <h2 class="text-lg font-bold">
              {Calendar.strftime(@current_month, "%B %Y")}
            </h2>
            <button :if={@current_month != @today} phx-click="today" class="btn btn-ghost btn-xs mt-1">
              Today
            </button>
          </div>

          <button phx-click="next_month" class="btn btn-ghost btn-sm btn-circle">
            <.icon name="hero-chevron-right" class="size-5" />
          </button>
        </div>

        <!-- Calendar Grid -->
        <div class="rounded-xl bg-base-200/30 overflow-hidden border border-base-200">
          <!-- Day Headers -->
          <div class="grid grid-cols-7 bg-base-200/50">
            <div :for={day <- ~w(M T W T F S S)} class="p-2 text-center text-xs font-medium text-base-content/60">
              {day}
            </div>
          </div>

          <!-- Calendar Days -->
          <div class="grid grid-cols-7">
            <div
              :for={date <- @calendar_days}
              class={[
                "min-h-[60px] md:min-h-[80px] border-t border-r border-base-200/50 p-1",
                !is_current_month?(date, @current_month) && "bg-base-200/20 opacity-50",
                is_today?(date, @today) && "bg-primary/10",
                is_past?(date, @today) && is_current_month?(date, @current_month) && "bg-base-200/10"
              ]}
            >
              <div class={[
                "text-xs font-medium mb-1 px-1",
                is_today?(date, @today) && "text-primary font-bold",
                !is_current_month?(date, @current_month) && "text-base-content/40"
              ]}>
                {date.day}
              </div>

              <div class="space-y-0.5">
                <%= for chore <- Map.get(@chores_by_date, date, []) |> Enum.take(2) do %>
                  <div class={[
                    "text-xs p-0.5 rounded truncate",
                    chore.status == "approved" && "bg-success/20 text-success line-through",
                    chore.status == "completed" && "bg-warning/20 text-warning",
                    chore.status in ["pending", "assigned"] && "bg-primary/20 text-primary"
                  ]}>
                    <span class="hidden sm:inline">{chore.title}</span>
                    <span class="sm:hidden">{chore.emoji || "📋"}</span>
                  </div>
                <% end %>

                <div
                  :if={length(Map.get(@chores_by_date, date, [])) > 2}
                  class="text-xs text-center text-base-content/60"
                >
                  +{length(Map.get(@chores_by_date, date, [])) - 2}
                </div>
              </div>
            </div>
          </div>
        </div>

        <!-- Upcoming Quests -->
        <section>
          <h3 class="font-semibold mb-3 flex items-center gap-2">
            <.icon name="hero-clock" class="size-5 text-info" />
            Upcoming Quests
          </h3>

          <div class="space-y-2">
            <div
              :for={chore <- Enum.filter(@chores, fn c ->
                c.due_date && DateTime.compare(c.due_date, DateTime.utc_now()) == :gt && c.status in ["pending", "assigned"]
              end) |> Enum.take(5)}
              class="flex items-center gap-3 p-3 rounded-xl bg-base-200/30"
            >
              <div class="w-10 h-10 rounded-lg bg-primary/10 flex items-center justify-center">
                <.icon name="hero-clipboard-document-list" class="size-5 text-primary" />
              </div>
              <div class="flex-1">
                <p class="font-medium text-sm">{chore.title}</p>
                <p class="text-xs text-base-content/60">
                  Due {Calendar.strftime(chore.due_date, "%b %d at %I:%M %p")}
                </p>
              </div>
              <div class="flex items-center gap-0.5 text-sm font-semibold text-amber-500">
                <.icon name="hero-star-solid" class="size-4" />
                {chore.points}
              </div>
            </div>

            <div
              :if={Enum.empty?(Enum.filter(@chores, fn c ->
                c.due_date && DateTime.compare(c.due_date, DateTime.utc_now()) == :gt && c.status in ["pending", "assigned"]
              end))}
              class="rounded-xl border border-dashed border-base-300 p-6 text-center"
            >
              <.icon name="hero-check-circle" class="size-8 text-success/50 mx-auto mb-2" />
              <p class="text-sm text-base-content/60">No upcoming quests!</p>
            </div>
          </div>
        </section>

        <!-- Legend -->
        <div class="flex flex-wrap gap-4 text-xs">
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-primary/20"></div>
            <span>Active</span>
          </div>
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-warning/20"></div>
            <span>Pending</span>
          </div>
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-success/20"></div>
            <span>Done</span>
          </div>
        </div>

        <!-- Calendar Subscription -->
        <section class="rounded-xl bg-gradient-to-r from-info/10 to-primary/10 p-4 border border-info/20">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <.icon name="hero-calendar-days" class="size-6 text-info" />
              <div>
                <h3 class="font-semibold text-sm">Subscribe to Calendar</h3>
                <p class="text-xs text-base-content/60">Add quests to your phone's calendar</p>
              </div>
            </div>
            <button phx-click="show_subscribe" class="btn btn-info btn-sm">
              Get Link
            </button>
          </div>
        </section>
      </div>

      <!-- Subscribe Modal -->
      <.modal
        :if={@show_subscribe_modal}
        id="subscribe-modal"
        show={@show_subscribe_modal}
        on_cancel={JS.push("close_subscribe")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <.icon name="hero-calendar-days" class="size-6 text-info" />
            Calendar Subscription
          </div>
        </:title>

        <div class="space-y-4">
          <p class="text-sm text-base-content/70">
            Copy this URL to add your ChoreQuest calendar to any calendar app.
          </p>

          <div class="form-control">
            <div class="join w-full">
              <input
                type="text"
                value={@calendar_url}
                readonly
                class="input input-bordered join-item flex-1 font-mono text-xs"
              />
              <button
                onclick={"navigator.clipboard.writeText('#{@calendar_url}')"}
                class="btn btn-info join-item"
              >
                <.icon name="hero-clipboard" class="size-4" />
              </button>
            </div>
          </div>

          <div class="grid gap-2">
            <a
              href={"webcal://#{String.replace(@calendar_url || "", ~r/^https?:\/\//, "")}"}
              class="btn btn-outline gap-2"
            >
              <.icon name="hero-calendar" class="size-5" />
              Add to Calendar
            </a>
          </div>

          <div class="alert alert-warning text-sm">
            <.icon name="hero-exclamation-triangle" class="size-4" />
            <span>Keep this URL private!</span>
          </div>
        </div>

        <:footer>
          <button phx-click="close_subscribe" class="btn btn-ghost">Close</button>
        </:footer>
      </.modal>
    </.child_page>
    """
  end

  defp render_parent_view(assigns) do
    ~H"""
    <div class="min-h-screen bg-base-200 pb-20 md:pb-6">
      <!-- Header -->
      <header class="bg-base-100 border-b border-base-200 sticky top-0 z-40">
        <div class="max-w-4xl mx-auto px-4 py-3 safe-top">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <.link navigate={~p"/dashboard"} class="btn btn-ghost btn-sm btn-circle">
                <.icon name="hero-arrow-left" class="size-5" />
              </.link>
              <div>
                <h1 class="text-lg font-bold">Family Calendar</h1>
                <p class="text-xs text-base-content/60">View all family chores</p>
              </div>
            </div>
            <.theme_toggle />
          </div>
        </div>
      </header>

      <main class="max-w-4xl mx-auto px-4 py-6">
        <!-- Calendar Navigation -->
        <div class="flex items-center justify-between mb-6">
          <button phx-click="prev_month" class="btn btn-ghost btn-sm btn-circle">
            <.icon name="hero-chevron-left" class="size-5" />
          </button>

          <div class="text-center">
            <h2 class="text-xl font-bold">
              {Calendar.strftime(@current_month, "%B %Y")}
            </h2>
            <button :if={@current_month != @today} phx-click="today" class="btn btn-ghost btn-xs mt-1">
              Today
            </button>
          </div>

          <button phx-click="next_month" class="btn btn-ghost btn-sm btn-circle">
            <.icon name="hero-chevron-right" class="size-5" />
          </button>
        </div>

        <!-- Calendar Grid -->
        <div class="card bg-base-100 shadow-lg overflow-hidden">
          <!-- Day Headers -->
          <div class="grid grid-cols-7 border-b border-base-200">
            <div :for={day <- ~w(Mon Tue Wed Thu Fri Sat Sun)} class="p-2 text-center text-xs font-medium text-base-content/60">
              {day}
            </div>
          </div>

          <!-- Calendar Days -->
          <div class="grid grid-cols-7">
            <div
              :for={date <- @calendar_days}
              class={[
                "min-h-[80px] md:min-h-[100px] border-b border-r border-base-200 p-1",
                !is_current_month?(date, @current_month) && "bg-base-200/30",
                is_today?(date, @today) && "bg-primary/10",
                is_past?(date, @today) && is_current_month?(date, @current_month) && "bg-base-200/10"
              ]}
            >
              <div class={[
                "text-xs font-medium mb-1 px-1",
                is_today?(date, @today) && "text-primary font-bold",
                !is_current_month?(date, @current_month) && "text-base-content/40"
              ]}>
                {date.day}
              </div>

              <div class="space-y-0.5">
                <%= for chore <- Map.get(@chores_by_date, date, []) |> Enum.take(3) do %>
                  <div class={[
                    "text-xs p-1 rounded truncate",
                    chore.status == "approved" && "bg-success/20 text-success line-through",
                    chore.status == "completed" && "bg-warning/20 text-warning",
                    chore.status in ["pending", "assigned"] && "bg-primary/20 text-primary"
                  ]}>
                    <span class="mr-0.5">{chore.emoji}</span>
                    <span class="hidden sm:inline">{chore.title}</span>
                  </div>
                <% end %>

                <div
                  :if={length(Map.get(@chores_by_date, date, [])) > 3}
                  class="text-xs text-center text-base-content/60"
                >
                  +{length(Map.get(@chores_by_date, date, [])) - 3}
                </div>
              </div>
            </div>
          </div>
        </div>

        <!-- Upcoming Chores List -->
        <section class="mt-6">
          <h3 class="font-bold mb-3 flex items-center gap-2">
            <.icon name="hero-clock" class="size-5" />
            Upcoming Chores
          </h3>

          <div class="space-y-2">
            <div
              :for={chore <- Enum.filter(@chores, fn c ->
                c.due_date && DateTime.compare(c.due_date, DateTime.utc_now()) == :gt && c.status in ["pending", "assigned"]
              end) |> Enum.take(5)}
              class="card bg-base-100 shadow"
            >
              <div class="card-body p-3 flex-row items-center justify-between">
                <div class="flex items-center gap-3">
                  <span class="text-2xl">{chore.emoji}</span>
                  <div>
                    <p class="font-medium">{chore.title}</p>
                    <p class="text-xs text-base-content/60">
                      Due {Calendar.strftime(chore.due_date, "%b %d at %I:%M %p")}
                      <span :if={chore.assigned_to} class="badge badge-ghost badge-xs ml-1">
                        {chore.assigned_to.name}
                      </span>
                    </p>
                  </div>
                </div>
                <.point_badge points={chore.points} size="sm" />
              </div>
            </div>

            <div
              :if={Enum.empty?(Enum.filter(@chores, fn c ->
                c.due_date && DateTime.compare(c.due_date, DateTime.utc_now()) == :gt && c.status in ["pending", "assigned"]
              end))}
              class="text-center py-8 text-base-content/60"
            >
              <div class="text-4xl mb-2">🎉</div>
              <p>No upcoming chores!</p>
            </div>
          </div>
        </section>

        <!-- Legend -->
        <div class="mt-6 flex flex-wrap gap-4 text-xs">
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-primary/20"></div>
            <span>Pending</span>
          </div>
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-warning/20"></div>
            <span>Awaiting Approval</span>
          </div>
          <div class="flex items-center gap-1">
            <div class="w-3 h-3 rounded bg-success/20"></div>
            <span>Completed</span>
          </div>
        </div>

        <!-- Calendar Subscription -->
        <section class="mt-6 card bg-gradient-to-r from-info/10 to-primary/10 border border-info/20">
          <div class="card-body p-4">
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-3">
                <.icon name="hero-calendar-days" class="size-8 text-info" />
                <div>
                  <h3 class="font-bold">Subscribe to Calendar</h3>
                  <p class="text-sm text-base-content/60">Add your chores to Google Calendar, Apple Calendar, or any iCal app</p>
                </div>
              </div>
              <button phx-click="show_subscribe" class="btn btn-info btn-sm">
                <.icon name="hero-link" class="size-4" />
                Get Link
              </button>
            </div>
          </div>
        </section>
      </main>

      <!-- Subscribe Modal -->
      <.modal
        :if={@show_subscribe_modal}
        id="subscribe-modal"
        show={@show_subscribe_modal}
        on_cancel={JS.push("close_subscribe")}
      >
        <:title>
          <div class="flex items-center gap-2">
            <.icon name="hero-calendar-days" class="size-6 text-info" />
            Calendar Subscription
          </div>
        </:title>

        <div class="space-y-4">
          <p class="text-sm text-base-content/70">
            Copy this URL to add your ChoreQuest calendar to any calendar app that supports iCal subscriptions.
          </p>

          <div class="form-control">
            <label class="label">
              <span class="label-text font-medium">Subscription URL</span>
            </label>
            <div class="join w-full">
              <input
                type="text"
                value={@calendar_url}
                readonly
                class="input input-bordered join-item flex-1 font-mono text-sm"
              />
              <button
                onclick={"navigator.clipboard.writeText('#{@calendar_url}')"}
                class="btn btn-info join-item"
              >
                <.icon name="hero-clipboard" class="size-4" />
              </button>
            </div>
          </div>

          <div class="divider text-xs">Quick Add</div>

          <div class="grid gap-2">
            <a
              href={"https://calendar.google.com/calendar/r?cid=#{URI.encode(@calendar_url || "")}"}
              target="_blank"
              class="btn btn-outline gap-2"
            >
              <svg class="size-5" viewBox="0 0 24 24" fill="currentColor">
                <path d="M19.5 22h-15A2.5 2.5 0 012 19.5v-15A2.5 2.5 0 014.5 2H9v2H4.5a.5.5 0 00-.5.5v15a.5.5 0 00.5.5h15a.5.5 0 00.5-.5V15h2v4.5a2.5 2.5 0 01-2.5 2.5z"/>
                <path d="M8.5 17.5h7v-2h-7v2zm0-4h7v-2h-7v2zm0-4h4V7.5h-4v2z"/>
              </svg>
              Add to Google Calendar
            </a>

            <a
              href={"webcal://#{String.replace(@calendar_url || "", ~r/^https?:\/\//, "")}"}
              class="btn btn-outline gap-2"
            >
              <.icon name="hero-calendar" class="size-5" />
              Add to Apple Calendar / iCal
            </a>
          </div>

          <div class="alert alert-warning text-sm">
            <.icon name="hero-exclamation-triangle" class="size-4" />
            <span>Keep this URL private! Anyone with this link can see your chores.</span>
          </div>

          <div class="text-center">
            <button phx-click="regenerate_token" class="btn btn-ghost btn-sm text-error">
              <.icon name="hero-arrow-path" class="size-4" />
              Regenerate Link (invalidates old one)
            </button>
          </div>
        </div>

        <:footer>
          <button phx-click="close_subscribe" class="btn btn-ghost">Close</button>
        </:footer>
      </.modal>
    </div>
    """
  end
end
