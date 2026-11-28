defmodule Phoenixmaze.MazeTest do
  use ExUnit.Case, async: true

  alias Phoenixmaze.Maze
  alias Phoenixmaze.Maze.{Generators, Solvers, OriginShift}

  # Replays a trace onto an empty/open grid and returns the resulting edge set.
  defp replay(rows, cols, %{initial: initial, frames: frames}) do
    start = if initial == "open", do: Maze.open(rows, cols), else: Maze.new(rows, cols)

    Enum.reduce(frames, start, fn ops, m ->
      Enum.reduce(ops, m, fn
        ["c", a, b], m -> Maze.link(m, a, b)
        ["w", a, b], m -> Maze.unlink(m, a, b)
        _, m -> m
      end)
    end)
  end

  for algo <- Generators.algorithms() do
    test "#{algo} makes a perfect maze and its replay rebuilds it exactly" do
      for {r, c} <- [{1, 1}, {1, 6}, {5, 1}, {7, 9}, {12, 12}] do
        {maze, replay} = Generators.generate(unquote(algo), r, c)
        assert Maze.perfect?(maze), "#{unquote(algo)} #{r}x#{c} not perfect"
        assert replay(r, c, replay).links == maze.links
      end
    end
  end

  for algo <- Solvers.algorithms() do
    test "#{algo} finds the unique path" do
      maze = Generators.maze(:backtracker, 14, 11)
      expected = Solvers.shortest_path(maze, 0, Maze.goal(maze))
      result = Solvers.solve(unquote(algo), maze)
      assert result.path == expected
      assert result.explored > 0
    end
  end

  test "A* explores no more than BFS" do
    maze = Generators.maze(:prim, 20, 20)
    assert Solvers.astar(maze).explored <= Solvers.bfs(maze).explored
  end

  test "origin shift keeps any maze perfect" do
    maze = Generators.maze(:kruskal, 10, 13)
    state = OriginShift.from_maze(maze) |> OriginShift.shift(500)
    assert Maze.perfect?(state.maze)
    assert state.maze.links != maze.links
  end

  test "moving respects walls" do
    m = Maze.new(2, 2) |> Maze.link(0, 1)
    assert Maze.move(m, 0, :right) == 1
    assert Maze.move(m, 0, :down) == 0
    assert Maze.move(m, 0, :up) == 0
  end

  test "analysis adds up" do
    a = Generators.maze(:binary_tree, 10, 10) |> Maze.analyse()
    assert a.cells == 100
    assert a.solution_length >= 19
  end
end
