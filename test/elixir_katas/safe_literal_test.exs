defmodule ElixirKatas.SafeLiteralTest do
  use ExUnit.Case, async: true

  alias ElixirKatas.SafeLiteral

  doctest SafeLiteral

  test "reads literal values" do
    assert SafeLiteral.parse("[1, -2, 3.5, \"a\", :ok]") == {:ok, [1, -2, 3.5, "a", :ok]}
    assert SafeLiteral.parse("{1, {2, 3}, {}}") == {:ok, {1, {2, 3}, {}}}
    assert SafeLiteral.parse(~S(%{"name" => "Ada", ok: [a: 1]})) == {:ok, %{"name" => "Ada", ok: [a: 1]}}
    assert SafeLiteral.parse("1..10//2") == {:ok, 1..10//2}
    assert SafeLiteral.parse("5..1") == {:ok, 5..1//-1}
  end

  test "refuses code" do
    for input <- ["File.cwd!()", "x", "fn -> 1 end", "1 + 1", ~S|"#{System.halt()}"|, "<<1>>", "&IO.puts/1"] do
      assert {:error, _} = SafeLiteral.parse(input), "accepted #{input}"
    end
  end

  test "refuses new atoms and huge ranges" do
    assert {:error, message} = SafeLiteral.parse(":atom_nobody_defines_#{System.unique_integer([:positive])}")
    assert message =~ "new atoms are not allowed"
    assert {:error, "ranges are limited to 10000 elements"} = SafeLiteral.parse("1..100000000")
  end

  test "calls trusted functions with literal arguments" do
    assert SafeLiteral.call("fn a, b -> a + b end", "1, 2") == {:ok, 3}
    assert SafeLiteral.call("&Enum.sum/1", "[1, 2, 3]") == {:ok, 6}
    assert {:error, "expected 1 argument(s), got 2"} = SafeLiteral.call("&Enum.sum/1", "1, 2")
    assert {:error, _} = SafeLiteral.call("&Enum.sum/1", "File.ls!()")
  end
end
