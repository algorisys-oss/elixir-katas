// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix"
import { LiveSocket } from "phoenix_live_view"
import { hooks as colocatedHooks } from "phoenix-colocated/elixir_katas"
import topbar from "../vendor/topbar"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

// Hook to preserve scroll position
const ScrollPosition = {
  mounted() {
    const scrollKey = this.el.dataset.scrollKey || 'default'
    const savedPosition = sessionStorage.getItem(`scroll-${scrollKey}`)

    if (savedPosition) {
      this.el.scrollTop = parseInt(savedPosition, 10)
    }

    this.el.addEventListener('scroll', () => {
      sessionStorage.setItem(`scroll-${scrollKey}`, this.el.scrollTop)
    })
  }
}

import { InfiniteScroll } from "./hooks/infinite_scroll"
import { CursorTracker } from "./hooks/cursor_tracker"
import { InputMask } from "./hooks/input_mask"
import { ChartJS } from "./hooks/chart_hook"
import { AudioPlayer } from "./hooks/audio_player"
import { VirtualScroll } from "./hooks/virtual_scroll"
import CodeEditor from "./hooks/code_editor"
import { SkillzEngineBridge } from "./hooks/skillzengine_bridge"
import { LiveviewLabHooks } from "./hooks/liveview_lab"
import { PopcornEval } from "./hooks/popcorn_eval"

const urlParams = new URLSearchParams(window.location.search);
const se_api = urlParams.get("se_api") || sessionStorage.getItem("se_api");
const se_token = urlParams.get("se_token") || sessionStorage.getItem("se_token");
const se_path = urlParams.get("se_path") || sessionStorage.getItem("se_path");

if (urlParams.get("se_api")) sessionStorage.setItem("se_api", urlParams.get("se_api"));
if (urlParams.get("se_token")) sessionStorage.setItem("se_token", urlParams.get("se_token"));
if (urlParams.get("se_path")) sessionStorage.setItem("se_path", urlParams.get("se_path"));

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { 
    _csrf_token: csrfToken,
    se_api: se_api,
    se_token: se_token,
    se_path: se_path
  },
  hooks: { ...colocatedHooks, ScrollPosition, InfiniteScroll, CursorTracker, InputMask, ChartJS, AudioPlayer, VirtualScroll, CodeEditor, SkillzEngineBridge, PopcornEval, ...LiveviewLabHooks },
})

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" })
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({ detail: reloader }) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", e => keyDown = null)
    window.addEventListener("click", e => {
      if (keyDown === "c") {
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if (keyDown === "d") {
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

