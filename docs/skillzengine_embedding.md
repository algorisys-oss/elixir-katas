# SkillzEngine: changes needed to run kata code in the iframe

Status: open. Written 2026-12-07, when learner code moved from the server to
the browser (branch `spike/popcorn-guards`).

## The problem

The Core Elixir katas (`/elixir-katas/*`) now run learner code in the browser,
on a BEAM runtime compiled to WebAssembly (Popcorn). That runtime uses
threads (`SharedArrayBuffer`), which the browser only allows on a
*cross-origin isolated* page (`window.crossOriginIsolated === true`).

A page inside an iframe is isolated only if its parent page is isolated too.
The SkillzEngine page that embeds the katas is not, so inside SkillzEngine
the kata shows **"Code runner unavailable"** and the code sandboxes do
nothing. Opened directly (not in an iframe), the katas work.

In development (`config/dev.exs`) elixir-katas falls back to running the code
on the server, so the problem does not show locally. In production that
fallback is off, because any visitor could use it to run code on the server.

## What SkillzEngine must change

1. **Isolate the page that holds the kata iframe.** Send these headers on
   that page's HTML response:

   ```
   Cross-Origin-Opener-Policy: same-origin
   Cross-Origin-Embedder-Policy: credentialless
   ```

   `require-corp` also works, but it is stricter (see step 3).

   Send them only on the kata player route if you can, not site-wide:
   - `COOP: same-origin` cuts the link between this page and any popup or
     opener on another origin. OAuth or payment popups opened from this page
     will no longer be able to talk back to it.
   - COEP blocks cross-origin resources that do not opt in. With
     `credentialless` most images, fonts and scripts still load (they are
     fetched without cookies). With `require-corp`, every cross-origin
     resource (CDN images, Google Fonts, analytics, YouTube embeds) must send
     CORS or `Cross-Origin-Resource-Policy` headers, or it fails to load.

2. **Allow isolation in the iframe.** Add the permission on the iframe tag:

   ```html
   <iframe src="https://<katas-host>/elixir-katas/..." allow="cross-origin-isolated"></iframe>
   ```

   Keep any other `allow` values already there (separate them with `;`).

3. **Check in the browser.** Open a Core Elixir kata in SkillzEngine, then
   in DevTools select the iframe's context in the console and run
   `crossOriginIsolated`. It must be `true`, and the kata's badge must say
   "Runs in your browser". If an example button still fails, look in the
   console for resources blocked by COEP (on the parent or the iframe).

## What elixir-katas must change with it

These are on this side, in `lib/elixir_katas_web/router.ex`:

- **Cross-Origin-Resource-Policy on kata pages.** The kata page is on another
  origin than SkillzEngine. If SkillzEngine uses `COEP: require-corp`, the
  iframe document must send `Cross-Origin-Resource-Policy: cross-origin`
  (add it next to the COOP/COEP headers in `put_cross_origin_isolation/2`).
  Test with `credentialless` first; add the header if the iframe is blocked.
- **Production origin in `frame-ancestors`.** The CSP allows framing only by
  `'self' http://localhost:3000`. Add the production SkillzEngine origin
  (better: read it from config/env), or the iframe is refused in production.

## Related follow-ups (not needed for isolation)

`assets/js/hooks/skillzengine_bridge.js` talks to SkillzEngine with
`postMessage`. Isolation does not break this, but:

- It sends `KATA_COMPLETED` and `GET_KATA_PROGRESS` with target origin `"*"`,
  so any page that frames the kata receives them. Use the SkillzEngine origin.
- It accepts `KATA_PROGRESS_DATA` without checking `event.origin`, so any
  page that frames the kata can set the learner's progress. Check the origin.
- SkillzEngine should check `event.origin` on messages from the iframe too.

## If isolating SkillzEngine is not possible

Open the kata in a new tab (or a top-level window) instead of an iframe.
The kata page is already isolated on its own, so code then runs in the
browser. Progress would then need another channel than `window.parent`
messages (for example the SkillzEngine API, or `window.opener` messages,
which `COOP: same-origin` on the kata page blocks).

Do **not** turn on `:server_eval_fallback` in production to work around
this: it lets any visitor run code on the server.
