import {store} from "./store"
import {Viz} from "./viz"
import {Pilot} from "./pilot"
import {Demo} from "./demo"

const Hooks = {Viz, Pilot, Demo}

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

export default Hooks
