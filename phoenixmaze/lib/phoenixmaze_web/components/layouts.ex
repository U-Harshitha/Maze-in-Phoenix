defmodule PhoenixmazeWeb.Layouts do
  @moduledoc """
  This module holds different layouts used by your application.

  See the `layouts` directory for all templates available.
  The "root" layout is a skeleton rendered as part of the
  application router. The "app" layout is set as the default
  layout on both `use PhoenixmazeWeb, :controller` and
  `use PhoenixmazeWeb, :live_view`.
  """
  use PhoenixmazeWeb, :html

  embed_templates "layouts/*"

  # Inline so the saved house colours apply before first paint. The Content
  # Security Policy allows exactly this script by its hash (see Router).
  @house_script ~s|try{var h=localStorage.getItem("pm:house");if(h)document.documentElement.dataset.house=h}catch(e){}|
  @house_script_hash "sha256-" <> Base.encode64(:crypto.hash(:sha256, @house_script))

  def house_script, do: @house_script

  # Rendered as one string so no formatter can add whitespace inside the
  # tag: the CSP hash covers the script's exact text.
  def house_script_tag, do: "<script>" <> @house_script <> "</script>"
  def house_script_hash, do: @house_script_hash
end
