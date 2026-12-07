defmodule KatasWasm.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    # Error messages are shown as plain text in the page, not a terminal.
    Application.put_env(:elixir, :ansi_enabled, false)
    # Packaged apps are not started by default; examples call Mix.env/0.
    {:ok, _} = Application.ensure_all_started(:mix)

    Supervisor.start_link([KatasWasm.Evaluator],
      strategy: :one_for_one,
      name: KatasWasm.Supervisor
    )
  end
end
