defmodule Phoenixmaze.Scores do
  @moduledoc """
  The House Cup: house points and the best maze runs, held in ETS.

  A single GenServer owns the table and serialises writes; reads go straight
  to ETS so they are cheap and concurrent. Every change is broadcast on
  PubSub so open House Cup pages update live.
  """
  use GenServer

  @table :phoenixmaze_scores
  @topic "house_cup"
  @max_runs 100

  @houses [
    %{id: "gryffindor", name: "Gryffindor", animal: "Lion", trait: "Courage", crest: "🦁"},
    %{id: "slytherin", name: "Slytherin", animal: "Serpent", trait: "Ambition", crest: "🐍"},
    %{id: "ravenclaw", name: "Ravenclaw", animal: "Eagle", trait: "Wit", crest: "🦅"},
    %{id: "hufflepuff", name: "Hufflepuff", animal: "Badger", trait: "Loyalty", crest: "🦡"}
  ]
  @house_ids Enum.map(@houses, & &1.id)

  def houses, do: @houses
  def house(id), do: Enum.find(@houses, &(&1.id == id))
  def valid_house?(id), do: id in @house_ids
  def topic, do: @topic

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "Award points to a house (ignored for unknown houses)."
  def award(house, points) when is_integer(points) and points > 0 do
    if valid_house?(house), do: GenServer.call(__MODULE__, {:award, house, points}), else: :ok
  end

  def award(_house, _points), do: :ok

  @doc "Record a finished maze run and award its score to the runner's house."
  def record_run(%{score: score, house: house} = run) do
    GenServer.call(__MODULE__, {:run, run})
    award(house, score)
  end

  def house_totals do
    Enum.map(@houses, fn h ->
      points =
        case :ets.lookup(@table, {:house, h.id}) do
          [{_, p}] -> p
          [] -> 0
        end

      Map.put(h, :points, points)
    end)
    |> Enum.sort_by(& &1.points, :desc)
  end

  def top_runs(limit \\ 10) do
    :ets.select(@table, [{{{:run, :_, :_}, :"$1"}, [], [:"$1"]}])
    |> Enum.sort_by(&{-&1.score, &1.at})
    |> Enum.take(limit)
  end

  @impl true
  def init(_) do
    :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    {:ok, 0}
  end

  @impl true
  def handle_call({:award, house, points}, _from, n) do
    :ets.update_counter(@table, {:house, house}, points, {{:house, house}, 0})
    broadcast()
    {:reply, :ok, n}
  end

  def handle_call({:run, run}, _from, n) do
    run = Map.put_new(run, :at, System.system_time(:second))
    :ets.insert(@table, {{:run, run.score, n}, run})
    prune()
    {:reply, :ok, n + 1}
  end

  defp prune do
    runs = :ets.select(@table, [{{{:run, :"$1", :"$2"}, :_}, [], [{{:"$1", :"$2"}}]}])

    if length(runs) > @max_runs do
      runs
      |> Enum.sort(:desc)
      |> Enum.drop(@max_runs)
      |> Enum.each(fn {s, i} -> :ets.delete(@table, {:run, s, i}) end)
    end
  end

  defp broadcast, do: Phoenix.PubSub.broadcast(Phoenixmaze.PubSub, @topic, :scores_updated)
end
