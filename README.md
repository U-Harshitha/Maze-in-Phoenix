# 🔥 Maze of the Phoenix

A wizarding-school maze game **and** an interactive library for learning how maze algorithms work —
built with Elixir and Phoenix LiveView.

> Fan-made and lightly inspired by the wizarding world (houses, spells, the Third Task's shifting hedges).
> Not affiliated with any official franchise.

## What's inside

### 🏆 The Maze (`/play`)
- **Four years of difficulty** — First Year (8×8) up to Champion (22×22).
- **Keys and the Cup** — enchanted keys hide in the maze's far dead ends; the Cup stays sealed until you have them all.
- **Enchantments** — *Darkness* (only your wand-light shows the way) and *Shifting hedges*: the maze rewires
  itself every couple of seconds using the **Origin Shift** algorithm, so it changes under your feet but is always solvable.
- **Spells** — *Point Me* reveals your next few steps, *Lumos Maxima* lights the whole route (both computed with BFS).
- **Choose the algorithm** that builds your maze, then compare your route with the optimal one when you win.
- Arrow keys / WASD / on-screen d-pad / swipe.

### 📜 The Library (`/library`)
- **10 generators** — Recursive Backtracker, Prim's, Kruskal's, Aldous–Broder, Wilson's, Hunt-and-Kill,
  Binary Tree, Sidewinder, Recursive Division, Origin Shift.
- **5 solvers** — BFS, DFS, A*, Wall Follower, Dead-End Filling.
- Watch each one **step by step** (play / pause / single-step / speed), with a page explaining how it works,
  pseudocode, time & memory complexity, the texture of mazes it makes, and a fun fact.
- **Maze anatomy** stats (dead ends, junctions, straightness, solution length) and a **Great Comparison**
  table across all algorithms.

### 🦉 O.W.L. in Mazecraft (`/owl`)
An 8-question exam drawn from a pool, with explanations — graded from *Outstanding* to *Troll*.

### ⚜️ The House Cup (`/house-cup`)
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
| Canvas replayer, swipe, sounds | `assets/js/viz.js`, `assets/js/hooks.js`, `assets/js/sfx.js` |

Algorithms run on the server in Elixir and record every step as compact operations
(`carve`, `wall`, `paint`); the browser replays them on a canvas. The game itself is a LiveView:
moves, keys, spells and the shifting walls are all server state, rendered as SVG.

## Running it

Requires Elixir ≥ 1.15 (Erlang/OTP 25+). No database and no Node.js needed.

```bash
cd phoenixmaze
mix setup          # fetch deps + download esbuild + build assets
mix phx.server     # → http://localhost:4000
```

Run the tests (generators, solvers, origin shift, and a full scripted playthrough):

```bash
mix test
```
