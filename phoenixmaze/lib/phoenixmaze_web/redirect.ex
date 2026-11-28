defmodule PhoenixmazeWeb.Redirect do
  @moduledoc false
  import Plug.Conn
  def init(opts), do: opts
  def call(conn, opts), do: conn |> Phoenix.Controller.redirect(to: opts[:to]) |> halt()
end
