defmodule ElixirKatasWeb.KataCatalogController do
  use ElixirKatasWeb, :controller

  alias ElixirKatasWeb.KataCatalog

  @doc """
  `GET /kata-catalog.json`: every kata with its title, track, section and
  path, for embedders that build their own navigation (SkillzEngine).
  """
  def index(conn, _params) do
    json(conn, %{version: 1, tracks: KataCatalog.tracks(), katas: KataCatalog.all()})
  end
end
