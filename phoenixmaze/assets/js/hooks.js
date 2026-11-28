import {store} from "./store"
import {Viz} from "./viz"

const Hooks = {Viz}

Hooks.Mute = {
  mounted() {
    this.render()
    this.el.addEventListener("click", () => {
      store.set("pm:muted", store.get("pm:muted") === "1" ? null : "1")
      this.render()
    })
  },
  updated() { this.render() },
  render() {
    const muted = store.get("pm:muted") === "1"
    this.el.setAttribute("aria-pressed", String(muted))
    this.el.title = muted ? "Sound is off" : "Sound is on"
  }
}

// Bring the whole map into view when a game starts (matters most on phones)
Hooks.ArenaFocus = {
  mounted() {
    requestAnimationFrame(() => this.el.scrollIntoView({block: "start", behavior: "instant"}))
  }
}

// Swipe on the maze to move (touch screens)
Hooks.Swipe = {
  mounted() {
    let sx = 0, sy = 0
    this.el.addEventListener("touchstart", (e) => {
      const t = e.touches[0]; sx = t.clientX; sy = t.clientY
    }, {passive: true})
    this.el.addEventListener("touchend", (e) => {
      const t = e.changedTouches[0]
      const dx = t.clientX - sx, dy = t.clientY - sy
      if (Math.max(Math.abs(dx), Math.abs(dy)) < 18) return
      const dir = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up")
      this.pushEvent("move", {dir})
    })
  }
}

export default Hooks
