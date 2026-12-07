defmodule ElixirKatasWeb.BrowserEval do
  @moduledoc """
  Runs kata code in the visitor's browser instead of on the server.

  The browser runtime is Popcorn (the BEAM compiled to WebAssembly), built
  from `wasm/` into `priv/static/assets/popcorn/`. The `PopcornEval` hook
  (`assets/js/hooks/popcorn_eval.js`) boots it and evaluates code with
  `ElixirKatas.EvalCore`, the same module the server fallback uses.

  ## Using it in a kata (a LiveComponent)

      alias ElixirKatasWeb.BrowserEval

      def update(assigns, socket) do
        socket = socket |> assign(assigns) |> BrowserEval.init()
        ...
      end

      # in render/1, inside the root element:
      <BrowserEval.runtime_badge eval={@eval} />

      # first handle_event clause:
      def handle_event("eval:" <> _ = event, params, socket),
        do: BrowserEval.handle_event(event, params, socket)

      # evaluate, then put the formatted result in an assign:
      socket = BrowserEval.eval_into(socket, :sandbox_result, code)

      # or handle the reply yourself:
      socket = BrowserEval.eval(socket, code, fn socket, reply -> ... end)

  Results arrive asynchronously when the code runs in the browser, so
  `eval/4` and `eval_into/4` return the socket at once and update it later.
  Replies from the browser are untrusted: they are reduced to strings and
  lists before a callback sees them, and callbacks must treat them as data.

  ## Server fallback

  The browser runtime needs a cross-origin isolated page (see the router).
  When the hook reports that it cannot boot, code can run on the server with
  `ElixirKatas.EvalCore` instead, which applies the same time limit but no
  other sandboxing. A client can claim the runtime is unavailable, so the
  fallback is a server code-execution path for anyone who can open a kata.
  It is off unless configured; config/dev.exs turns it on:

      config :elixir_katas, :server_eval_fallback, true

  With it off, code that cannot run in the browser does not run at all.
  """
  use Phoenix.Component

  alias ElixirKatas.EvalCore

  @hook_id "kata-eval-runtime"
  @max_string 100_000
  @default_inspect [pretty: true, limit: 50]

  @doc "Adds the `:eval` assign. Call it from the component's `update/2`."
  def init(socket) do
    assign_new(socket, :eval, fn -> %{runtime: :loading, note: nil, pending: %{}} end)
  end

  @doc """
  Evaluates `code` and calls `on_result.(socket, reply)` with an
  `ElixirKatas.EvalCore` reply. Takes `ElixirKatas.EvalCore.run/2` options;
  `:inspect` defaults to `#{inspect(@default_inspect)}`.
  """
  def eval(socket, code, on_result, opts \\ []) when is_function(on_result, 2) do
    socket = init(socket)
    opts = Keyword.put_new(opts, :inspect, @default_inspect)

    case socket.assigns.eval.runtime do
      :browser -> socket |> enqueue(code, opts, on_result) |> send_pending()
      :loading -> enqueue(socket, code, opts, on_result)
      :server -> on_result.(socket, EvalCore.run(code, opts))
      :unavailable -> on_result.(socket, unavailable_reply())
    end
  end

  @doc """
  Evaluates `code` and assigns the result to `key` as

      %{ok: true, input: code, output: "inspected value"}
      %{ok: false, input: code, output: "Error: message"}

  ## Options

    * `:input_key` - key for the code (default `:input`; some katas use `:code`)
    * `:output_key` - key for the output (default `:output`)
    * `:error_prefix` - put before error messages (default `"Error: "`)
    * `:skip_blank` - assign `nil` and skip evaluation when `code` is blank
    * `:inspect` - `inspect/2` options (default `#{inspect(@default_inspect)}`)
  """
  def eval_into(socket, key, code, opts \\ []) do
    {format, opts} = Keyword.split(opts, [:input_key, :output_key, :error_prefix, :skip_blank])
    input_key = Keyword.get(format, :input_key, :input)
    output_key = Keyword.get(format, :output_key, :output)
    prefix = Keyword.get(format, :error_prefix, "Error: ")

    if format[:skip_blank] && String.trim(code) == "" do
      assign(socket, key, nil)
    else
      eval(
        socket,
        code,
        fn socket, reply ->
          output = if reply.ok, do: reply.value, else: prefix <> reply.value
          assign(socket, key, %{:ok => reply.ok, input_key => code, output_key => output})
        end,
        opts
      )
    end
  end

  @doc """
  Reads a reply whose code returned `{clause_id, value}`, as the clause
  testers build it (`case ... do pattern -> {0, body} ... end`).

  Returns `{:ok, clause_id, inspected_value}` when `clause_id` is an integer
  in `0..clause_count - 1`, or `{:error, message}`.
  """
  def clause_result(%{ok: false, value: message}, _clause_count), do: {:error, message}

  def clause_result(%{parts: [id, value]} = reply, clause_count) do
    case Integer.parse(id) do
      {clause_id, ""} when clause_id >= 0 and clause_id < clause_count -> {:ok, clause_id, value}
      _ -> {:error, "unexpected result: #{reply.value}"}
    end
  end

  def clause_result(reply, _clause_count), do: {:error, "unexpected result: #{reply.value}"}

  @doc "Handles the `eval:*` events the `PopcornEval` hook sends."
  def handle_event("eval:status", %{"status" => "ready"} = params, socket) do
    socket = init(socket)
    note = "Code runs in your browser (WebAssembly). Runtime booted in #{to_int(params["boot_ms"])} ms."

    {:noreply,
     socket
     |> update(:eval, &%{&1 | runtime: :browser, note: note})
     |> send_pending()}
  end

  def handle_event("eval:status", params, socket) do
    socket = init(socket)
    reason = params |> Map.get("reason") |> to_str() |> String.slice(0, 200)
    runtime = if server_fallback?(), do: :server, else: :unavailable
    note = "Browser runtime unavailable: #{reason}"

    socket = update(socket, :eval, &%{&1 | runtime: runtime, note: note})
    {:noreply, run_pending_elsewhere(socket)}
  end

  def handle_event("eval:result", %{"ref" => ref} = params, socket) do
    socket = init(socket)

    case Map.pop(socket.assigns.eval.pending, ref) do
      {%{sent: true, on_result: on_result}, pending} ->
        socket = update(socket, :eval, &%{&1 | pending: pending})
        {:noreply, on_result.(socket, reply_from_client(params))}

      _unknown_or_stale ->
        {:noreply, socket}
    end
  end

  def handle_event("eval:" <> _, _params, socket), do: {:noreply, socket}

  @doc """
  The hook element plus a badge saying where code runs. Place it once
  inside the kata's root element.
  """
  attr :eval, :map, required: true

  def runtime_badge(assigns) do
    assigns = assign(assigns, :busy, Enum.any?(assigns.eval.pending, fn {_, p} -> p.sent end))

    ~H"""
    <div class="flex justify-end">
      <div id={hook_id()} phx-hook="PopcornEval" phx-update="ignore" class="hidden"></div>
      <span class={["badge badge-sm gap-1", badge_class(@eval.runtime)]} title={@eval.note}>
        <span :if={@busy} class="loading loading-spinner loading-xs"></span>
        {label(@eval.runtime, @busy)}
      </span>
    </div>
    """
  end

  def hook_id, do: @hook_id

  defp label(:browser, true), do: "Running in your browser..."
  defp label(:browser, false), do: "Runs in your browser"
  defp label(:server, _), do: "Runs on server"
  defp label(:unavailable, _), do: "Code runner unavailable"
  defp label(:loading, _), do: "Loading code runner..."

  defp badge_class(:browser), do: "badge-success"
  defp badge_class(:server), do: "badge-warning"
  defp badge_class(:unavailable), do: "badge-error"
  defp badge_class(:loading), do: "badge-ghost"

  defp enqueue(socket, code, opts, on_result) do
    ref = Integer.to_string(System.unique_integer([:positive]))
    entry = %{code: code, opts: opts, on_result: on_result, sent: false}
    update(socket, :eval, fn eval -> %{eval | pending: Map.put(eval.pending, ref, entry)} end)
  end

  # Sends every queued request to the browser.
  defp send_pending(socket) do
    unsent = for {ref, %{sent: false} = entry} <- socket.assigns.eval.pending, do: {ref, entry}

    Enum.reduce(unsent, socket, fn {ref, entry}, socket ->
      socket
      |> Phoenix.LiveView.push_event("kata_eval:run", %{
        target: @hook_id,
        ref: ref,
        code: entry.code,
        opts: EvalCore.opts_to_json(entry.opts)
      })
      |> update(:eval, fn eval -> put_in(eval.pending[ref].sent, true) end)
    end)
  end

  # The browser runtime failed: answer queued requests from the server, or
  # with an error when the fallback is off.
  defp run_pending_elsewhere(socket) do
    pending = socket.assigns.eval.pending
    socket = update(socket, :eval, &%{&1 | pending: %{}})

    Enum.reduce(pending, socket, fn {_ref, entry}, socket ->
      reply = if server_fallback?(), do: EvalCore.run(entry.code, entry.opts), else: unavailable_reply()
      entry.on_result.(socket, reply)
    end)
  end

  defp server_fallback?, do: Application.get_env(:elixir_katas, :server_eval_fallback, false)

  defp unavailable_reply do
    %{
      ok: false,
      value: "this page cannot run code: the browser runtime did not start",
      error: "unavailable",
      parts: [],
      bindings: [],
      output: ""
    }
  end

  # Replies come from the client: keep only well-typed, size-limited fields.
  defp reply_from_client(params) do
    ok = params["ok"] == true

    %{
      ok: ok,
      value: to_str(params["value"]),
      error: if(ok, do: nil, else: to_str(params["error"] || "error")),
      parts: params |> Map.get("parts") |> list_of(&to_str/1),
      bindings:
        params
        |> Map.get("bindings")
        |> list_of(fn
          [name, value] -> [to_str(name), to_str(value)]
          _ -> nil
        end),
      output: to_str(params["output"])
    }
  end

  defp list_of(list, fun) when is_list(list),
    do: list |> Enum.take(1_000) |> Enum.map(fun) |> Enum.reject(&is_nil/1)

  defp list_of(_, _fun), do: []

  defp to_str(value) when is_binary(value), do: String.slice(value, 0, @max_string)
  defp to_str(_), do: ""

  defp to_int(value) when is_integer(value), do: value
  defp to_int(value) when is_float(value), do: round(value)
  defp to_int(_), do: 0
end
