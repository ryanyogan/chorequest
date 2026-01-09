defmodule Chorequest.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ChorequestWeb.Telemetry,
      Chorequest.Repo,
      {Ecto.Migrator,
       repos: Application.fetch_env!(:chorequest, :ecto_repos), skip: skip_migrations?()},
      {DNSCluster, query: Application.get_env(:chorequest, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Chorequest.PubSub},
      # Registry for FamilyServer processes
      {Registry, keys: :unique, name: Chorequest.FamilyRegistry},
      # DynamicSupervisor for FamilyServer processes
      {DynamicSupervisor, strategy: :one_for_one, name: Chorequest.FamilySupervisor},
      # Timed rewards countdown server
      Chorequest.Rewards.TimedRewardServer,
      # Start to serve requests, typically the last entry
      ChorequestWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Chorequest.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ChorequestWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  defp skip_migrations?() do
    # By default, sqlite migrations are run when using a release
    System.get_env("RELEASE_NAME") == nil
  end
end
