defmodule ElixirKatasWeb.BrowserEvalTest do
  # Not async: some tests change the :server_eval_fallback setting.
  use ElixirKatasWeb.ConnCase

  import Phoenix.LiveViewTest

  # A Core Elixir kata with a free-form code sandbox.
  @kata "/elixir-katas/37-mapset"

  # In the browser the hook pushes to the component that owns its element;
  # LiveViewTest needs the target spelled out.
  defp runtime(view), do: with_target(view, "[data-phx-component]:has(> #kata-eval-runtime), [data-phx-component]:has(> div > #kata-eval-runtime)")

  defp run_custom(view, code),
    do: view |> element(~s(form[phx-submit="run_custom"])) |> render_submit(%{"code" => code})

  test "queues code until the browser runtime is ready, then sends it there", %{conn: conn} do
    {:ok, view, html} = live(conn, @kata)
    assert html =~ "Loading code runner"

    run_custom(view, "File.cwd!()")
    refute render(view) =~ File.cwd!()

    assert render_hook(runtime(view), "eval:status", %{"status" => "ready", "boot_ms" => 900}) =~ "in your browser"
    assert_push_event(view, "kata_eval:run", %{code: "File.cwd!()", ref: ref, target: "kata-eval-runtime"})

    html =
      render_hook(runtime(view), "eval:result", %{
        "ref" => ref,
        "ok" => true,
        "value" => ~S("/"),
        "parts" => [],
        "output" => ""
      })

    assert html =~ "&quot;/&quot;"
    refute html =~ File.cwd!()
  end

  test "ignores results it did not ask for", %{conn: conn} do
    {:ok, view, _html} = live(conn, @kata)
    render_hook(runtime(view), "eval:status", %{"status" => "ready"})

    html = render_hook(runtime(view), "eval:result", %{"ref" => "forged", "ok" => true, "value" => "FORGED"})
    refute html =~ "FORGED"
  end

  test "falls back to the server when the runtime is unavailable and the fallback is on", %{conn: conn} do
    Application.put_env(:elixir_katas, :server_eval_fallback, true)
    on_exit(fn -> Application.delete_env(:elixir_katas, :server_eval_fallback) end)

    {:ok, view, _html} = live(conn, @kata)
    render_hook(runtime(view), "eval:status", %{"status" => "unavailable", "reason" => "not isolated"})

    html = run_custom(view, "MapSet.new([1, 1, 2]) |> MapSet.size()")
    assert html =~ "Runs on server"
    assert html =~ "2"
  end

  test "by default, refuses to run code when the browser runtime is unavailable", %{conn: conn} do
    {:ok, view, _html} = live(conn, @kata)
    render_hook(runtime(view), "eval:status", %{"status" => "unavailable", "reason" => "not isolated"})

    html = run_custom(view, "File.cwd!()")
    assert html =~ "Code runner unavailable"
    assert html =~ "cannot run code"
    refute html =~ File.cwd!()
  end
end

defmodule ElixirKatasWeb.SafeLiteralKatasTest do
  use ElixirKatasWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "the recursion kata reads a list without evaluating code", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/elixir-katas/22-recursion")
    view |> element(~s([phx-click="select_example"][phx-value-id="sum"])) |> render_click()

    form = element(view, ~s(form[phx-submit="run_recursion"]))
    assert render_submit(form, %{"input" => "[1, 2, 3]"}) =~ "Max Stack Depth"

    # Code is refused: no call stack is built (the kata shows nothing for bad input).
    html = render_submit(form, %{"input" => "File.cwd!()"})
    refute html =~ "Max Stack Depth"
    refute html =~ File.cwd!()
  end
end
