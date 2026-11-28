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

  def render(assigns) do
    ~H"""
    <section class="section-head">
      <p class="eyebrow">Live from the Great Hall</p>
      <h1>The House Cup</h1>
      <p class="lede">
        Points from every finished maze and every O.W.L. exam. This board updates the moment anyone scores.
      </p>
    </section>

    <section class="hourglasses">
      <div
        :for={{h, i} <- Enum.with_index(@totals)}
        class={["hourglass card", "house-#{h.id}", i == 0 && h.points > 0 && "leader"]}
      >
        <div class="glass">
          <i class="sand" style={"--fill: #{round(h.points * 100 / @top)}%"}></i>
        </div>
        <div class="hourglass-info">
          <span class="crest">{h.crest}</span>
          <strong>{h.name}</strong>
          <span class="points">{h.points}</span>
          <small :if={i == 0 and h.points > 0}>leading</small>
        </div>
      </div>
    </section>

    <section class="card">
      <h2>Champions of the Maze</h2>
      <%= if @runs == [] do %>
        <p class="muted">
          No one has braved the maze yet. <a href="/play">Will you be the first?</a>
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
                <td>{r.year}<small :for={m <- r.mods} class="mod">{m}</small></td>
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
