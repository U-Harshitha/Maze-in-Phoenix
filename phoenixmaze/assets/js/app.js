import "phoenix_html"
import {Socket, LongPoll} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import Hooks from "./hooks"
import {store} from "./store"
import {Sfx} from "./sfx"
import "../css/app.css"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

// Vercel rewrites can't proxy WebSockets. Served through the portfolio, a
// WebSocket attempt is refused (a console error and a 1.5 s wait before
// falling back), so there we go straight to long-polling. On the Render
// host itself, or locally, we use a WebSocket and keep the fallback.
const direct = /(^|\.)onrender\.com$|^localhost$|^127\.0\.0\.1$/.test(location.hostname)

const liveSocket = new LiveSocket("/maze/live", Socket, {
  ...(direct ? {longPollFallbackMs: 1500} : {transport: LongPoll}),
  hooks: Hooks,
  // Identity lives in localStorage and is sent with every connection
  params: () => ({
    _csrf_token: csrfToken,
    wizard: store.get("pm:wizard"),
    house: store.get("pm:house"),
    avatar: store.get("pm:avatar"),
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

window.addEventListener("phx:avatar", (e) => store.set("pm:avatar", e.detail.avatar))

window.addEventListener("phx:sfx", (e) => Sfx.play(e.detail.name))

liveSocket.connect()
window.liveSocket = liveSocket
