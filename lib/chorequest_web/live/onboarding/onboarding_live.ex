defmodule ChorequestWeb.Onboarding.OnboardingLive do
  use ChorequestWeb, :live_view

  alias Chorequest.{Family, Accounts}
  alias Chorequest.Family.Family, as: FamilySchema

  @avatar_options ["👤", "🦄", "🦖", "🐱", "🐶", "🦊", "🐼", "🦁", "🐸", "🐰", "🐻", "🦋"]

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    # If user already has a family, redirect to dashboard
    if user.family_id do
      {:ok, push_navigate(socket, to: ~p"/dashboard")}
    else
      {:ok,
       socket
       |> assign(:current_user, user)
       |> assign(:page_title, "Welcome to ChoreQuest")
       |> assign(:step, :choose_action)
       |> assign(:family_form, to_form(Family.change_family(%FamilySchema{})))
       |> assign(:join_code, "")
       |> assign(:join_error, nil)
       |> assign(:selected_avatar, user.avatar_emoji || "👤")
       |> assign(:avatar_options, @avatar_options)
       |> assign(:user_name, user.name)}
    end
  end

  @impl true
  def handle_event("choose_create", _, socket) do
    {:noreply, assign(socket, :step, :create_family)}
  end

  @impl true
  def handle_event("choose_join", _, socket) do
    {:noreply, assign(socket, :step, :join_family)}
  end

  @impl true
  def handle_event("back", _, socket) do
    {:noreply, assign(socket, :step, :choose_action)}
  end

  @impl true
  def handle_event("validate_family", %{"family" => family_params}, socket) do
    form =
      %FamilySchema{}
      |> Family.change_family(family_params)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, :family_form, form)}
  end

  @impl true
  def handle_event("create_family", %{"family" => family_params}, socket) do
    user = socket.assigns.current_user

    case Family.create_family(family_params) do
      {:ok, family} ->
        # Add user to family as parent
        {:ok, _user} = Accounts.associate_user_with_family(user, family.id)

        {:noreply,
         socket
         |> put_flash(:info, "Family created! Share code #{family.join_code} with your kids.")
         |> push_navigate(to: ~p"/dashboard")}

      {:error, changeset} ->
        {:noreply, assign(socket, :family_form, to_form(changeset))}
    end
  end

  @impl true
  def handle_event("update_join_code", %{"code" => code}, socket) do
    {:noreply,
     socket
     |> assign(:join_code, String.upcase(code))
     |> assign(:join_error, nil)}
  end

  @impl true
  def handle_event("join_family", _params, socket) do
    user = socket.assigns.current_user
    code = socket.assigns.join_code

    case Family.get_family_by_join_code(code) do
      nil ->
        {:noreply, assign(socket, :join_error, "Invalid family code. Please check and try again.")}

      family ->
        {:ok, _user} = Accounts.associate_user_with_family(user, family.id)

        {:noreply,
         socket
         |> put_flash(:info, "Welcome to #{family.name}!")
         |> push_navigate(to: ~p"/dashboard")}
    end
  end

  @impl true
  def handle_event("select_avatar", %{"emoji" => emoji}, socket) do
    user = socket.assigns.current_user
    {:ok, _user} = Accounts.update_user_profile(user, %{avatar_emoji: emoji})

    {:noreply, assign(socket, :selected_avatar, emoji)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-b from-primary/10 to-base-100 flex items-center justify-center p-4">
      <div class="w-full max-w-md">
        <!-- Logo -->
        <div class="text-center mb-8">
          <h1 class="text-4xl font-bold text-primary mb-2">ChoreQuest</h1>
          <p class="text-base-content/60">Turn chores into adventures!</p>
        </div>

        <!-- Choose Action Step -->
        <div :if={@step == :choose_action} class="card bg-base-100 shadow-xl">
          <div class="card-body text-center">
            <h2 class="card-title justify-center text-2xl mb-2">Welcome, {@user_name}!</h2>
            <p class="text-base-content/70 mb-6">Let's get you set up.</p>

            <!-- Avatar Selection -->
            <div class="mb-6">
              <p class="text-sm text-base-content/60 mb-3">Choose your avatar:</p>
              <div class="flex flex-wrap justify-center gap-2">
                <button
                  :for={emoji <- @avatar_options}
                  phx-click="select_avatar"
                  phx-value-emoji={emoji}
                  class={[
                    "text-3xl p-2 rounded-full transition-all",
                    @selected_avatar == emoji && "bg-primary/20 ring-2 ring-primary scale-110",
                    @selected_avatar != emoji && "hover:bg-base-200"
                  ]}
                >
                  {emoji}
                </button>
              </div>
            </div>

            <div class="space-y-3">
              <button phx-click="choose_create" class="btn btn-primary btn-block btn-lg">
                <.icon name="hero-home" class="size-5" />
                Create a Family
              </button>
              <button phx-click="choose_join" class="btn btn-outline btn-block">
                <.icon name="hero-user-plus" class="size-5" />
                Join a Family
              </button>
            </div>
          </div>
        </div>

        <!-- Create Family Step -->
        <div :if={@step == :create_family} class="card bg-base-100 shadow-xl">
          <div class="card-body">
            <button phx-click="back" class="btn btn-ghost btn-sm btn-circle self-start">
              <.icon name="hero-arrow-left" class="size-5" />
            </button>

            <h2 class="card-title text-xl mb-4">Create Your Family</h2>

            <.form for={@family_form} phx-change="validate_family" phx-submit="create_family">
              <.input
                field={@family_form[:name]}
                label="Family Name"
                placeholder="The Smith Family"
                required
              />

              <p class="text-sm text-base-content/60 mt-4 mb-4">
                After creating your family, you'll get a code to share with your kids.
              </p>

              <button type="submit" phx-disable-with="Creating..." class="btn btn-primary btn-block">
                Create Family
              </button>
            </.form>
          </div>
        </div>

        <!-- Join Family Step -->
        <div :if={@step == :join_family} class="card bg-base-100 shadow-xl">
          <div class="card-body">
            <button phx-click="back" class="btn btn-ghost btn-sm btn-circle self-start">
              <.icon name="hero-arrow-left" class="size-5" />
            </button>

            <h2 class="card-title text-xl mb-4">Join Your Family</h2>

            <form phx-change="update_join_code" phx-submit="join_family">
              <div class="form-control">
                <label class="label">
                  <span class="label-text font-medium">Family Code</span>
                </label>
                <input
                  type="text"
                  value={@join_code}
                  name="code"
                  maxlength="6"
                  placeholder="ABC123"
                  autocomplete="off"
                  class={[
                    "input input-bordered w-full text-center text-2xl tracking-widest uppercase",
                    @join_error && "input-error"
                  ]}
                />
                <p :if={@join_error} class="text-error text-sm mt-2">
                  {@join_error}
                </p>
              </div>

              <p class="text-sm text-base-content/60 mt-4 mb-4">
                Ask a parent for the 6-character family code.
              </p>

              <button
                type="submit"
                phx-disable-with="Joining..."
                disabled={String.length(@join_code) != 6}
                class="btn btn-primary btn-block"
              >
                Join Family
              </button>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
