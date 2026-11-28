defmodule PhoenixmazeWeb.CoreComponents do
  @moduledoc "Small shared UI pieces."
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  attr :flash, :map, required: true

  def flash_group(assigns) do
    ~H"""
    <div class="flash-stack" aria-live="polite">
      <div
        :for={kind <- [:info, :error]}
        :if={msg = Phoenix.Flash.get(@flash, kind)}
        id={"flash-#{kind}"}
        class={"flash flash-#{kind}"}
        role="alert"
        phx-click={JS.push("lv:clear-flash", value: %{key: kind}) |> JS.hide(to: "#flash-#{kind}")}
      >
        {msg}
      </div>
    </div>
    """
  end

  @doc "A house crest chip, or a neutral one for the unsorted."
  attr :house, :string, default: nil
  attr :class, :string, default: nil

  def house_chip(assigns) do
    assigns = assign(assigns, :info, assigns.house && Phoenixmaze.Scores.house(assigns.house))

    ~H"""
    <span class={["house-chip", @house && "house-#{@house}", @class]}>
      <%= if @info do %>
        <span aria-hidden="true">{@info.crest}</span> {@info.name}
      <% else %>
        <span aria-hidden="true">🎩</span> Unsorted
      <% end %>
    </span>
    """
  end

  @doc "A coloured swatch matching a replay cell state."
  attr :state, :integer, required: true
  attr :label, :string, required: true

  def legend_item(assigns) do
    ~H"""
    <span class="legend-item">
      <i class={"swatch st-#{Phoenixmaze.Spellbook.state_class(@state)}"}></i>{@label}
    </span>
    """
  end

  def format_time(seconds) when is_integer(seconds) do
    m = div(seconds, 60)
    s = rem(seconds, 60) |> Integer.to_string() |> String.pad_leading(2, "0")
    "#{m}:#{s}"
  end
end
