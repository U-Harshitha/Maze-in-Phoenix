defmodule PhoenixmazeWeb.Router do
  use PhoenixmazeWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PhoenixmazeWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  # Everything is served under /maze so the portfolio can proxy it as-is.
  scope "/maze", PhoenixmazeWeb do
    get "/health", HealthController, :show

    pipe_through :browser

    live_session :default, on_mount: PhoenixmazeWeb.Identity do
      live "/", HomeLive
      live "/play", PlayLive
      live "/library", LibraryLive
      live "/owl", QuizLive
      live "/house-cup", HouseCupLive
    end
  end

  # Visiting the bare host (e.g. the Render URL) lands on the game.
  get "/", PhoenixmazeWeb.HealthController, :to_game
end
