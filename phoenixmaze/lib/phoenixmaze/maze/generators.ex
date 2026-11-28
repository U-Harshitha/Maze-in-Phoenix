defmodule Phoenixmaze.Maze.Generators do
  @moduledoc """
  Ten classic maze-generation algorithms.

  Every generator returns `{maze, replay}` where `replay` is
  `%{initial: "walls" | "open", frames: [...]}` — the step-by-step trace the
  Library uses to animate the algorithm (see `Phoenixmaze.Maze.Trace`).
  All of them produce *perfect* mazes (spanning trees).
  """

  alias Phoenixmaze.Maze
  import Phoenixmaze.Maze.Trace

  @algorithms ~w(backtracker prim kruskal aldous_broder wilson hunt_and_kill binary_tree sidewinder division origin_shift)a

  def algorithms, do: @algorithms

  def generate(algo, rows, cols) when algo in @algorithms do
    {maze, frames} = apply(__MODULE__, algo, [rows, cols])
    initial = if algo == :division, do: "open", else: "walls"
    {maze, %{initial: initial, frames: frames}}
  end

  @doc "Generate without keeping the replay."
  def maze(algo, rows, cols), do: generate(algo, rows, cols) |> elem(0)

  # ── Recursive backtracker (randomised depth-first search) ──────────────────
  def backtracker(rows, cols) do
    m = Maze.new(rows, cols)
    start = Enum.random(Maze.cells(m))
    backtrack(m, [start], MapSet.new([start]), frame(new(), [paint(start, :current)]))
  end

  defp backtrack(m, [], _seen, t), do: {m, finish(t)}

  defp backtrack(m, [top | rest] = stack, seen, t) do
    case Enum.reject(Maze.neighbors(m, top), &MapSet.member?(seen, &1)) do
      [] ->
        t = frame(t, [paint(top, :done), rest != [] && paint(hd(rest), :current)])
        backtrack(m, rest, seen, t)

      options ->
        n = Enum.random(options)
        t = frame(t, [carve(top, n), paint(top, :active), paint(n, :current)])
        backtrack(Maze.link(m, top, n), [n | stack], MapSet.put(seen, n), t)
    end
  end

  # ── Randomised Prim's ──────────────────────────────────────────────────────
  def prim(rows, cols) do
    m = Maze.new(rows, cols)
    start = Enum.random(Maze.cells(m))
    frontier = MapSet.new(Maze.neighbors(m, start))
    t = frame(new(), [paint(start, :done) | Enum.map(frontier, &paint(&1, :frontier))])
    prim_loop(m, MapSet.new([start]), frontier, t)
  end

  defp prim_loop(m, inside, frontier, t) do
    if MapSet.size(frontier) == 0 do
      {m, finish(t)}
    else
      f = Enum.random(frontier)
      n = m |> Maze.neighbors(f) |> Enum.filter(&MapSet.member?(inside, &1)) |> Enum.random()
      inside = MapSet.put(inside, f)

      fresh =
        Maze.neighbors(m, f)
        |> Enum.reject(&(MapSet.member?(inside, &1) or MapSet.member?(frontier, &1)))

      frontier = frontier |> MapSet.delete(f) |> MapSet.union(MapSet.new(fresh))
      t = frame(t, [carve(f, n), paint(f, :done) | Enum.map(fresh, &paint(&1, :frontier))])
      prim_loop(Maze.link(m, f, n), inside, frontier, t)
    end
  end

  # ── Randomised Kruskal's (with union–find) ─────────────────────────────────
  def kruskal(rows, cols) do
    m = Maze.new(rows, cols)

    edges =
      for a <- Maze.cells(m), b <- Maze.neighbors(m, a), b > a, do: {a, b}

    sets = Map.new(Maze.cells(m), &{&1, &1})

    {m, _sets, t} =
      edges
      |> Enum.shuffle()
      |> Enum.reduce({m, sets, new()}, fn {a, b}, {m, sets, t} ->
        {ra, sets} = find(sets, a)
        {rb, sets} = find(sets, b)

        if ra == rb do
          {m, sets, t}
        else
          {Maze.link(m, a, b), Map.put(sets, ra, rb),
           frame(t, [carve(a, b), paint(a, :done), paint(b, :done)])}
        end
      end)

    {m, finish(t)}
  end

  # union–find "find" with path compression
  defp find(sets, x) do
    case Map.fetch!(sets, x) do
      ^x ->
        {x, sets}

      parent ->
        {root, sets} = find(sets, parent)
        {root, Map.put(sets, x, root)}
    end
  end

  # ── Aldous–Broder (random walk, uniform spanning tree) ─────────────────────
  def aldous_broder(rows, cols) do
    m = Maze.new(rows, cols)
    cur = Enum.random(Maze.cells(m))
    ab_walk(m, cur, MapSet.new([cur]), frame(new(), [paint(cur, :current)]))
  end

  defp ab_walk(m, cur, seen, t) do
    if MapSet.size(seen) == Maze.size(m) do
      {m, finish(frame(t, [paint(cur, :done)]))}
    else
      n = Enum.random(Maze.neighbors(m, cur))

      if MapSet.member?(seen, n) do
        ab_walk(m, n, seen, frame(t, [paint(cur, :done), paint(n, :current)]))
      else
        t = frame(t, [carve(cur, n), paint(cur, :done), paint(n, :current)])
        ab_walk(Maze.link(m, cur, n), n, MapSet.put(seen, n), t)
      end
    end
  end

  # ── Wilson's (loop-erased random walks, uniform spanning tree) ─────────────
  def wilson(rows, cols) do
    m = Maze.new(rows, cols)
    first = Enum.random(Maze.cells(m))
    t = frame(new(), [paint(first, :done)])
    wilson_next(m, MapSet.new([first]), t)
  end

  defp wilson_next(m, inside, t) do
    case Enum.reject(Maze.cells(m), &MapSet.member?(inside, &1)) do
      [] ->
        {m, finish(t)}

      outside ->
        u = Enum.random(outside)
        wilson_walk(m, inside, [u], MapSet.new([u]), frame(t, [paint(u, :active)]))
    end
  end

  defp wilson_walk(m, inside, [cur | _] = path, on_path, t) do
    n = Enum.random(Maze.neighbors(m, cur))

    cond do
      MapSet.member?(inside, n) ->
        # walk hit the maze: carve the whole loop-erased path into it
        {m, inside, t} =
          Enum.zip(path, [n | path])
          |> Enum.reduce({m, inside, t}, fn {a, b}, {m, inside, t} ->
            {Maze.link(m, a, b), MapSet.put(inside, a), frame(t, [carve(a, b), paint(a, :done)])}
          end)

        wilson_next(m, inside, t)

      MapSet.member?(on_path, n) ->
        # loop! erase everything walked since we were last at n
        {erased, [^n | _] = kept} = Enum.split_while(path, &(&1 != n))
        on_path = Enum.reduce(erased, on_path, &MapSet.delete(&2, &1))
        wilson_walk(m, inside, kept, on_path, frame(t, Enum.map(erased, &paint(&1, :blank))))

      true ->
        wilson_walk(m, inside, [n | path], MapSet.put(on_path, n), frame(t, [paint(n, :active)]))
    end
  end

  # ── Hunt-and-kill ──────────────────────────────────────────────────────────
  def hunt_and_kill(rows, cols) do
    m = Maze.new(rows, cols)
    cur = Enum.random(Maze.cells(m))
    hk_walk(m, cur, MapSet.new([cur]), frame(new(), [paint(cur, :current)]))
  end

  defp hk_walk(m, cur, seen, t) do
    case Enum.reject(Maze.neighbors(m, cur), &MapSet.member?(seen, &1)) do
      [] ->
        hk_hunt(m, cur, seen, frame(t, [paint(cur, :done)]), 0)

      options ->
        n = Enum.random(options)
        t = frame(t, [carve(cur, n), paint(cur, :done), paint(n, :current)])
        hk_walk(Maze.link(m, cur, n), n, MapSet.put(seen, n), t)
    end
  end

  # scan row by row for an unvisited cell that touches the visited region
  defp hk_hunt(m, _cur, _seen, t, row) when row >= m.rows, do: {m, finish(t)}

  defp hk_hunt(m, cur, seen, t, row) do
    row_cells = Enum.map(0..(m.cols - 1), &Maze.id(m, row, &1))

    if Enum.all?(row_cells, &MapSet.member?(seen, &1)) do
      # nothing left to find in a fully-carved row; skip it quietly
      hk_hunt(m, cur, seen, t, row + 1)
    else
      hk_scan(m, cur, seen, t, row, row_cells)
    end
  end

  defp hk_scan(m, cur, seen, t, row, row_cells) do
    restore =
      Enum.map(row_cells, &paint(&1, if(MapSet.member?(seen, &1), do: :done, else: :blank)))

    t = frame(t, Enum.map(row_cells, &paint(&1, :frontier)))

    found =
      Enum.find(row_cells, fn id ->
        not MapSet.member?(seen, id) and
          Enum.any?(Maze.neighbors(m, id), &MapSet.member?(seen, &1))
      end)

    case found do
      nil ->
        hk_hunt(m, cur, seen, frame(t, restore), row + 1)

      h ->
        n = m |> Maze.neighbors(h) |> Enum.filter(&MapSet.member?(seen, &1)) |> Enum.random()
        t = frame(t, restore ++ [carve(h, n), paint(h, :current)])
        hk_walk(Maze.link(m, h, n), h, MapSet.put(seen, h), t)
    end
  end

  # ── Binary tree ────────────────────────────────────────────────────────────
  def binary_tree(rows, cols) do
    m = Maze.new(rows, cols)

    {m, t} =
      Enum.reduce(Maze.cells(m), {m, new()}, fn id, {m, t} ->
        options = Enum.filter([Maze.step(m, id, :up), Maze.step(m, id, :right)], & &1)

        case options do
          [] ->
            {m, frame(t, [paint(id, :done)])}

          _ ->
            n = Enum.random(options)
            {Maze.link(m, id, n), frame(t, [carve(id, n), paint(id, :done)])}
        end
      end)

    {m, finish(t)}
  end

  # ── Sidewinder ─────────────────────────────────────────────────────────────
  def sidewinder(rows, cols) do
    m = Maze.new(rows, cols)

    {m, t} =
      Enum.reduce(0..(rows - 1), {m, new()}, fn r, acc ->
        {m, t, _run} =
          Enum.reduce(0..(cols - 1), Tuple.append(acc, []), fn c, {m, t, run} ->
            id = Maze.id(m, r, c)
            run = [id | run]
            close? = c == cols - 1 or (r > 0 and :rand.uniform(2) == 1)

            cond do
              close? and r > 0 ->
                member = Enum.random(run)
                north = member - cols
                ops = [carve(member, north) | Enum.map(run, &paint(&1, :done))]
                {Maze.link(m, member, north), frame(t, ops), []}

              close? ->
                {m, frame(t, Enum.map(run, &paint(&1, :done))), []}

              true ->
                {Maze.link(m, id, id + 1), frame(t, [carve(id, id + 1), paint(id, :active)]), run}
            end
          end)

        {m, t}
      end)

    {m, finish(t)}
  end

  # ── Recursive division (adds walls instead of carving) ─────────────────────
  def division(rows, cols) do
    m = Maze.open(rows, cols)
    {m, t} = divide(m, new(), 0, 0, cols, rows)
    {m, finish(t)}
  end

  defp divide(m, t, _x, _y, w, h) when w < 2 or h < 2, do: {m, t}

  defp divide(m, t, x, y, w, h) do
    horizontal? =
      cond do
        w < h -> true
        h < w -> false
        true -> :rand.uniform(2) == 1
      end

    if horizontal? do
      wy = y + :rand.uniform(h - 1) - 1
      gap = x + :rand.uniform(w) - 1
      pairs = for c <- x..(x + w - 1), c != gap, do: {Maze.id(m, wy, c), Maze.id(m, wy + 1, c)}
      {m, t} = build_walls(m, t, pairs)
      {m, t} = divide(m, t, x, y, w, wy - y + 1)
      divide(m, t, x, wy + 1, w, y + h - wy - 1)
    else
      wx = x + :rand.uniform(w - 1) - 1
      gap = y + :rand.uniform(h) - 1
      pairs = for r <- y..(y + h - 1), r != gap, do: {Maze.id(m, r, wx), Maze.id(m, r, wx + 1)}
      {m, t} = build_walls(m, t, pairs)
      {m, t} = divide(m, t, x, y, wx - x + 1, h)
      divide(m, t, wx + 1, y, x + w - wx - 1, h)
    end
  end

  defp build_walls(m, t, pairs) do
    m = Enum.reduce(pairs, m, fn {a, b}, m -> Maze.unlink(m, a, b) end)
    {m, frame(t, Enum.map(pairs, fn {a, b} -> wall(a, b) end))}
  end

  # ── Origin shift ───────────────────────────────────────────────────────────
  def origin_shift(rows, cols) do
    state = Phoenixmaze.Maze.OriginShift.initial(rows, cols)
    m = state.maze

    first =
      Enum.flat_map(state.next, fn
        {_id, nil} -> []
        {id, n} -> [carve(id, n)]
      end) ++ Enum.map(Maze.cells(m), &paint(&1, :done)) ++ [paint(state.origin, :origin)]

    iterations = rows * cols * 8

    {state, t} =
      Enum.reduce(1..iterations, {state, frame(new(), first)}, fn _, {s, t} ->
        old_origin = s.origin

        case Phoenixmaze.Maze.OriginShift.shift_once(s) do
          {s, nil} ->
            {s, t}

          {s, {a, b}} ->
            {s,
             frame(t, [
               wall(a, b),
               carve(old_origin, s.origin),
               paint(old_origin, :done),
               paint(s.origin, :origin)
             ])}
        end
      end)

    {state.maze, finish(t)}
  end
end
