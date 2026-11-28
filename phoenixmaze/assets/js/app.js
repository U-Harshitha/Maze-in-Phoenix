import "phoenix_html"
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import Hooks from "./hooks"
import {store} from "./store"
import {Sfx} from "./sfx"
import "../css/app.css"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

const liveSocket = new LiveSocket("/maze/live", Socket, {
  // Vercel rewrites can't proxy WebSockets, so through the portfolio
  // domain the socket falls back to HTTP long-polling after this delay.
  longPollFallbackMs: 1500,
  hooks: Hooks,
  // Identity lives in localStorage and is sent with every connection
  params: () => ({
    _csrf_token: csrfToken,
    wizard: store.get("pm:wizard"),
    house: store.get("pm:house"),
    muted: store.get("pm:muted") === "1"
  })
})

window.addEventListener("phx:identity", (e) => {
  const {wizard, house} = e.detail
  store.set("pm:wizard", wizard)
  store.set("pm:house", house)
  if (house) document.documentElement.dataset.house = house
  else delete document.documentElement.dataset.house
})

window.addEventListener("phx:sfx", (e) => Sfx.play(e.detail.name))

// Arrow keys should move the wizard, not scroll the page, while in the maze
window.addEventListener("keydown", (e) => {
  if (document.querySelector(".arena") && ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", " "].includes(e.key)) {
    const tag = (e.target.tagName || "").toLowerCase()
    if (tag !== "input" && tag !== "select" && tag !== "textarea") e.preventDefault()
  }
})

liveSocket.connect()
window.liveSocket = liveSocket
