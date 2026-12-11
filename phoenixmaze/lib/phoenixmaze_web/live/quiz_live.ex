defmodule PhoenixmazeWeb.QuizLive do
  use PhoenixmazeWeb, :live_view

  alias Phoenixmaze.{Quiz, Scores}

  @points_per_answer 15

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       page: :owl,
       page_title: "O.W.L. in Mazecraft",
       points_per_answer: @points_per_answer
     )
     |> new_exam()}
  end

  defp new_exam(socket) do
    assign(socket,
      questions: Quiz.draw(8),
      index: 0,
      chosen: nil,
      score: 0,
      finished: false,
      awarded: 0
    )
  end

  def handle_event("answer", %{"i" => raw}, %{assigns: %{chosen: nil, finished: false}} = socket) do
    q = Enum.at(socket.assigns.questions, socket.assigns.index)

    case Integer.parse(to_string(raw)) do
      {i, ""} when i >= 0 and i < length(q.options) -> {:noreply, answer(socket, q, i)}
      _ -> {:noreply, socket}
    end
  end

  def handle_event("answer", _params, socket), do: {:noreply, socket}

  # Only move on from an answered question, and award points exactly once.
  def handle_event("next", _params, %{assigns: %{chosen: chosen, finished: false}} = socket)
      when not is_nil(chosen) do
    %{index: index, questions: qs} = socket.assigns

    if index + 1 >= length(qs) do
      points = socket.assigns.score * @points_per_answer
      Scores.award(socket.assigns.house, points)

      {:noreply,
       socket |> assign(finished: true, awarded: points) |> push_event("sfx", %{name: "win"})}
    else
      {:noreply, assign(socket, index: index + 1, chosen: nil)}
    end
  end

  def handle_event("next", _params, socket), do: {:noreply, socket}

  def handle_event("retake", _params, socket), do: {:noreply, new_exam(socket)}

  # Anything else (stale or hand-crafted events) is ignored rather than crashing.
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp answer(socket, q, i) do
    correct = i == q.answer

    socket
    |> assign(chosen: i, score: socket.assigns.score + if(correct, do: 1, else: 0))
    |> push_event("sfx", %{name: if(correct, do: "key", else: "locked")})
  end

  def render(assigns) do
    ~H"""
    <section class="section-head">
      <h1>O.W.L. in Mazecraft</h1>
      <p class="lede">
        Eight questions. Each correct answer earns {@points_per_answer} points for your house.
      </p>
    </section>

    <section class="card exam">
      <%= if @finished do %>
        <% {letter, word} = Quiz.grade(@score, length(@questions)) %>
        <div class="grade">
          <div class={"grade-letter grade-#{letter}"}>{letter}</div>
          <h2>{word}</h2>
          <p>You answered <b>{@score}</b> of <b>{length(@questions)}</b> correctly.</p>
          <p :if={@house && @awarded > 0}>
            <b>{@awarded}</b> points to <.house_chip house={@house} />!
          </p>
          <p :if={!@house} class="muted">
            <a href={~p"/maze#sorting"}>Get sorted</a> to earn points for a house next time.
          </p>
          <div class="actions">
            <button class="btn btn-primary" phx-click="retake">Resit the exam</button>
            <a class="btn btn-ghost" href={~p"/maze/library"}>Study in the Library</a>
          </div>
        </div>
      <% else %>
        <% q = Enum.at(@questions, @index) %>
        <div class="exam-progress">
          <span>Question {@index + 1} of {length(@questions)}</span>
          <span>Score: {@score}</span>
        </div>
        <div class="progress"><i style={"width: #{@index * 100 / length(@questions)}%"}></i></div>
        <h2 class="question">{q.question}</h2>
        <div class="options">
          <button
            :for={{opt, i} <- Enum.with_index(q.options)}
            class={[
              "option",
              @chosen != nil && i == q.answer && "right",
              @chosen == i && i != q.answer && "wrong"
            ]}
            phx-click="answer"
            phx-value-i={i}
            disabled={@chosen != nil}
          >
            <span class="opt-letter">{<<?A + i>>}</span>{opt}
          </button>
        </div>
        <div :if={@chosen != nil} class="explain">
          <strong>{if @chosen == q.answer, do: "Correct.", else: "Not quite."}</strong>
          <p>{q.why}</p>
          <button class="btn btn-primary" phx-click="next">
            {if @index + 1 == length(@questions), do: "See my grade", else: "Next question →"}
          </button>
        </div>
      <% end %>
    </section>
    """
  end

  def handle_info(_, socket), do: {:noreply, socket}
end
