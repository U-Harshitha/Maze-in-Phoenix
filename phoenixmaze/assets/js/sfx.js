import {store} from "./store"

// Tiny synthesised sound effects (no audio files needed)
let ctx = null

function tone(freq, start, dur, type = "sine", gain = 0.08) {
  const o = ctx.createOscillator()
  const g = ctx.createGain()
  o.type = type
  o.frequency.setValueAtTime(freq, ctx.currentTime + start)
  g.gain.setValueAtTime(0, ctx.currentTime + start)
  g.gain.linearRampToValueAtTime(gain, ctx.currentTime + start + 0.02)
  g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + start + dur)
  o.connect(g).connect(ctx.destination)
  o.start(ctx.currentTime + start)
  o.stop(ctx.currentTime + start + dur + 0.05)
}

const sounds = {
  key: () => [784, 988, 1319].forEach((f, i) => tone(f, i * 0.07, 0.35, "triangle")),
  locked: () => { tone(160, 0, 0.25, "square", 0.04); tone(120, 0.12, 0.3, "square", 0.04) },
  spell: () => [1046, 1318, 1568, 2093].forEach((f, i) => tone(f, i * 0.04, 0.5, "sine", 0.05)),
  win: () => [523, 659, 784, 1046, 784, 1046].forEach((f, i) => tone(f, i * 0.11, 0.6, "triangle", 0.07))
}

export const Sfx = {
  muted() { return store.get("pm:muted") === "1" },
  play(name) {
    if (this.muted() || !sounds[name]) return
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)()
      if (ctx.state === "suspended") ctx.resume()
      sounds[name]()
    } catch (_) {}
  }
}
