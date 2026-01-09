defmodule ChorequestWeb.Router do
  use ChorequestWeb, :router

  import ChorequestWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ChorequestWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :api_authenticated do
    plug :accepts, ["json"]
    plug :fetch_session
    plug :fetch_current_scope_for_user
    plug :require_authenticated_user_api
  end

  pipeline :ical do
    plug :accepts, ["ics", "text"]
  end

  # Public routes
  scope "/", ChorequestWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  # Calendar feed routes (public with token auth)
  scope "/calendar", ChorequestWeb do
    pipe_through :ical

    get "/feed/:token", CalendarFeedController, :show
  end

  # Push notification API routes (public VAPID key)
  scope "/api/push", ChorequestWeb do
    pipe_through :api

    get "/vapid-key", PushController, :vapid_key
  end

  # Push notification API routes (authenticated)
  scope "/api/push", ChorequestWeb do
    pipe_through :api_authenticated

    post "/subscribe", PushController, :subscribe
    delete "/unsubscribe", PushController, :unsubscribe
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:chorequest, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ChorequestWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  # Routes that require authentication
  scope "/", ChorequestWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :require_authenticated_user,
      on_mount: [{ChorequestWeb.UserAuth, :require_authenticated}] do
      # User settings
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email

      # Onboarding
      live "/onboarding", Onboarding.OnboardingLive, :index

      # Dashboard
      live "/dashboard", Dashboard.DashboardLive, :index
      live "/dashboard/kid", Dashboard.KidDashboardLive, :index
      live "/dashboard/parent", Dashboard.ParentDashboardLive, :index
      live "/dashboard/child/:id", Dashboard.ChildDetailLive, :index
      live "/calendar", Calendar.CalendarLive, :index

      # Chores
      live "/chores", Chores.ChoreListLive, :index
      live "/chores/new", Chores.ChoreFormLive, :new
      live "/chores/:id/edit", Chores.ChoreFormLive, :edit

      # Rewards
      live "/rewards", Rewards.RewardListLive, :index
      live "/rewards/new", Rewards.RewardFormLive, :new
      live "/rewards/:id/edit", Rewards.RewardFormLive, :edit

      # Wallet (for kids)
      live "/wallet", Wallet.WalletLive, :index
    end

    post "/users/update-password", UserSessionController, :update_password
  end

  # Public auth routes
  scope "/", ChorequestWeb do
    pipe_through [:browser]

    live_session :current_user,
      on_mount: [{ChorequestWeb.UserAuth, :mount_current_scope}] do
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
      live "/users/log-in/:token", UserLive.Confirmation, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
