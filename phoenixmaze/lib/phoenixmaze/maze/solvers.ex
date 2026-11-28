defmodule Phoenixmaze.Maze.Solvers do
  @moduledoc """
  Maze-solving algorithms. Each one returns

      %{path: [cell_id], frames: [...], explored: n, steps: n}

  where `frames` is a replay trace (see `Phoenixmaze.Maze.Trace`) and
  `explored` counts the distinct cells the algorithm had to look at.
  Solvers go from the top-left cell to the bottom-right cell.
  """

  alias Phoenixmaze.Maze
  import Phoenixmaze.Maze.Trace

  @algorithms ~w(bfs dfs astar wall_follower dead_end_fill)a
  def algorithms, do: @algorithms

  def solve(algo, maze) when algo in @algorithms, do: apply(__MODULE__, algo, [maze])

  # ── Plain helpers used by the game ─────────────────────────────────────────

  @doc "Breadth-first distances from `from` to every reachable cell."
  def distances(maze, from), do: bfs_tree(maze, :queue.from_list([from]), %{from => 0}, :dist)

  @doc "Shortest path (list of cells, inclusive) between two cells, or [] if unreachable."
  def shortest_path(_maze, a, a), do: [a]

  def shortest_path(maze, from, to) do
    parents = bfs_tree(maze, :queue.from_list([from]), %{from => nil}, :parent)
    if Map.has_key?(parents, to), do: walk_back(parents, to, []), else: []
  end

  defp bfs_tree(maze, q, acc, kind) do
    case :queue.out(q) do
      {:empty, _} ->
        acc

      {{:value, cur}, q} ->
        fresh = maze |> Maze.links(cur) |> Enum.reject(&Map.has_key?(acc, &1))
        val = if kind == :dist, do: Map.fetch!(acc, cur) + 1, else: cur
        acc = Enum.reduce(fresh, acc, &Map.put(&2, &1, val))
        bfs_tree(maze, Enum.reduce(fresh, q, &:queue.in/2), acc, kind)
    end
  end

  defp walk_back(_parents, nil, acc), do: acc
  defp walk_back(parents, id, acc), do: walk_back(parents, Map.fetch!(parents, id), [id | acc])

  # ── Breadth-first search ───────────────────────────────────────────────────
  def bfs(maze) do
    s = Maze.start(maze)
    t = frame(new(), [reset(), paint(s, :queued)])
    bfs_loop(maze, :queue.from_list([s]), %{s => nil}, t, 0)
  end

  defp bfs_loop(maze, q, parents, t, steps) do
    {{:value, cur}, q} = :queue.out(q)
    goal = Maze.goal(maze)

    if cur == goal do
      finish_solve(maze, walk_back(parents, goal, []), t, map_size(parents), steps)
    else
      fresh = maze |> Maze.links(cur) |> Enum.reject(&Map.has_key?(parents, &1))
      parents = Enum.reduce(fresh, parents, &Map.put(&2, &1, cur))
      t = frame(t, [paint(cur, :explored) | Enum.map(fresh, &paint(&1, :queued))])
      bfs_loop(maze, Enum.reduce(fresh, q, &:queue.in/2), parents, t, steps + 1)
    end
  end

  # ── Depth-first search ─────────────────────────────────────────────────────
  def dfs(maze) do
    s = Maze.start(maze)
    dfs_loop(maze, [s], MapSet.new([s]), frame(new(), [reset(), paint(s, :current)]), 0)
  end

  defp dfs_loop(maze, [top | rest] = stack, seen, t, steps) do
    if top == Maze.goal(maze) do
      finish_solve(maze, Enum.reverse(stack), t, MapSet.size(seen), steps)
    else
      case maze |> Maze.links(top) |> Enum.reject(&MapSet.member?(seen, &1)) |> Enum.shuffle() do
        [n | _] ->
          t = frame(t, [paint(top, :active), paint(n, :current)])
          dfs_loop(maze, [n | stack], MapSet.put(seen, n), t, steps + 1)

        [] ->
          t = frame(t, [paint(top, :explored), paint(hd(rest), :current)])
          dfs_loop(maze, rest, seen, t, steps + 1)
      end
    end
  end

  # ── A* search (Manhattan-distance heuristic) ───────────────────────────────
  def astar(maze) do
    s = Maze.start(maze)
    open = :gb_sets.singleton({h(maze, s), h(maze, s), s})
    t = frame(new(), [reset(), paint(s, :queued)])
    astar_loop(maze, open, %{s => 0}, %{s => nil}, MapSet.new(), t, 0)
  end

  defp h(maze, id) do
    {r, c} = Maze.coords(maze, id)
    maze.rows - 1 - r + (maze.cols - 1 - c)
  end

  defp astar_loop(maze, open, g, parents, closed, t, steps) do
    {{_f, _h, cur}, open} = :gb_sets.take_smallest(open)
    goal = Maze.goal(maze)

    cond do
      cur == goal ->
        finish_solve(maze, walk_back(parents, goal, []), t, map_size(parents), steps)

      MapSet.member?(closed, cur) ->
        astar_loop(maze, open, g, parents, closed, t, steps)

      true ->
        closed = MapSet.put(closed, cur)
        gc = Map.fetch!(g, cur) + 1

        better =
          maze
          |> Maze.links(cur)
          |> Enum.filter(&(not MapSet.member?(closed, &1) and gc < Map.get(g, &1, :infinity)))

        {open, g, parents} =
          Enum.reduce(better, {open, g, parents}, fn n, {o, g, p} ->
            hn = h(maze, n)
            {:gb_sets.add({gc + hn, hn, n}, o), Map.put(g, n, gc), Map.put(p, n, cur)}
          end)

        t = frame(t, [paint(cur, :explored) | Enum.map(better, &paint(&1, :queued))])
        astar_loop(maze, open, g, parents, closed, t, steps + 1)
    end
  end

  # ── Wall follower (right-hand rule) ────────────────────────────────────────
  def wall_follower(maze) do
    s = Maze.start(maze)
    t = frame(new(), [reset(), paint(s, :current)])
    follow(maze, s, :down, [s], MapSet.new([s]), t, 0)
  end

  @right %{up: :right, right: :down, down: :left, left: :up}
  @left %{up: :left, left: :down, down: :right, right: :up}
  @back %{up: :down, down: :up, left: :right, right: :left}

  defp follow(maze, cur, heading, path, seen, t, steps) do
    if cur == Maze.goal(maze) do
      finish_solve(maze, Enum.reverse(path), t, MapSet.size(seen), steps)
    else
      # prefer: turn right, go straight, turn left, turn back
      dir =
        [@right[heading], heading, @left[heading], @back[heading]]
        |> Enum.find(&(Maze.move(maze, cur, &1) != cur))

      n = Maze.move(maze, cur, dir)
      # keep a loop-erased copy of the walk: stepping back onto where we came from pops it
      path =
        case path do
          [_, ^n | rest] -> [n | rest]
          _ -> [n | path]
        end

      t = frame(t, [paint(cur, :explored), paint(n, :current)])
      follow(maze, n, dir, path, MapSet.put(seen, n), t, steps + 1)
    end
  end

  # ── Dead-end filling ───────────────────────────────────────────────────────
  def dead_end_fill(maze) do
    s = Maze.start(maze)
    g = Maze.goal(maze)
    degrees = Map.new(Maze.cells(maze), &{&1, Maze.degree(maze, &1)})
    queue = for {id, 1} <- degrees, id not in [s, g], do: id
    t = frame(new(), [reset()])
    fill(maze, queue, degrees, MapSet.new(), t, 0)
  end

  defp fill(maze, [], _degrees, filled, t, steps) do
    remaining = %{maze | links: Map.drop(maze.links, MapSet.to_list(filled))}

    remaining = %{
      remaining
      | links: Map.new(remaining.links, fn {k, v} -> {k, MapSet.difference(v, filled)} end)
    }

    path = shortest_path(remaining, Maze.start(maze), Maze.goal(maze))
    finish_solve(maze, path, t, Maze.size(maze), steps)
  end

  defp fill(maze, [cell | queue], degrees, filled, t, steps) do
    filled = MapSet.put(filled, cell)
    s = Maze.start(maze)
    g = Maze.goal(maze)

    {degrees, newly} =
      maze
      |> Maze.links(cell)
      |> Enum.reject(&MapSet.member?(filled, &1))
      |> Enum.reduce({degrees, []}, fn n, {d, acc} ->
        d = Map.update!(d, n, &(&1 - 1))
        if d[n] == 1 and n not in [s, g], do: {d, [n | acc]}, else: {d, acc}
      end)

    fill(maze, newly ++ queue, degrees, filled, frame(t, [paint(cell, :filled)]), steps + 1)
  end

  # ── Shared ending: animate the found path ──────────────────────────────────
  defp finish_solve(_maze, path, t, explored, steps) do
    t = Enum.reduce(path, t, fn id, t -> frame(t, [paint(id, :solution)]) end)
    %{path: path, frames: finish(t), explored: explored, steps: steps}
  end
end
