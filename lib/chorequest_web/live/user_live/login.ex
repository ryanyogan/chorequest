defmodule ChorequestWeb.UserLive.Login do
  use ChorequestWeb, :live_view

  alias Chorequest.Accounts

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
          <p class="text-base-content/60 mt-2 text-lg">Welcome back, adventurer!</p>
        </div>

        <.flash kind={:info} flash={@flash} />
        <.flash kind={:error} flash={@flash} />

        <div class="card bg-base-100 shadow-2xl border border-base-200">
          <div class="card-body p-6 md:p-8">
            <div :if={local_mail_adapter?()} class="alert alert-info mb-6">
              <.icon name="hero-information-circle" class="size-5" />
              <span>
                Local mail adapter active.
                <.link href="/dev/mailbox" class="link font-medium">View mailbox</.link>
              </span>
            </div>

            <!-- Magic Link Section -->
            <div class="space-y-4">
              <div class="flex items-center gap-2">
                <.icon name="hero-sparkles" class="size-5 text-primary" />
                <h2 class="font-bold text-lg">Quick Login</h2>
              </div>
              <.form
                :let={f}
                for={@form}
                id="login_form_magic"
                action={~p"/users/log-in"}
                phx-submit="submit_magic"
              >
                <div class="form-control">
                  <label class="label">
                    <span class="label-text font-medium">Email Address</span>
                  </label>
                  <input
                    type="email"
                    name={f[:email].name}
                    value={f[:email].value}
                    readonly={!!@current_scope}
                    placeholder="you@example.com"
                    autocomplete="email"
                    required
                    class="input input-bordered input-lg w-full text-base"
                    phx-mounted={JS.focus()}
                  />
                </div>
                <button type="submit" class="btn btn-primary btn-lg btn-block mt-4 gap-2">
                  <.icon name="hero-envelope" class="size-5" />
                  Send Magic Link
                </button>
              </.form>
            </div>

            <div class="divider text-sm text-base-content/40">or use password</div>

            <!-- Password Login Section -->
            <.form
              :let={f}
              for={@form}
              id="login_form_password"
              action={~p"/users/log-in"}
              phx-submit="submit_password"
              phx-trigger-action={@trigger_submit}
              class="space-y-4"
            >
              <div class="form-control">
                <label class="label">
                  <span class="label-text font-medium">Email Address</span>
                </label>
                <input
                  type="email"
                  name={f[:email].name}
                  value={f[:email].value}
                  readonly={!!@current_scope}
                  placeholder="you@example.com"
                  autocomplete="email"
                  required
                  class="input input-bordered input-lg w-full text-base"
                />
              </div>
              <div class="form-control">
                <label class="label">
                  <span class="label-text font-medium">Password</span>
                </label>
                <input
                  type="password"
                  name={@form[:password].name}
                  placeholder="Your password"
                  autocomplete="current-password"
                  class="input input-bordered input-lg w-full text-base"
                />
              </div>
              <button
                type="submit"
                name={@form[:remember_me].name}
                value="true"
                class="btn btn-outline btn-lg btn-block gap-2"
              >
                <.icon name="hero-arrow-right-on-rectangle" class="size-5" />
                Log In with Password
              </button>
            </.form>

            <div class="divider"></div>

            <p class="text-center text-base-content/70">
              New to ChoreQuest?
              <.link navigate={~p"/users/register"} class="link link-primary font-bold text-lg">
                Create Account
              </.link>
            </p>
          </div>
        </div>

        <!-- Footer -->
        <p class="text-center text-sm text-base-content/40">
          Start your family's adventure today!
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
    email = Phoenix.Flash.get(socket.assigns.flash, :email)
    form = to_form(%{"email" => email}, as: "user")

    {:ok,
     socket
     |> assign(:page_title, "Log In")
     |> assign(form: form, trigger_submit: false)}
  end

  @impl true
  def handle_event("submit_password", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end

  def handle_event("submit_magic", %{"user" => %{"email" => email}}, socket) do
    if user = Accounts.get_user_by_email(email) do
      Accounts.deliver_login_instructions(
        user,
        &url(~p"/users/log-in/#{&1}")
      )
    end

    info =
      "If your email is in our system, you will receive instructions for logging in shortly."

    {:noreply,
     socket
     |> put_flash(:info, info)
     |> push_navigate(to: ~p"/users/log-in")}
  end

  defp local_mail_adapter? do
    Application.get_env(:chorequest, Chorequest.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
