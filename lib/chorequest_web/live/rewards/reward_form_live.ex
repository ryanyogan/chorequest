defmodule ChorequestWeb.Rewards.RewardFormLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Rewards
  alias Chorequest.Rewards.Reward

  @emoji_options [
    {"🎁", "Gift"},
    {"🎮", "Gaming"},
    {"📱", "Screen Time"},
    {"🍦", "Ice Cream"},
    {"🎬", "Movie"},
    {"🛍️", "Shopping"},
    {"🎨", "Crafts"},
    {"🎪", "Activity"},
    {"💰", "Money"},
    {"⭐", "Special"},
    {"🎈", "Party"},
    {"🍕", "Food Treat"}
  ]

  @impl true
  def mount(params, _session, socket) do
    user = socket.assigns.current_scope.user
    socket = assign(socket, :current_user, user)

    if is_nil(user.family_id) do
      {:ok, push_navigate(socket, to: ~p"/onboarding")}
    else
      case params do
        %{"id" => id} ->
          reward = Rewards.get_reward!(id)
          form = reward |> Rewards.change_reward() |> to_form()

          {:ok,
           socket
           |> assign(:page_title, "Edit Reward")
           |> assign(:reward, reward)
           |> assign(:form, form)
           |> assign(:emoji_options, @emoji_options)}

        _ ->
          form = %Reward{} |> Rewards.change_reward() |> to_form()

          {:ok,
           socket
           |> assign(:page_title, "New Reward")
           |> assign(:reward, nil)
           |> assign(:form, form)
           |> assign(:emoji_options, @emoji_options)}
      end
    end
  end

  @impl true
  def handle_event("validate", %{"reward" => reward_params}, socket) do
    reward = socket.assigns.reward || %Reward{}

    form =
      reward
      |> Rewards.change_reward(reward_params)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, :form, form)}
  end

  @impl true
  def handle_event("save", %{"reward" => reward_params}, socket) do
    user = socket.assigns.current_user

    reward_params =
      reward_params
      |> Map.put("family_id", user.family_id)
      |> Map.put("created_by_id", user.id)

    save_reward(socket, socket.assigns.reward, reward_params)
  end

  defp save_reward(socket, nil, reward_params) do
    case Rewards.create_reward(reward_params) do
      {:ok, _reward} ->
        {:noreply,
         socket
         |> put_flash(:info, "Reward created!")
         |> push_navigate(to: ~p"/rewards")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_reward(socket, reward, reward_params) do
    case Rewards.update_reward(reward, reward_params) do
      {:ok, _reward} ->
        {:noreply,
         socket
         |> put_flash(:info, "Reward updated!")
         |> push_navigate(to: ~p"/rewards")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-b from-base-200 to-base-100">
      <header class="bg-base-100 border-b border-base-200 sticky top-0 z-40">
        <div class="max-w-2xl mx-auto px-4 py-4">
          <div class="flex items-center gap-3">
            <.link navigate={~p"/rewards"} class="btn btn-ghost btn-sm btn-circle">
              <.icon name="hero-arrow-left" class="size-5" />
            </.link>
            <h1 class="text-xl font-bold">{@page_title}</h1>
          </div>
        </div>
      </header>

      <main class="max-w-2xl mx-auto px-4 py-6">
        <div class="card bg-base-100 shadow-lg">
          <div class="card-body">
            <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
              <!-- Emoji Picker -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text font-medium">Icon</span>
                </label>
                <div class="flex flex-wrap gap-2">
                  <%= for {emoji, _label} <- @emoji_options do %>
                    <label class="cursor-pointer">
                      <input
                        type="radio"
                        name={@form[:emoji].name}
                        value={emoji}
                        checked={@form[:emoji].value == emoji}
                        class="hidden peer"
                      />
                      <span class="text-2xl p-2 rounded-lg border-2 border-transparent peer-checked:border-accent peer-checked:bg-accent/10 hover:bg-base-200 transition-colors">
                        {emoji}
                      </span>
                    </label>
                  <% end %>
                </div>
              </div>

              <.input field={@form[:title]} label="Title" placeholder="30 minutes of screen time" required />

              <.input
                field={@form[:description]}
                type="textarea"
                label="Description (optional)"
                placeholder="Watch TV, play games, or use tablet..."
              />

              <.input
                field={@form[:point_cost]}
                type="number"
                label="Point Cost"
                min="1"
                max="10000"
                required
              />

              <div class="card-actions justify-end pt-4">
                <.link navigate={~p"/rewards"} class="btn btn-ghost">
                  Cancel
                </.link>
                <button type="submit" phx-disable-with="Saving..." class="btn btn-primary">
                  {if @reward, do: "Update Reward", else: "Create Reward"}
                </button>
              </div>
            </.form>
          </div>
        </div>
      </main>
    </div>
    """
  end
end
