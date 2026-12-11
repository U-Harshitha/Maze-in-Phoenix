defmodule PhoenixmazeWeb.PlayLive do
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.{Maze, Scores, Spellbook}
  alias Phoenixmaze.Maze.{Generators, OriginShift, Solvers}

  @years [
    %{
      id: "first",
      name: "First Year",
      size: {8, 8},
      keys: 1,
      blurb: "A gentle stroll through the hedges."
    },
    %{id: "owl", name: "O.W.L. Year", size: {12, 12}, keys: 2, blurb: "Getting serious now."},
    %{
      id: "newt",
      name: "N.E.W.T. Year",
      size: {16, 16},
      keys: 3,
      blurb: "Only the brightest return."
    },
    %{id: "champion", name: "Champion", size: {22, 22}, keys: 3, blurb: "The full Third Task."}
  ]

  @shift_every 2_200
  @hint_ms %{point_me: 5_000, lumos: 3_500}
  @light_radius 2.8

  @keymap %{
    "ArrowUp" => :up,
    "w" => :up,
    "W" => :up,
    "k" => :up,
    "ArrowDown" => :down,
    "s" => :down,
    "S" => :down,
    "j" => :down,
    "ArrowLeft" => :left,
    "a" => :left,
    "A" => :left,
    "h" => :left,
    "ArrowRight" => :right,
    "d" => :right,
    "D" => :right,
    "l" => :right
  }

  def mount(params, _session, socket) do
    if connected?(socket), do: :timer.send_interval(1_000, :tick)

    algo = valid_algo(params["algo"]) || :backtracker

    {:ok,
     socket
     |> assign(
       page: :play,
       page_title: "The Maze",
       light_radius: @light_radius,
       years: @years,
       generators: Spellbook.generators(),
       year: "owl",
       algo: algo,
       dark: false,
       shifting: false,
       phase: :setup,
       message: nil
     )}
  end

  defp apply_settings(socket, %{"year" => _} = params) do
    assign(socket,
      year:
        if(Enum.any?(@years, &(&1.id == params["year"])),
          do: params["year"],
          else: socket.assigns.year
        ),
      algo: valid_algo(params["algo"]) || socket.assigns.algo,
      dark: params["dark"] == "true",
      shifting: params["shifting"] == "true"
    )
  end

  # a submit without form fields (e.g. a hand-crafted event) keeps the settings
  defp apply_settings(socket, _params), do: socket

  defp valid_algo(nil), do: nil
  defp valid_algo(id), do: (g = Spellbook.lookup(:generator, id)) && g.id

  # ── Setup ──────────────────────────────────────────────────────────────────

  def handle_event("settings", params, socket), do: {:noreply, apply_settings(socket, params)}

  # Start from the form as submitted, not only from earlier change events:
  # on a slow connection the last tick of a checkbox can still be on its way.
  def handle_event("start", params, socket),
    do: {:noreply, socket |> apply_settings(params) |> start_game()}

  def handle_event("again", _params, socket), do: {:noreply, start_game(socket)}

  def handle_event("setup", _params, socket),
    do: {:noreply, socket |> stop_shifting() |> assign(phase: :setup)}

  # ── Moving ─────────────────────────────────────────────────────────────────

  def handle_event("key", %{"key" => key}, socket) do
    case @keymap[key] do
      nil -> {:noreply, socket}
      dir -> {:noreply, move(socket, dir)}
    end
  end

  # Sent by the browser, which has already moved the wizard on screen
  # (see the Pilot hook). The server checks the move and acknowledges `seq`;
  # if it disagrees (e.g. a hedge just shifted), the browser snaps back.
  def handle_event("step", %{"dir" => dir, "seq" => seq}, socket)
      when dir in ~w(up down left right) and is_integer(seq) do
    {:noreply, socket |> move(String.to_existing_atom(dir)) |> assign(:ack, seq)}
  end

  def handle_event("avatar", %{"avatar" => avatar}, socket) do
    avatar = PhoenixmazeWeb.Identity.clean_avatar(avatar)
    {:noreply, socket |> assign(:avatar, avatar) |> push_event("avatar", %{avatar: avatar})}
  end

  def handle_event("move", %{"dir" => dir}, socket) when dir in ~w(up down left right) do
    {:noreply, move(socket, String.to_existing_atom(dir))}
  end

  # ── Spells ─────────────────────────────────────────────────────────────────

  def handle_event("cast", %{"spell" => spell}, %{assigns: %{phase: :playing}} = socket)
      when spell in ~w(point_me lumos) do
    spell = String.to_existing_atom(spell)
    left = socket.assigns.spells[spell]

    if left > 0 do
      token = make_ref()
      Process.send_after(self(), {:end_spell, token}, @hint_ms[spell])

      {:noreply,
       socket
       |> assign(
         spells: Map.put(socket.assigns.spells, spell, left - 1),
         spells_used: socket.assigns.spells_used + 1,
         active_spell: {spell, token}
       )
       |> refresh_hint()
       |> push_event("sfx", %{name: "spell"})}
    else
      {:noreply, put_message(socket, "Your wand fizzles — no casts of that spell left.")}
    end
  end

  def handle_event("cast", _params, socket), do: {:noreply, socket}

  # Anything else (stale or hand-crafted events) is ignored rather than crashing.
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  # ── Timers ─────────────────────────────────────────────────────────────────

  def handle_info(:tick, %{assigns: %{phase: :playing}} = socket) do
    {:noreply, assign(socket, :elapsed, elapsed(socket))}
  end

  def handle_info(:tick, socket), do: {:noreply, socket}

  def handle_info(:shift, %{assigns: %{phase: :playing, shift: %OriginShift{} = s}} = socket) do
    k = max(2, div(Maze.size(s.maze), 40))
    s = OriginShift.shift(s, k)

    {:noreply,
     socket
     |> assign(
       shift: s,
       maze: s.maze,
       walls: Maze.wall_path(s.maze),
       wall_hex: Maze.wall_hex(s.maze),
       shifts: socket.assigns.shifts + 1
     )
     |> refresh_hint()}
  end

  def handle_info(:shift, socket), do: {:noreply, socket}

  def handle_info({:end_spell, token}, socket) do
    case socket.assigns[:active_spell] do
      {_, ^token} -> {:noreply, socket |> assign(active_spell: nil) |> refresh_hint()}
      _ -> {:noreply, socket}
    end
  end

  def handle_info({:clear_message, token}, socket) do
    if socket.assigns[:message_token] == token,
      do: {:noreply, assign(socket, message: nil)},
      else: {:noreply, socket}
  end

  # ── Game logic ─────────────────────────────────────────────────────────────

  defp start_game(socket) do
    socket = stop_shifting(socket)
    year = Enum.find(@years, &(&1.id == socket.assigns.year))
    {rows, cols} = year.size
    maze = Generators.maze(socket.assigns.algo, rows, cols)
    start = Maze.start(maze)
    goal = Maze.goal(maze)
    keys = place_keys(maze, year.keys)

    timer =
      if socket.assigns.shifting and connected?(socket),
        do: elem(:timer.send_interval(@shift_every, :shift), 1)

    assign(socket,
      phase: :playing,
      maze: maze,
      walls: Maze.wall_path(maze),
      wall_hex: Maze.wall_hex(maze),
      shift: if(socket.assigns.shifting, do: OriginShift.from_maze(maze, goal)),
      shift_timer: timer,
      shifts: 0,
      rows: rows,
      cols: cols,
      player: start,
      facing: :right,
      ack: 0,
      game_id: System.unique_integer([:positive]),
      goal: goal,
      keys: MapSet.new(keys),
      keys_total: length(keys),
      trail: [start],
      moves: 0,
      optimal: optimal_tour(maze, start, keys, goal),
      started_at: System.monotonic_time(:millisecond),
      elapsed: 0,
      spells: %{point_me: 3, lumos: 1},
      spells_used: 0,
      active_spell: nil,
      hint: [],
      result: nil,
      message: nil
    )
  end

  defp stop_shifting(socket) do
    if t = socket.assigns[:shift_timer], do: :timer.cancel(t)
    assign(socket, :shift_timer, nil)
  end

  # Keys go in dead ends far from the start: the most satisfying places to find them.
  defp place_keys(maze, n) do
    dist = Solvers.distances(maze, Maze.start(maze))
    forbidden = [Maze.start(maze), Maze.goal(maze)]

    candidates =
      maze
      |> Maze.dead_ends()
      |> Enum.reject(&(&1 in forbidden))
      |> Enum.sort_by(&(-dist[&1]))

    pool = Enum.take(candidates, max(n, div(length(candidates), 2)))
    picked = pool |> Enum.shuffle() |> Enum.take(n)

    if length(picked) < n do
      extra =
        Maze.cells(maze) |> Enum.reject(&(&1 in forbidden or &1 in picked)) |> Enum.shuffle()

      picked ++ Enum.take(extra, n - length(picked))
    else
      picked
    end
  end

  # Shortest walk start → every key (in the best order) → goal, by BFS distances.
  defp optimal_tour(maze, start, keys, goal) do
    dist = Map.new([start | keys], &{&1, Solvers.distances(maze, &1)})

    keys
    |> permutations()
    |> Enum.map(fn order ->
      [start | order]
      |> Enum.zip(order ++ [goal])
      |> Enum.map(fn {a, b} -> dist[a][b] end)
      |> Enum.sum()
    end)
    |> Enum.min()
  end

  defp permutations([]), do: [[]]
  defp permutations(list), do: for(x <- list, rest <- permutations(list -- [x]), do: [x | rest])

  defp move(%{assigns: %{phase: :playing}} = socket, dir) do
    %{maze: maze, player: pos} = socket.assigns
    next = Maze.move(maze, pos, dir)
    socket = if dir in [:left, :right], do: assign(socket, :facing, dir), else: socket

    if next == pos do
      socket
    else
      socket
      |> assign(
        player: next,
        moves: socket.assigns.moves + 1,
        trail: [next | socket.assigns.trail]
      )
      |> collect_key()
      |> check_goal()
      |> refresh_hint()
    end
  end

  defp move(socket, _dir), do: socket

  defp collect_key(%{assigns: %{player: p, keys: keys}} = socket) do
    if MapSet.member?(keys, p) do
      keys = MapSet.delete(keys, p)
      left = MapSet.size(keys)

      msg =
        if left == 0,
          do: "That's the last key. The Cup is unsealed, so run for it!",
          else: "Key found. #{left} more to go."

      socket |> assign(keys: keys) |> put_message(msg) |> push_event("sfx", %{name: "key"})
    else
      socket
    end
  end

  defp check_goal(%{assigns: %{player: p, goal: p, keys: keys}} = socket) do
    if MapSet.size(keys) == 0 do
      win(socket)
    else
      socket
      |> put_message("The Cup is sealed. Find every key first.")
      |> push_event("sfx", %{name: "locked"})
    end
  end

  defp check_goal(socket), do: socket

  defp win(socket) do
    a = socket.assigns
    elapsed = elapsed(socket)
    year = Enum.find(@years, &(&1.id == a.year))
    cells = a.rows * a.cols

    base = cells * 6
    par = round(a.optimal * 0.6) + 10
    time_bonus = max(0, (par - elapsed) * 8)
    efficiency = min(1.0, a.optimal / max(a.moves, 1))
    path_bonus = round(base * 0.6 * efficiency)
    mult = if(a.dark, do: 1.5, else: 1.0) * if(a.shifting, do: 1.5, else: 1.0)
    penalty = a.spells_used * 60
    score = max(10, round((base + time_bonus + path_bonus - penalty) * mult))

    result = %{
      score: score,
      base: base,
      time_bonus: time_bonus,
      path_bonus: path_bonus,
      penalty: penalty,
      mult: mult,
      efficiency: round(efficiency * 100),
      elapsed: elapsed
    }

    Scores.record_run(%{
      name: PhoenixmazeWeb.Identity.display_name(a.wizard),
      house: a.house,
      score: score,
      year: year.name,
      time: elapsed,
      moves: a.moves,
      algo: Spellbook.generator(a.algo).name,
      mods: Enum.filter([a.dark && "Dark", a.shifting && "Shifting"], & &1)
    })

    socket
    |> stop_shifting()
    |> assign(phase: :won, result: result, elapsed: elapsed, active_spell: nil, hint: [])
    |> push_event("sfx", %{name: "win"})
  end

  defp elapsed(socket),
    do: div(System.monotonic_time(:millisecond) - socket.assigns.started_at, 1000)

  # The path a spell reveals: to the nearest key, or to the Cup once keys are in hand.
  defp refresh_hint(%{assigns: %{active_spell: {spell, _}, phase: :playing}} = socket) do
    %{maze: maze, player: p, keys: keys, goal: goal} = socket.assigns
    targets = if MapSet.size(keys) == 0, do: [goal], else: MapSet.to_list(keys)
    dist = Solvers.distances(maze, p)
    target = Enum.min_by(targets, &Map.get(dist, &1, :infinity))
    path = Solvers.shortest_path(maze, p, target)
    path = if spell == :point_me, do: Enum.take(path, 7), else: path
    assign(socket, :hint, path)
  end

  defp refresh_hint(socket), do: assign(socket, :hint, [])

  defp put_message(socket, msg) do
    token = make_ref()
    Process.send_after(self(), {:clear_message, token}, 2_600)
    assign(socket, message: msg, message_token: token)
  end

  # ── Rendering ──────────────────────────────────────────────────────────────

  defp lit?(assigns), do: match?({:lumos, _}, assigns.active_spell)

  def render(assigns) do
    ~H"""
    <%= if @phase == :setup do %>
      <.setup {assigns} />
    <% else %>
      <.arena {assigns} />
    <% end %>
    """
  end

  defp setup(assigns) do
    ~H"""
    <section class="section-head">
      <h1>Into the maze</h1>
      <p class="lede">
        Collect every key hidden in the maze's dead ends, then reach the Cup in the far corner.
        Fewer moves and a faster time mean more points for your house.
      </p>
    </section>

    <div class="setup-grid">
      <form class="card setup-form" phx-change="settings" phx-submit="start">
        <fieldset>
          <legend>Your wizard</legend>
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
        </fieldset>

        <fieldset>
          <legend>Year</legend>
          <div class="options-list">
            <label :for={y <- @years} class={["opt", @year == y.id && "chosen"]}>
              <input type="radio" name="year" value={y.id} checked={@year == y.id} />
              <i class="tick"></i>
              <strong>{y.name}</strong>
              <span class="meta">
                {elem(y.size, 0)}×{elem(y.size, 1)} · {y.keys} {if y.keys == 1,
                  do: "key",
                  else: "keys"}
              </span>
              <small>{y.blurb}</small>
            </label>
          </div>
        </fieldset>

        <fieldset>
          <legend>Enchantments</legend>
          <div class="options-list">
            <label class={["opt check", @dark && "chosen"]}>
              <input type="hidden" name="dark" value="false" />
              <input type="checkbox" name="dark" value="true" checked={@dark} />
              <i class="tick"></i>
              <strong>Darkness</strong>
              <span class="meta">×1.5</span>
              <small>The map only shows the ink around you.</small>
            </label>
            <label class={["opt check", @shifting && "chosen"]}>
              <input type="hidden" name="shifting" value="false" />
              <input type="checkbox" name="shifting" value="true" checked={@shifting} />
              <i class="tick"></i>
              <strong>Shifting hedges</strong>
              <span class="meta">×1.5</span>
              <small>
                Walls move every two seconds (Origin Shift), but there is always a way through.
              </small>
            </label>
          </div>
        </fieldset>

        <fieldset>
          <legend>Which algorithm builds the maze?</legend>
          <select name="algo" class="select">
            <option :for={g <- @generators} value={g.id} selected={@algo == g.id}>
              {g.name}
            </option>
          </select>
          <p class="hint-text">
            {Spellbook.generator(@algo).texture}
            <a href={~p"/maze/library?algo=#{@algo}"}>Watch it being built</a>
          </p>
        </fieldset>

        <button class="btn btn-primary btn-lg" type="submit">Enter the maze</button>
      </form>

      <aside class="card paper">
        <h3>How to play</h3>
        <ul class="how-to">
          <li>
            Move with <kbd>↑</kbd> <kbd>↓</kbd> <kbd>←</kbd> <kbd>→</kbd>
            or
            <kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd>. On a phone, swipe on the map or use the buttons.
          </li>
          <li><b>Keys</b> are tucked into dead ends far from the start.</li>
          <li><b>The Cup</b> stays sealed until you're holding every key.</li>
          <li>
            <b>Point Me</b>
            shows your next few steps. <b>Lumos Maxima</b>
            lights the whole route. Each cast costs 60 points.
          </li>
          <li>Your footprints stay on the map, so you can tell where you've already been.</li>
        </ul>
      </aside>
    </div>
    """
  end

  defp arena(assigns) do
    assigns =
      assign(assigns, lit: lit?(assigns), got: assigns.keys_total - MapSet.size(assigns.keys))

    ~H"""
    <section
      id="arena"
      class="arena"
      phx-hook="Pilot"
      data-walls={@wall_hex}
      data-cols={@cols}
      data-pos={@player}
      data-ack={@ack}
      data-game={@game_id}
      data-playing={to_string(@phase == :playing)}
    >
      <div class="board-col">
        <div class="board-wrap">
          <svg
            id="board"
            class="board"
            viewBox={"-0.15 -0.15 #{@cols + 0.3} #{@rows + 0.3}"}
            role="img"
            aria-label={"Maze map, #{@rows} by #{@cols}. You have #{@got} of #{@keys_total} keys."}
          >
            <defs>
              <radialGradient id="light">
                <stop offset="0.5" stop-color="black" />
                <stop offset="1" stop-color="white" />
              </radialGradient>
              <mask id="fog">
                <rect x="-1" y="-1" width={@cols + 2} height={@rows + 2} fill="white" />
                <circle
                  r={@light_radius}
                  fill="url(#light)"
                  style={place(@maze, @player)}
                  class="mover"
                  data-follow
                />
              </mask>
            </defs>

            <rect width={@cols} height={@rows} class="floor" />
            <rect width="1" height="1" class="start-tile" />
            <text x="0.5" y="0.9" class="start-label">start</text>

            <%!-- drawn by the Pilot hook in the same frame the wizard moves --%>
            <g id={"trail-#{@game_id}"} class="prints trail" phx-update="ignore"></g>
            <path :if={@hint != []} d={Maze.cells_path(@maze, @hint)} class="hint" />

            <g :for={k <- @keys} style={place(@maze, k)} class="on-map"><.key_icon /></g>

            <path d={@walls} class="walls" />

            <rect
              :if={@dark and not @lit}
              x="-1"
              y="-1"
              width={@cols + 2}
              height={@rows + 2}
              class="fog"
              mask="url(#fog)"
            />

            <g style={place(@maze, @goal)}><.cup open={@got == @keys_total} /></g>

            <g class="mover" style={place(@maze, @player)} data-follow>
              <.wizard facing={@facing} avatar={@avatar} />
            </g>
          </svg>
        </div>

        <div class="dpad" aria-label="Movement buttons">
          <button type="button" data-dir="up" aria-label="Up" class="up">
            <.icon name="up" />
          </button>
          <button type="button" data-dir="left" aria-label="Left" class="left">
            <.icon name="left" />
          </button>
          <button type="button" data-dir="down" aria-label="Down" class="down">
            <.icon name="down" />
          </button>
          <button type="button" data-dir="right" aria-label="Right" class="right">
            <.icon name="right" />
          </button>
        </div>
      </div>

      <aside class="side">
        <div class="card">
          <div class="stats">
            <div class="stat">
              <span class="label">Time</span><span class="v">{format_time(@elapsed)}</span>
            </div>
            <div class="stat"><span class="label">Moves</span><span class="v">{@moves}</span></div>
            <div class="stat">
              <span class="label">Keys</span>
              <span class="keys-row">
                <svg
                  :for={i <- 1..@keys_total}
                  viewBox="-0.35 -0.3 0.7 0.6"
                  class={i > @got && "missing"}
                >
                  <.key_icon />
                </svg>
              </span>
            </div>
          </div>
        </div>

        <div class="spells">
          <button
            class="spell"
            phx-click="cast"
            phx-value-spell="point_me"
            disabled={@spells.point_me == 0 or @phase != :playing}
          >
            <strong>Point Me</strong><small>next few steps</small><span class="left">{@spells.point_me}</span>
          </button>
          <button
            class="spell"
            phx-click="cast"
            phx-value-spell="lumos"
            disabled={@spells.lumos == 0 or @phase != :playing}
          >
            <strong>Lumos Maxima</strong><small>{if @dark, do: "light the whole map", else: "the whole route"}</small><span class="left">{@spells.lumos}</span>
          </button>
        </div>

        <div :if={@dark or @shifting} class="mods">
          <span :if={@dark} class="mod-tag">darkness</span>
          <span :if={@shifting} class="mod-tag">shifting · {@shifts} shifts</span>
        </div>

        <button class="btn btn-ghost btn-sm leave" phx-click="setup">Leave the maze</button>
      </aside>

      <div :if={@message} class="toast" role="status">{@message}</div>

      <.victory :if={@phase == :won} {assigns} />
    </section>
    """
  end

  defp victory(assigns) do
    ~H"""
    <div class="overlay">
      <div class="card victory" role="dialog" aria-labelledby="win-title">
        <div class="victory-head">
          <svg viewBox="-0.45 -0.45 0.9 0.9"><.cup open={true} /></svg>
          <div>
            <h2 id="win-title">You reached the Cup</h2>
            <p class="score">{@result.score} <small>points</small></p>
          </div>
        </div>

        <p :if={@house} class="muted" style="margin: 0.8rem 0 0">
          Added to <.house_chip house={@house} />
        </p>
        <p :if={!@house} class="muted" style="margin: 0.8rem 0 0">
          <a href={~p"/maze#sorting"}>Choose a house</a> and your points will count for the House Cup.
        </p>

        <dl class="breakdown">
          <div>
            <dt>Maze size</dt>
            <dd>+{@result.base}</dd>
          </div>
          <div>
            <dt>Speed ({format_time(@result.elapsed)})</dt>
            <dd>+{@result.time_bonus}</dd>
          </div>
          <div>
            <dt>Route ({@result.efficiency}% efficient)</dt>
            <dd>+{@result.path_bonus}</dd>
          </div>
          <div :if={@result.penalty > 0}>
            <dt>Spells cast</dt>
            <dd>−{@result.penalty}</dd>
          </div>
          <div :if={@result.mult > 1}>
            <dt>Enchantments</dt>
            <dd>×{@result.mult}</dd>
          </div>
        </dl>

        <div class="note">
          <span class="hand">a note from the Library</span>
          <p>
            You took <b>{@moves}</b>
            moves. A breadth-first search over every order of the keys
            says the shortest route was
            <b>{@optimal}</b>{if @shifting, do: " (before the hedges moved)"}.
            This maze was built by <b>{Spellbook.generator(@algo).name}</b>.
          </p>
          <a href={~p"/maze/library?algo=#{@algo}"}>See how it works</a>
        </div>

        <div class="actions">
          <button class="btn btn-primary" phx-click="again" phx-mounted={JS.focus()}>
            Another maze
          </button>
          <button class="btn btn-ghost" phx-click="setup">Change settings</button>
          <a class="btn btn-ghost" href={~p"/maze/house-cup"}>House Cup</a>
        </div>
      </div>
    </div>
    """
  end
end
