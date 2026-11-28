import Config

config :phoenixmaze, PhoenixmazeWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PORT") || "4000")],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "Gx+6LZMmXH8zPRgL3x9AIR0c4jmqFtHvHBeWodBzovtAc8Lvfnm+vpzhsEvqBs5e",
  watchers: [
    esbuild: {Esbuild, :install_and_run, [:phoenixmaze, ~w(--sourcemap=inline --watch)]}
  ]

config :phoenixmaze, PhoenixmazeWeb.Endpoint,
  live_reload: [
    patterns: [
      ~r"priv/static/(?!uploads/).*(js|css|png|jpeg|jpg|gif|svg)$",
      ~r"lib/phoenixmaze_web/(controllers|live|components)/.*(ex|heex)$"
    ]
  ]

config :logger, :console, format: "[$level] $message\n"
config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  debug_heex_annotations: true,
  enable_expensive_runtime_checks: true
