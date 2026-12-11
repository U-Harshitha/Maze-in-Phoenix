defmodule PhoenixmazeWeb.ErrorHTML do
  @moduledoc """
  Error pages for HTML requests. They are self-contained (inline styles, no
  JavaScript) so they still render if something else is broken.
  """
  use PhoenixmazeWeb, :html

  def render(template, _assigns) do
    status = Phoenix.Controller.status_message_from_template(template)

    {title, text} =
      case template do
        "404" <> _ ->
          {"This corridor doesn't exist",
           "The hedges must have moved. Head back to the start and try another way."}

        _ ->
          {"Something went wrong", "A spell misfired on our side. Please try again in a moment."}
      end

    # a complete page of our own markup (no user input), so mark it safe
    Phoenix.HTML.raw(~s"""
    <!DOCTYPE html>
    <html lang="en">
    <head>
    <meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
    <title>#{status} · Maze of the Phoenix</title>
    <style>
    body{margin:0;min-height:100vh;display:grid;place-items:center;background:#efeeeb;color:#111114;font-family:system-ui,sans-serif;padding:1.5rem}
    main{max-width:28rem;text-align:center}
    p.code{font-family:ui-monospace,monospace;color:#8b8a93;margin:0}
    h1{font-size:1.8rem;margin:.4rem 0}
    p{color:#5d5d66;line-height:1.5}
    a{display:inline-block;margin-top:.8rem;padding:.7rem 1.1rem;border:1.5px solid #111114;border-radius:999px;box-shadow:2px 2px 0 #111114;background:#f2b705;color:#111114;font-weight:600;text-decoration:none}
    </style>
    </head>
    <body><main>
    <p class="code">#{status}</p>
    <h1>#{title}</h1>
    <p>#{text}</p>
    <a href="/maze">Back to the maze</a>
    </main></body>
    </html>
    """)
  end
end
