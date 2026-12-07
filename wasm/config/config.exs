import Config

# Kata examples use Logger, ExUnit assertions, Mix.env/0 and :crypto.
config :popcorn,
  extra_apps: [:logger, :ex_unit, :mix, :crypto],
  runtime_variant: :crypto
