# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :elixir_katas, :scopes,
  user: [
    default: true,
    module: ElixirKatas.Accounts.Scope,
    assign_key: :current_scope,
    access_path: [:user, :id],
    schema_key: :user_id,
    schema_type: :id,
    schema_table: :users,
    test_data_fixture: ElixirKatas.AccountsFixtures,
    test_setup_helper: :register_and_log_in_user
  ]

config :elixir_katas,
  ecto_repos: [ElixirKatas.Repo],
  generators: [timestamp_type: :utc_datetime]

# Configures the endpoint
# Both settings below let visitors run code on the server. They are off
# here and turned on only in config/dev.exs.
#
# Who may edit kata source, which is compiled on the server.
# See ElixirKatas.Katas.can_edit_source?/1.
config :elixir_katas, :source_editors, []

# Whether learner code may run on the server when the browser runtime
# cannot start. See ElixirKatasWeb.BrowserEval.
config :elixir_katas, :server_eval_fallback, false

config :elixir_katas, ElixirKatasWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: ElixirKatasWeb.ErrorHTML, json: ElixirKatasWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: ElixirKatas.PubSub,
  live_view: [signing_salt: "OdYnvyr0"]

# Configures the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :elixir_katas, ElixirKatas.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  elixir_katas: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.7",
  elixir_katas: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configures Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
