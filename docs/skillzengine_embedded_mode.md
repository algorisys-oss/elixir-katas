# Embedded mode: running inside SkillzEngine

Written 2026-12-10 (branch `feat/skillzengine-embedded-mode`).

SkillzEngine (the Algorisys assessment platform) shows katas inside an iframe
on its learning-path page. That page has its own sidebar: phases and the
katas in each. So, embedded, this app shows **only the kata**, and
SkillzEngine drives navigation. Opened directly, nothing changes: this app
stays public, with its full navigation.

The message protocol both sides implement is in SkillzEngine's
`docs/katas-integration.md`.

## When a page counts as embedded

Inside an iframe (`window.self !== window.top`) **and** `se_path` is known,
either from the URL or from `sessionStorage`, which survives navigation
inside the iframe. An inline script in `layouts/root.html.heex` checks this
before first paint and sets `<html data-se-embedded>`. CSS in the same file
then hides every element marked `data-se-chrome`:

- the root top bar (home, breadcrumb, theme toggle, login links);
- each track layout's sidebar and sidebar-toggle bar (`layouts.ex`).

A new layout or navigation element that should not show inside SkillzEngine
needs `data-se-chrome`.

## Opening a kata: `?se_kata=<slug>`

SkillzEngine loads the iframe at its configured URL (usually `/`) with
`se_kata`. `ElixirKatasWeb.Plugs.SkillzEngineDeepLink` (in the `:browser`
pipeline) redirects to that kata's page and keeps the query string. Unknown
slugs are ignored.

## Catalog: `GET /kata-catalog.json`

`ElixirKatasWeb.KataCatalog` flattens the four `*KataData` modules into one
list: id (slug), title, track, section and path. The
`KataCatalogController` serves it in the `:api` pipeline, so no session or
CSRF is involved. SkillzEngine uses it for titles and track headings. Slugs
must stay unique across all tracks, because a slug alone identifies a kata.

## Learning path template: `priv/static/learning-path-metadata.json`

SkillzEngine's admin **Autofill** reads this file to create a learning path
(name, description, phases with kata slugs). It is a template only: paths
created from it earlier don't change when it does.

Since 2026-12-11 it covers every kata in the catalog (279), in 13 phases:

| Phases | Track | Katas |
| --- | --- | --- |
| 1–5 | Core Elixir | 85 |
| 6–8 | Phoenix Web | 55 |
| 9–12 | LiveView (Phase 12: LiveView Lab, katas 141–153) | 119 |
| 13 | Phoenix API (Phase 13: Phoenix APIs) | 20 |

Phases 12 and 13 were added at the end, instead of placing Phoenix APIs after
Phoenix Web, so existing phase ids (which contain the phase number) didn't
change. When adding katas, add their slugs to a phase here too. Otherwise
SkillzEngine's admin coverage line ("Catalog: x of y katas used") shows them
as unused.

## Messages (`assets/js/hooks/skillzengine_bridge.js`)

The `SkillzEngineBridge` hook sits on each track layout's root element, which
carries `data-se-kata` (the current kata's slug).

| Direction | Message | Handling |
|---|---|---|
| out | `GET_KATA_PROGRESS` | On mount. |
| out | `KATA_OPENED { kataId }` | On mount and when `data-se-kata` changes. |
| out | `KATA_COMPLETED { kataId }` | After **Mark Complete** (`kata_completed` push event). |
| in | `KATA_PROGRESS_DATA { completed_katas }` | `sync_remote_progress` event: updates `@completed_katas`. |
| in | `NAVIGATE_TO_KATA { kataId }` | `se_navigate` event: `push_navigate` to the kata. Across live_sessions (tracks) this is a full page load. |

The two incoming events are handled for every LiveView by a `handle_event`
hook that `ElixirKatasWeb.Hooks.SkillzEngineBridge.on_mount/4` attaches.
Before, nothing handled `sync_remote_progress`.

Messages go only to the origin of `se_api` (SkillzEngine), never `"*"`.
Incoming messages are accepted only from that origin and from
`window.parent`. The hook removes its `message` listener in `destroyed()`,
because live navigation remounts it.

## Testing

There is no automated test yet. A manual check in Chrome:

1. Serve any page at `http://localhost:3000` (allowed by `frame-ancestors`).
   It should iframe
   `http://localhost:4000/?se_api=http%3A%2F%2Flocalhost%3A3000&se_token=x&se_path=p&se_kata=07-lists`.
2. Check that the iframe lands on `/elixir-katas/07-lists` with no sidebar or
   top bar, and the parent receives `GET_KATA_PROGRESS` and `KATA_OPENED`.
3. From the parent, post `{type: "NAVIGATE_TO_KATA", kataId: "02-counter"}`
   to `http://localhost:4000`. The iframe moves to
   `/liveview-katas/02-counter`, still without navigation.
4. Open `http://localhost:4000/elixir-katas/07-lists` directly. The sidebar
   and top bar are there.

## Still open

- `frame-ancestors` only allows `'self' http://localhost:3000`. It should come
  from config, so the production SkillzEngine origin can frame the katas.
- Cross-origin isolation inside the iframe (Popcorn): see
  `skillzengine_embedding.md`.
- Theme: the iframe keeps its own light/dark setting. SkillzEngine could send
  its theme.
