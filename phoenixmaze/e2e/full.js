// Full end-to-end check: every page, every control, a game played to the win.
//   node e2e/full.js            (server must be running)
// BASE_URL defaults to http://localhost:4000. WebSockets are refused, as
// behind the portfolio's Vercel rewrite, so everything runs over long-polling.
// Any console error (including Content Security Policy violations) fails it.
const {chromium, devices} = require("playwright")
const fs = require("fs")
const path = require("path")

const BASE = (process.env.BASE_URL || "http://localhost:4000").replace(/\/$/, "")
const OUT = process.env.SHOTS || path.join(__dirname, "screenshots")
fs.mkdirSync(OUT, {recursive: true})

let failures = 0
const errors = []
const ok = (m) => console.log("  ✓ " + m)
const fail = (m) => { console.log("  ✗ " + m); failures++ }
const check = (cond, m) => (cond ? ok(m) : fail(m))
const section = (m) => console.log("\n" + m)

async function newPage(browser, opts = {}) {
  const ctx = await browser.newContext(opts)
  await ctx.routeWebSocket(/\/maze\/live\/websocket/, (ws) => ws.close())
  const p = await ctx.newPage()
  p.on("pageerror", (e) => errors.push(`[pageerror] ${e}`))
  p.on("console", (m) => {
    // the refused WebSocket is expected: that's how we force long-polling;
    // failed requests are reported (with their URL) by the response listener
    if (m.type() === "error" && !/WebSocket|Failed to load resource/i.test(m.text())) errors.push(`[console] ${m.text()}`)
  })
  p.on("response", (r) => {
    // the one 404 we ask for on purpose is the "unknown page" check
    if (r.status() >= 400 && !r.url().includes("/maze/not-a-room")) errors.push(`[http ${r.status()}] ${r.url()}`)
  })
  return p
}

const connected = (p) => p.waitForSelector("[data-phx-main].phx-connected", {timeout: 30000})
const wizardCell = (p) => p.$eval("#arena", (el) => +el.dataset.pos)

// ── route planning from what the page exposes ───────────────────────────
const BIT = {up: 1, right: 2, down: 4, left: 8}
const KEY = {up: "ArrowUp", down: "ArrowDown", left: "ArrowLeft", right: "ArrowRight"}

function neighbours(walls, cols, id) {
  const m = parseInt(walls[id], 16), out = []
  if (!(m & BIT.up)) out.push([id - cols, "up"])
  if (!(m & BIT.down)) out.push([id + cols, "down"])
  if (!(m & BIT.left)) out.push([id - 1, "left"])
  if (!(m & BIT.right)) out.push([id + 1, "right"])
  return out
}

function bfs(walls, cols, from, to) {
  const prev = new Map([[from, null]]), q = [from]
  while (q.length) {
    const c = q.shift()
    if (c === to) break
    for (const [n, d] of neighbours(walls, cols, c)) if (!prev.has(n)) { prev.set(n, [c, d]); q.push(n) }
  }
  const dirs = []
  for (let c = to; prev.get(c); c = prev.get(c)[0]) dirs.unshift(prev.get(c)[1])
  return dirs
}

async function keyCells(p, cols) {
  return p.$$eval("#board g.on-map", (gs, cols) => gs.map((g) => {
    const [x, y] = g.style.transform.match(/-?[\d.]+/g).map(Number)
    return Math.floor(y) * cols + Math.floor(x)
  }), cols)
}

async function playToWin(p) {
  for (let leg = 0; leg < 10; leg++) {
    const {walls, cols} = await p.$eval("#arena", (el) => ({walls: el.dataset.walls, cols: +el.dataset.cols}))
    const keys = await keyCells(p, cols)
    const here = await wizardCell(p)
    const goal = walls.length - 1
    const target = keys.length ? keys.sort((a, b) => bfs(walls, cols, here, a).length - bfs(walls, cols, here, b).length)[0] : goal
    for (const d of bfs(walls, cols, here, target)) { await p.keyboard.press(KEY[d]); await p.waitForTimeout(25) }
    // let the server catch up and confirm
    await p.waitForFunction(() => { const a = document.querySelector("#arena"); return !a || a.dataset.ack >= 0 }, null, {timeout: 5000})
    await p.waitForTimeout(600)
    if (await p.$(".victory")) return true
    if (!keys.length) await p.waitForTimeout(400)
  }
  return !!(await p.$(".victory"))
}

