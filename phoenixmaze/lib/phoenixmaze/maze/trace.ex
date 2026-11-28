defmodule Phoenixmaze.Maze.Trace do
  @moduledoc """
  Records the steps an algorithm takes so the browser can replay them.

  A trace is a list of *frames*; each frame is a list of operations applied
  together. Operations are compact lists so they serialise to small JSON:

    * `["c", a, b]`  – carve a passage between cells `a` and `b`
    * `["w", a, b]`  – build a wall between cells `a` and `b`
    * `["s", id, k]` – paint cell `id` with state `k` (see `state/1`)
    * `["r"]`        – reset every cell's paint to blank
  """

  @states %{
    blank: 0,
    done: 1,
    frontier: 2,
    current: 3,
    active: 4,
    solution: 5,
    filled: 6,
    origin: 7,
    explored: 8,
    queued: 9
  }

  def state(name), do: Map.fetch!(@states, name)
  def states, do: @states

  def new, do: []

  @doc "Append a frame (`nil`/`false` ops are dropped, so conditionals can be inlined)."
  def frame(trace, ops) do
    case Enum.reject(ops, &(&1 in [nil, false])) do
      [] -> trace
      ops -> [ops | trace]
    end
  end

  def finish(trace), do: Enum.reverse(trace)

  def carve(a, b), do: ["c", a, b]
  def wall(a, b), do: ["w", a, b]
  def paint(id, state), do: ["s", id, state(state)]
  def reset, do: ["r"]
end
