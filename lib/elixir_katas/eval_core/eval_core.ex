defmodule ElixirKatas.EvalCore do
  @moduledoc """
  Evaluates a string of Elixir code and describes the result as plain data.

  This module is compiled into two places:

    * the browser runtime in `wasm/` (Popcorn, BEAM in WebAssembly), where
      kata code normally runs, and
    * this app, for the server fallback in `ElixirKatasWeb.BrowserEval`.

  So it must only use the Elixir standard library.

  Each evaluation runs in its own process with a time limit, and anything it
  prints is captured. The reply is a map of strings, booleans and lists, so
  it can travel to JavaScript and back to the LiveView unchanged:

    * `ok` - whether evaluation finished without an error
    * `value` - `inspect/2` of the result, or the error message
    * `error` - the exception module (`"MatchError"`), `"throw"`, `"exit"`
      or `"timeout"`, or `nil` when `ok` is true
    * `parts` - `inspect/2` of each element when the result is a tuple
    * `bindings` - `[name, inspected value]` pairs, when asked for
    * `output` - what the code printed
  """

  @timeout_ms 3_000
  @inspect_keys [:pretty, :limit, :width, :printable_limit, :charlists]

  @type reply :: %{
          ok: boolean(),
          value: String.t(),
          error: String.t() | nil,
          parts: [String.t()],
          bindings: [[String.t()]],
          output: String.t()
        }

  @doc """
  Runs `code`.

  ## Options

    * `:inspect` - options for `inspect/2` (`:pretty`, `:limit`, `:width`,
      `:printable_limit`, `:charlists`). Others are ignored.
    * `:bindings` - also return the variables the code binds. Default `false`.
    * `:timeout` - in milliseconds. Default #{@timeout_ms}.
  """
  @spec run(String.t(), keyword()) :: reply()
  def run(code, opts \\ []) when is_binary(code) do
    timeout = Keyword.get(opts, :timeout, @timeout_ms)
    task = Task.async(fn -> eval(code, opts) end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, reply} -> reply
      {:exit, reason} -> failure("exit", "evaluation crashed: #{Exception.format_exit(reason)}", "")
      nil -> failure("timeout", "evaluation timed out after #{timeout} ms", "")
    end
  end

  @doc """
  Turns options that arrived as JSON (string keys) into `run/2` options,
  keeping only the ones `run/2` knows.
  """
  @spec opts_from_json(map() | nil) :: keyword()
  def opts_from_json(json) when is_map(json) do
    inspect_opts =
      case json["inspect"] do
        %{} = map ->
          for key <- @inspect_keys, Map.has_key?(map, Atom.to_string(key)),
              do: {key, inspect_value(key, map[Atom.to_string(key)])}

        _ ->
          []
      end

    [inspect: inspect_opts, bindings: json["bindings"] == true]
  end

  def opts_from_json(_), do: []

  @doc "The inverse of `opts_from_json/1`, used when sending options to the browser."
  @spec opts_to_json(keyword()) :: map()
  def opts_to_json(opts) do
    inspect_opts =
      for {key, value} <- Keyword.get(opts, :inspect, []), key in @inspect_keys,
          into: %{},
          do: {Atom.to_string(key), json_value(value)}

    %{"inspect" => inspect_opts, "bindings" => Keyword.get(opts, :bindings, false)}
  end

  defp json_value(value) when is_boolean(value) or is_nil(value), do: value
  defp json_value(value) when is_atom(value), do: Atom.to_string(value)
  defp json_value(value), do: value

  defp inspect_value(:charlists, value) when value in ["as_lists", "as_charlists"],
    do: String.to_existing_atom(value)

  defp inspect_value(:charlists, _), do: :infer
  defp inspect_value(:pretty, value), do: value == true
  defp inspect_value(_key, value) when is_integer(value) and value > 0, do: value
  defp inspect_value(_key, _value), do: :infinity

  defp eval(code, opts) do
    {:ok, io} = StringIO.open("")
    Process.group_leader(self(), io)
    inspect_opts = Keyword.get(opts, :inspect, [])

    try do
      {result, bindings} = Code.eval_string(code)

      %{
        ok: true,
        value: inspect(result, inspect_opts),
        error: nil,
        parts: parts(result, inspect_opts),
        bindings: if(opts[:bindings], do: bindings(bindings, inspect_opts), else: []),
        output: output(io)
      }
    rescue
      e -> failure(inspect(e.__struct__), Exception.message(e), output(io))
    catch
      kind, reason -> failure(Atom.to_string(kind), Exception.format_banner(kind, reason), output(io))
    end
  end

  defp parts(result, inspect_opts) when is_tuple(result),
    do: result |> Tuple.to_list() |> Enum.map(&inspect(&1, inspect_opts))

  defp parts(_result, _inspect_opts), do: []

  defp bindings(bindings, inspect_opts) do
    for {name, value} <- bindings, is_atom(name) do
      [Atom.to_string(name), inspect(value, inspect_opts)]
    end
  end

  defp output(io), do: io |> StringIO.contents() |> elem(1)

  defp failure(error, message, output),
    do: %{ok: false, value: message, error: error, parts: [], bindings: [], output: output}
end
