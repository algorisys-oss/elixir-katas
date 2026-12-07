// PopcornEval: runs kata code in the browser instead of on the server.
// Server side: ElixirKatasWeb.BrowserEval, which renders the hook element.
//
// The Elixir VM (Popcorn, BEAM compiled to WebAssembly) is built from
// wasm/ into /assets/popcorn/ and loaded only on pages that use this hook.
//
// Protocol with the LiveComponent that owns the hook element:
//   hook   -> server  "eval:status"     {status: "ready" | "unavailable", reason?, boot_ms?}
//   server -> hook    "kata_eval:run"   {target, ref, code, opts}   (push_event)
//   hook   -> server  "eval:result"     {ref, ok, value, error, parts, bindings, output}
//
// Popcorn needs SharedArrayBuffer, so the page must be cross-origin isolated
// (COOP/COEP headers, and an isolated parent when framed). When it is not,
// or the runtime fails to boot, the hook reports "unavailable".

const RUNTIME_URL = "/assets/popcorn/popcorn_eval.js"

let runtime = null

function loadRuntime() {
  // Kept out of the main bundle: the URL is resolved at runtime.
  runtime ??= import(`${RUNTIME_URL}`).then(async (mod) => {
    await mod.boot()
    return mod
  })
  runtime.catch(() => { runtime = null })
  return runtime
}

export const PopcornEval = {
  mounted() {
    this.handleEvent("kata_eval:run", ({ target, ref, code, opts }) => {
      if (target !== this.el.id) return
      this.evaluate(ref, code, opts)
    })

    if (!window.crossOriginIsolated) {
      this.report("unavailable", "the page is not cross-origin isolated")
      return
    }

    const started = performance.now()
    loadRuntime()
      .then(() => this.report("ready", null, Math.round(performance.now() - started)))
      .catch((error) => this.report("unavailable", String(error?.message ?? error)))
  },

  async evaluate(ref, code, opts) {
    try {
      const mod = await loadRuntime()
      const result = await mod.evalElixir(code, opts ?? {})
      this.pushEventTo(this.el, "eval:result", { ref, ...result })
    } catch (error) {
      this.pushEventTo(this.el, "eval:result", {
        ref, ok: false, error: "runtime", value: `browser runtime error: ${error?.message ?? error}`,
        parts: [], bindings: [], output: "",
      })
    }
  },

  report(status, reason, boot_ms) {
    this.pushEventTo(this.el, "eval:status", { status, reason, boot_ms })
  },
}
