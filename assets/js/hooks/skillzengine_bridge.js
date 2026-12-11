// Talks to SkillzEngine when a kata page is embedded in its iframe.
// Protocol: docs/skillzengine_embedded_mode.md
//
//   kata -> SkillzEngine: GET_KATA_PROGRESS, KATA_OPENED, KATA_COMPLETED
//   SkillzEngine -> kata: KATA_PROGRESS_DATA, NAVIGATE_TO_KATA
//
// Messages go only to, and are accepted only from, the SkillzEngine origin
// (the origin of `se_api`), never "*".

function stored(name) {
  const fromUrl = new URLSearchParams(window.location.search).get(name)
  if (fromUrl) return fromUrl
  try { return sessionStorage.getItem(name) } catch (_e) { return null }
}

function parentOrigin() {
  const api = stored("se_api")
  if (!api) return null
  try { return new URL(api).origin } catch (_e) { return null }
}

export const SkillzEngineBridge = {
  mounted() {
    this.embedded = window.parent && window.parent !== window
    this.origin = parentOrigin()
    this.sePath = stored("se_path")
    if (!this.embedded || !this.origin) return

    this.handleEvent("kata_completed", ({ kata_id }) => {
      this.post({ type: "KATA_COMPLETED", kataId: kata_id, pathId: this.sePath })
    })

    this.onMessage = (event) => {
      if (event.origin !== this.origin || event.source !== window.parent) return
      let data = event.data
      if (typeof data === "string") {
        try { data = JSON.parse(data) } catch (_e) { return }
      }
      if (!data || typeof data !== "object") return

      if (data.type === "KATA_PROGRESS_DATA" && Array.isArray(data.completed_katas)) {
        this.pushEvent("sync_remote_progress", { completed_katas: data.completed_katas })
      } else if (data.type === "NAVIGATE_TO_KATA" && typeof data.kataId === "string") {
        if (data.kataId !== this.el.dataset.seKata) {
          this.pushEvent("se_navigate", { kata_id: data.kataId })
        }
      }
    }
    window.addEventListener("message", this.onMessage)

    this.post({ type: "GET_KATA_PROGRESS", pathId: this.sePath })
    this.reportOpened()
  },

  updated() {
    this.reportOpened()
  },

  destroyed() {
    if (this.onMessage) window.removeEventListener("message", this.onMessage)
  },

  post(message) {
    if (this.embedded && this.origin) window.parent.postMessage(message, this.origin)
  },

  // Tells SkillzEngine which kata is showing, so its sidebar can follow
  // navigation that happened inside the iframe.
  reportOpened() {
    const kataId = this.el.dataset.seKata || null
    if (kataId === this.lastReported) return
    this.lastReported = kataId
    this.post({ type: "KATA_OPENED", kataId, pathId: this.sePath })
  },
}
