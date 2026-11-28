defmodule PhoenixmazeWeb.LibraryLive do
  @moduledoc """
  The Library: pick an algorithm, watch it work, read how it works.

  The algorithms run here on the server (in Elixir) and record every step.
  The recording is pushed to the browser, where the `Viz` hook replays it on
  a canvas with play / pause / step / speed controls.
  """
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.{Maze, Spellbook}
  alias Phoenixmaze.Maze.{Generators, Solvers}

  @sizes [8, 12, 16, 20, 24]

  def mount(params, _session, socket) do
    gen =
      (params["algo"] && Spellbook.lookup(:generator, params["algo"])) ||
        Spellbook.generator(:backtracker)

    solver = params["solver"] && Spellbook.lookup(:solver, params["solver"])

    socket =
      assign(socket,
        page: :library,
        page_title: "The Library",
        generators: Spellbook.generators(),
        solvers: Spellbook.solvers(),
        concepts: Spellbook.concepts(),
        sizes: @sizes,
        size: 16,
        gen: gen,
        solver: solver || Spellbook.solver(:bfs),
        focus: if(solver, do: :solver, else: :generator),
        maze: nil,
        analysis: nil,
        solve_stats: nil,
        compare: nil
      )

    socket = if connected?(socket), do: generate(socket, solver && true), else: socket
    {:ok, socket}
  end

  def handle_event("pick_gen", %{"id" => id}, socket) do
    case Spellbook.lookup(:generator, id) do
      nil -> {:noreply, socket}
      gen -> {:noreply, socket |> assign(gen: gen, focus: :generator) |> generate()}
    end
  end

  def handle_event("pick_solver", %{"id" => id}, socket) do
    case Spellbook.lookup(:solver, id) do
      nil -> {:noreply, socket}
      solver -> {:noreply, socket |> assign(solver: solver, focus: :solver) |> solve()}
    end
  end

  def handle_event("regen", _params, socket),
    do: {:noreply, socket |> assign(focus: :generator) |> generate()}

  def handle_event("solve", _params, socket),
    do: {:noreply, socket |> assign(focus: :solver) |> solve()}

  def handle_event("size", %{"size" => size}, socket) do
    size = String.to_integer(size)
    size = if size in @sizes, do: size, else: 16
    {:noreply, socket |> assign(size: size, compare: nil) |> generate()}
  end

  def handle_event("compare", _params, socket),
    do: {:noreply, assign(socket, compare: compare(socket.assigns.maze))}

  def handle_event("focus", %{"to" => to}, socket) when to in ~w(generator solver) do
    {:noreply, assign(socket, focus: String.to_existing_atom(to))}
  end

  # Generate a maze and send its construction replay to the browser.
  # With `and_solve`, immediately follow it with the current solver.
  defp generate(socket, and_solve \\ false) do
    %{gen: gen, size: size} = socket.assigns
    {maze, replay} = Generators.generate(gen.id, size, size)

    socket =
      socket
      |> assign(maze: maze, analysis: Maze.analyse(maze), solve_stats: nil)
      |> push_event("viz:load", %{
        mode: "generate",
        rows: size,
        cols: size,
        initial: replay.initial,
        frames: replay.frames,
        speed: default_speed(gen.id)
      })

    if and_solve, do: solve(socket), else: socket
  end

  defp solve(%{assigns: %{maze: nil}} = socket), do: socket

  defp solve(socket) do
    %{maze: maze, solver: solver} = socket.assigns
    result = Solvers.solve(solver.id, maze)

    socket
    |> assign(
      solve_stats: %{
        name: solver.name,
        explored: result.explored,
        explored_pct: round(result.explored * 100 / Maze.size(maze)),
        path: length(result.path),
        steps: result.steps
      }
    )
    |> push_event("viz:load", %{
      mode: "solve",
      rows: maze.rows,
      cols: maze.cols,
      walls: wall_masks(maze),
      frames: result.frames,
      speed: 5
    })
  end

  # Long random walks are tedious at normal speed; start those faster.
  defp default_speed(id) when id in [:aldous_broder, :wilson, :origin_shift], do: 8
  defp default_speed(_), do: 5

  # Per-cell bitmask of standing walls: 1 north, 2 east, 4 south, 8 west.
  defp wall_masks(maze) do
    for id <- Maze.cells(maze) do
      [{:up, 1}, {:right, 2}, {:down, 4}, {:left, 8}]
      |> Enum.reduce(0, fn {dir, bit}, acc ->
        if Maze.move(maze, id, dir) == id, do: acc + bit, else: acc
      end)
    end
  end

  defp compare(maze) do
    gens =
      for g <- Spellbook.generators() do
        runs = for _ <- 1..3, do: Generators.maze(g.id, 20, 20) |> Maze.analyse()
        avg = fn key -> round(Enum.sum(Enum.map(runs, & &1[key])) / length(runs)) end

        %{
          id: g.id,
          name: g.name,
          dead_ends: avg.(:dead_end_pct),
          junctions: avg.(:junction_pct),
          straight: avg.(:straightness_pct),
          solution: avg.(:solution_pct)
        }
      end

    solvers =
      for s <- Spellbook.solvers() do
        r = Solvers.solve(s.id, maze)
        %{id: s.id, name: s.name, explored: r.explored, steps: r.steps, path: length(r.path)}
      end

    %{
      generators: gens,
      solvers: solvers,
      max_explored: Enum.max(Enum.map(solvers, & &1.explored))
    }
  end

  def render(assigns) do
    assigns =
      assign(
        assigns,
        :page_algo,
        if(assigns.focus == :solver, do: assigns.solver, else: assigns.gen)
      )

    ~H"""
    <section class="section-head">
      <h1>The Library</h1>
      <p class="lede">
        A maze is a graph, and building or solving one is a graph algorithm. Pick one below to watch it
        run step by step, then set a solver loose on the maze it made.
      </p>
    </section>

    <section class="concepts">
      <details :for={{c, i} <- Enum.with_index(@concepts)} class="concept card" open={i == 0}>
        <summary>{c.title}</summary>
        <p>{c.body}</p>
      </details>
    </section>

    <section class="library">
      <aside class="shelf card">
        <p class="label">Building a maze</p>
        <div class="shelf-list">
          <button
            :for={g <- @generators}
            class={["shelf-item", @gen.id == g.id && @focus == :generator && "chosen"]}
            phx-click="pick_gen"
            phx-value-id={g.id}
          >
            <strong>{g.name}</strong><small>{g.title}</small>
          </button>
        </div>

        <p class="label">Solving a maze</p>
        <div class="shelf-list">
          <button
            :for={s <- @solvers}
            class={["shelf-item", @solver.id == s.id && @focus == :solver && "chosen"]}
            phx-click="pick_solver"
            phx-value-id={s.id}
          >
            <strong>{s.name}</strong><small>{s.title}</small>
          </button>
        </div>
      </aside>

      <div class="stage">
        <div class="card stage-card">
          <div class="stage-top">
            <form phx-change="size" class="inline-form">
              <label>
                Size
                <select name="size" class="select select-sm">
                  <option :for={s <- @sizes} value={s} selected={s == @size}>{s}×{s}</option>
                </select>
              </label>
            </form>
            <button class="btn btn-ghost btn-sm" phx-click="regen">New maze</button>
            <button class="btn btn-primary btn-sm" phx-click="solve">
              Solve with {@solver.name}
            </button>
          </div>

          <div id="viz" phx-hook="Viz" phx-update="ignore" class="viz">
            <div class="viz-frame"><canvas class="viz-canvas" width="640" height="640"></canvas></div>
            <div class="viz-controls">
              <button type="button" data-act="restart" title="Restart" aria-label="Restart">
                <.icon name="restart" />
              </button>
              <button type="button" data-act="toggle" class="viz-play" aria-label="Play or pause">
                <.icon name="pause" class="i-pause" /><.icon name="play" class="i-play" />
              </button>
              <button type="button" data-act="step" title="One step" aria-label="Step forward">
                <.icon name="step" />
              </button>
              <button type="button" data-act="end" title="Skip to the end" aria-label="Skip to end">
                <.icon name="end" />
              </button>
              <label class="viz-speed">
                Speed <input type="range" min="1" max="10" value="5" data-act="speed" />
              </label>
              <span class="viz-progress">—</span>
            </div>
          </div>

          <div class="legend">
            <.legend_item :for={{k, label} <- @page_algo.legend} state={k} label={label} />
          </div>
        </div>

        <div class="stats-row">
          <div :if={@analysis} class="card stat-card">
            <h4>Maze anatomy <small>({@gen.name})</small></h4>
            <dl class="mini-stats">
              <div>
                <dt>Dead ends</dt>
                <dd>{@analysis.dead_ends} <small>({@analysis.dead_end_pct}%)</small></dd>
              </div>
              <div>
                <dt>Junctions</dt>
                <dd>{@analysis.junctions} <small>({@analysis.junction_pct}%)</small></dd>
              </div>
              <div>
                <dt>Straight corridors</dt>
                <dd>{@analysis.straightness_pct}%</dd>
              </div>
              <div>
                <dt>Solution length</dt>
                <dd>{@analysis.solution_length} <small>cells ({@analysis.solution_pct}%)</small></dd>
              </div>
            </dl>
          </div>
          <div :if={@solve_stats} class="card stat-card">
            <h4>Solver report <small>({@solve_stats.name})</small></h4>
            <dl class="mini-stats">
              <div>
                <dt>Cells explored</dt>
                <dd>{@solve_stats.explored} <small>({@solve_stats.explored_pct}%)</small></dd>
              </div>
              <div>
                <dt>Steps taken</dt>
                <dd>{@solve_stats.steps}</dd>
              </div>
              <div>
                <dt>Path found</dt>
                <dd>{@solve_stats.path} cells</dd>
              </div>
            </dl>
          </div>
        </div>
      </div>

      <article class="page-card card">
        <div class="page-tabs">
          <button class={@focus == :generator && "on"} phx-click="focus" phx-value-to="generator">
            {@gen.name}
          </button>
          <button class={@focus == :solver && "on"} phx-click="focus" phx-value-to="solver">
            {@solver.name}
          </button>
        </div>
        <p class="family">{@page_algo.family}</p>
        <h2>{@page_algo.name}</h2>
        <p class="aka">“{@page_algo.title}”</p>
        <p>{@page_algo.summary}</p>

        <h4>How it works</h4>
        <ol class="steps">
          <li :for={s <- @page_algo.steps}>{s}</li>
        </ol>

        <h4>Pseudocode</h4>
        <pre class="pseudo"><code>{@page_algo.pseudo}</code></pre>

        <div class="facts">
          <div><span>Time</span><strong>{@page_algo.time}</strong></div>
          <div><span>Memory</span><strong>{@page_algo.space}</strong></div>
        </div>

        <h4>Character</h4>
        <p>{@page_algo.texture}</p>
        <p class="fact">{@page_algo.fact}</p>

        <a
          :if={@focus == :generator}
          class="btn btn-primary btn-sm"
          href={~p"/maze/play?algo=#{@gen.id}"}
        >
          Play a maze made by this spell →
        </a>
      </article>
    </section>

    <section class="card compare">
      <div class="compare-head">
        <div>
          <h2>The Great Comparison</h2>
          <p class="muted">
            Generators are compared over three random 20×20 mazes each; solvers race on the maze shown above.
          </p>
        </div>
        <button class="btn btn-primary" phx-click="compare">
          {if @compare, do: "Run again", else: "Run the comparison"}
        </button>
      </div>

      <div :if={@compare} class="compare-grid">
        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Generator</th>
                <th>Dead ends</th>
                <th>Junctions</th>
                <th>Straight</th>
                <th>Solution</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={g <- @compare.generators} class={g.id == @gen.id && "hl"}>
                <td>{g.name}</td>
                <td><.bar value={g.dead_ends} />{g.dead_ends}%</td>
                <td><.bar value={g.junctions} />{g.junctions}%</td>
                <td><.bar value={g.straight} />{g.straight}%</td>
                <td><.bar value={g.solution} />{g.solution}%</td>
              </tr>
            </tbody>
          </table>
        </div>
        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Solver</th>
                <th>Cells explored</th>
                <th>Steps</th>
                <th>Path</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={s <- @compare.solvers} class={s.id == @solver.id && "hl"}>
                <td>{s.name}</td>
                <td>
                  <.bar value={round(s.explored * 100 / max(@compare.max_explored, 1))} />{s.explored}
                </td>
                <td>{s.steps}</td>
                <td>{s.path}</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p class="muted small">
          Notice how the backtracker and hunt-and-kill have the fewest dead ends (long rivers), binary tree and
          sidewinder are the straightest, and every solver finds the same path — because in a perfect maze there is only one.
        </p>
      </div>
    </section>
    """
  end

  attr :value, :integer, required: true

  defp bar(assigns) do
    ~H"""
    <i class="bar" style={"--w: #{min(@value, 100)}%"}></i>
    """
  end
end
