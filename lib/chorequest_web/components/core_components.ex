defmodule ChorequestWeb.CoreComponents do
  @moduledoc """
  Provides core UI components.

  At first glance, this module may seem daunting, but its goal is to provide
  core building blocks for your application, such as tables, forms, and
  inputs. The components consist mostly of markup and are well-documented
  with doc strings and declarative assigns. You may customize and style
  them in any way you want, based on your application growth and needs.

  The foundation for styling is Tailwind CSS, a utility-first CSS framework,
  augmented with daisyUI, a Tailwind CSS plugin that provides UI components
  and themes. Here are useful references:

    * [daisyUI](https://daisyui.com/docs/intro/) - a good place to get
      started and see the available components.

    * [Tailwind CSS](https://tailwindcss.com) - the foundational framework
      we build on. You will use it for layout, sizing, flexbox, grid, and
      spacing.

    * [Heroicons](https://heroicons.com) - see `icon/1` for usage.

    * [Phoenix.Component](https://hexdocs.pm/phoenix_live_view/Phoenix.Component.html) -
      the component system used by Phoenix. Some components, such as `<.link>`
      and `<.form>`, are defined there.

  """
  use Phoenix.Component
  use Gettext, backend: ChorequestWeb.Gettext

  alias Phoenix.LiveView.JS

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash kind={:info} phx-mounted={show("#flash")}>Welcome Back!</.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"
  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      class="toast toast-top toast-end z-50"
      {@rest}
    >
      <div class={[
        "alert w-80 sm:w-96 max-w-80 sm:max-w-96 text-wrap",
        @kind == :info && "alert-info",
        @kind == :error && "alert-error"
      ]}>
        <.icon :if={@kind == :info} name="hero-information-circle" class="size-5 shrink-0" />
        <.icon :if={@kind == :error} name="hero-exclamation-circle" class="size-5 shrink-0" />
        <div>
          <p :if={@title} class="font-semibold">{@title}</p>
          <p>{msg}</p>
        </div>
        <div class="flex-1" />
        <button type="button" class="group self-start cursor-pointer" aria-label={gettext("close")}>
          <.icon name="hero-x-mark" class="size-5 opacity-40 group-hover:opacity-70" />
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with navigation support.

  ## Examples

      <.button>Send!</.button>
      <.button phx-click="go" variant="primary">Send!</.button>
      <.button navigate={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href navigate patch method download name value disabled)
  attr :class, :string
  attr :variant, :string, values: ~w(primary)
  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    variants = %{"primary" => "btn-primary", nil => "btn-primary btn-soft"}

    assigns =
      assign_new(assigns, :class, fn ->
        ["btn", Map.fetch!(variants, assigns[:variant])]
      end)

    if rest[:href] || rest[:navigate] || rest[:patch] do
      ~H"""
      <.link class={@class} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc """
  Renders an input with label and error messages.

  A `Phoenix.HTML.FormField` may be passed as argument,
  which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Types

  This function accepts all HTML input types, considering that:

    * You may also set `type="select"` to render a `<select>` tag

    * `type="checkbox"` is used exclusively to render boolean values

    * For live file uploads, see `Phoenix.Component.live_file_input/1`

  See https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input
  for more information. Unsupported types, such as hidden and radio,
  are best written directly in your templates.

  ## Examples

      <.input field={@form[:email]} type="email" />
      <.input name="my-input" errors={["oh no!"]} />
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox color date datetime-local email file month number password
               search select tel text textarea time url week)

  attr :field, Phoenix.HTML.FormField,
    doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"
  attr :class, :string, default: nil, doc: "the input class to use over defaults"
  attr :error_class, :string, default: nil, doc: "the input error class to use over defaults"

  attr :rest, :global,
    include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step)

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(%{type: "checkbox"} = assigns) do
    assigns =
      assign_new(assigns, :checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", assigns[:value])
      end)

    ~H"""
    <div class="fieldset mb-2">
      <label>
        <input type="hidden" name={@name} value="false" disabled={@rest[:disabled]} />
        <span class="label">
          <input
            type="checkbox"
            id={@id}
            name={@name}
            value="true"
            checked={@checked}
            class={@class || "checkbox checkbox-sm"}
            {@rest}
          />{@label}
        </span>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "select"} = assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <select
          id={@id}
          name={@name}
          class={[@class || "w-full select", @errors != [] && (@error_class || "select-error")]}
          multiple={@multiple}
          {@rest}
        >
          <option :if={@prompt} value="">{@prompt}</option>
          {Phoenix.HTML.Form.options_for_select(@options, @value)}
        </select>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <textarea
          id={@id}
          name={@name}
          class={[
            @class || "w-full textarea",
            @errors != [] && (@error_class || "textarea-error")
          ]}
          {@rest}
        >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # All other inputs text, datetime-local, url, password, etc. are handled here...
  def input(assigns) do
    ~H"""
    <div class="fieldset mb-2">
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <input
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={[
            @class || "w-full input",
            @errors != [] && (@error_class || "input-error")
          ]}
          {@rest}
        />
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # Helper used by inputs to generate form errors
  defp error(assigns) do
    ~H"""
    <p class="mt-1.5 flex gap-2 items-center text-sm text-error">
      <.icon name="hero-exclamation-circle" class="size-5" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders a header with title.
  """
  slot :inner_block, required: true
  slot :subtitle
  slot :actions

  def header(assigns) do
    ~H"""
    <header class={[@actions != [] && "flex items-center justify-between gap-6", "pb-4"]}>
      <div>
        <h1 class="text-lg font-semibold leading-8">
          {render_slot(@inner_block)}
        </h1>
        <p :if={@subtitle != []} class="text-sm text-base-content/70">
          {render_slot(@subtitle)}
        </p>
      </div>
      <div class="flex-none">{render_slot(@actions)}</div>
    </header>
    """
  end

  @doc """
  Renders a table with generic styling.

  ## Examples

      <.table id="users" rows={@users}>
        <:col :let={user} label="id">{user.id}</:col>
        <:col :let={user} label="username">{user.username}</:col>
      </.table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil, doc: "the function for generating the row id"
  attr :row_click, :any, default: nil, doc: "the function for handling phx-click on each row"

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  def table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    ~H"""
    <table class="table table-zebra">
      <thead>
        <tr>
          <th :for={col <- @col}>{col[:label]}</th>
          <th :if={@action != []}>
            <span class="sr-only">{gettext("Actions")}</span>
          </th>
        </tr>
      </thead>
      <tbody id={@id} phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}>
        <tr :for={row <- @rows} id={@row_id && @row_id.(row)}>
          <td
            :for={col <- @col}
            phx-click={@row_click && @row_click.(row)}
            class={@row_click && "hover:cursor-pointer"}
          >
            {render_slot(col, @row_item.(row))}
          </td>
          <td :if={@action != []} class="w-0 font-semibold">
            <div class="flex gap-4">
              <%= for action <- @action do %>
                {render_slot(action, @row_item.(row))}
              <% end %>
            </div>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  @doc """
  Renders a data list.

  ## Examples

      <.list>
        <:item title="Title">{@post.title}</:item>
        <:item title="Views">{@post.views}</:item>
      </.list>
  """
  slot :item, required: true do
    attr :title, :string, required: true
  end

  def list(assigns) do
    ~H"""
    <ul class="list">
      <li :for={item <- @item} class="list-row">
        <div class="list-col-grow">
          <div class="font-bold">{item.title}</div>
          <div>{render_slot(item)}</div>
        </div>
      </li>
    </ul>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :string, default: "size-4"

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({msg, opts}) do
    # When using gettext, we typically pass the strings we want
    # to translate as a static argument:
    #
    #     # Translate the number of files with plural rules
    #     dngettext("errors", "1 file", "%{count} files", count)
    #
    # However the error messages in our forms and APIs are generated
    # dynamically, so we need to translate them by calling Gettext
    # with our gettext backend as first argument. Translations are
    # available in the errors.po file (as we use the "errors" domain).
    if count = opts[:count] do
      Gettext.dngettext(ChorequestWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(ChorequestWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end

  # ============================================================================
  # ChoreQuest Custom Components
  # ============================================================================

  @doc """
  Renders a user avatar with emoji.

  ## Examples

      <.avatar emoji="🦄" name="Emma" />
      <.avatar emoji="🦖" name="Jake" size="lg" />
  """
  attr :emoji, :string, default: "👤"
  attr :name, :string, default: nil
  attr :size, :string, default: "md", values: ~w(sm md lg xl)
  attr :class, :string, default: nil

  def avatar(assigns) do
    size_classes = %{
      "sm" => "w-8 h-8 text-lg",
      "md" => "w-12 h-12 text-2xl",
      "lg" => "w-16 h-16 text-3xl",
      "xl" => "w-24 h-24 text-5xl"
    }

    assigns = assign(assigns, :size_class, Map.get(size_classes, assigns.size, "w-12 h-12 text-2xl"))

    ~H"""
    <div class={[
      "flex items-center justify-center rounded-full bg-gradient-to-br from-primary/20 to-accent/20 border-2 border-primary/30",
      @size_class,
      @class
    ]}>
      <span>{@emoji}</span>
    </div>
    """
  end

  @doc """
  Renders a point badge showing user points.

  ## Examples

      <.point_badge points={450} />
      <.point_badge points={450} animate={true} />
  """
  attr :points, :integer, required: true
  attr :size, :string, default: "md", values: ~w(sm md lg)
  attr :animate, :boolean, default: false
  attr :class, :string, default: nil

  def point_badge(assigns) do
    size_classes = %{
      "sm" => "text-sm px-2 py-0.5",
      "md" => "text-base px-3 py-1",
      "lg" => "text-lg px-4 py-1.5"
    }

    assigns = assign(assigns, :size_class, Map.get(size_classes, assigns.size, "text-base px-3 py-1"))

    ~H"""
    <div class={[
      "inline-flex items-center gap-1.5 rounded-full bg-gradient-to-r from-secondary to-warning text-secondary-content font-bold shadow-md",
      @size_class,
      @animate && "animate-point-bounce",
      @class
    ]}>
      <span class="text-lg">⭐</span>
      <span>{@points}</span>
    </div>
    """
  end

  @doc """
  Renders a streak badge.

  ## Examples

      <.streak_badge streak={3} />
  """
  attr :streak, :integer, required: true
  attr :class, :string, default: nil

  def streak_badge(assigns) do
    ~H"""
    <div
      :if={@streak > 0}
      class={[
        "inline-flex items-center gap-1 px-3 py-1 rounded-full bg-gradient-to-r from-orange-500 to-red-500 text-white font-bold text-sm",
        @streak >= 7 && "streak-glow",
        @class
      ]}
    >
      <span class="text-base">🔥</span>
      <span>{@streak} day{if @streak != 1, do: "s", else: ""}</span>
    </div>
    """
  end

  @doc """
  Renders a chore card.

  ## Examples

      <.chore_card chore={@chore} on_complete="complete_chore" />
  """
  attr :chore, :map, required: true
  attr :show_assignee, :boolean, default: true
  attr :is_kid, :boolean, default: false
  attr :class, :string, default: nil

  slot :actions

  def chore_card(assigns) do
    ~H"""
    <div class={[
      "card bg-base-100 shadow-lg card-hover border border-base-200",
      @class
    ]}>
      <div class="card-body p-4">
        <div class="flex items-start justify-between gap-3">
          <div class="flex items-center gap-3">
            <span class="text-3xl">{@chore.emoji || "✨"}</span>
            <div>
              <h3 class="font-semibold text-base-content">{@chore.title}</h3>
              <p :if={@chore.description} class="text-sm text-base-content/60 line-clamp-2">
                {@chore.description}
              </p>
            </div>
          </div>
          <.point_badge points={@chore.points} size="sm" />
        </div>

        <div class="flex flex-wrap items-center gap-2 mt-3 text-sm">
          <div :if={@chore.due_date} class="flex items-center gap-1 text-base-content/70">
            <.icon name="hero-clock" class="size-4" />
            <span>{format_due_date(@chore.due_date)}</span>
          </div>

          <div :if={@show_assignee && @chore.assigned_to} class="flex items-center gap-1">
            <span class="text-lg">{@chore.assigned_to.avatar_emoji}</span>
            <span class="text-base-content/70">{@chore.assigned_to.name}</span>
          </div>

          <div :if={@chore.status == "completed"} class="badge badge-warning badge-sm">
            Pending Approval
          </div>

          <div :if={@chore.status == "approved"} class="badge badge-success badge-sm">
            Completed
          </div>
        </div>

        <div :if={@actions != []} class="card-actions justify-end mt-3">
          {render_slot(@actions)}
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a reward card.

  ## Examples

      <.reward_card reward={@reward} user_points={450} />
  """
  attr :reward, :map, required: true
  attr :user_points, :integer, default: 0
  attr :class, :string, default: nil

  slot :actions

  def reward_card(assigns) do
    can_afford = assigns.user_points >= assigns.reward.point_cost
    assigns = assign(assigns, :can_afford, can_afford)

    ~H"""
    <div class={[
      "card bg-base-100 shadow-lg card-hover border border-base-200",
      !@can_afford && "opacity-60",
      @class
    ]}>
      <div class="card-body p-4">
        <div class="flex items-center gap-3">
          <span class="text-4xl">{@reward.emoji || "🎁"}</span>
          <div class="flex-1">
            <h3 class="font-semibold text-base-content">{@reward.title}</h3>
            <p :if={@reward.description} class="text-sm text-base-content/60">
              {@reward.description}
            </p>
          </div>
        </div>

        <div class="flex items-center justify-between mt-3">
          <div class="flex items-center gap-1 text-secondary font-bold">
            <span>⭐</span>
            <span>{@reward.point_cost} points</span>
          </div>

          <div :if={!@can_afford} class="text-sm text-base-content/50">
            Need {@reward.point_cost - @user_points} more
          </div>
        </div>

        <div :if={@actions != []} class="card-actions justify-end mt-3">
          {render_slot(@actions)}
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders an activity item in the feed.

  ## Examples

      <.activity_item activity={@activity} />
  """
  attr :activity, :map, required: true
  attr :class, :string, default: nil

  def activity_item(assigns) do
    ~H"""
    <div class={["flex items-center gap-3 py-2", @class]}>
      <span class="text-2xl">{@activity.emoji || "📌"}</span>
      <div class="flex-1 min-w-0">
        <p class="text-sm text-base-content truncate">{@activity.message}</p>
        <p class="text-xs text-base-content/50">{format_relative_time(@activity.timestamp)}</p>
      </div>
      <div :if={@activity[:points]} class="text-secondary font-bold text-sm">
        +{@activity.points}
      </div>
    </div>
    """
  end

  @doc """
  Renders a skeleton loader.

  ## Examples

      <.skeleton type="card" />
      <.skeleton type="text" lines={3} />
  """
  attr :type, :string, default: "card", values: ~w(card text avatar badge)
  attr :lines, :integer, default: 1
  attr :class, :string, default: nil

  def skeleton(assigns) do
    ~H"""
    <div :if={@type == "card"} class={["skeleton h-32 w-full rounded-box", @class]} />
    <div :if={@type == "text"} class={["space-y-2", @class]}>
      <div :for={_ <- 1..@lines} class="skeleton h-4 w-full rounded" />
    </div>
    <div :if={@type == "avatar"} class={["skeleton size-12 rounded-full", @class]} />
    <div :if={@type == "badge"} class={["skeleton h-8 w-20 rounded-full", @class]} />
    """
  end

  @doc """
  Renders a modal dialog.

  ## Examples

      <.modal id="chore-modal" show={@show_modal} on_cancel={JS.push("close_modal")}>
        <:title>Chore Details</:title>
        Modal content here
      </.modal>
  """
  attr :id, :string, required: true
  attr :show, :boolean, default: false
  attr :on_cancel, JS, default: %JS{}
  attr :class, :string, default: nil

  slot :title
  slot :inner_block, required: true
  slot :footer

  def modal(assigns) do
    ~H"""
    <dialog
      id={@id}
      class="modal"
      phx-mounted={@show && show_modal(@id)}
      phx-remove={hide_modal(@id)}
    >
      <div class={["modal-box max-w-lg", @class]}>
        <form method="dialog">
          <button
            class="btn btn-sm btn-circle btn-ghost absolute right-2 top-2"
            phx-click={@on_cancel}
          >
            ✕
          </button>
        </form>

        <h3 :if={@title != []} class="font-bold text-lg mb-4">
          {render_slot(@title)}
        </h3>

        {render_slot(@inner_block)}

        <div :if={@footer != []} class="modal-action">
          {render_slot(@footer)}
        </div>
      </div>
      <form method="dialog" class="modal-backdrop">
        <button phx-click={@on_cancel}>close</button>
      </form>
    </dialog>
    """
  end

  @doc """
  Renders an empty state placeholder.

  ## Examples

      <.empty_state icon="hero-clipboard-document-list" title="No chores yet">
        Create your first chore to get started!
      </.empty_state>
  """
  attr :icon, :string, default: "hero-inbox"
  attr :title, :string, required: true
  attr :class, :string, default: nil

  slot :inner_block
  slot :action

  def empty_state(assigns) do
    ~H"""
    <div class={["flex flex-col items-center justify-center py-12 text-center", @class]}>
      <.icon name={@icon} class="size-16 text-base-content/30 mb-4" />
      <h3 class="text-lg font-semibold text-base-content/70 mb-2">{@title}</h3>
      <p :if={@inner_block != []} class="text-base-content/50 max-w-sm mb-4">
        {render_slot(@inner_block)}
      </p>
      <div :if={@action != []}>
        {render_slot(@action)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a stat card for dashboards.

  ## Examples

      <.stat_card title="Total Points" value="450" icon="⭐" />
  """
  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :icon, :string, default: nil
  attr :trend, :string, default: nil, values: [nil, "up", "down"]
  attr :trend_value, :string, default: nil
  attr :class, :string, default: nil

  def stat_card(assigns) do
    ~H"""
    <div class={["card bg-base-100 shadow border border-base-200", @class]}>
      <div class="card-body p-4">
        <div class="flex items-center justify-between">
          <span :if={@icon} class="text-2xl">{@icon}</span>
          <div :if={@trend} class={[
            "flex items-center gap-1 text-sm font-medium",
            @trend == "up" && "text-success",
            @trend == "down" && "text-error"
          ]}>
            <.icon
              name={if @trend == "up", do: "hero-arrow-trending-up", else: "hero-arrow-trending-down"}
              class="size-4"
            />
            <span>{@trend_value}</span>
          </div>
        </div>
        <div>
          <p class="text-sm text-base-content/60">{@title}</p>
          <p class="text-2xl font-bold text-base-content">{@value}</p>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp format_due_date(nil), do: nil

  defp format_due_date(datetime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(datetime, now, :hour)

    cond do
      diff < 0 -> "Overdue"
      diff < 1 -> "Due now"
      diff < 24 -> "Today"
      diff < 48 -> "Tomorrow"
      true -> Calendar.strftime(datetime, "%b %d")
    end
  end

  defp format_relative_time(nil), do: ""

  defp format_relative_time(datetime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "Just now"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86400 -> "#{div(diff, 3600)}h ago"
      true -> Calendar.strftime(datetime, "%b %d")
    end
  end

  def show_modal(id) do
    JS.dispatch("modal:open", to: "##{id}")
    |> JS.add_class("modal-open", to: "##{id}")
  end

  def hide_modal(id) do
    JS.dispatch("modal:close", to: "##{id}")
    |> JS.remove_class("modal-open", to: "##{id}")
  end

  @doc """
  Renders a theme toggle button for switching between system, light, and dark modes.

  ## Examples

      <.theme_toggle />
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="flex items-center gap-1 rounded-full bg-base-200 p-1">
      <button
        class="btn btn-ghost btn-circle btn-sm"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
        title="Light mode"
      >
        <svg class="size-4" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="currentColor">
          <path d="M12 2.25a.75.75 0 01.75.75v2.25a.75.75 0 01-1.5 0V3a.75.75 0 01.75-.75zM7.5 12a4.5 4.5 0 119 0 4.5 4.5 0 01-9 0zM18.894 6.166a.75.75 0 00-1.06-1.06l-1.591 1.59a.75.75 0 101.06 1.061l1.591-1.59zM21.75 12a.75.75 0 01-.75.75h-2.25a.75.75 0 010-1.5H21a.75.75 0 01.75.75zM17.834 18.894a.75.75 0 001.06-1.06l-1.59-1.591a.75.75 0 10-1.061 1.06l1.59 1.591zM12 18a.75.75 0 01.75.75V21a.75.75 0 01-1.5 0v-2.25A.75.75 0 0112 18zM7.758 17.303a.75.75 0 00-1.061-1.06l-1.591 1.59a.75.75 0 001.06 1.061l1.591-1.59zM6 12a.75.75 0 01-.75.75H3a.75.75 0 010-1.5h2.25A.75.75 0 016 12zM6.697 7.757a.75.75 0 001.06-1.06l-1.59-1.591a.75.75 0 00-1.061 1.06l1.59 1.591z" />
        </svg>
      </button>
      <button
        class="btn btn-ghost btn-circle btn-sm"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
        title="Dark mode"
      >
        <svg class="size-4" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="currentColor">
          <path fill-rule="evenodd" d="M9.528 1.718a.75.75 0 01.162.819A8.97 8.97 0 009 6a9 9 0 009 9 8.97 8.97 0 003.463-.69.75.75 0 01.981.98 10.503 10.503 0 01-9.694 6.46c-5.799 0-10.5-4.701-10.5-10.5 0-4.368 2.667-8.112 6.46-9.694a.75.75 0 01.818.162z" clip-rule="evenodd" />
        </svg>
      </button>
    </div>
    """
  end

  @doc """
  Renders an XP progress bar for gamification.

  ## Examples

      <.xp_bar current={450} max={500} level={3} />
  """
  attr :current, :integer, required: true
  attr :max, :integer, required: true
  attr :level, :integer, default: 1
  attr :class, :string, default: nil

  def xp_bar(assigns) do
    percentage = min(100, round(assigns.current / max(assigns.max, 1) * 100))
    assigns = assign(assigns, :percentage, percentage)

    ~H"""
    <div class={["xp-bar-container", @class]}>
      <div class="flex items-center justify-between mb-1">
        <div class="level-badge">
          <span class="text-xs font-bold">LVL</span>
          <span class="text-lg font-bold">{@level}</span>
        </div>
        <span class="text-xs text-base-content/70">{@current}/{@max} XP</span>
      </div>
      <div class="xp-bar">
        <div class="xp-bar-fill" style={"width: #{@percentage}%"}></div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a level badge with optional animation.

  ## Examples

      <.level_badge level={5} />
      <.level_badge level={5} animate={true} />
  """
  attr :level, :integer, required: true
  attr :animate, :boolean, default: false
  attr :class, :string, default: nil

  def level_badge(assigns) do
    ~H"""
    <div class={[
      "level-badge",
      @animate && "animate-level-up",
      @class
    ]}>
      <span class="text-xs font-bold">LVL</span>
      <span class="text-2xl font-bold">{@level}</span>
    </div>
    """
  end

  @doc """
  Renders an achievement card.

  ## Examples

      <.achievement_card
        title="First Chore!"
        description="Complete your first chore"
        emoji="🌟"
        unlocked={true}
      />
  """
  attr :title, :string, required: true
  attr :description, :string, default: nil
  attr :emoji, :string, default: "🏆"
  attr :unlocked, :boolean, default: false
  attr :class, :string, default: nil

  def achievement_card(assigns) do
    ~H"""
    <div class={[
      "achievement-card",
      @unlocked && "unlocked",
      !@unlocked && "opacity-50 grayscale",
      @class
    ]}>
      <div class="flex items-center gap-3">
        <span class="text-3xl">{@emoji}</span>
        <div>
          <h4 class="font-bold text-sm">{@title}</h4>
          <p :if={@description} class="text-xs text-base-content/60">{@description}</p>
        </div>
      </div>
      <div :if={@unlocked} class="absolute -top-1 -right-1">
        <span class="text-lg animate-sparkle">✨</span>
      </div>
    </div>
    """
  end

  @doc """
  Renders a quest/mission card that's more engaging for kids.

  ## Examples

      <.quest_card
        title="Clean Your Room"
        points={25}
        emoji="🧹"
        status="available"
      />
  """
  attr :title, :string, required: true
  attr :points, :integer, required: true
  attr :emoji, :string, default: "⚔️"
  attr :status, :string, default: "available", values: ~w(available in_progress completed locked)
  attr :description, :string, default: nil
  attr :class, :string, default: nil

  slot :actions

  def quest_card(assigns) do
    status_styles = %{
      "available" => "border-primary/30 bg-gradient-to-br from-base-100 to-primary/5",
      "in_progress" => "border-warning/50 bg-gradient-to-br from-base-100 to-warning/10 ring-2 ring-warning/30",
      "completed" => "border-success/50 bg-gradient-to-br from-base-100 to-success/10",
      "locked" => "border-base-300 bg-base-200 opacity-60"
    }

    assigns = assign(assigns, :status_style, Map.get(status_styles, assigns.status, ""))

    ~H"""
    <div class={[
      "quest-card card border-2 shadow-lg transition-all duration-300 hover:shadow-xl hover:scale-[1.02]",
      @status_style,
      @class
    ]}>
      <div class="card-body p-4">
        <div class="flex items-start gap-3">
          <div class="quest-emoji text-4xl animate-float">{@emoji}</div>
          <div class="flex-1 min-w-0">
            <h3 class="font-bold text-base-content">{@title}</h3>
            <p :if={@description} class="text-sm text-base-content/60 mt-1">{@description}</p>
          </div>
          <div class="points-display shrink-0">
            <span class="text-xl">⭐</span>
            <span class="font-bold text-secondary">{@points}</span>
          </div>
        </div>

        <div class="flex items-center justify-between mt-4">
          <div :if={@status == "in_progress"} class="badge badge-warning gap-1">
            <span class="loading loading-spinner loading-xs"></span>
            In Progress
          </div>
          <div :if={@status == "completed"} class="badge badge-success gap-1">
            <.icon name="hero-check" class="size-3" /> Done!
          </div>
          <div :if={@status == "locked"} class="badge badge-ghost gap-1">
            <.icon name="hero-lock-closed" class="size-3" /> Locked
          </div>
          <div :if={@status == "available"} class="badge badge-primary badge-outline">
            Available
          </div>

          <div :if={@actions != []} class="flex gap-2">
            {render_slot(@actions)}
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a treasure/reward card that's exciting for kids.

  ## Examples

      <.treasure_card
        title="Ice Cream"
        cost={50}
        emoji="🍦"
        affordable={true}
      />
  """
  attr :title, :string, required: true
  attr :cost, :integer, required: true
  attr :emoji, :string, default: "🎁"
  attr :description, :string, default: nil
  attr :affordable, :boolean, default: false
  attr :class, :string, default: nil

  slot :actions

  def treasure_card(assigns) do
    ~H"""
    <div class={[
      "treasure-card card border-2 shadow-lg transition-all duration-300",
      @affordable && "border-accent/50 bg-gradient-to-br from-base-100 to-accent/10 hover:shadow-accent/20 hover:shadow-xl hover:scale-[1.02]",
      !@affordable && "border-base-300 bg-base-200/50 opacity-70",
      @class
    ]}>
      <div class="card-body p-4 text-center">
        <div class="text-5xl mb-2 animate-float">{@emoji}</div>
        <h3 class="font-bold text-base-content">{@title}</h3>
        <p :if={@description} class="text-sm text-base-content/60">{@description}</p>

        <div class="flex items-center justify-center gap-1 mt-2">
          <span class="text-xl">⭐</span>
          <span class={["text-lg font-bold", @affordable && "text-accent", !@affordable && "text-base-content/50"]}>
            {@cost}
          </span>
        </div>

        <div :if={!@affordable} class="text-xs text-base-content/50 mt-1">
          Keep earning points!
        </div>

        <div :if={@actions != []} class="mt-3">
          {render_slot(@actions)}
        </div>
      </div>
    </div>
    """
  end
end