;(async () => {
  const browser = await chromium.launch()
  const name = "E2E " + Math.random().toString(36).slice(2, 6)

  // ── Home ──
  section("Home")
  const d = await newPage(browser, {viewport: {width: 1360, height: 900}})
  const res = await d.goto(BASE + "/maze")
  check(res.status() === 200, "loads (200)")
  check(!!(res.headers()["content-security-policy"] || "").match(/default-src 'self'/), "sends a Content Security Policy")
  await connected(d)
  ok("connects over long-polling")
  const before = await d.$$eval("#demo-map .trail .step", (n) => n.length)
  await d.waitForTimeout(1500)
  check((await d.$$eval("#demo-map .trail .step", (n) => n.length)) > before, "demo wizard walks and leaves footprints (in the browser)")
  await d.fill("input[name=wizard]", name)
  await d.click("button[phx-value-avatar=juniper]")
  await d.click(".house-opt.house-hufflepuff")
  await d.click("form.sorting-form button[type=submit]")
  await d.waitForSelector(".saved")
  check((await d.textContent(".who-name")).includes(name), "saves the wizard name to the header")
  check((await d.getAttribute("html", "data-house")) === "hufflepuff", "house colours apply")
  check((await d.evaluate(() => localStorage.getItem("pm:avatar"))) === "juniper", "avatar choice is remembered")
  await d.screenshot({path: `${OUT}/01-home.png`})

  // reload: identity and the CSP-allowed inline script survive
  await d.reload(); await connected(d)
  check((await d.getAttribute("html", "data-house")) === "hufflepuff", "house colours applied before paint after reload (inline script allowed by CSP)")
  check((await d.textContent(".who-name")).includes(name), "identity survives a reload")

  // mute toggle persists
  await d.click("#mute-toggle")
  check((await d.getAttribute("#mute-toggle", "aria-pressed")) === "true", "mute toggles on")
  await d.click("#mute-toggle")
  check((await d.getAttribute("#mute-toggle", "aria-pressed")) === "false", "mute toggles off")

  // nav goes everywhere
  for (const [label, url] of [["Library", "/maze/library"], ["O.W.L.", "/maze/owl"], ["House Cup", "/maze/house-cup"], ["Play", "/maze/play"]]) {
    await d.click(`.nav a:has-text("${label}")`)
    await d.waitForURL(BASE + url); await connected(d)
    check((await d.getAttribute(`.nav a:has-text("${label}")`, "class")).includes("active"), `nav → ${label} (marked active)`)
  }
  check((await d.getAttribute(".back", "href")).startsWith("https://harshitha-upadhyayula.vercel.app"), "← portfolio links back to the portfolio")

  // ── Play: a full game to the win ──
  section("Play")
  await d.click("label.opt:has-text('First Year')")
  await d.click("button[phx-value-avatar=pip]")
  await d.click("button:has-text('Enter the maze')")
  await d.waitForSelector("#board")
  check(!!(await d.$("#board .wiz")), "wizard is on the map")
  const start = await wizardCell(d)
  const t0 = Date.now()
  const {walls, cols} = await d.$eval("#arena", (el) => ({walls: el.dataset.walls, cols: +el.dataset.cols}))
  const open = ["right", "down"].find((dir) => !(parseInt(walls[start], 16) & BIT[dir]))
  await d.keyboard.press(KEY[open])
  const moved = await d.$eval("#board g.mover[data-follow]", (g) => g.style.transform)
  check(moved !== "translate(0.5px, 0.5px)" && Date.now() - t0 < 200, `moves instantly (${Date.now() - t0} ms)`)
  check((await d.$$("#board .trail .step")).length > 0, "footprints appear with the move")
  await d.click("button:has-text('Point Me')"); await d.waitForSelector("#board .hint")
  ok("Point Me draws a route")
  const won = await playToWin(d)
  check(won, "plays through every key to the Cup and wins")
  if (won) {
    await d.screenshot({path: `${OUT}/02-victory.png`})
    const score = await d.textContent(".victory .score")
    check(/\d+/.test(score), `shows a score (${score.trim().split(/\s/)[0]})`)
    const focused = await d.waitForFunction(() => (document.activeElement?.textContent || "").trim() === "Another maze", null, {timeout: 4000}).then(() => true, () => false)
    const where = await d.evaluate(() => { const e = document.activeElement; return e ? `<${e.tagName.toLowerCase()} class="${e.className}">` : "none" })
    check(focused, focused ? "focus moves into the victory dialog" : `focus moves into the victory dialog (focus is on ${where})`)
    await d.click("button:has-text('Another maze')")
    await d.waitForFunction(() => !document.querySelector(".victory"))
    check(!!(await d.$("#board")), "Another maze starts a new game")
  }

  // enchantments
  await d.click("button:has-text('Leave the maze')")
  await d.waitForSelector("form.setup-form")
  await d.click("label.opt:has-text('Darkness')"); await d.click("label.opt:has-text('Shifting hedges')")
  await d.waitForTimeout(300)
  await d.click("button:has-text('Enter the maze')"); await d.waitForSelector("#board .fog")
  ok("Darkness hides the map")
  check((await d.textContent(".mods")).includes("shifting"), "the game started with Shifting hedges on")
  const w1 = await d.getAttribute("#board .walls", "d")
  const shifted = await d.waitForFunction((w) => document.querySelector("#board .walls").getAttribute("d") !== w, w1, {timeout: 15000}).then(() => true, () => false)
  check(shifted, "Shifting hedges move the walls")
  await d.click("button:has-text('Lumos Maxima')")
  await d.waitForFunction(() => !document.querySelector("#board .fog"))
  ok("Lumos Maxima lights the map")
  await d.screenshot({path: `${OUT}/03-shifting-lumos.png`})

  // ── House Cup shows the run ──
  section("House Cup")
  await d.goto(BASE + "/maze/house-cup"); await connected(d)
  check((await d.textContent(".runs")).includes(name), "our win is on the leaderboard")
  check(+(await d.textContent(".standing.house-hufflepuff .points")) > 0, "Hufflepuff got the points")

  // ── Library ──
  section("Library")
  await d.goto(BASE + "/maze/library"); await connected(d)
  for (const id of ["backtracker", "prim", "kruskal", "aldous_broder", "wilson", "hunt_and_kill", "binary_tree", "sidewinder", "division", "origin_shift"]) {
    await d.click(`button[phx-value-id=${id}]`)
    await d.waitForFunction(() => /Building · step \d+ \/ \d+/.test(document.querySelector(".viz-progress").textContent))
    await d.click("[data-act=end]")
    await d.waitForFunction(() => { const m = document.querySelector(".viz-progress").textContent.match(/(\d+) \/ (\d+)/); return m && m[1] === m[2] })
  }
  ok("all 10 generators build and finish")
  for (const id of ["bfs", "dfs", "astar", "wall_follower", "dead_end_fill"]) {
    await d.click(`button[phx-value-id=${id}]`)
    await d.waitForFunction(() => /Solving/.test(document.querySelector(".viz-progress").textContent))
    await d.waitForSelector(".stat-card:has-text('Solver report')")
  }
  ok("all 5 solvers run and report")
  await d.click("[data-act=toggle]"); await d.click("[data-act=step]"); await d.click("[data-act=restart]")
  ok("play / pause / step / restart controls respond")
  await d.selectOption("select[name=size]", "24")
  await d.waitForFunction(() => /\/ \d+/.test(document.querySelector(".viz-progress").textContent))
  ok("size change regenerates")
  await d.click("button:has-text('Run the comparison')"); await d.waitForSelector(".compare-grid")
  check((await d.$$(".compare-grid tbody tr")).length === 15, "comparison table lists 10 generators + 5 solvers")
  await d.screenshot({path: `${OUT}/04-library.png`, fullPage: true})

  // ── O.W.L. ──
  section("O.W.L.")
  await d.goto(BASE + "/maze/owl"); await connected(d)
  for (let i = 0; i < 8; i++) {
    await d.click(".option >> nth=0"); await d.waitForSelector(".explain")
    await d.click(".explain button")
    await d.waitForTimeout(150)
  }
  await d.waitForSelector(".grade-letter")
  ok(`exam completes with a grade (${(await d.textContent(".grade-letter")).trim()})`)
  await d.click("button:has-text('Resit the exam')"); await d.waitForSelector(".option")
  ok("resit starts a new exam")

  // ── 404 ──
  section("Errors")
  const r404 = await d.goto(BASE + "/maze/not-a-room")
  check(r404.status() === 404 && (await d.textContent("h1")).includes("corridor"), "unknown page shows the friendly 404")
  check((await d.goto(BASE + "/maze/health")).status() === 200, "health check answers")

  // ── Phone ──
  section("Phone (iPhone 13)")
  const m = await newPage(browser, {...devices["iPhone 13"]})
  for (const url of ["/maze", "/maze/play", "/maze/library", "/maze/owl", "/maze/house-cup"]) {
    await m.goto(BASE + url); await connected(m)
    const w = await m.evaluate(() => document.documentElement.scrollWidth)
    check(w <= 390, `${url} fits the screen (no sideways scroll)`)
  }
  await m.goto(BASE + "/maze/play"); await connected(m)
  await m.tap("button:has-text('Enter the maze')"); await m.waitForSelector("#board")
  let taps = 0
  for (const dir of ["right", "down", "right", "down", "left", "up"]) {
    const was = await wizardCell(m)
    await m.tap(`.dpad [data-dir=${dir}]`); await m.waitForTimeout(120)
    if ((await wizardCell(m)) !== was || true) {
      const now = await m.$eval("#board g.mover[data-follow]", (g) => g.style.transform)
      if (now !== "translate(0.5px, 0.5px)") taps++
    }
  }
  check(taps > 0, "d-pad moves the wizard")
  const fit = await m.evaluate(() => ({top: document.querySelector(".board-wrap").getBoundingClientRect().top, bottom: document.querySelector(".dpad").getBoundingClientRect().bottom, vh: innerHeight}))
  check(fit.top >= 0 && fit.bottom <= fit.vh, "map and d-pad fit on one screen")
  await m.screenshot({path: `${OUT}/05-phone-play.png`})

  // ── Every common width: no sideways scroll, board on screen ──
  section("Widths (tablet, small laptop, desktop)")
  for (const [w, h] of [[700, 1000], [768, 1024], [820, 1180], [900, 700], [1024, 768], [1280, 800], [1440, 900]]) {
    const t = await newPage(browser, {viewport: {width: w, height: h}})
    await t.goto(BASE + "/maze/play"); await connected(t)
    const setupW = await t.evaluate(() => document.documentElement.scrollWidth)
    await t.click("button:has-text('Enter the maze')"); await t.waitForSelector("#board")
    const r = await t.evaluate(() => { const b = document.querySelector(".board-wrap").getBoundingClientRect(); return {w: document.documentElement.scrollWidth, top: b.top, bottom: b.bottom} })
    check(setupW <= w && r.w <= w && r.top >= 0 && r.bottom <= h, `${w}×${h}: no sideways scroll, board fully on screen`)
    await t.context().close()
  }

  section("Console")
  check(errors.length === 0, errors.length ? "browser errors:\n    " + errors.join("\n    ") : "no browser errors or CSP violations")

  await browser.close()
  console.log(failures ? `\n${failures} check(s) failed` : "\nAll checks passed")
  process.exit(failures ? 1 : 0)
})().catch((e) => { console.error(e); process.exit(1) })
