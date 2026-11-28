defmodule PhoenixmazeWeb.Identity do
  @moduledoc """
  Who is playing. The wizard name and house live in the browser's
  localStorage and arrive as LiveView connect params, so no login is needed.
  """
  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [connected?: 1, get_connect_params: 1]

  alias Phoenixmaze.Scores

  def on_mount(:default, _params, _session, socket) do
    params = if connected?(socket), do: get_connect_params(socket) || %{}, else: %{}

    {:cont,
     socket
     |> assign(:wizard, clean_name(params["wizard"]))
     |> assign(:house, clean_house(params["house"]))
     |> assign(:avatar, clean_avatar(params["avatar"]))
     |> assign(:muted, params["muted"] == true)
     |> assign(:portfolio_url, Application.get_env(:phoenixmaze, :portfolio_url))}
  end

  def clean_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.slice(0, 24)
    |> case do
      "" -> nil
      n -> n
    end
  end

  def clean_name(_), do: nil

  def clean_house(house), do: if(Scores.valid_house?(house), do: house, else: nil)

  def clean_avatar(avatar),
    do: if(PhoenixmazeWeb.MapComponents.valid_avatar?(avatar), do: avatar, else: "wren")

  def display_name(nil), do: "A mysterious wizard"
  def display_name(name), do: name
end
