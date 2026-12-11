defmodule PhoenixmazeWeb.PagesTest do
  use PhoenixmazeWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Phoenixmaze.{Maze, Scores}
  alias Phoenixmaze.Maze.Solvers

  test "every page renders", %{conn: conn} do
    for {path, text} <- [
          {"/maze", "Maze of the Phoenix"},
          {"/maze/play", "Into the maze"},
          {"/maze/library", "The Library"},
          {"/maze/owl", "O.W.L. in Mazecraft"},
          {"/maze/house-cup", "The House Cup"}
        ] do
      {:ok, _view, html} = live(conn, path)
      assert html =~ text
    end
  end

  test "the bare host redirects to /maze and the health check answers", %{conn: conn} do
    assert redirected_to(get(conn, "/")) == "/maze"
    assert text_response(get(conn, "/maze/health"), 200) == "ok"
  end

  test "pages link to assets and the socket under /maze", %{conn: conn} do
    html = conn |> get("/maze/play") |> html_response(200)
    assert html =~ ~s(src="/maze/assets/app.js)
    assert html =~ ~s(href="/maze/assets/app.css)
    refute html =~ ~r{href="/(play|library|owl|house-cup)"}
  end

  defp assigns(view), do: :sys.get_state(view.pid).socket.assigns

  defp walk(view, path) do
    path
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.each(fn [a, b] ->
      dir = Maze.direction(assigns(view).maze, a, b)
      render_keydown(view, "key", %{"key" => arrow(dir)})
    end)
  end

  defp arrow(:up), do: "ArrowUp"
  defp arrow(:down), do: "ArrowDown"
  defp arrow(:left), do: "ArrowLeft"
  defp arrow(:right), do: "ArrowRight"

  test "a full game: collect keys, the Cup unlocks, the house gets points", %{conn: conn} do
    {:ok, view, _} =
      live(
        conn |> put_connect_params(%{"wizard" => "Tester", "house" => "hufflepuff"}),
        "/maze/play"
      )

    before = Enum.find(Scores.house_totals(), &(&1.id == "hufflepuff")).points

    view |> element("form.setup-form") |> render_change(%{"year" => "first", "algo" => "prim"})
    view |> element("form.setup-form") |> render_submit()

    a = assigns(view)
    assert a.phase == :playing
    assert MapSet.size(a.keys) == 1

    # walk straight to the Cup first: it must stay sealed
    walk(view, Solvers.shortest_path(a.maze, a.player, a.goal))
    assert assigns(view).phase == :playing
    assert render(view) =~ "The Cup is sealed"

    # fetch the key, then go to the Cup
    a = assigns(view)
    [key] = MapSet.to_list(a.keys)
    walk(view, Solvers.shortest_path(a.maze, a.player, key))
    assert MapSet.size(assigns(view).keys) == 0
    # footprints are drawn by the browser, into a layer the server leaves alone
    assert render(view) =~ ~s(class="prints trail" phx-update="ignore")
    a = assigns(view)
    walk(view, Solvers.shortest_path(a.maze, a.player, a.goal))

    a = assigns(view)
    assert a.phase == :won
    assert render(view) =~ "You reached the Cup"

    assert Enum.find(Scores.house_totals(), &(&1.id == "hufflepuff")).points ==
             before + a.result.score

    assert Enum.any?(Scores.top_runs(100), &(&1.name == "Tester"))
  end

  test "walls block movement and spells are limited", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/play")
    view |> element("form.setup-form") |> render_submit()
    a = assigns(view)

    blocked =
      Enum.find([:up, :left, :down, :right], &(Maze.move(a.maze, a.player, &1) == a.player))

    render_keydown(view, "key", %{"key" => arrow(blocked)})
    assert assigns(view).player == a.player
    assert assigns(view).moves == 0

    for _ <- 1..4, do: render_click(view, "cast", %{"spell" => "point_me"})
    assert assigns(view).spells.point_me == 0
    assert assigns(view).spells_used == 3
    assert assigns(view).hint != []
  end

  test "browser-predicted steps are checked and acknowledged by the server", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/play")
    view |> element("form.setup-form") |> render_submit()
    a = assigns(view)
    html = render(view)
    assert html =~ ~s(data-walls="#{Maze.wall_hex(a.maze)}")

    open = Enum.find([:right, :down], &(Maze.move(a.maze, a.player, &1) != a.player))
    blocked = Enum.find([:up, :left], &(Maze.move(a.maze, a.player, &1) == a.player))

    render_hook(view, "step", %{"dir" => to_string(open), "seq" => 1})
    assert assigns(view).player == Maze.move(a.maze, a.player, open)
    assert assigns(view).ack == 1

    # a step through a wall is refused but still acknowledged, so the browser snaps back
    here = assigns(view).player

    wall =
      Enum.find([:up, :down, :left, :right], &(Maze.move(a.maze, here, &1) == here)) || blocked

    render_hook(view, "step", %{"dir" => to_string(wall), "seq" => 2})
    assert assigns(view).player == here
    assert assigns(view).ack == 2
    assert render(view) =~ ~s(data-ack="2")
  end

  test "choosing an avatar dresses the wizard and remembers it", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/play")
    view |> element("button[phx-value-avatar=pip]") |> render_click()
    assert_push_event(view, "avatar", %{avatar: "pip"})
    view |> element("form.setup-form") |> render_submit()
    assert assigns(view).avatar == "pip"
    render_hook(view, "avatar", %{"avatar" => "not-a-wizard"})
    assert assigns(view).avatar == "wren"
  end

  test "shifting hedges keep the maze perfect", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/play")
    view |> element("form.setup-form") |> render_change(%{"shifting" => "true", "year" => "owl"})
    view |> element("form.setup-form") |> render_submit()
    before = assigns(view).maze
    for _ <- 1..5, do: send(view.pid, :shift)
    after_ = assigns(view).maze
    assert Maze.perfect?(after_)
    assert after_.links != before.links
    assert assigns(view).shifts == 5
  end

  test "the library generates, solves and compares", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/library?algo=wilson")
    assert render(view) =~ "Wilson"
    assert_push_event(view, "viz:load", %{mode: "generate", rows: 16})

    view |> element("button[phx-value-id=astar]") |> render_click()
    assert_push_event(view, "viz:load", %{mode: "solve", walls: walls})
    assert length(walls) == 256
    assert render(view) =~ "Solver report"

    html = view |> element("button", "Run the comparison") |> render_click()
    assert html =~ "Dead-End Filling"
  end

  test "the O.W.L. can be completed and grades you", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/owl")

    for _ <- 1..8 do
      q = Enum.at(assigns(view).questions, assigns(view).index)
      render_click(view, "answer", %{"i" => to_string(q.answer)})
      render_click(view, "next", %{})
    end

    assert render(view) =~ "Outstanding"
  end

  test "saving identity pushes it to the browser", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze")
    render_click(view, "pick_house", %{"house" => "ravenclaw"})
    view |> element("form.sorting-form") |> render_submit(%{"wizard" => "  Luna  "})
    assert_push_event(view, "identity", %{wizard: "Luna", house: "ravenclaw"})
  end

  test "the O.W.L. awards house points exactly once and can't be skipped", %{conn: conn} do
    {:ok, view, _} =
      live(conn |> put_connect_params(%{"house" => "slytherin"}), "/maze/owl")

    points = fn -> Enum.find(Scores.house_totals(), &(&1.id == "slytherin")).points end
    before = points.()

    # "next" without answering does nothing
    render_click(view, "next", %{})
    assert assigns(view).index == 0

    for _ <- 1..8 do
      q = Enum.at(assigns(view).questions, assigns(view).index)
      render_click(view, "answer", %{"i" => to_string(q.answer)})
      render_click(view, "next", %{})
    end

    assert points.() == before + 8 * 15
    # replaying "next" after the exam must not award again
    for _ <- 1..5, do: render_click(view, "next", %{})
    assert points.() == before + 8 * 15
  end

  test "malformed or unknown events are ignored instead of crashing", %{conn: conn} do
    {:ok, quiz, _} = live(conn, "/maze/owl")
    render_click(quiz, "answer", %{"i" => "not-a-number"})
    render_click(quiz, "answer", %{"i" => "99"})
    render_click(quiz, "made-up-event", %{})
    assert assigns(quiz).chosen == nil
    assert Process.alive?(quiz.pid)

    {:ok, lib, _} = live(conn, "/maze/library")
    render_change(lib, "size", %{"size" => "abc"})
    render_change(lib, "size", %{"size" => "100000"})
    assert assigns(lib).size == 16

    {:ok, play, _} = live(conn, "/maze/play")
    play |> element("form.setup-form") |> render_submit()
    render_hook(play, "step", %{"dir" => "sideways", "seq" => 1})
    render_hook(play, "step", %{"dir" => "up", "seq" => "x"})
    render_click(play, "cast", %{"spell" => "avada"})
    assert Process.alive?(play.pid)
    assert assigns(play).moves == 0
  end

  test "pages send a content security policy that allows the inline script", %{conn: conn} do
    conn = get(conn, "/maze")
    [csp] = get_resp_header(conn, "content-security-policy")
    assert csp =~ "default-src 'self'"
    assert csp =~ PhoenixmazeWeb.Layouts.house_script_hash()
    # byte-for-byte, or the browser would block it
    assert html_response(conn, 200) =~ "<script>#{PhoenixmazeWeb.Layouts.house_script()}</script>"
  end

  test "unknown pages get the friendly 404", %{conn: conn} do
    conn = get(conn, "/maze/no-such-room")
    assert html_response(conn, 404) =~ "Back to the maze"
  end

  test "starting uses the submitted form even if a change event never arrived", %{conn: conn} do
    {:ok, view, _} = live(conn, "/maze/play")

    # no phx-change first: submit straight away with the enchantments ticked
    render_submit(view, "start", %{
      "year" => "newt",
      "algo" => "wilson",
      "dark" => "true",
      "shifting" => "true"
    })

    a = assigns(view)
    assert a.phase == :playing
    assert {a.rows, a.cols} == {16, 16}
    assert a.dark and a.shifting and a.algo == :wilson
    assert %Phoenixmaze.Maze.OriginShift{} = a.shift
  end
end
