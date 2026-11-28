// Replays an algorithm trace recorded on the server (see Phoenixmaze.Maze.Trace).
// Ops: ["c", a, b] carve · ["w", a, b] wall · ["s", id, state] paint · ["r"] reset paint

const N = 1, E = 2, S = 4, W = 8
const STATES = ["blank", "done", "frontier", "current", "active", "path", "filled", "origin", "explored", "queued"]
const SPEEDS = [1, 3, 6, 12, 25, 50, 100, 220, 500, 1500] // frames per second

export const Viz = {
  mounted() {
    this.canvas = this.el.querySelector("canvas")
    this.ctx = this.canvas.getContext("2d")
    this.playBtn = this.el.querySelector(".viz-play")
    this.progress = this.el.querySelector(".viz-progress")
    this.speedInput = this.el.querySelector("[data-act=speed]")
    this.speed = 5
    this.readColors()

    this.el.addEventListener("click", (e) => {
      const act = e.target.closest("[data-act]")?.dataset.act
      if (act === "toggle") this.toggle()
      if (act === "step") { this.pause(); this.advance(1) }
      if (act === "end") { this.advance(Infinity) }
      if (act === "restart") { this.load(this.payload); }
    })
    this.speedInput.addEventListener("input", () => { this.speed = +this.speedInput.value })

    this.resize = () => this.fit()
    window.addEventListener("resize", this.resize)

    this.handleEvent("viz:load", (payload) => {
      // a solve arriving mid-construction: finish building first
      this.load(payload)
    })
  },

  destroyed() {
    window.removeEventListener("resize", this.resize)
    cancelAnimationFrame(this.raf)
  },

  readColors() {
    const css = getComputedStyle(document.documentElement)
    const v = (name) => css.getPropertyValue(name).trim()
    this.colors = STATES.map((s) => v(`--st-${s}`))
    this.stone = v("--viz-stone")
    this.wallColor = v("--viz-wall")
  },

  load(p) {
    if (!p) return
    this.payload = p
    const {rows, cols} = p
    this.rows = rows; this.cols = cols
    const n = rows * cols
    this.walls = new Uint8Array(n)
    this.paint = new Uint8Array(n)

    if (p.walls) this.walls.set(p.walls)
    else if (p.initial === "open") {
      for (let i = 0; i < n; i++) {
        const r = Math.floor(i / cols), c = i % cols
        this.walls[i] = (r === 0 ? N : 0) | (c === cols - 1 ? E : 0) | (r === rows - 1 ? S : 0) | (c === 0 ? W : 0)
      }
    } else this.walls.fill(N | E | S | W)

    this.frames = p.frames
    this.idx = 0
    this.acc = 0
    if (p.speed) { this.speed = p.speed; this.speedInput.value = p.speed }
    this.fit()
    this.play()
  },

  between(a, b) {
    const c = this.cols
    if (b === a - c) return [N, S]
    if (b === a + c) return [S, N]
    if (b === a + 1) return [E, W]
    return [W, E]
  },

  apply(op) {
    switch (op[0]) {
      case "c": { const [x, y] = this.between(op[1], op[2]); this.walls[op[1]] &= ~x; this.walls[op[2]] &= ~y; break }
      case "w": { const [x, y] = this.between(op[1], op[2]); this.walls[op[1]] |= x; this.walls[op[2]] |= y; break }
      case "s": this.paint[op[1]] = op[2]; break
      case "r": this.paint.fill(0); break
    }
  },

  advance(k) {
    if (!this.frames) return
    const end = Math.min(this.frames.length, this.idx + k)
    for (; this.idx < end; this.idx++) this.frames[this.idx].forEach((op) => this.apply(op))
    if (this.idx >= this.frames.length) this.pause()
    this.draw()
  },

  play() {
    if (this.idx >= (this.frames?.length || 0)) return this.draw()
    this.playing = true
    this.playBtn.dataset.playing = "true"
    cancelAnimationFrame(this.raf)
    let last = performance.now()
    const loop = (now) => {
      if (!this.playing) return
      this.acc += ((now - last) / 1000) * SPEEDS[this.speed - 1]
      last = now
      const k = Math.floor(this.acc)
      if (k > 0) { this.acc -= k; this.advance(k) }
      this.raf = requestAnimationFrame(loop)
    }
    this.raf = requestAnimationFrame(loop)
  },

  pause() {
    this.playing = false
    this.playBtn.dataset.playing = "false"
    cancelAnimationFrame(this.raf)
  },

  toggle() {
    if (this.playing) this.pause()
    else if (this.idx >= this.frames.length) this.load(this.payload)
    else this.play()
  },

  fit() {
    const dpr = window.devicePixelRatio || 1
    const w = this.canvas.clientWidth || 600
    const h = w * (this.rows / this.cols)
    this.canvas.width = Math.round(w * dpr)
    this.canvas.height = Math.round(h * dpr)
    this.canvas.style.height = h + "px"
    this.draw()
  },

  draw() {
    if (!this.walls) return
    const {ctx, rows, cols} = this
    const W0 = this.canvas.width, H0 = this.canvas.height
    const pad = Math.max(4, W0 * 0.012)
    const cs = Math.min((W0 - pad * 2) / cols, (H0 - pad * 2) / rows)
    ctx.clearRect(0, 0, W0, H0)

    for (let i = 0; i < rows * cols; i++) {
      const r = Math.floor(i / cols), c = i % cols
      const st = this.paint[i]
      ctx.fillStyle = st === 0 ? (this.walls[i] === 15 ? this.stone : this.colors[0]) : this.colors[st]
      ctx.fillRect(pad + c * cs, pad + r * cs, cs + 0.5, cs + 0.5)
    }

    ctx.strokeStyle = this.wallColor
    ctx.lineWidth = Math.max(1.5, cs * 0.12)
    ctx.lineCap = "round"
    ctx.beginPath()
    for (let i = 0; i < rows * cols; i++) {
      const r = Math.floor(i / cols), c = i % cols
      const x = pad + c * cs, y = pad + r * cs, m = this.walls[i]
      if (m & N) { ctx.moveTo(x, y); ctx.lineTo(x + cs, y) }
      if (m & W) { ctx.moveTo(x, y); ctx.lineTo(x, y + cs) }
      if (c === cols - 1 && m & E) { ctx.moveTo(x + cs, y); ctx.lineTo(x + cs, y + cs) }
      if (r === rows - 1 && m & S) { ctx.moveTo(x, y + cs); ctx.lineTo(x + cs, y + cs) }
    }
    ctx.stroke()

    // mark entrance & exit
    if (this.payload.mode === "solve") {
      const dot = (c, r, fill) => {
        ctx.beginPath(); ctx.arc(pad + (c + 0.5) * cs, pad + (r + 0.5) * cs, cs * 0.22, 0, 7)
        ctx.fillStyle = fill; ctx.fill(); ctx.lineWidth = Math.max(1, cs * 0.06); ctx.strokeStyle = this.wallColor; ctx.stroke()
      }
      dot(0, 0, "#ffffff")
      dot(cols - 1, rows - 1, "#f2b705")
    }

    const total = this.frames.length
    const label = this.payload.mode === "solve" ? "Solving" : "Building"
    this.progress.textContent = `${label} · step ${this.idx} / ${total}`
  }
}
