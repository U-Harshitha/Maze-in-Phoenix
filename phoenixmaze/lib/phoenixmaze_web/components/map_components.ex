defmodule PhoenixmazeWeb.MapComponents do
  @moduledoc """
  The drawn pieces of the enchanted map. Everything is SVG in "cell units":
  each maze cell is 1×1, so a piece drawn around (0, 0) sits in the middle
  of whatever cell it is translated to.
  """
  use Phoenix.Component

  alias Phoenixmaze.Maze

  @doc "Centre of a cell in map units."
  def center(maze, id) do
    {r, c} = Maze.coords(maze, id)
    {c + 0.5, r + 0.5}
  end

  @doc "CSS transform placing a piece on a cell (animated by `.mover`)."
  def place(maze, id) do
    {x, y} = center(maze, id)
    "transform: translate(#{x}px, #{y}px)"
  end

  @doc """
  Footprints for the most recent steps, newest first, fading with age —
  the way an enchanted map shows where someone has walked.
  `trail` is newest-first and its head is where the wizard stands now.
  """
  def footprints(maze, trail, limit \\ 28) do
    trail
    |> Enum.take(limit + 2)
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.drop(1)
    |> Enum.with_index()
    |> Enum.map(fn {[to, from], i} ->
      {x, y} = center(maze, to)
      rot = %{up: 0, right: 90, down: 180, left: -90}[Maze.direction(maze, from, to)]
      %{x: x, y: y, rot: rot, o: Float.round(0.75 * (1 - i / (limit + 1)), 2)}
    end)
  end

  attr :prints, :list, required: true

  def prints(assigns) do
    ~H"""
    <g class="prints">
      <g :for={p <- @prints} transform={"translate(#{p.x} #{p.y}) rotate(#{p.rot})"} opacity={p.o}>
        <ellipse cx="-0.1" cy="0.08" rx="0.055" ry="0.095" />
        <ellipse cx="0.1" cy="-0.09" rx="0.055" ry="0.095" />
      </g>
    </g>
    """
  end

  @doc """
  The player: a small hand-drawn wizard — untidy hair, round glasses, a
  lightning-bolt scar, a scarf in your house colours and a lit wand.
  """
  attr :facing, :atom, default: :right

  def wizard(assigns) do
    ~H"""
    <g class="wiz">
      <g transform={if @facing == :left, do: "scale(-0.0096 0.0096)", else: "scale(0.0096)"}>
        <ellipse cx="0" cy="44" rx="23" ry="6" fill="rgba(74,51,32,.25)" />
        <ellipse cx="-9" cy="42" rx="6" ry="3.5" fill="#1a1820" />
        <ellipse cx="9" cy="42" rx="6" ry="3.5" fill="#1a1820" />
        <path d="M-15 0 Q-24 22 -25 41 Q0 46 25 41 Q24 22 15 0 Z" fill="#26232e" />
        <path d="M-5 3 L0 22 L5 3 Z" class="scarf-a" />
        <path
          d="M13 7 Q22 14 27 6"
          stroke="#26232e"
          stroke-width="7"
          stroke-linecap="round"
          fill="none"
        />
        <circle cx="27" cy="5" r="4" fill="#f3cfa9" />
        <line
          x1="27"
          y1="5"
          x2="40"
          y2="-10"
          stroke="#6b4a2b"
          stroke-width="3"
          stroke-linecap="round"
        />
        <circle cx="41" cy="-11" r="9" class="wand-glow" />
        <circle cx="41" cy="-11" r="3.2" class="wand-tip" />
        <rect x="-15" y="-5" width="30" height="8" rx="4" class="scarf-a" />
        <rect x="-6" y="-5" width="4" height="8" class="scarf-b" />
        <rect x="4" y="-5" width="4" height="8" class="scarf-b" />
        <rect x="-14" y="1" width="8" height="19" rx="2" class="scarf-a" />
        <rect x="-14" y="6" width="8" height="3" class="scarf-b" />
        <rect x="-14" y="13" width="8" height="3" class="scarf-b" />
        <circle cx="-18.5" cy="-17" r="4" fill="#f3cfa9" stroke="#4a3320" stroke-width="1" />
        <circle cx="18.5" cy="-17" r="4" fill="#f3cfa9" stroke="#4a3320" stroke-width="1" />
        <circle cx="0" cy="-20" r="19" fill="#f3cfa9" stroke="#4a3320" stroke-width="1.2" />
        <path
          d="M-20 -22 Q-23 -40 -7 -42 Q-3 -49 6 -43 Q20 -43 21 -25 Q17 -33 11 -30 Q9 -37 3 -32 Q-3 -37 -8 -31 Q-14 -35 -20 -22 Z"
          fill="#2b1d14"
        />
        <path
          d="M1 -30 L-2 -26 L2 -25.5 L-1 -21.5"
          stroke="#c0392b"
          stroke-width="1.6"
          fill="none"
          stroke-linecap="round"
          stroke-linejoin="round"
        />
        <circle cx="-7" cy="-14.5" r="1.7" fill="#111" />
        <circle cx="7" cy="-14.5" r="1.7" fill="#111" />
        <circle
          cx="-7"
          cy="-15"
          r="5.6"
          fill="rgba(255,255,255,.25)"
          stroke="#111"
          stroke-width="1.8"
        />
        <circle cx="7" cy="-15" r="5.6" fill="rgba(255,255,255,.25)" stroke="#111" stroke-width="1.8" />
        <path d="M-1.4 -15.5 Q0 -17 1.4 -15.5" stroke="#111" stroke-width="1.6" fill="none" />
        <path
          d="M-4 -6 Q0 -3 4 -6"
          stroke="#4a3320"
          stroke-width="1.4"
          fill="none"
          stroke-linecap="round"
        />
      </g>
    </g>
    """
  end

  @doc "An enchanted key, drawn around (0, 0)."
  attr :class, :string, default: nil

  def key_icon(assigns) do
    ~H"""
    <g class={["key-icon", @class]}>
      <g transform="rotate(-30)">
        <path d="M0 0 H0.25 M0.17 0 V0.09 M0.24 0 V0.1" class="shaft" />
        <path d="M0 0 H0.25 M0.17 0 V0.09 M0.24 0 V0.1" class="shaft-fill" />
        <circle cx="-0.12" cy="0" r="0.12" class="bow" />
        <circle cx="-0.12" cy="0" r="0.045" fill="#f4ecda" />
      </g>
    </g>
    """
  end

  @doc "The Cup, drawn around (0, 0); glows once it is unsealed."
  attr :open, :boolean, default: false

  def cup(assigns) do
    ~H"""
    <g class={["cup", @open && "open"]}>
      <circle r="0.4" class="ring" />
      <path
        d="M-0.2 -0.06 Q-0.33 -0.06 -0.3 -0.16 Q-0.27 -0.22 -0.19 -0.18"
        fill="none"
        stroke="#4a3320"
        stroke-width="0.04"
      />
      <path
        d="M0.2 -0.06 Q0.33 -0.06 0.3 -0.16 Q0.27 -0.22 0.19 -0.18"
        fill="none"
        stroke="#4a3320"
        stroke-width="0.04"
      />
      <path d="M-0.2 -0.23 H0.2 Q0.21 0.03 0 0.06 Q-0.21 0.03 -0.2 -0.23 Z" class="bowl" />
      <rect x="-0.03" y="0.05" width="0.06" height="0.1" class="bowl" />
      <rect x="-0.13" y="0.14" width="0.26" height="0.07" rx="0.02" class="bowl" />
    </g>
    """
  end

  @doc "Small line icons used in the interface."
  attr :name, :string, required: true
  attr :class, :string, default: nil

  def icon(assigns) do
    ~H"""
    <svg
      class={@class}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="2"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      <%= case @name do %>
        <% "back" -> %>
          <path d="M15 18l-6-6 6-6" />
        <% "up" -> %>
          <path d="M6 15l6-6 6 6" />
        <% "down" -> %>
          <path d="M6 9l6 6 6-6" />
        <% "left" -> %>
          <path d="M15 6l-6 6 6 6" />
        <% "right" -> %>
          <path d="M9 6l6 6-6 6" />
        <% "sound" -> %>
          <path d="M4 9v6h4l5 4V5L8 9H4z" /><path d="M16.5 8.5a5 5 0 010 7" />
        <% "mute" -> %>
          <path d="M4 9v6h4l5 4V5L8 9H4z" /><path d="M17 9l5 6M22 9l-5 6" />
        <% "restart" -> %>
          <path d="M3 12a9 9 0 109-9 9 9 0 00-7 3.3" /><path d="M3 3v4h4" />
        <% "play" -> %>
          <path d="M7 5l12 7-12 7V5z" />
        <% "pause" -> %>
          <path d="M8 5v14M16 5v14" />
        <% "step" -> %>
          <path d="M6 5l9 7-9 7V5zM18 5v14" />
        <% "end" -> %>
          <path d="M4 5l7 7-7 7M12 5l7 7-7 7" />
        <% _ -> %>
          <circle cx="12" cy="12" r="8" />
      <% end %>
    </svg>
    """
  end
end
