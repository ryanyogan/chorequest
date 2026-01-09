defmodule ChorequestWeb.UserLive.Registration do
  use ChorequestWeb, :live_view

  alias Chorequest.Accounts
  alias Chorequest.Accounts.User

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-primary/5 via-base-100 to-accent/5 flex items-center justify-center p-4 safe-top safe-bottom">
      <div class="w-full max-w-md space-y-6">
        <!-- Logo and Welcome -->
        <div class="text-center">
          <div class="text-6xl mb-4">🏰</div>
          <h1 class="text-4xl font-bold bg-gradient-to-r from-primary to-accent bg-clip-text text-transparent">
            ChoreQuest
          </h1>
          <p class="text-base-content/60 mt-2 text-lg">Start your family adventure!</p>
        </div>

        <div class="card bg-base-100 shadow-2xl border border-base-200">
          <div class="card-body p-6 md:p-8">
            <.form for={@form} id="registration_form" phx-submit="save" phx-change="validate" class="space-y-5">
              <!-- Role Selection First -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text font-bold text-lg">I am a...</span>
                </label>
                <div class="grid grid-cols-2 gap-4">
                  <label class="cursor-pointer">
                    <input
                      type="radio"
                      name={@form[:role].name}
                      value="parent"
                      checked={@form[:role].value == "parent" or is_nil(@form[:role].value)}
                      class="hidden peer"
                    />
                    <div class="card bg-base-200 border-2 border-transparent peer-checked:border-primary peer-checked:bg-primary/10 transition-all hover:bg-base-300">
                      <div class="card-body p-5 text-center">
                        <span class="text-4xl mb-2">👨‍👩‍👧</span>
                        <span class="font-bold text-lg">Parent</span>
                        <span class="text-xs text-base-content/60">Create & manage chores</span>
                      </div>
                    </div>
                  </label>
                  <label class="cursor-pointer">
                    <input
                      type="radio"
                      name={@form[:role].name}
                      value="kid"
                      checked={@form[:role].value == "kid"}
                      class="hidden peer"
                    />
                    <div class="card bg-base-200 border-2 border-transparent peer-checked:border-accent peer-checked:bg-accent/10 transition-all hover:bg-base-300">
                      <div class="card-body p-5 text-center">
                        <span class="text-4xl mb-2">🧒</span>
                        <span class="font-bold text-lg">Kid</span>
                        <span class="text-xs text-base-content/60">Complete quests & earn</span>
                      </div>
                    </div>
                  </label>
                </div>
              </div>

              <div class="divider text-sm text-base-content/40">your details</div>

              <!-- Name Input -->
              <.input
                field={@form[:name]}
                type="text"
                label="Your Name"
                placeholder="What should we call you?"
                required
                class="input-lg w-full text-base"
                phx-mounted={JS.focus()}
              />

              <!-- Email Input -->
              <.input
                field={@form[:email]}
                type="email"
                label="Email Address"
                placeholder="you@example.com"
                autocomplete="username"
                required
                class="input-lg w-full text-base"
              />

              <!-- Password Input -->
              <div>
                <.input
                  field={@form[:password]}
                  type="password"
                  label="Password"
                  placeholder="At least 12 characters"
                  autocomplete="new-password"
                  required
                  class="input-lg w-full text-base"
                />
                <p class="text-xs text-base-content/60 mt-1 ml-1">
                  Use a mix of letters, numbers & symbols
                </p>
              </div>

              <button
                type="submit"
                phx-disable-with="Creating account..."
                class="btn btn-primary btn-lg btn-block mt-4 gap-2"
              >
                <.icon name="hero-rocket-launch" class="size-5" />
                Start Adventure
              </button>
            </.form>

            <div class="divider"></div>

            <p class="text-center text-base-content/70">
              Already have an account?
              <.link navigate={~p"/users/log-in"} class="link link-primary font-bold text-lg">
                Log In
              </.link>
            </p>
          </div>
        </div>

        <!-- Footer -->
        <p class="text-center text-sm text-base-content/40">
          Join thousands of families making chores fun!
        </p>
      </div>
    </div>
    """
  end

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: ~p"/dashboard")}
  end

  def mount(_params, _session, socket) do
    changeset = Accounts.change_user_registration(%User{}, %{})

    {:ok,
     socket
     |> assign(:page_title, "Register")
     |> assign_form(changeset), temporary_assigns: [form: nil]}
  end

  @impl true
  def handle_event("save", %{"user" => user_params}, socket) do
    case Accounts.register_user(user_params) do
      {:ok, user} ->
        {:ok, _} =
          Accounts.deliver_login_instructions(
            user,
            &url(~p"/users/log-in/#{&1}")
          )

        {:noreply,
         socket
         |> put_flash(
           :info,
           "Check your email (#{user.email}) to confirm your account!"
         )
         |> push_navigate(to: ~p"/users/log-in")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset =
      Accounts.change_user_registration(%User{}, user_params)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    form = to_form(changeset, as: "user")
    assign(socket, form: form)
  end
end
