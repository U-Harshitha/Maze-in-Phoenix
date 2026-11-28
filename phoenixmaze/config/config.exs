import Config

# The whole app lives under /maze so the portfolio can proxy it 1:1:
#   https://harshitha-upadhyayula.vercel.app/maze  →  <render-app>/maze
config :phoenixmaze, PhoenixmazeWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PhoenixmazeWeb.ErrorHTML, json: PhoenixmazeWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Phoenixmaze.PubSub,
  live_view: [signing_salt: "iZ5xweXD"]

# esbuild bundles both the JS and the CSS (no Node/Tailwind toolchain needed)
config :esbuild,
  version: "0.17.11",
  phoenixmaze: [
    args:
      ~w(js/app.js --bundle --target=es2020 --outdir=../priv/static/maze/assets --external:/maze/images/*),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

config :phoenixmaze, :portfolio_url, "https://harshitha-upadhyayula.vercel.app"

import_config "#{config_env()}.exs"
