defmodule Phoenixmaze.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Phoenix.PubSub, name: Phoenixmaze.PubSub},
      # House points & leaderboard, kept in an ETS table
      Phoenixmaze.Scores,
      PhoenixmazeWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: Phoenixmaze.Supervisor)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PhoenixmazeWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
