defmodule ElixirKatas.SafeLiteral do
  @moduledoc """
  Reads a value a learner typed, such as `[1, 2, 3]` or `%{name: "Ada"}`,
  without evaluating it as code.

  Katas that only need data from the learner use this on the server instead
  of `Code.eval_string/1`, which would run anything. Accepted: numbers
  (with a sign), strings, atoms that already exist, lists, keyword lists,
  tuples, maps and integer ranges (`1..10`, `1..10//2`). Anything else,
  including function calls, variables and string interpolation, is refused.
  """

  @max_range 10_000

  @type error :: {:error, String.t()}

  @doc """
  Parses `input` as one literal value.

      iex> ElixirKatas.SafeLiteral.parse("[1, -2, {:ok, %{a: 1..3}}]")
      {:ok, [1, -2, {:ok, %{a: 1..3}}]}

      iex> {:error, _} = ElixirKatas.SafeLiteral.parse("File.rm_rf!(\\"/\\")")

  ## Options

    * `:atoms` - atoms the input may use that nothing else in the app
      defines, such as `[:hexagon]`. Only atoms that already exist are read,
      so input cannot fill the atom table; listing atoms here creates them.
  """
  @spec parse(String.t(), keyword()) :: {:ok, term()} | error()
  def parse(input, opts \\ []) when is_binary(input) do
    _listed_atoms_exist = Keyword.get(opts, :atoms, [])

    case Code.string_to_quoted(input, existing_atoms_only: true) do
      {:ok, ast} ->
        try do
          {:ok, literal!(ast)}
        catch
          {:not_literal, message} -> {:error, message}
        end

      {:error, {_meta, message, token}} ->
        {:error, "could not read #{inspect(input)}: #{format_message(message)}#{token}"}
    end
  end

  @doc """
  Parses `input` as a comma-separated argument list, like the inside of a
  function call: `"1, [2, 3]"` gives `{:ok, [1, [2, 3]]}`.
  """
  @spec parse_args(String.t(), keyword()) :: {:ok, [term()]} | error()
  def parse_args(input, opts \\ []) when is_binary(input), do: parse("[" <> input <> "]", opts)

  @doc """
  Calls a function written by the kata (trusted code, such as
  `"fn a, b -> a + b end"`) with arguments the learner typed
  (`"1, 2"`). The arguments must be literals; see `parse/2` for `opts`.
  """
  @spec call(String.t(), String.t(), keyword()) :: {:ok, term()} | error()
  def call(trusted_fun_code, args_input, opts \\ []) do
    with {:ok, args} <- parse_args(args_input, opts) do
      {fun, _bindings} = Code.eval_string(trusted_fun_code)

      if is_function(fun, length(args)) do
        {:ok, apply(fun, args)}
      else
        {:error, "expected #{arity(fun)} argument(s), got #{length(args)}"}
      end
    end
  end

  defp arity(fun), do: fun |> Function.info(:arity) |> elem(1)

  defp literal!(value) when is_number(value) or is_atom(value) or is_binary(value), do: value
  defp literal!(list) when is_list(list), do: Enum.map(list, &literal!/1)
  defp literal!({left, right}), do: {literal!(left), literal!(right)}
  defp literal!({:{}, _meta, elements}), do: elements |> Enum.map(&literal!/1) |> List.to_tuple()
  defp literal!({:%{}, _meta, pairs}), do: Map.new(pairs, fn {k, v} -> {literal!(k), literal!(v)} end)
  defp literal!({:-, _meta, [number]}) when is_number(number), do: -number
  defp literal!({:+, _meta, [number]}) when is_number(number), do: number
  defp literal!({:.., _meta, [first, last]}), do: range!(integer!(first), integer!(last), nil)

  defp literal!({:"..//", _meta, [first, last, step]}),
    do: range!(integer!(first), integer!(last), integer!(step))

  defp literal!(ast) do
    throw({:not_literal, "only values are allowed here (numbers, strings, atoms, lists, tuples, maps, ranges), not #{Macro.to_string(ast)}"})
  end

  defp integer!(ast) do
    case literal!(ast) do
      int when is_integer(int) -> int
      other -> throw({:not_literal, "range bounds must be integers, got #{inspect(other)}"})
    end
  end

  defp range!(_first, _last, 0), do: throw({:not_literal, "a range step cannot be 0"})

  defp range!(first, last, step) do
    step = step || if(first <= last, do: 1, else: -1)
    range = Range.new(first, last, step)

    if Range.size(range) > @max_range do
      throw({:not_literal, "ranges are limited to #{@max_range} elements"})
    else
      range
    end
  end

  defp format_message({prefix, suffix}), do: "#{prefix}#{suffix}"

  defp format_message("unsafe atom does not exist: " <> _),
    do: "unknown atom or name (new atoms are not allowed here): "

  defp format_message(message), do: to_string(message)
end
