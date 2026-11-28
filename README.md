# Maze of the Phoenix

A wizarding-school maze game **and** an interactive library for learning how maze algorithms work,
built with Elixir and Phoenix LiveView.

**Play:** https://harshitha-upadhyayula.vercel.app/maze

> Fan-made and lightly inspired by the wizarding world (houses, spells, the Third Task's shifting hedges).
> Not affiliated with any official franchise.

## What's inside

### The Maze (`/maze/play`)
- **Four years of difficulty** — First Year (8×8) up to Champion (22×22).
- **Keys and the Cup** — enchanted keys hide in the maze's far dead ends; the Cup stays sealed until you have them all.
- **Enchantments** — *Darkness* (only your wand-light shows the way) and *Shifting hedges*: the maze rewires
  itself every couple of seconds using the **Origin Shift** algorithm, so it changes under your feet but is always solvable.
- **Spells** — *Point Me* reveals your next few steps, *Lumos Maxima* lights the whole route (both computed with BFS).
- **Choose the algorithm** that builds your maze, then compare your route with the optimal one when you win.
- You play as a small hand-drawn wizard (round glasses, scarf in your house colours, lit wand) who
  leaves footprints on the map behind them.
- Arrow keys / WASD / on-screen d-pad / swipe. On a phone the map and d-pad fit on one screen.

### The Library (`/maze/library`)
- **10 generators** — Recursive Backtracker, Prim's, Kruskal's, Aldous–Broder, Wilson's, Hunt-and-Kill,
  Binary Tree, Sidewinder, Recursive Division, Origin Shift.
- **5 solvers** — BFS, DFS, A*, Wall Follower, Dead-End Filling.
- Watch each one **step by step** (play / pause / single-step / speed), with a page explaining how it works,
  pseudocode, time & memory complexity, the texture of mazes it makes, and a fun fact.
- **Maze anatomy** stats (dead ends, junctions, straightness, solution length) and a **Great Comparison**
  table across all algorithms.

### O.W.L. in Mazecraft (`/maze/owl`)
An 8-question exam drawn from a pool, with explanations — graded from *Outstanding* to *Troll*.

### The House Cup (`/maze/house-cup`)
Pick a name and house on the home page. Finished mazes and exam answers earn house points;
the board and leaderboard update live for everyone (stored in ETS, reset on restart).

## How it works

| Piece | Where |
| --- | --- |
| Grid/graph model, wall rendering, maze analysis | `lib/phoenixmaze/maze.ex` |
| Generators (each records a step-by-step replay) | `lib/phoenixmaze/maze/generators.ex` |
| Solvers + BFS helpers | `lib/phoenixmaze/maze/solvers.ex` |
| Origin Shift (used for the shifting maze) | `lib/phoenixmaze/maze/origin_shift.ex` |
| Replay format | `lib/phoenixmaze/maze/trace.ex` |
| Library text, quiz questions | `lib/phoenixmaze/spellbook.ex`, `lib/phoenixmaze/quiz.ex` |
| House points (GenServer + ETS + PubSub) | `lib/phoenixmaze/scores.ex` |
| Pages | `lib/phoenixmaze_web/live/*_live.ex` |
| The wizard, footprints, key, Cup (SVG) | `lib/phoenixmaze_web/components/map_components.ex` |
| Canvas replayer, swipe, sounds | `assets/js/viz.js`, `assets/js/hooks.js`, `assets/js/sfx.js` |

Algorithms run on the server in Elixir and record every step as compact operations
(`carve`, `wall`, `paint`); the browser replays them on a canvas. The game itself is a LiveView:
moves, keys, spells and the shifting walls are all server state, rendered as SVG.

Styled to sit next to the portfolio: the same light studio, type (Bricolage Grotesque, Instrument Sans,
JetBrains Mono, Kalam) and haldi accent, with the maze drawn as ink on parchment. All drawings are original.

Everything is served under the `/maze` path, so the app can sit behind the portfolio's domain.

## Run it locally (optional)

Requires Elixir 1.15+. No database and no Node.js needed.

```bash
cd phoenixmaze
mix setup          # deps + esbuild + asset build
mix phx.server     # http://localhost:4000/maze
mix test           # engine, LiveView and full-playthrough tests
```

## Deployment

Vercel can't run Elixir/BEAM servers, so the game runs on **Render** (free plan, Docker) and the
portfolio on Vercel **proxies** `/maze` to it. Visitors only ever see the portfolio's URL.

```
browser ──► harshitha-upadhyayula.vercel.app/maze ──(Vercel rewrite)──► <render-app>.onrender.com/maze
```

### 1. Render (one-time, in the browser)

1. Sign in at https://dashboard.render.com with GitHub.
2. **New → Blueprint**, pick this repository and branch, then click **Apply**. `render.yaml` configures
   everything: the Docker build, the health check, and a generated `SECRET_KEY_BASE`.
3. Note the service URL, e.g. `https://maze-in-phoenix.onrender.com`.

### 2. Vercel (in the portfolio repository)

Add these rewrites to the portfolio's `vercel.json` (next to the `/hangman` ones), then redeploy.
Replace the host with your Render URL:

```json
{ "source": "/maze", "destination": "https://maze-in-phoenix.onrender.com/maze" },
{ "source": "/maze/:path*", "destination": "https://maze-in-phoenix.onrender.com/maze/:path*" }
```

Link to it with a normal link (`<a href="/maze">`), not client-side routing.

> Vercel rewrites don't proxy WebSockets, so through the portfolio domain LiveView falls back to
> HTTP long-polling after 1.5 s. The CI browser test blocks WebSockets to check exactly that path.

### 3. Optional: keep it warm

Free Render services sleep after 15 idle minutes. Set the repository variable `MAZE_URL` to your Render
URL (GitHub → Settings → Secrets and variables → Actions → Variables) and the `Keep warm` workflow
pings it every 10 minutes.

### Environment variables

| Variable | Default | Purpose |
| --- | --- | --- |
| `SECRET_KEY_BASE` | *(required)* | Signs cookies/sessions. Render generates it. |
| `CHECK_ORIGINS` | `//harshitha-upadhyayula.vercel.app` | Extra origins allowed to connect (comma separated) |
| `PORTFOLIO_URL` | `https://harshitha-upadhyayula.vercel.app` | Target of the "← portfolio" link |
| `PHX_HOST` | Render's hostname | Public host of the server itself |
| `BIND_IPV6` | `false` | Bind `::` instead of `0.0.0.0` |
