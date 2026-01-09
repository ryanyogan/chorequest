defmodule ChorequestWeb.Chores.ChoreFormLive do
  use ChorequestWeb, :live_view

  alias Chorequest.Chores
  alias Chorequest.Chores.Chore
  alias Chorequest.Family
  alias Chorequest.AI.ChoreAssistant

  @emoji_options [
    {"✨", "Sparkle"},
    {"🧹", "Broom"},
    {"🧺", "Laundry"},
    {"🍽️", "Dishes"},
    {"🛏️", "Bed"},
    {"🗑️", "Trash"},
    {"🐕", "Pet"},
    {"🌱", "Plants"},
    {"📚", "Homework"},
    {"🧸", "Toys"},
    {"🚿", "Bathroom"},
    {"🍳", "Cooking"}
  ]

  @impl true
  def mount(params, _session, socket) do
    user = socket.assigns.current_scope.user
    socket = assign(socket, :current_user, user)

    if is_nil(user.family_id) do
      {:ok, push_navigate(socket, to: ~p"/onboarding")}
    else
      kids = Family.list_family_kids(user.family_id)

      case params do
        %{"id" => id} ->
          chore = Chores.get_chore!(id)
          form = chore |> Chores.change_chore() |> to_form()

          {:ok,
           socket
           |> assign(:page_title, "Edit Chore")
           |> assign(:chore, chore)
           |> assign(:form, form)
           |> assign(:kids, kids)
           |> assign(:emoji_options, @emoji_options)
           |> assign(:ai_suggestions, nil)
           |> assign(:loading_suggestions, false)}

        _ ->
          form = %Chore{} |> Chores.change_chore() |> to_form()

          {:ok,
           socket
           |> assign(:page_title, "New Chore")
           |> assign(:chore, nil)
           |> assign(:form, form)
           |> assign(:kids, kids)
           |> assign(:emoji_options, @emoji_options)
           |> assign(:ai_suggestions, nil)
           |> assign(:loading_suggestions, false)}
      end
    end
  end

  @impl true
  def handle_event("validate", %{"chore" => chore_params}, socket) do
    chore = socket.assigns.chore || %Chore{}

    form =
      chore
      |> Chores.change_chore(chore_params)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, :form, form)}
  end

  @impl true
  def handle_event("save", %{"chore" => chore_params}, socket) do
    user = socket.assigns.current_user

    chore_params =
      chore_params
      |> Map.put("family_id", user.family_id)
      |> Map.put("created_by_id", user.id)

    save_chore(socket, socket.assigns.chore, chore_params)
  end

  @impl true
  def handle_event("get_suggestions", _, socket) do
    user = socket.assigns.current_user
    existing_titles = Chores.list_chores(user.family_id) |> Enum.map(& &1.title)

    {:noreply,
     socket
     |> assign(:loading_suggestions, true)
     |> start_async(:load_suggestions, fn ->
       ChoreAssistant.suggest_chores(8, existing_titles)
     end)}
  end

  @impl true
  def handle_event("use_suggestion", %{"index" => index}, socket) do
    suggestion = Enum.at(socket.assigns.ai_suggestions, String.to_integer(index))

    if suggestion do
      form =
        %Chore{}
        |> Chores.change_chore(%{
          title: suggestion.title,
          description: suggestion.description,
          points: suggestion.points,
          emoji: suggestion.emoji
        })
        |> to_form()

      {:noreply,
       socket
       |> assign(:form, form)
       |> assign(:ai_suggestions, nil)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_async(:load_suggestions, {:ok, {:ok, suggestions}}, socket) do
    {:noreply,
     socket
     |> assign(:ai_suggestions, suggestions)
     |> assign(:loading_suggestions, false)}
  end

  @impl true
  def handle_async(:load_suggestions, {:ok, {:error, _}}, socket) do
    {:noreply,
     socket
     |> assign(:loading_suggestions, false)
     |> put_flash(:error, "Could not get suggestions")}
  end

  @impl true
  def handle_async(:load_suggestions, {:exit, _reason}, socket) do
    {:noreply, assign(socket, :loading_suggestions, false)}
  end

  defp save_chore(socket, nil, chore_params) do
    case Chores.create_chore(chore_params) do
      {:ok, _chore} ->
        {:noreply,
         socket
         |> put_flash(:info, "Chore created!")
         |> push_navigate(to: ~p"/chores")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_chore(socket, chore, chore_params) do
    case Chores.update_chore(chore, chore_params) do
      {:ok, _chore} ->
        {:noreply,
         socket
         |> put_flash(:info, "Chore updated!")
         |> push_navigate(to: ~p"/chores")}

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
            <.link navigate={~p"/chores"} class="btn btn-ghost btn-sm btn-circle">
              <.icon name="hero-arrow-left" class="size-5" />
            </.link>
            <h1 class="text-xl font-bold">{@page_title}</h1>
          </div>
        </div>
      </header>

      <main class="max-w-2xl mx-auto px-4 py-6">
        <div class="card bg-base-100 shadow-lg">
          <div class="card-body">
            <!-- AI Suggestions -->
            <div :if={is_nil(@chore)} class="mb-6">
              <button
                :if={!@ai_suggestions && !@loading_suggestions}
                phx-click="get_suggestions"
                class="btn btn-outline btn-accent btn-block"
              >
                <.icon name="hero-sparkles" class="size-5" />
                Get AI Suggestions
              </button>

              <div :if={@loading_suggestions} class="flex items-center justify-center py-4">
                <span class="loading loading-spinner loading-md text-accent"></span>
                <span class="ml-2">Getting ideas...</span>
              </div>

              <div :if={@ai_suggestions} class="space-y-3">
                <p class="text-sm text-base-content/60 font-medium">AI Suggestions:</p>
                <div class="grid gap-2">
                  <button
                    :for={{suggestion, index} <- Enum.with_index(@ai_suggestions)}
                    phx-click="use_suggestion"
                    phx-value-index={index}
                    class="btn btn-ghost btn-sm justify-start h-auto py-2 text-left"
                  >
                    <span class="text-xl">{suggestion.emoji}</span>
                    <div class="flex-1">
                      <p class="font-medium">{suggestion.title}</p>
                      <p class="text-xs text-base-content/60">{suggestion.description}</p>
                    </div>
                    <span class="badge badge-secondary badge-sm">{suggestion.points} pts</span>
                  </button>
                </div>
                <button
                  phx-click={JS.push("get_suggestions")}
                  class="btn btn-ghost btn-xs"
                >
                  <.icon name="hero-arrow-path" class="size-4" /> Get more
                </button>
              </div>
            </div>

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
                      <span class="text-2xl p-2 rounded-lg border-2 border-transparent peer-checked:border-primary peer-checked:bg-primary/10 hover:bg-base-200 transition-colors">
                        {emoji}
                      </span>
                    </label>
                  <% end %>
                </div>
              </div>

              <.input field={@form[:title]} label="Title" placeholder="Clean your room" required />

              <.input
                field={@form[:description]}
                type="textarea"
                label="Description (optional)"
                placeholder="Pick up toys, make bed, put clothes away..."
              />

              <div class="grid grid-cols-2 gap-4">
                <.input
                  field={@form[:points]}
                  type="number"
                  label="Points"
                  min="1"
                  max="1000"
                  required
                />

                <.input
                  field={@form[:recurring]}
                  type="select"
                  label="Recurring"
                  options={[{"One-time", "none"}, {"Daily", "daily"}, {"Weekly", "weekly"}]}
                />
              </div>

              <.input
                field={@form[:due_date]}
                type="datetime-local"
                label="Due Date (optional)"
              />

              <.input
                :if={@kids != []}
                field={@form[:assigned_to_id]}
                type="select"
                label="Assign To"
                prompt="Anyone can claim"
                options={Enum.map(@kids, &{&1.name, &1.id})}
              />

              <div class="card-actions justify-end pt-4">
                <.link navigate={~p"/chores"} class="btn btn-ghost">
                  Cancel
                </.link>
                <button type="submit" phx-disable-with="Saving..." class="btn btn-primary">
                  {if @chore, do: "Update Chore", else: "Create Chore"}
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
