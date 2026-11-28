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

  @avatars [
    %{id: "wren", name: "Wren", blurb: "tousled hair, oval specs"},
    %{id: "juniper", name: "Juniper", blurb: "two buns and a spellbook"},
    %{id: "pip", name: "Pip", blurb: "starry hat and freckles"}
  ]
  @avatar_ids Enum.map(@avatars, & &1.id)

  def avatars, do: @avatars
  def valid_avatar?(id), do: id in @avatar_ids

  @doc """
  The player: a chibi student wizard (big head, tiny robe, house scarf, lit
  wand). Three original characters to choose from: Wren, Juniper and Pip.
  Facing is a CSS class so the browser can flip it instantly while moving.
  """
  attr :facing, :atom, default: :right
  attr :avatar, :string, default: "wren"

  def wizard(assigns) do
    assigns =
      assign(
        assigns,
        :avatar,
        if(valid_avatar?(assigns.avatar), do: assigns.avatar, else: "wren")
      )

    ~H"""
    <g class="wiz">
      <g class={["wiz-flip", @facing == :left && "face-left"]}>
        <g transform="scale(0.0098) translate(0 -2)">
          <ellipse cx="0" cy="46" rx="21" ry="5" fill="rgba(74,51,32,.22)" />
          <%!-- hair that sits behind the head --%>
          <%= if @avatar == "juniper" do %>
            <circle cx="-24" cy="-34" r="11" fill="#5a3825" />
            <circle cx="24" cy="-34" r="11" fill="#5a3825" />
            <path d="M-27 -12 Q-30 14 -20 20 L20 20 Q30 14 27 -12 Z" fill="#5a3825" />
          <% end %>
          <%!-- tiny body --%>
          <ellipse cx="-7" cy="43" rx="5.5" ry="3.2" fill="#1d1b24" />
          <ellipse cx="7" cy="43" rx="5.5" ry="3.2" fill="#1d1b24" />
          <path d="M-13 12 Q-19 28 -18 41 Q0 46 18 41 Q19 28 13 12 Z" fill="#2a2733" />
          <path d="M-4 13 L0 26 L4 13 Z" class="scarf-a" />
          <%!-- wand arm --%>
          <path
            d="M11 20 Q17 24 20 22"
            stroke="#2a2733"
            stroke-width="6"
            stroke-linecap="round"
            fill="none"
          />
          <circle cx="21" cy="21" r="3.6" fill="#f7d6b5" />
          <line
            x1="21"
            y1="21"
            x2="32"
            y2="7"
            stroke="#7a5230"
            stroke-width="2.8"
            stroke-linecap="round"
          />
          <circle cx="33" cy="6" r="8" class="wand-glow" />
          <circle cx="33" cy="6" r="3" class="wand-tip" />
          <%= if @avatar == "juniper" do %>
            <g transform="rotate(-12 -18 28)">
              <rect
                x="-26"
                y="20"
                width="14"
                height="17"
                rx="2"
                fill="#8e5bd8"
                stroke="#4a3320"
                stroke-width="1.2"
              />
              <rect x="-24" y="22" width="2" height="13" fill="#f2b705" />
            </g>
          <% end %>
          <%!-- scarf --%>
          <rect x="-14" y="8" width="28" height="7" rx="3.5" class="scarf-a" />
          <rect x="-5" y="8" width="3.5" height="7" class="scarf-b" />
          <rect x="4" y="8" width="3.5" height="7" class="scarf-b" />
          <rect x="7" y="13" width="7" height="14" rx="2" class="scarf-a" />
          <rect x="7" y="17" width="7" height="2.6" class="scarf-b" />
          <rect x="7" y="22.5" width="7" height="2.6" class="scarf-b" />
          <%!-- big round head --%>
          <circle cx="0" cy="-14" r="26" fill="#f7d6b5" stroke="#4a3320" stroke-width="1.2" />
          <ellipse cx="-14" cy="-3" rx="5" ry="3" fill="#f59a9a" opacity=".65" />
          <ellipse cx="14" cy="-3" rx="5" ry="3" fill="#f59a9a" opacity=".65" />
          <%!-- big shiny eyes --%>
          <ellipse cx="-9" cy="-10" rx="4.6" ry="6" fill="#2b1d14" />
          <ellipse cx="9" cy="-10" rx="4.6" ry="6" fill="#2b1d14" />
          <circle cx="-7.3" cy="-12.6" r="1.9" fill="#fff" />
          <circle cx="10.7" cy="-12.6" r="1.9" fill="#fff" />
          <circle cx="-10.4" cy="-7.6" r="0.9" fill="#fff" />
          <circle cx="7.6" cy="-7.6" r="0.9" fill="#fff" />
          <path
            d="M-3.5 0 Q0 3.4 3.5 0"
            stroke="#7a3b2e"
            stroke-width="1.6"
            fill="none"
            stroke-linecap="round"
          />
          <%!-- hair and hats in front --%>
          <%= case @avatar do %>
            <% "juniper" -> %>
              <path
                d="M-26 -12 Q-27 -40 0 -41 Q27 -40 26 -12 Q22 -26 12 -24 Q4 -34 -4 -25 Q-14 -32 -26 -12 Z"
                fill="#5a3825"
              />
              <path
                d="M17 -34 l2 4.2 4.6 .6 -3.4 3.2 .9 4.6 -4.1 -2.2 -4.1 2.2 .9 -4.6 -3.4 -3.2 4.6 -.6 Z"
                fill="#f2b705"
                stroke="#9a7300"
                stroke-width=".8"
              />
            <% "pip" -> %>
              <ellipse cx="-21" cy="-20" rx="7" ry="10" fill="#d9a95b" />
              <ellipse cx="21" cy="-20" rx="7" ry="10" fill="#d9a95b" />
              <path d="M-22 -28 Q0 -22 22 -28 Q18 -36 0 -37 Q-18 -36 -22 -28 Z" fill="#d9a95b" />
              <circle cx="-14" cy="-6" r="0.9" fill="#b0703a" />
              <circle cx="-11.5" cy="-4" r="0.9" fill="#b0703a" />
              <circle cx="14" cy="-6" r="0.9" fill="#b0703a" />
              <circle cx="11.5" cy="-4" r="0.9" fill="#b0703a" />
              <ellipse cx="0" cy="-31" rx="32" ry="6.5" fill="#3b3354" />
              <path d="M-18 -32 Q-6 -58 12 -76 Q6 -52 19 -32 Z" fill="#3b3354" />
              <path
                d="M-1 -52 l1.6 3.3 3.6 .5 -2.6 2.5 .6 3.6 -3.2 -1.7 -3.2 1.7 .6 -3.6 -2.6 -2.5 3.6 -.5 Z"
                fill="#f2b705"
              />
              <circle cx="9" cy="-40" r="1.4" fill="#f2b705" />
            <% _ -> %>
              <path
                d="M-27 -14 Q-31 -42 -4 -42 Q8 -50 18 -40 Q30 -36 27 -14 Q22 -27 14 -23 Q12 -33 4 -26 Q-4 -34 -10 -25 Q-18 -31 -27 -14 Z"
                fill="#2b2230"
              />
              <path d="M2 -42 Q6 -54 14 -52 Q8 -49 7 -42" fill="#2b2230" />
              <ellipse
                cx="-9"
                cy="-10"
                rx="7.6"
                ry="6.8"
                fill="rgba(255,255,255,.18)"
                stroke="#3a2a22"
                stroke-width="1.8"
              />
              <ellipse
                cx="9"
                cy="-10"
                rx="7.6"
                ry="6.8"
                fill="rgba(255,255,255,.18)"
                stroke="#3a2a22"
                stroke-width="1.8"
              />
              <path d="M-1.4 -10.5 Q0 -12 1.4 -10.5" stroke="#3a2a22" stroke-width="1.6" fill="none" />
          <% end %>
        </g>
      </g>
    </g>
    """
  end

  @doc "A small framed portrait of an avatar, for pickers."
  attr :avatar, :string, required: true

  def avatar_portrait(assigns) do
    ~H"""
    <svg class="portrait" viewBox="-0.55 -0.78 1.1 1.3" aria-hidden="true">
      <.wizard avatar={@avatar} />
    </svg>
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
