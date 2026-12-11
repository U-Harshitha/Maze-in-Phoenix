// The home page's little map: the wizard walks the BFS route to the Cup,
// pauses, and starts again. Entirely in the browser, so an idle home page
// sends nothing to the server.
import {drawStep} from "./pilot"

const STEP_MS = 420

export const Demo = {
  mounted() {
    this.route = this.el.dataset.route.split(",").map(Number)
    this.cols = +this.el.dataset.cols
    this.mover = this.el.querySelector("[data-follow]")
    this.flip = this.el.querySelector(".wiz-flip")
    this.trail = this.el.querySelector(".trail")
    this.cup = this.el.querySelector(".cup")
    this.reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.start()
  },

  destroyed() { clearTimeout(this.timer) },

  start() {
    this.i = 0
    this.trail.replaceChildren()
    this.cup.classList.remove("open")
    this.place(this.route[0])
    // with reduced motion, show the finished walk and stay still
    if (this.reduced) return this.finish()
    this.timer = setTimeout(() => this.tick(), STEP_MS)
  },

  tick() {
    if (document.hidden) { this.timer = setTimeout(() => this.tick(), 1000); return }
    const from = this.route[this.i], to = this.route[this.i + 1]
    if (to === undefined) {
      this.cup.classList.add("open")
      this.timer = setTimeout(() => this.start(), 1800)
      return
    }
    const d = to - from, dir = d === 1 ? "right" : d === -1 ? "left" : d > 0 ? "down" : "up"
    if (dir === "left" || dir === "right") this.flip.classList.toggle("face-left", dir === "left")
    drawStep(this.trail, this.cols, from, dir, 16)
    this.place(to)
    this.i += 1
    this.timer = setTimeout(() => this.tick(), STEP_MS)
  },

  finish() {
    this.place(this.route[this.route.length - 1])
    this.cup.classList.add("open")
  },

  place(id) {
    this.mover.style.transform = `translate(${(id % this.cols) + 0.5}px, ${Math.floor(id / this.cols) + 0.5}px)`
  }
}
