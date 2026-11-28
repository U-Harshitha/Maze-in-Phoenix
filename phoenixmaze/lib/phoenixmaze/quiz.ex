defmodule Phoenixmaze.Quiz do
  @moduledoc "The O.W.L. in Mazecraft: multiple-choice questions about maze algorithms."

  @questions [
    {"A perfect maze with 100 cells has exactly how many passages?",
     ["100", "99", "200", "It depends on the algorithm"], 1,
     "A perfect maze is a spanning tree, and a tree on n nodes always has n − 1 edges."},
    {"Which search always finds the shortest path in an unweighted maze, even one with loops?",
     ["Depth-first search", "Wall follower", "Breadth-first search", "Random walk"], 2,
     "BFS explores in rings of increasing distance, so the first time it reaches the goal is by a shortest route."},
    {"Which data structure turns a graph search into depth-first search?",
     ["Queue", "Stack", "Priority queue", "Hash set"], 1,
     "Last in, first out: a stack always continues from the most recent cell — diving deep first."},
    {"Which two algorithms generate every possible perfect maze with equal probability?",
     [
       "Prim's and Kruskal's",
       "Binary Tree and Sidewinder",
       "Aldous–Broder and Wilson's",
       "Backtracker and Hunt-and-Kill"
     ], 2,
     "Both build uniform spanning trees using random walks; Wilson's erases loops so it usually finishes sooner."},
    {"In a Binary Tree maze, what is always true about the top row?",
     [
       "It is full of dead ends",
       "It is one long straight corridor",
       "It has no passages",
       "It contains the solution"
     ], 1, "On the top row you can only carve east, so the whole row joins into one corridor."},
    {"What does the 'h' in A*'s f = g + h stand for?",
     [
       "Height of the maze",
       "A heuristic estimate of the remaining distance",
       "Hops already taken",
       "Hash of the cell"
     ], 1,
     "g is the known cost so far; h is a guess of what is left. If h never overestimates, A* still finds the shortest path."},
    {"Which generator ADDS walls instead of carving passages?",
     ["Recursive Division", "Prim's", "Origin Shift", "Sidewinder"], 0,
     "Recursive Division starts from an empty room and keeps splitting it with walls that have one doorway."},
    {"Why is the Recursive Backtracker popular for game mazes?",
     [
       "It is the fastest",
       "It produces long winding corridors with few dead ends",
       "It uses no memory",
       "It always puts the exit in the middle"
     ], 1, "Its depth-first nature produces a long 'river' — mazes that feel hard and twisty."},
    {"The wall follower (right-hand rule) is guaranteed to solve…",
     [
       "Any maze at all",
       "Only perfect (simply connected) mazes",
       "Only mazes made by Prim's",
       "Nothing — it is random"
     ], 1,
     "If the maze has loops or the exit is on an 'island', you can circle forever with your hand on the wall."},
    {"In Origin Shift, what happens to the maze after one shift?",
     [
       "It gains a loop",
       "One passage disappears and another appears; it stays perfect",
       "Every wall moves",
       "It must be regenerated"
     ], 1,
     "The old origin starts pointing to its neighbour and the neighbour stops pointing anywhere — one edge swapped for another."},
    {"Kruskal's algorithm needs to quickly check whether two cells are already connected. Which structure does it use?",
     ["Union–find (disjoint sets)", "A binary heap", "A linked list", "A trie"], 0,
     "Union–find answers 'same set?' and merges sets in nearly constant time."},
    {"Which algorithm can generate a maze while remembering only the current row?",
     ["Wilson's", "Sidewinder", "Prim's", "Aldous–Broder"], 1,
     "Sidewinder works row by row and only remembers the current run — so it can make infinitely tall mazes."},
    {"Dead-end filling finds the solution by…",
     [
       "Walking from the start",
       "Filling in dead ends until only the path remains",
       "Guessing with a heuristic",
       "Following the left wall"
     ], 1,
     "Every filled dead end can't be on the solution, so whatever is never filled must be the path."},
    {"Prim's mazes tend to have…",
     [
       "Very long corridors",
       "Lots of short dead ends and a short solution",
       "No dead ends",
       "A strong diagonal bias"
     ], 1, "Growing from a random frontier cell creates a spiky texture full of short branches."}
  ]

  def all do
    @questions
    |> Enum.with_index()
    |> Enum.map(fn {{q, options, answer, why}, i} ->
      %{id: i, question: q, options: options, answer: answer, why: why}
    end)
  end

  def draw(n \\ 8), do: all() |> Enum.shuffle() |> Enum.take(n)

  @doc "Wizarding-exam grade for a score out of total."
  def grade(score, total) do
    ratio = if total == 0, do: 0, else: score / total

    cond do
      ratio >= 0.9 -> {"O", "Outstanding"}
      ratio >= 0.75 -> {"E", "Exceeds Expectations"}
      ratio >= 0.5 -> {"A", "Acceptable"}
      ratio >= 0.3 -> {"P", "Poor"}
      ratio > 0 -> {"D", "Dreadful"}
      true -> {"T", "Troll"}
    end
  end
end
