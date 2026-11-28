defmodule PhoenixmazeWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :phoenixmaze

  @session_options [
    store: :cookie,
    key: "_phoenixmaze_key",
    signing_salt: "6lGTtFZZ",
    same_site: "Lax"
  ]

  # Vercel rewrites can't proxy WebSockets, so when the game is opened
  # through the portfolio domain the client falls back to long-polling.
  socket "/maze/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]],
    longpoll: [connect_info: [session: @session_options]]

  plug Plug.Static,
    at: "/",
    from: :phoenixmaze,
    gzip: not code_reloading?,
    only: PhoenixmazeWeb.static_paths()

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug PhoenixmazeWeb.Router
end
