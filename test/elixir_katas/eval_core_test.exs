defmodule ElixirKatas.EvalCoreTest do
  use ExUnit.Case, async: true

  alias ElixirKatas.EvalCore

  test "returns the inspected value, tuple parts and bindings" do
    reply = EvalCore.run("x = 1\n{x, :ok}", bindings: true)
    assert %{ok: true, value: "{1, :ok}", parts: ["1", ":ok"], bindings: [["x", "1"]], error: nil} = reply
  end

  test "captures output" do
    assert %{ok: true, output: "hi\n"} = EvalCore.run(~S|IO.puts("hi")|)
  end

  test "describes errors" do
    assert %{ok: false, error: "MatchError"} = EvalCore.run("[a] = [1, 2]")
    assert %{ok: false, error: "throw", value: "** (throw) 1"} = EvalCore.run("throw 1")
  end

  test "stops code that runs too long" do
    assert %{ok: false, error: "timeout"} = EvalCore.run("Process.sleep(:infinity)", timeout: 100)
  end

  test "options survive a JSON round trip" do
    opts = [inspect: [pretty: true, limit: 30, charlists: :as_lists], bindings: true]
    json = opts |> EvalCore.opts_to_json() |> Jason.encode!() |> Jason.decode!()
    assert EvalCore.opts_from_json(json) == opts
  end
end
