defmodule PhoenixmazeWeb.HomeLive do
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.Scores
  alias PhoenixmazeWeb.Identity

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       page: :home,
       page_title: "Welcome",
       houses: Scores.houses(),
       draft_name: socket.assigns.wizard || "",
       draft_house: socket.assigns.house,
       saved: false
     )}
  end

  def handle_event("draft", params, socket) do
    {:noreply,
     assign(socket,
       draft_name: Map.get(params, "wizard", socket.assigns.draft_name),
       saved: false
     )}
  end

  def handle_event("pick_house", %{"house" => house}, socket) do
    {:noreply, assign(socket, draft_house: Identity.clean_house(house), saved: false)}
  end

  def handle_event("hat", _params, socket) do
    # Let the Sorting Hat decide
    house = Enum.random(Scores.houses()).id

    {:noreply,
     socket |> assign(draft_house: house, saved: false) |> push_event("sfx", %{name: "spell"})}
  end

  def handle_event("save", params, socket) do
    name = Identity.clean_name(params["wizard"] || socket.assigns.draft_name)
    house = socket.assigns.draft_house

    {:noreply,
     socket
     |> assign(wizard: name, house: house, saved: true)
     |> push_event("identity", %{wizard: name, house: house})}
  end

  def render(assigns) do
    ~H"""
    <section class="hero">
      <div class="candles" aria-hidden="true">
        <span :for={i <- 1..7} class="candle" style={"--i: #{i}"}><b></b></span>
      </div>
      <p class="eyebrow">A School of Mazecraft &amp; Algorithmery</p>
      <h1 class="title">Maze <em>of the</em> Phoenix</h1>
      <p class="lede">
        Brave enchanted hedges that shift around you, collect the keys, and seize the Cup —
        then visit the Library to watch the very spells that conjured your maze, step by step.
      </p>
      <div class="hero-actions">
        <a class="btn btn-gold btn-lg" href="/play">Enter the Maze</a>
        <a class="btn btn-ghost btn-lg" href="/library">Open the Library</a>
      </div>
    </section>

    <section class="doors">
      <a class="door" href="/play">
        <span class="door-icon">🏆</span>
        <h3>The Maze</h3>
        <p>Four difficulty years, darkness, and hedges that rearrange themselves while you walk.</p>
      </a>
      <a class="door" href="/library">
        <span class="door-icon">📜</span>
        <h3>The Library</h3>
        <p>Ten generators and five solvers, animated, explained and compared side by side.</p>
      </a>
      <a class="door" href="/owl">
        <span class="door-icon">🦉</span>
        <h3>Your O.W.L.</h3>
        <p>Sit the Ordinary Wizarding Level in Mazecraft. Score an Outstanding for your house.</p>
      </a>
      <a class="door" href="/house-cup">
        <span class="door-icon">⚜️</span>
        <h3>The House Cup</h3>
        <p>Every maze you finish and every exam you pass earns points for your house.</p>
      </a>
    </section>

    <section id="sorting" class="card sorting">
      <div class="sorting-head">
        <h2>The Sorting</h2>
        <p class="muted">
          Tell us your name and choose your house — your points will count towards its total.
        </p>
      </div>

      <form phx-change="draft" phx-submit="save" class="sorting-form">
        <label class="field">
          <span>Wizard name</span>
          <input
            type="text"
            name="wizard"
            value={@draft_name}
            maxlength="24"
            placeholder="e.g. Luna the Bold"
            autocomplete="off"
          />
        </label>

        <div class="house-grid" role="radiogroup" aria-label="House">
          <button
            :for={h <- @houses}
            type="button"
            role="radio"
            aria-checked={to_string(@draft_house == h.id)}
            class={["house-card", "house-#{h.id}", @draft_house == h.id && "chosen"]}
            phx-click="pick_house"
            phx-value-house={h.id}
          >
            <span class="crest">{h.crest}</span>
            <strong>{h.name}</strong>
            <small>{h.trait}</small>
          </button>
        </div>

        <div class="sorting-actions">
          <button type="button" class="btn btn-ghost" phx-click="hat">🎩 Let the Hat decide</button>
          <button type="submit" class="btn btn-gold">Save</button>
          <span :if={@saved} class="saved">
            ✨ Welcome{if @wizard, do: ", #{@wizard}"}!
            <%= if h = @house && Scores.house(@house) do %>
              Better be… <strong>{h.name}!</strong>
            <% end %>
          </span>
        </div>
      </form>
    </section>
    """
  end
end
