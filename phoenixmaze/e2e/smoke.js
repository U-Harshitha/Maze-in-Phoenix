// Browser smoke test: node e2e/smoke.js  (server must be running)
// BASE_URL defaults to http://localhost:4000. WebSockets are blocked to
// mimic the portfolio's Vercel rewrite, so LiveView must work over long-polling.
const {chromium, devices} = require("playwright")
const fs = require("fs")
const path = require("path")

const BASE = (process.env.BASE_URL || "http://localhost:4000").replace(/\/$/, "")
const OUT = process.env.SHOTS || path.join(__dirname, "screenshots")
fs.mkdirSync(OUT, {recursive: true})

const errors = []
const fail = (msg) => { console.error("✗ " + msg); process.exitCode = 1 }
const ok = (msg) => console.log("✓ " + msg)

async function page(browser, opts) {
  const ctx = await browser.newContext(opts)
  // Vercel can't proxy WebSockets: refuse them so the client falls back.
  await ctx.routeWebSocket(/\/maze\/live\/websocket/, (ws) => ws.close())
  const p = await ctx.newPage()
  p.on("pageerror", (e) => errors.push(String(e)))
  p.on("console", (m) => { if (m.type() === "error" && !/WebSocket/i.test(m.text())) errors.push(m.text()) })
  return p
}

const connected = (p) => p.waitForSelector("[data-phx-main].phx-connected", {timeout: 15000})

async function wizardPos(p) {
  return p.$eval("#board g.mover[data-follow]", (el) => el.style.transform)
}

;(async () => {
  const browser = await chromium.launch()

  // ── desktop ──
  const d = await page(browser, {viewport: {width: 1360, height: 900}})
  await d.goto(BASE + "/maze"); await connected(d)
  ok("home connects over long-polling")
  await d.fill("input[name=wizard]", "Smoke Test")
  await d.click(".house-opt.house-ravenclaw")
  await d.click("button[type=submit]")
  await d.waitForSelector(".saved")
  await d.waitForTimeout(1200)
  await d.screenshot({path: `${OUT}/desktop-home.png`})

  await d.goto(BASE + "/maze/play"); await connected(d)
  await d.screenshot({path: `${OUT}/desktop-setup.png`})
  await d.click("button:has-text('Enter the maze')")
  await d.waitForSelector("#board")
  // count every press that visibly moves the wizard (a walk can end back at the start)
  let moves = 0
  for (const k of ["ArrowRight", "ArrowDown", "ArrowRight", "ArrowDown", "ArrowRight", "ArrowDown", "ArrowLeft", "ArrowUp"]) {
    const was = await wizardPos(d)
    await d.keyboard.press(k)
    if ((await wizardPos(d)) !== was) moves++
    await d.waitForTimeout(120)
  }
  moves > 0 ? ok(`the wizard moves instantly (${moves} of 8 presses got through)`) : fail("the wizard did not move")
  await d.click("button:has-text('Point Me')"); await d.waitForSelector("#board .hint")
  ok("Point Me draws a route")
  await d.waitForTimeout(300)
  await d.screenshot({path: `${OUT}/desktop-play.png`})

  await d.goto(BASE + "/maze/library"); await connected(d)
  await d.waitForTimeout(1500)
  await d.screenshot({path: `${OUT}/desktop-library.png`})
  await d.click(".shelf-item:has-text('A* Search')"); await d.waitForTimeout(2500)
  await d.waitForSelector(".stat-card:has-text('Solver report')")
  ok("library solves")

  await d.goto(BASE + "/maze/owl"); await connected(d)
  await d.click(".option >> nth=1"); await d.waitForSelector(".explain")
  await d.screenshot({path: `${OUT}/desktop-owl.png`})
  await d.goto(BASE + "/maze/house-cup"); await connected(d)
  await d.screenshot({path: `${OUT}/desktop-cup.png`})

  // ── phone ──
  const m = await page(browser, {...devices["iPhone 13"]})
  await m.goto(BASE + "/maze"); await connected(m)
  await m.screenshot({path: `${OUT}/phone-home.png`})
  await m.goto(BASE + "/maze/play"); await connected(m)
  await m.screenshot({path: `${OUT}/phone-setup.png`, fullPage: true})
  await m.tap("button:has-text('Enter the maze')"); await m.waitForSelector("#board")
  let taps = 0
  for (const dir of ["right", "down", "right", "down", "left", "up"]) {
    const was = await wizardPos(m)
    await m.tap(`.dpad .${dir}`)
    if ((await wizardPos(m)) !== was) taps++
    await m.waitForTimeout(150)
  }
  taps > 0 ? ok(`the d-pad moves the wizard (${taps} of 6 taps got through)`) : fail("the d-pad did not move")
  await m.waitForTimeout(300)
  await m.screenshot({path: `${OUT}/phone-play.png`})
  const fits = await m.evaluate(() => {
    const board = document.querySelector(".board-wrap").getBoundingClientRect()
    const pad = document.querySelector(".dpad").getBoundingClientRect()
    return {scroll: document.documentElement.scrollWidth, vw: innerWidth, boardTop: board.top, padBottom: pad.bottom, vh: innerHeight}
  })
  fits.boardTop >= 0 && fits.padBottom <= fits.vh ? ok("map and d-pad fit on one phone screen") : fail("phone game needs scrolling: " + JSON.stringify(fits))
  fits.scroll <= fits.vw ? ok("no sideways scroll on a phone") : fail(`page is ${fits.scroll}px wide on a ${fits.vw}px phone`)
  console.log("  phone layout", JSON.stringify(fits))
  await m.goto(BASE + "/maze/library"); await connected(m); await m.waitForTimeout(1200)
  await m.screenshot({path: `${OUT}/phone-library.png`})
  const lw = await m.evaluate(() => document.documentElement.scrollWidth)
  lw <= 390 ? ok("library fits a phone") : fail(`library is ${lw}px wide`)

  errors.length ? fail("browser errors: " + errors.join(" | ")) : ok("no browser errors")
  await browser.close()
})().catch((e) => { console.error(e); process.exit(1) })
