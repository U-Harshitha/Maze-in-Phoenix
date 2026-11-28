defmodule Phoenixmaze.Maze do
  @moduledoc """
  A rectangular grid maze modelled as a graph.

  Every cell has an integer id (`row * cols + col`). Two cells are connected
  ("linked") when there is a passage between them, i.e. no wall. A *perfect*
  maze is one where every pair of cells is joined by exactly one path — in
  graph terms, a spanning tree of the grid.
  """

  defstruct rows: 0, cols: 0, links: %{}

  @type id :: non_neg_integer()
  @type t :: %__MODULE__{rows: pos_integer(), cols: pos_integer(), links: %{id => MapSet.t(id)}}

  @doc "A grid where every wall is standing (no passages)."
  def new(rows, cols) when is_integer(rows) and rows > 0 and is_integer(cols) and cols > 0 do
    links = Map.new(0..(rows * cols - 1), &{&1, MapSet.new()})
    %__MODULE__{rows: rows, cols: cols, links: links}
  end

  @doc "A grid with every interior wall removed."
  def open(rows, cols) do
    maze = new(rows, cols)

    Enum.reduce(cells(maze), maze, fn id, acc ->
      Enum.reduce(neighbors(acc, id), acc, &link(&2, id, &1))
    end)
  end

  def size(%__MODULE__{rows: r, cols: c}), do: r * c
  def cells(%__MODULE__{} = m), do: 0..(size(m) - 1)

  def id(%__MODULE__{cols: cols}, row, col), do: row * cols + col
  def coords(%__MODULE__{cols: cols}, id), do: {div(id, cols), rem(id, cols)}

  def start(_maze), do: 0
  def goal(maze), do: size(maze) - 1

  @doc "Grid neighbours of a cell (ignores walls)."
  def neighbors(%__MODULE__{rows: rows, cols: cols} = m, id) do
    {r, c} = coords(m, id)

    [
      r > 0 && id - cols,
      c < cols - 1 && id + 1,
      r < rows - 1 && id + cols,
      c > 0 && id - 1
    ]
    |> Enum.filter(& &1)
  end

  @doc "Cells reachable in one step from `id` (through passages)."
  def links(%__MODULE__{links: links}, id), do: Map.fetch!(links, id)

  def linked?(%__MODULE__{links: links}, a, b), do: MapSet.member?(Map.fetch!(links, a), b)

  def link(%__MODULE__{links: links} = m, a, b) do
    links = links |> Map.update!(a, &MapSet.put(&1, b)) |> Map.update!(b, &MapSet.put(&1, a))
    %{m | links: links}
  end

  def unlink(%__MODULE__{links: links} = m, a, b) do
    links =
      links |> Map.update!(a, &MapSet.delete(&1, b)) |> Map.update!(b, &MapSet.delete(&1, a))

    %{m | links: links}
  end

  def degree(maze, id), do: MapSet.size(links(maze, id))

  @doc "Direction from cell `a` to the adjacent cell `b`."
  def direction(%__MODULE__{cols: cols}, a, b) do
    cond do
      b == a - cols -> :up
      b == a + cols -> :down
      b == a + 1 -> :right
      b == a - 1 -> :left
    end
  end

  @doc "The neighbouring cell in `dir`, or nil if that is off the grid."
  def step(%__MODULE__{rows: rows, cols: cols} = m, id, dir) do
    {r, c} = coords(m, id)

    case dir do
      :up when r > 0 -> id - cols
      :down when r < rows - 1 -> id + cols
      :left when c > 0 -> id - 1
      :right when c < cols - 1 -> id + 1
      _ -> nil
    end
  end

  @doc "Try to move from `id` in `dir`; returns the new cell, or `id` if a wall blocks."
  def move(maze, id, dir) do
    case step(maze, id, dir) do
      nil -> id
      next -> if linked?(maze, id, next), do: next, else: id
    end
  end

  @doc "Per-cell bitmask of standing walls: 1 north, 2 east, 4 south, 8 west."
  def wall_masks(maze) do
    for id <- cells(maze) do
      [{:up, 1}, {:right, 2}, {:down, 4}, {:left, 8}]
      |> Enum.reduce(0, fn {dir, bit}, acc ->
        if move(maze, id, dir) == id, do: acc + bit, else: acc
      end)
    end
  end

  @doc "The wall masks as one hex digit per cell, compact enough for an HTML attribute."
  def wall_hex(maze), do: maze |> wall_masks() |> Enum.map_join(&Integer.to_string(&1, 16))

  @doc "Number of passages (edges). A perfect maze has exactly cells - 1."
  def edge_count(%__MODULE__{links: links}) do
    links |> Map.values() |> Enum.map(&MapSet.size/1) |> Enum.sum() |> div(2)
  end

  @doc "True when every cell is reachable and there are no loops (a spanning tree)."
  def perfect?(maze) do
    edge_count(maze) == size(maze) - 1 and
      map_size(Phoenixmaze.Maze.Solvers.distances(maze, 0)) == size(maze)
  end

  def dead_ends(maze), do: Enum.filter(cells(maze), &(degree(maze, &1) == 1))

  @doc """
  An SVG path (`d` attribute) drawing every wall, in a coordinate system where
  each cell is 1×1. Only north/west walls are drawn per cell plus the outer
  south/east border, so no wall is drawn twice.
  """
  def wall_path(%__MODULE__{rows: rows, cols: cols} = m) do
    inner =
      for id <- cells(m), into: [] do
        {r, c} = coords(m, id)
        north = if r == 0 or not linked?(m, id, id - cols), do: "M#{c} #{r}h1", else: ""
        west = if c == 0 or not linked?(m, id, id - 1), do: "M#{c} #{r}v1", else: ""
        north <> west
      end

    IO.iodata_to_binary([inner, "M0 #{rows}H#{cols}M#{cols} 0V#{rows}"])
  end

  @doc "An SVG polyline-style path through the centres of the given cells."
  def cells_path(_maze, []), do: ""

  def cells_path(maze, [first | rest]) do
    {r, c} = coords(maze, first)

    segs =
      Enum.map(rest, fn id ->
        {r, c} = coords(maze, id)
        "L#{c + 0.5} #{r + 0.5}"
      end)

    IO.iodata_to_binary(["M#{c + 0.5} #{r + 0.5}" | segs])
  end

  @doc """
  Texture statistics that make different algorithms easy to tell apart.
  """
  def analyse(maze) do
    total = size(maze)
    degrees = Enum.map(cells(maze), &degree(maze, &1))
    dead = Enum.count(degrees, &(&1 == 1))
    junctions = Enum.count(degrees, &(&1 >= 3))

    straights =
      Enum.count(cells(maze), fn id ->
        case MapSet.to_list(links(maze, id)) do
          [a, b] -> direction(maze, id, a) in opposite(direction(maze, id, b))
          _ -> false
        end
      end)

    corridors = Enum.count(degrees, &(&1 == 2))
    path = Phoenixmaze.Maze.Solvers.shortest_path(maze, start(maze), goal(maze))

    %{
      cells: total,
      dead_ends: dead,
      dead_end_pct: pct(dead, total),
      junctions: junctions,
      junction_pct: pct(junctions, total),
      straightness_pct: pct(straights, max(corridors, 1)),
      solution_length: length(path),
      solution_pct: pct(length(path), total)
    }
  end

  defp opposite(:up), do: [:down]
  defp opposite(:down), do: [:up]
  defp opposite(:left), do: [:right]
  defp opposite(:right), do: [:left]

  defp pct(_n, 0), do: 0
  defp pct(n, d), do: round(n * 100 / d)
end
