defmodule Phoenixmaze.Maze.OriginShift do
  @moduledoc """
  The *origin shift* algorithm (popularised by CaptainLuma, 2024).

  A perfect maze is stored as a rooted tree: every cell points to a neighbour
  (`next`), and following the arrows from any cell leads to the single cell
  that points nowhere — the *origin*. One step of the algorithm:

    1. make the origin point to a random neighbour `n`
    2. make `n` point nowhere — `n` is the new origin

  Each step removes one passage and adds another, and the result is **always
  still a perfect maze**. That makes it ideal for mazes that shift while
  you are inside them, which is exactly how the Shifting Maze mode works.
  """

  alias Phoenixmaze.Maze

  defstruct maze: nil, next: %{}, origin: 0

  @doc "The classic starting maze: every row flows right, the last column flows down."
  def initial(rows, cols) do
    m = Maze.new(rows, cols)
    last = Maze.size(m) - 1

    next =
      Map.new(Maze.cells(m), fn id ->
        {_r, c} = Maze.coords(m, id)

        cond do
          id == last -> {id, nil}
          c < cols - 1 -> {id, id + 1}
          true -> {id, id + cols}
        end
      end)

    maze = Enum.reduce(next, m, fn {a, b}, acc -> if b, do: Maze.link(acc, a, b), else: acc end)
    %__MODULE__{maze: maze, next: next, origin: last}
  end

  @doc "Wrap any perfect maze, rooting the tree at `origin`."
  def from_maze(%Maze{} = maze, origin \\ nil) do
    origin = origin || Enum.random(Maze.cells(maze))
    next = bfs_parents(maze, [origin], %{origin => nil})
    %__MODULE__{maze: maze, next: next, origin: origin}
  end

  defp bfs_parents(_maze, [], parents), do: parents

  defp bfs_parents(maze, [cur | queue], parents) do
    children = maze |> Maze.links(cur) |> Enum.reject(&Map.has_key?(parents, &1))
    parents = Enum.reduce(children, parents, &Map.put(&2, &1, cur))
    bfs_parents(maze, queue ++ children, parents)
  end

  @doc "One shift. Returns the new state and the passage `{a, b}` that was removed."
  def shift_once(%__MODULE__{maze: %Maze{rows: 1, cols: 1}} = s), do: {s, nil}

  def shift_once(%__MODULE__{maze: m, next: next, origin: o} = s) do
    n = Enum.random(Maze.neighbors(m, o))
    old = Map.fetch!(next, n)
    m = m |> Maze.unlink(n, old) |> Maze.link(o, n)
    next = next |> Map.put(o, n) |> Map.put(n, nil)
    {%{s | maze: m, next: next, origin: n}, {n, old}}
  end

  def shift(s, 0), do: s
  def shift(s, k) when k > 0, do: s |> shift_once() |> elem(0) |> shift(k - 1)
end
