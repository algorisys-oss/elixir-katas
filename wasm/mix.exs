defmodule KatasWasm.MixProject do
  use Mix.Project

  # Runs inside the browser on Popcorn (BEAM compiled to WebAssembly).
  # Popcorn packages with the host's OTP, which must match its runtime (OTP 29),
  # so this project has its own toolchain in .tool-versions. The main app
  # only serves the built files from priv/static/assets/popcorn/.
  def project do
    [
      app: :katas_wasm,
      version: "0.1.0",
      elixir: "~> 1.19",
      # ElixirKatas.EvalCore is shared with the main app's server fallback.
      elixirc_paths: ["lib", Path.expand("../lib/elixir_katas/eval_core", __DIR__)],
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: [
        build: ["deps.get", "compile", &npm_install/1, &build_js/1]
      ]
    ]
  end

  def application do
    [extra_applications: [], mod: {KatasWasm.Application, []}]
  end

  defp deps do
    [{:popcorn, "~> 1.0"}]
  end

  defp npm_install(_) do
    unless File.dir?("assets/node_modules") do
      {_, 0} = System.cmd("npm", ["install"], cd: "assets", into: IO.stream())
    end
  end

  defp build_js(_) do
    {_, 0} = System.cmd("node", ["build.mjs"], cd: "assets", into: IO.stream())
  end
end
