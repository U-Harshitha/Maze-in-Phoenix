// Instant movement. Every move used to wait for a server round trip before
// the wizard moved, which through the portfolio (HTTP long-polling, because
// Vercel can't proxy WebSockets) felt sluggish. Now the browser moves the
// wizard straight away using the walls the server sent (one hex digit per
// cell: 1 north, 2 east, 4 south, 8 west), and tells the server. The server
// stays in charge: it re-checks each move and acknowledges its sequence
// number. Once it has caught up we take its position, so if it disagreed
// (a hedge shifted under you) the wizard simply snaps back.

const KEYS = {
  ArrowUp: "up", w: "up", W: "up", k: "up",
  ArrowDown: "down", s: "down", S: "down", j: "down",
  ArrowLeft: "left", a: "left", A: "left", h: "left",
  ArrowRight: "right", d: "right", D: "right", l: "right"
}
const BIT = {up: 1, right: 2, down: 4, left: 8}
const REPEAT_MS = 70 // a held key moves at most ~14 cells a second
const NS = "http://www.w3.org/2000/svg"
const ROT = {up: 0, right: 90, down: 180, left: -90}

// Footprints and a puff of wand-sparkle on the cell just left, drawn in
// the browser so they keep pace with the wizard. Keeps the newest `keep`
// steps, older ones fading out like old ink.
export function drawStep(layer, cols, from, dir, keep = 28) {
  const x = (from % cols) + 0.5, y = Math.floor(from / cols) + 0.5

  const prints = document.createElementNS(NS, "g")
  prints.setAttribute("class", "step")
  prints.setAttribute("transform", `translate(${x} ${y}) rotate(${ROT[dir]})`)
  prints.innerHTML = '<ellipse cx="-0.1" cy="0.08" rx="0.055" ry="0.095"/><ellipse cx="0.1" cy="-0.09" rx="0.055" ry="0.095"/>'
  layer.appendChild(prints)

  const puff = document.createElementNS(NS, "g")
  puff.setAttribute("class", "puff")
  puff.setAttribute("transform", `translate(${x} ${y})`)
  puff.innerHTML = [[-0.16, -0.1, 0.05], [0.14, 0.12, 0.04], [0.02, -0.2, 0.035], [-0.05, 0.18, 0.03]]
    .map(([cx, cy, r]) => `<circle cx="${cx}" cy="${cy}" r="${r}"/>`).join("")
  layer.appendChild(puff)
  setTimeout(() => puff.remove(), 650)

  const steps = layer.querySelectorAll(".step")
  const n = steps.length
  steps.forEach((s, i) => {
    const age = n - 1 - i
    if (age >= keep) s.remove()
    else s.setAttribute("opacity", (0.75 * (1 - age / (keep + 1))).toFixed(2))
  })
}

export const Pilot = {
  mounted() {
    this.seq = 0
    this.facing = null
    this.last = 0
    this.sync()
    requestAnimationFrame(() => this.el.scrollIntoView({block: "start", behavior: "instant"}))

    this.onKey = (e) => {
      const tag = (e.target.tagName || "").toLowerCase()
      if (tag === "input" || tag === "select" || tag === "textarea") return
      const dir = KEYS[e.key]
      if (!dir || e.metaKey || e.ctrlKey || e.altKey) return
      e.preventDefault()
      if (e.repeat && performance.now() - this.last < REPEAT_MS) return
      this.step(dir)
    }
    window.addEventListener("keydown", this.onKey)

    // d-pad: react on press, not release, so taps feel immediate
    this.el.addEventListener("pointerdown", (e) => {
      const b = e.target.closest("[data-dir]")
      if (!b) return
      e.preventDefault()
      this.step(b.dataset.dir)
    })

    // swipe on the map
    let sx = 0, sy = 0
    const board = this.el.querySelector("#board")
    board.addEventListener("touchstart", (e) => { sx = e.touches[0].clientX; sy = e.touches[0].clientY }, {passive: true})
    board.addEventListener("touchend", (e) => {
      const t = e.changedTouches[0], dx = t.clientX - sx, dy = t.clientY - sy
      if (Math.max(Math.abs(dx), Math.abs(dy)) < 18) return
      this.step(Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up"))
    })
  },

  updated() { this.sync() },

  destroyed() { window.removeEventListener("keydown", this.onKey) },

  sync() {
    const d = this.el.dataset
    this.cols = +d.cols
    this.walls = d.walls
    this.playing = d.playing === "true"
    if (d.game !== this.game) { this.game = d.game; this.seq = 0; this.facing = null }
    // trust the server once it has seen every move we sent
    if (+d.ack >= this.seq) this.pos = +d.pos
    this.paint()
  },

  step(dir) {
    if (!this.playing) return
    this.last = performance.now()
    if (dir === "left" || dir === "right") this.facing = dir
    const wall = parseInt(this.walls[this.pos], 16) & BIT[dir]
    if (wall) return this.paint()
    const c = this.cols
    this.pos += dir === "up" ? -c : dir === "down" ? c : dir === "left" ? -1 : 1
    this.seq += 1
    this.leaveTrail(this.pos - (dir === "up" ? -c : dir === "down" ? c : dir === "left" ? -1 : 1), dir)
    this.paint()
    this.pushEvent("step", {dir, seq: this.seq})
  },

  leaveTrail(from, dir) {
    const layer = this.el.querySelector("#board .trail")
    if (layer) drawStep(layer, this.cols, from, dir)
  },

  paint() {
    const r = Math.floor(this.pos / this.cols), c = this.pos % this.cols
    const t = `translate(${c + 0.5}px, ${r + 0.5}px)`
    this.el.querySelectorAll("[data-follow]").forEach((n) => { n.style.transform = t })
    if (this.facing) this.el.querySelectorAll(".wiz-flip").forEach((n) => n.classList.toggle("face-left", this.facing === "left"))
  }
}
