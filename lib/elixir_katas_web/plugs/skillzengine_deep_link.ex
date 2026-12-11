defmodule ElixirKatasWeb.Plugs.SkillzEngineDeepLink do
  @moduledoc """
  Opens the kata an embedder asked for.

  SkillzEngine loads the iframe at its configured kata app URL (usually `/`)
  with `?se_kata=<slug>&se_path=...`. When the request is not already for
  that kata's page, redirect there and keep the query string, so the
  bridge hook still sees the `se_*` parameters. An unknown slug is ignored.
  """
  import Plug.Conn

  alias ElixirKatasWeb.KataCatalog

  def init(opts), do: opts

  def call(%Plug.Conn{method: "GET", query_params: %{"se_kata" => slug}} = conn, _opts) do
    case KataCatalog.find(slug) do
      %{path: path} when path != conn.request_path ->
        conn
        |> Phoenix.Controller.redirect(to: path <> "?" <> conn.query_string)
        |> halt()

      _ ->
        conn
    end
  end

  def call(conn, _opts), do: conn
end
