# Elixir Katas

Interactive learning platform for Elixir, Phoenix, and LiveView built with Phoenix LiveView.

## Tech Stack

Elixir, Phoenix, LiveView, SQLite (via Ecto), Tailwind CSS, esbuild

## Kata Tracks

| Track | Data Module | Route | File Prefix | Layout | Color |
|-------|-------------|-------|-------------|--------|-------|
| Core Elixir (85) | `ElixirKataData` | `/elixir-katas` | `elixir_kata_` | `:elixir_app` | Emerald |
| Phoenix Web (55) | `PhoenixKataData` | `/phoenix-katas` | `phoenix_kata_` | `:phoenix_app` | Amber |
| Phoenix API (20) | `PhoenixApiKataData` | `/phoenix-api-katas` | `phoenix_api_kata_` | `:phoenix_api_app` | Rose |
| LiveView (119) | `LiveviewKataData` | `/liveview-katas` | `kata_` | `:app` | Indigo |

## Adding a New Kata

1. Add entry to the data module (`lib/elixir_katas_web/<track>_kata_data.ex`)
2. Create `live_component` file: `lib/elixir_katas_web/live/<prefix><id>_<slug>_live.ex`
3. Create notes file: `notes/<prefix><id>_<slug>_notes.md`

Katas are discovered dynamically via `Path.wildcard/1` — no registration needed beyond the data entry.

LiveView katas 141–153 ("Section 11: LiveView Lab") are ported from the phoenix-liveview-tutorial repo. Their notes are generated: don't edit them here. Follow `docs/liveview_lab_sync.md` and run `mix liveview_lab.sync`.

## Running Learner Code

Never call `Code.eval_string/1` on anything a learner (or a `phx-value-*` param) supplies.

- Code to run: `ElixirKatasWeb.BrowserEval` runs it in the browser on Popcorn (BEAM in WebAssembly). See its moduledoc for the three lines a kata needs.
- Data only (a list, map, range, arguments): `ElixirKatas.SafeLiteral.parse/2` or `call/3` on the server.
- `:server_eval_fallback` and `:source_editors` both allow code to run on the server. Only `config/dev.exs` turns them on; keep it that way.
- The browser runtime is built from `wasm/` (needs OTP 29, pinned in `wasm/.tool-versions`): `cd wasm && mix build`. Output goes to the gitignored `priv/static/assets/popcorn/`.

## Key Files

- `lib/elixir_katas_web/router.ex` — routes and live_sessions per track
- `lib/elixir_katas_web/components/layouts.ex` — sidebar layouts per track
- `lib/elixir_katas_web/components/kata_components.ex` — shared kata_viewer, kata_card
- `lib/elixir_katas/katas/dynamic_compiler.ex` — runtime compilation for live editing
- `lib/elixir_katas_web/kata_catalog.ex` — every kata across tracks by slug; served at `/kata-catalog.json`

## Embedded in SkillzEngine

Inside SkillzEngine's iframe the app hides its own navigation (elements marked `data-se-chrome`) and SkillzEngine drives it with `postMessage`. Mark new navigation elements `data-se-chrome`, and keep slugs unique across tracks. See `docs/skillzengine_embedded_mode.md`.

## Commands

```bash
mix setup          # Install deps + setup DB
mix phx.server     # Start dev server at localhost:4000
mix test           # Run tests
mix compile        # Check for compilation errors
```
