defmodule PhoenixmazeWeb.HomeLive do
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.{Maze, Scores}
  alias Phoenixmaze.Maze.{Generators, Solvers}
  alias PhoenixmazeWeb.Identity

  @demo_size 9
  @demo_step 450

  def mount(_params, _session, socket) do
    if connected?(socket), do: :timer.send_interval(@demo_step, :demo_step)

    {:ok,
     socket
     |> assign(
       page: :home,
       page_title: "Welcome",
       houses: Scores.houses(),
       draft_name: socket.assigns.wizard || "",
       draft_house: socket.assigns.house,
       saved: false
     )
     |> new_demo()}
  end

  # The map on the home page: a wizard who walks themselves to the Cup.
  defp new_demo(socket) do
    maze = Generators.maze(:backtracker, @demo_size, @demo_size)
    route = Solvers.shortest_path(maze, Maze.start(maze), Maze.goal(maze))

    assign(socket,
      demo: maze,
      demo_walls: Maze.wall_path(maze),
      route: route,
      walked: [hd(route)]
    )
  end

  def handle_info(:demo_step, socket) do
    %{route: route, walked: walked} = socket.assigns

    if length(walked) >= length(route) + 3 do
      {:noreply, new_demo(socket)}
    else
      next = Enum.at(route, length(walked)) || hd(walked)
      {:noreply, assign(socket, walked: [next | walked])}
    end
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

  def handle_event("avatar", %{"avatar" => avatar}, socket) do
    avatar = Identity.clean_avatar(avatar)
    {:noreply, socket |> assign(:avatar, avatar) |> push_event("avatar", %{avatar: avatar})}
  end

  def handle_event("hat", _params, socket) do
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

  defp facing(maze, [a, b | _]) do
    if Maze.direction(maze, b, a) == :left, do: :left, else: :right
  end

  defp facing(_maze, _), do: :right

  def render(assigns) do
    ~H"""
    <section class="intro">
      <div>
        <h1>Maze of the Phoenix</h1>
        <p class="lede">
          A maze that rearranges itself while you're inside it. Find the keys hidden in its dead ends,
          reach the Cup, and earn points for your house. Then open the Library to watch the algorithms
          that built your maze, one step at a time.
        </p>
        <div class="intro-actions">
          <a class="btn btn-primary btn-lg" href={~p"/maze/play"}>Play</a>
          <a class="btn btn-ghost btn-lg" href={~p"/maze/library"}>How mazes are made</a>
        </div>
        <span class="scribble">mischief optional. the hedges move, so keep up.</span>
      </div>

      <figure class="map-card" style="margin: 0">
        <svg
          class="board"
          viewBox={"-0.15 -0.15 #{@demo.cols + 0.3} #{@demo.rows + 0.3}"}
          aria-hidden="true"
        >
          <rect width={@demo.cols} height={@demo.rows} class="floor" />
          <.prints prints={footprints(@demo, @walked, 16)} />
          <path d={@demo_walls} class="walls" />
          <g style={place(@demo, Maze.goal(@demo))}>
            <.cup open={hd(@walked) == Maze.goal(@demo)} />
          </g>
          <g class="mover" style={place(@demo, hd(@walked))}>
            <.wizard facing={facing(@demo, @walked)} avatar={@avatar} />
          </g>
        </svg>
        <figcaption class="map-caption">
          <span>fig. 1: a recursive backtracker maze</span><span>BFS walks it</span>
        </figcaption>
      </figure>
    </section>

    <ol class="ways">
      <li>
        <a href={~p"/maze/play"}>
          <span class="num">01</span><strong>The Maze</strong>
          <span class="desc">
            Four difficulty years, darkness, and hedges that shift as you walk.
          </span>
          <span class="arrow">→</span>
        </a>
      </li>
      <li>
        <a href={~p"/maze/library"}>
          <span class="num">02</span><strong>The Library</strong>
          <span class="desc">
            Ten ways to build a maze and five ways to solve one, animated and explained.
          </span>
          <span class="arrow">→</span>
        </a>
      </li>
      <li>
        <a href={~p"/maze/owl"}>
          <span class="num">03</span><strong>O.W.L. exam</strong>
          <span class="desc">Eight questions on maze algorithms, graded Outstanding to Troll.</span>
          <span class="arrow">→</span>
        </a>
      </li>
      <li>
        <a href={~p"/maze/house-cup"}>
          <span class="num">04</span><strong>House Cup</strong>
          <span class="desc">Live house points from every maze and every exam.</span>
          <span class="arrow">→</span>
        </a>
      </li>
    </ol>

    <section id="sorting" class="card sorting">
      <h2>The Sorting</h2>
      <p class="muted">
        Your name and house are saved in this browser, and your points count towards your house.
      </p>

      <form phx-change="draft" phx-submit="save" class="sorting-form">
        <label class="field">
          <span>Wizard name</span>
          <input
            type="text"
            name="wizard"
            value={@draft_name}
            maxlength="24"
            placeholder="e.g. Luna"
            autocomplete="off"
          />
        </label>

        <div class="field-group">
          <span class="field-label">Your wizard</span>
          <div class="avatars" role="radiogroup" aria-label="Your wizard">
            <button
              :for={a <- avatars()}
              type="button"
              role="radio"
              aria-checked={to_string(@avatar == a.id)}
              class={["avatar-opt", @avatar == a.id && "chosen"]}
              phx-click="avatar"
              phx-value-avatar={a.id}
            >
              <.avatar_portrait avatar={a.id} />
              <strong>{a.name}</strong><small>{a.blurb}</small>
            </button>
          </div>
        </div>

        <div class="houses" role="radiogroup" aria-label="House">
          <button
            :for={h <- @houses}
            type="button"
            role="radio"
            aria-checked={to_string(@draft_house == h.id)}
            class={["house-opt", "house-#{h.id}", @draft_house == h.id && "chosen"]}
            phx-click="pick_house"
            phx-value-house={h.id}
          >
            <i class="house-dot"></i>
            <span><strong>{h.name}</strong><small>{h.trait}</small></span>
          </button>
        </div>

        <div class="sorting-actions">
          <button type="submit" class="btn btn-primary">Save</button>
          <button type="button" class="link-btn" phx-click="hat">Let the hat decide</button>
          <span :if={@saved} class="saved">
            Welcome{if @wizard, do: ", #{@wizard}"}.<%= if h = @house && Scores.house(@house) do %>
              Better be… {h.name}!
            <% end %>
          </span>
        </div>
      </form>
    </section>
    """
  end
end
