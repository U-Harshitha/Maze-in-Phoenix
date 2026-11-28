defmodule PhoenixmazeWeb.HouseCupLive do
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.Scores

  def mount(_params, _session, socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(Phoenixmaze.PubSub, Scores.topic())
    {:ok, socket |> assign(page: :cup, page_title: "The House Cup") |> load()}
  end

  def handle_info(:scores_updated, socket), do: {:noreply, load(socket)}

  defp load(socket) do
    totals = Scores.house_totals()
    top = totals |> Enum.map(& &1.points) |> Enum.max(fn -> 0 end)
    assign(socket, totals: totals, top: max(top, 1), runs: Scores.top_runs(15))
  end

  defp ordinal(1), do: "leading"
  defp ordinal(2), do: "2nd"
  defp ordinal(3), do: "3rd"
  defp ordinal(n), do: "#{n}th"

  def render(assigns) do
    ~H"""
    <section class="section-head">
      <h1>The House Cup</h1>
      <p class="lede">
        Points from every finished maze and every O.W.L. exam. This board updates the moment anyone scores.
      </p>
    </section>

    <section class="standings">
      <div :for={{h, i} <- Enum.with_index(@totals)} class={["standing card", "house-#{h.id}"]}>
        <div class="tube">
          <i class="fill" style={"--fill: #{round(h.points * 100 / @top)}%"}></i>
        </div>
        <div class="head"><i class="house-dot"></i>{h.name}</div>
        <div class="points">{h.points}</div>
        <div class="rank">{if h.points > 0, do: ordinal(i + 1), else: "no points yet"}</div>
      </div>
    </section>

    <section class="card">
      <h2>Champions of the Maze</h2>
      <%= if @runs == [] do %>
        <p class="muted">
          No one has braved the maze yet. <a href={~p"/maze/play"}>Will you be the first?</a>
        </p>
      <% else %>
        <div class="table-wrap">
          <table class="runs">
            <thead>
              <tr>
                <th>#</th>
                <th>Wizard</th>
                <th>House</th>
                <th>Year</th>
                <th>Maze</th>
                <th>Time</th>
                <th>Score</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={{r, i} <- Enum.with_index(@runs, 1)}>
                <td>{i}</td>
                <td>{r.name}</td>
                <td><.house_chip house={r.house} /></td>
                <td>{r.year}<small :for={m <- r.mods} class="mod-tag">{m}</small></td>
                <td class="muted">{r.algo}</td>
                <td>{format_time(r.time)}</td>
                <td><strong>{r.score}</strong></td>
              </tr>
            </tbody>
          </table>
        </div>
      <% end %>
      <p class="muted small">
        Scores live in memory (ETS) and reset when the server restarts — like a fresh school year.
      </p>
    </section>
    """
  end
end
