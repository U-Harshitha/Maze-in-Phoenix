defmodule Phoenixmaze.ContentTest do
  use ExUnit.Case, async: true

  alias Phoenixmaze.{Quiz, Spellbook}
  alias Phoenixmaze.Maze.{Generators, Solvers}

  test "every algorithm has a Library page" do
    assert Enum.map(Spellbook.generators(), & &1.id) |> Enum.sort() ==
             Enum.sort(Generators.algorithms())

    assert Enum.map(Spellbook.solvers(), & &1.id) |> Enum.sort() ==
             Enum.sort(Solvers.algorithms())
  end

  test "quiz answers point at real options" do
    for q <- Quiz.all(), do: assert(q.answer in 0..(length(q.options) - 1))
    assert Quiz.grade(8, 8) == {"O", "Outstanding"}
    assert Quiz.grade(0, 8) == {"T", "Troll"}
  end
end
