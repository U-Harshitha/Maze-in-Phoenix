defmodule PhoenixmazeWeb.Router do
  use PhoenixmazeWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PhoenixmazeWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :content_security_policy
  end

  # Only our own scripts (plus the one inline script, by hash), Google Fonts,
  # and connections back to this origin (the LiveView socket / long-poll).
  # Inline *styles* are allowed because the map positions pieces with them.
  defp content_security_policy(conn, _opts) do
    policy =
      Enum.join(
        [
          "default-src 'self'",
          "script-src 'self' '#{PhoenixmazeWeb.Layouts.house_script_hash()}'",
          "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
          "font-src 'self' https://fonts.gstatic.com",
          "img-src 'self' data:",
          "connect-src 'self'",
          "object-src 'none'",
          "base-uri 'self'",
          "form-action 'self'",
          "frame-ancestors 'self'"
        ],
        "; "
      )

    put_resp_header(conn, "content-security-policy", policy)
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
