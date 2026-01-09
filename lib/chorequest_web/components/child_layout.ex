defmodule ChorequestWeb.ChildLayout do
  @moduledoc """
  Shared layout component for child-facing pages.
  Provides consistent header, sidebar, and bottom navigation.
  """

  use Phoenix.Component
  use ChorequestWeb, :verified_routes

  import ChorequestWeb.CoreComponents

  attr :current_user, :map, required: true
  attr :page_title, :string, default: "Dashboard"
  attr :active_nav, :atom, default: :home
  slot :inner_block, required: true

  def child_page(assigns) do
    level = calculate_level(assigns.current_user.points)
    xp = calculate_xp(assigns.current_user.points)

    assigns =
      assigns
      |> assign(:level, level)
      |> assign(:xp, xp)

    ~H"""
    <div class="min-h-screen bg-base-100 pb-20 md:pb-8 md:pl-20">
      <!-- Header -->
      <header class="sticky top-0 z-40 bg-base-100/95 backdrop-blur-sm border-b border-base-200">
        <div class="max-w-3xl mx-auto px-4 py-3">
          <div class="flex items-center justify-between">
            <!-- User Info -->
            <div class="flex items-center gap-3">
              <div class="relative">
                <div class="w-10 h-10 rounded-full bg-gradient-to-br from-primary to-secondary flex items-center justify-center text-white font-bold text-lg">
                  {String.first(@current_user.name)}
                </div>
                <div class="absolute -bottom-0.5 -right-0.5 w-5 h-5 rounded-full bg-base-100 flex items-center justify-center">
                  <span class="text-xs font-bold text-primary">{@level}</span>
                </div>
              </div>
              <div>
                <h1 class="font-semibold text-base-content leading-tight">{@page_title}</h1>
                <div class="flex items-center gap-1.5 text-xs text-base-content/60">
                  <.icon name="hero-star-solid" class="size-3 text-amber-500" />
                  <span>{@current_user.points} points</span>
                </div>
              </div>
            </div>

            <!-- Actions -->
            <div class="flex items-center gap-1">
              <.theme_toggle />
              <div class="dropdown dropdown-end">
                <div tabindex="0" role="button" class="btn btn-ghost btn-sm btn-square">
                  <.icon name="hero-ellipsis-vertical" class="size-5" />
                </div>
                <ul tabindex="0" class="dropdown-content menu bg-base-100 rounded-box z-50 w-48 p-2 shadow-xl border border-base-200">
                  <li><.link navigate={~p"/dashboard"}><.icon name="hero-home" class="size-4" /> Dashboard</.link></li>
                  <li><.link navigate={~p"/calendar"}><.icon name="hero-calendar" class="size-4" /> Calendar</.link></li>
                  <li><.link navigate={~p"/users/settings"}><.icon name="hero-cog-6-tooth" class="size-4" /> Settings</.link></li>
                  <li class="divider"></li>
                  <li><.link href={~p"/users/log-out"} method="delete"><.icon name="hero-arrow-right-on-rectangle" class="size-4" /> Log out</.link></li>
                </ul>
              </div>
            </div>
          </div>

          <!-- XP Progress -->
          <div class="mt-3">
            <div class="flex items-center justify-between text-xs mb-1">
              <span class="text-base-content/60">Level {@level}</span>
              <span class="text-base-content/60">{@xp}/100 XP</span>
            </div>
            <div class="h-1.5 bg-base-200 rounded-full overflow-hidden">
              <div
                class="h-full bg-gradient-to-r from-primary to-secondary transition-all duration-500"
                style={"width: #{@xp}%"}
              />
            </div>
          </div>
        </div>
      </header>

      <main class="max-w-3xl mx-auto px-4 py-6">
        {render_slot(@inner_block)}
      </main>

      <!-- Bottom Navigation (Mobile) -->
      <nav class="btm-nav btm-nav-sm md:hidden bg-base-100 border-t border-base-200 z-50">
        <.link navigate={~p"/dashboard"} class={nav_class(@active_nav, :home)}>
          <.icon name={if @active_nav == :home, do: "hero-home-solid", else: "hero-home"} class="size-5" />
          <span class="btm-nav-label text-xs">Home</span>
        </.link>
        <.link navigate={~p"/chores"} class={nav_class(@active_nav, :quests)}>
          <.icon name={if @active_nav == :quests, do: "hero-clipboard-document-list-solid", else: "hero-clipboard-document-list"} class="size-5" />
          <span class="btm-nav-label text-xs">Quests</span>
        </.link>
        <.link navigate={~p"/rewards"} class={nav_class(@active_nav, :rewards)}>
          <.icon name={if @active_nav == :rewards, do: "hero-gift-solid", else: "hero-gift"} class="size-5" />
          <span class="btm-nav-label text-xs">Rewards</span>
        </.link>
        <.link navigate={~p"/wallet"} class={nav_class(@active_nav, :wallet)}>
          <.icon name={if @active_nav == :wallet, do: "hero-wallet-solid", else: "hero-wallet"} class="size-5" />
          <span class="btm-nav-label text-xs">Wallet</span>
        </.link>
      </nav>

      <!-- Desktop Sidebar -->
      <aside class="hidden md:flex fixed left-0 top-0 h-full w-20 flex-col items-center py-6 gap-2 bg-base-100 border-r border-base-200 z-40">
        <div class="w-10 h-10 rounded-xl bg-gradient-to-br from-primary to-secondary flex items-center justify-center text-white font-bold mb-6">
          C
        </div>
        <nav class="flex flex-col gap-1 flex-1">
          <.link navigate={~p"/dashboard"} class={"btn btn-ghost btn-square tooltip tooltip-right #{if @active_nav == :home, do: "bg-primary/10"}"} data-tip="Home">
            <.icon name={if @active_nav == :home, do: "hero-home-solid", else: "hero-home"} class={"size-5 #{if @active_nav == :home, do: "text-primary"}"} />
          </.link>
          <.link navigate={~p"/chores"} class={"btn btn-ghost btn-square tooltip tooltip-right #{if @active_nav == :quests, do: "bg-primary/10"}"} data-tip="Quests">
            <.icon name={if @active_nav == :quests, do: "hero-clipboard-document-list-solid", else: "hero-clipboard-document-list"} class={"size-5 #{if @active_nav == :quests, do: "text-primary"}"} />
          </.link>
          <.link navigate={~p"/rewards"} class={"btn btn-ghost btn-square tooltip tooltip-right #{if @active_nav == :rewards, do: "bg-primary/10"}"} data-tip="Rewards">
            <.icon name={if @active_nav == :rewards, do: "hero-gift-solid", else: "hero-gift"} class={"size-5 #{if @active_nav == :rewards, do: "text-primary"}"} />
          </.link>
          <.link navigate={~p"/wallet"} class={"btn btn-ghost btn-square tooltip tooltip-right #{if @active_nav == :wallet, do: "bg-primary/10"}"} data-tip="Wallet">
            <.icon name={if @active_nav == :wallet, do: "hero-wallet-solid", else: "hero-wallet"} class={"size-5 #{if @active_nav == :wallet, do: "text-primary"}"} />
          </.link>
          <.link navigate={~p"/calendar"} class={"btn btn-ghost btn-square tooltip tooltip-right #{if @active_nav == :calendar, do: "bg-primary/10"}"} data-tip="Calendar">
            <.icon name={if @active_nav == :calendar, do: "hero-calendar-solid", else: "hero-calendar"} class={"size-5 #{if @active_nav == :calendar, do: "text-primary"}"} />
          </.link>
        </nav>
        <.link navigate={~p"/users/settings"} class="btn btn-ghost btn-square tooltip tooltip-right" data-tip="Settings">
          <.icon name="hero-cog-6-tooth" class="size-5" />
        </.link>
      </aside>
    </div>
    """
  end

  defp calculate_level(points), do: max(1, div(points, 100) + 1)
  defp calculate_xp(points), do: rem(points, 100)

  defp nav_class(active_nav, nav_item) do
    if active_nav == nav_item do
      "active text-primary"
    else
      "text-base-content/60"
    end
  end
end
