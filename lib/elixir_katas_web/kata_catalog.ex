defmodule ElixirKatasWeb.KataCatalog do
  @moduledoc """
  One flat list of every kata across the four tracks, keyed by slug.

  Slugs are unique across tracks, so a slug alone identifies a kata. Embedders
  such as SkillzEngine refer to katas by slug: they read the list from
  `GET /kata-catalog.json`, deep-link with `?se_kata=<slug>` and navigate an
  embedded page with the `NAVIGATE_TO_KATA` message (see
  `docs/skillzengine_embedded_mode.md`).
  """

  @tracks [
    %{
      key: "elixir",
      name: "Core Elixir",
      data: ElixirKatasWeb.ElixirKataData,
      prefix: "/elixir-katas"
    },
    %{
      key: "phoenix",
      name: "Phoenix Web",
      data: ElixirKatasWeb.PhoenixKataData,
      prefix: "/phoenix-katas"
    },
    %{
      key: "phoenix_api",
      name: "Phoenix API",
      data: ElixirKatasWeb.PhoenixApiKataData,
      prefix: "/phoenix-api-katas"
    },
    %{
      key: "liveview",
      name: "LiveView",
      data: ElixirKatasWeb.LiveviewKataData,
      prefix: "/liveview-katas"
    }
  ]

  @doc "The tracks, in display order, without their katas."
  def tracks do
    Enum.map(@tracks, &Map.take(&1, [:key, :name, :prefix]))
  end

  @doc "Every kata, in track and section order."
  def all do
    for track <- @tracks,
        section <- track.data.sections(),
        kata <- section.katas do
      %{
        id: kata.slug,
        num: kata.num,
        title: kata.label,
        description: Map.get(kata, :description),
        track: track.key,
        track_name: track.name,
        section: section.title,
        path: "#{track.prefix}/#{kata.slug}"
      }
    end
  end

  @doc "The kata with this slug, or nil."
  def find(slug) when is_binary(slug), do: Enum.find(all(), &(&1.id == slug))
  def find(_), do: nil
end
