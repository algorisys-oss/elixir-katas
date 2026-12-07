defmodule KatasWasm.Evaluator do
  @moduledoc """
  Evaluates kata code inside the browser's Wasm VM.

  JS calls it with `popcorn.call("kata_eval", ["eval", code, opts])`, where
  `opts` is the JSON form of `ElixirKatas.EvalCore.run/2` options. The reply
  is `ElixirKatas.EvalCore`'s map, which Popcorn hands to JS as an object.
  Each evaluation runs in its own process, so a crash or an endless loop
  does not take this server down.
  """
  use GenServer

  alias ElixirKatas.EvalCore

  @name :kata_eval

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: @name)

  @impl GenServer
  def init(nil), do: {:ok, nil}

  @impl GenServer
  def handle_call(["eval", code, opts], _from, state) when is_binary(code) do
    {:reply, EvalCore.run(code, EvalCore.opts_from_json(opts)), state}
  end

  def handle_call(["eval", code], from, state), do: handle_call(["eval", code, %{}], from, state)

  def handle_call(other, _from, state) do
    {:reply,
     %{
       ok: false,
       value: "unknown request: #{inspect(other)}",
       error: "request",
       parts: [],
       bindings: [],
       output: ""
     }, state}
  end
end
