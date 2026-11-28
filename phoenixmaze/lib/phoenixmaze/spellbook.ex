defmodule Phoenixmaze.Spellbook do
  @moduledoc """
  The Library's content: what every algorithm does, how it works, and what it
  is good (and bad) at. Kept as plain data so pages and tests can share it.
  """

  @generators [
    %{
      id: :backtracker,
      name: "Recursive Backtracker",
      title: "The Wandering Wand",
      family: "Depth-first search",
      summary:
        "Wander forward carving tunnels until you are boxed in, then retrace your steps until you find a cell with an unexplored neighbour.",
      steps: [
        "Pick a random cell, mark it visited and push it on a stack.",
        "Look at the cell on top of the stack. If it has unvisited neighbours, pick one at random, knock down the wall between them, and push it.",
        "If it has none, pop it — you are backtracking.",
        "Stop when the stack is empty."
      ],
      pseudo: """
      stack = [random_cell]
      while stack not empty:
        cell = top(stack)
        options = unvisited neighbours of cell
        if options:
          next = random(options)
          carve(cell, next); push(next)
        else:
          pop()
      """,
      time: "O(n)",
      space: "O(n) for the stack",
      texture:
        "Long, twisting corridors and very few dead ends. The solution path is usually long — great for a challenging game maze.",
      fact:
        "This is the most popular algorithm for game mazes. Its long 'river' of corridors is exactly what makes it feel like getting lost.",
      legend: [{3, "current cell"}, {4, "on the stack"}, {1, "finished"}]
    },
    %{
      id: :prim,
      name: "Prim's Algorithm",
      title: "The Spreading Ink Blot",
      family: "Minimum spanning tree",
      summary:
        "Grow the maze outward from one cell like ink soaking into parchment, always attaching a random cell from the edge of the blot.",
      steps: [
        "Start with one cell inside the maze; its neighbours form the frontier.",
        "Pick a random frontier cell and connect it to a random neighbour already inside.",
        "Add its outside neighbours to the frontier.",
        "Repeat until the frontier is empty."
      ],
      pseudo: """
      inside = {random_cell}
      frontier = neighbours(random_cell)
      while frontier not empty:
        f = random(frontier)
        carve(f, random(neighbours(f) ∩ inside))
        inside += f
        frontier += neighbours(f) − inside
      """,
      time: "O(n log n) with a heap (O(n²) naive)",
      space: "O(n)",
      texture:
        "Lots of short dead ends branching off everywhere and a short solution. Looks 'spiky' and radiates out from the start.",
      fact:
        "Robert Prim published this in 1957 to design cheap telephone networks — mazes are just spanning trees with random weights.",
      legend: [{2, "frontier"}, {1, "inside the maze"}]
    },
    %{
      id: :kruskal,
      name: "Kruskal's Algorithm",
      title: "The Joining of Houses",
      family: "Minimum spanning tree · union–find",
      summary:
        "Start with every cell as its own little island. Shuffle every wall, and knock one down whenever it separates two different islands.",
      steps: [
        "Put every cell in its own set.",
        "Shuffle the list of all interior walls.",
        "For each wall: if the cells on either side are in different sets, remove the wall and merge the sets.",
        "If they are already in the same set, keep the wall — removing it would create a loop."
      ],
      pseudo: """
      sets = each cell alone
      for wall (a, b) in shuffle(all_walls):
        if find(a) != find(b):
          carve(a, b)
          union(a, b)
      """,
      time: "O(n α(n)) — practically linear",
      space: "O(n)",
      texture:
        "Many short dead ends, similar to Prim's, but with no visible centre — corridors appear all over the grid at once.",
      fact:
        "The union–find structure it relies on is one of the fastest data structures known: α(n) is the inverse Ackermann function, which is under 5 for any n that fits in the universe.",
      legend: [{1, "joined"}]
    },
    %{
      id: :aldous_broder,
      name: "Aldous–Broder",
      title: "The Drunken Owl",
      family: "Random walk · uniform spanning tree",
      summary:
        "Fly around completely at random. Whenever you land on a cell you have never seen, carve a passage from where you came from.",
      steps: [
        "Start at a random cell.",
        "Move to a random neighbour.",
        "If it has not been visited, carve the wall between them.",
        "Repeat until every cell has been visited."
      ],
      pseudo: """
      cell = random_cell
      while unvisited cells remain:
        next = random(neighbours(cell))
        if next unvisited: carve(cell, next)
        cell = next
      """,
      time: "O(n log n) expected; very slow to finish",
      space: "O(n)",
      texture:
        "Perfectly unbiased: every possible maze is equally likely. The catch is the walk wastes ages re-visiting cells near the end.",
      fact:
        "It produces a *uniform spanning tree* — mathematically the fairest possible maze. Watch how long the last few cells take!",
      legend: [{3, "the owl"}, {1, "visited"}]
    },
    %{
      id: :wilson,
      name: "Wilson's Algorithm",
      title: "The Self-Correcting Quill",
      family: "Loop-erased random walk · uniform spanning tree",
      summary:
        "Take a random walk from an outside cell until you hit the maze — erasing any loop you make along the way — then carve that path in.",
      steps: [
        "Add one random cell to the maze.",
        "Pick a cell not in the maze and random-walk from it.",
        "If the walk crosses itself, erase the loop.",
        "When the walk touches the maze, carve the whole walk into it.",
        "Repeat until every cell is in the maze."
      ],
      pseudo: """
      maze = {random_cell}
      while cells outside maze:
        path = [random outside cell]
        until last(path) in maze:
          next = random(neighbours(last(path)))
          if next in path: erase loop back to next
          else: append next
        carve along path
      """,
      time: "O(n log n) expected; slow start, fast finish",
      space: "O(n)",
      texture:
        "Unbiased, exactly like Aldous–Broder, but it is the opposite in speed: the first walk is slow and it accelerates as the maze grows.",
      fact:
        "David Wilson found this in 1996. It samples the same perfectly fair distribution as Aldous–Broder, usually much faster.",
      legend: [{4, "current walk"}, {1, "in the maze"}]
    },
    %{
      id: :hunt_and_kill,
      name: "Hunt-and-Kill",
      title: "The Seeker",
      family: "Random walk with scanning",
      summary:
        "Like the backtracker, but instead of retracing steps when stuck, it hunts across the grid for an unvisited cell next to the maze.",
      steps: [
        "Random-walk to unvisited neighbours, carving as you go (the 'kill').",
        "When stuck, scan the grid row by row (the 'hunt') for an unvisited cell beside a visited one.",
        "Connect it to the maze and start walking again.",
        "Stop when the hunt finds nothing."
      ],
      pseudo: """
      cell = random_cell
      loop:
        while cell has unvisited neighbours:
          next = random one; carve(cell, next); cell = next
        cell = scan for unvisited cell touching the maze
        if none: stop
        carve(cell, a visited neighbour)
      """,
      time: "O(n²) worst case (because of scanning)",
      space: "O(1) extra — no stack needed!",
      texture:
        "Long winding passages like the backtracker, with slightly more dead ends. Uses almost no memory.",
      fact:
        "Because it needs no stack, Hunt-and-Kill can generate enormous mazes on tiny devices.",
      legend: [{3, "current cell"}, {2, "row being hunted"}, {1, "visited"}]
    },
    %{
      id: :binary_tree,
      name: "Binary Tree",
      title: "The Lazy Prefect",
      family: "Cell-by-cell, no memory",
      summary:
        "For each cell, flip a coin: carve north or carve east. That's it — the simplest maze algorithm there is.",
      steps: [
        "Visit every cell in any order.",
        "Carve a passage either north or east, chosen at random.",
        "On the top row you can only go east; in the rightmost column only north."
      ],
      pseudo: """
      for each cell:
        options = [north, east] that exist
        if options: carve(cell, random(options))
      """,
      time: "O(n)",
      space: "O(1) — needs to remember nothing",
      texture:
        "Strong diagonal bias. The top row and right column are always one long straight corridor, and you can always reach the top-right by only going up and right.",
      fact:
        "Every cell has exactly one 'parent' (north or east), which makes the maze a binary tree rooted at the top-right corner — hence the name.",
      legend: [{1, "processed"}]
    },
    %{
      id: :sidewinder,
      name: "Sidewinder",
      title: "The Basilisk's Path",
      family: "Row-by-row",
      summary:
        "Go along each row building 'runs' of eastward passages. When you close a run, carve north from one random cell in it.",
      steps: [
        "Work row by row, left to right.",
        "Add the cell to the current run. Randomly decide whether to keep going east or close the run.",
        "Keep going: carve east. Close: pick a random cell from the run and carve north, then start a new run.",
        "The top row is always one long run."
      ],
      pseudo: """
      for each row:
        run = []
        for each cell in row:
          run += cell
          if at east edge or (not top row and coin flip):
            carve north from random(run); run = []
          else:
            carve east
      """,
      time: "O(n)",
      space: "O(cols) — only the current run",
      texture:
        "The top row is one long corridor and there is a vertical bias — paths tend to snake upwards. Easier to solve bottom-up.",
      fact:
        "Sidewinder only ever needs to remember the current row, so it can generate infinitely tall mazes.",
      legend: [{4, "current run"}, {1, "done"}]
    },
    %{
      id: :division,
      name: "Recursive Division",
      title: "The Room of Requirement",
      family: "Wall adding · divide and conquer",
      summary:
        "Start with an empty room. Build a wall across it with one doorway, then do the same to each half — over and over.",
      steps: [
        "Begin with a grid that has no interior walls.",
        "Split the chamber with a horizontal or vertical wall, leaving one random gap.",
        "Recursively divide each of the two sub-chambers.",
        "Stop when a chamber is only one cell wide."
      ],
      pseudo: """
      divide(chamber):
        if chamber too small: return
        draw wall across chamber with one gap
        divide(first half)
        divide(second half)
      """,
      time: "O(n)",
      space: "O(log n) recursion",
      texture:
        "Long straight walls and a boxy, rectangular look. You can often spot the big first walls.",
      fact:
        "It is the only algorithm here that *adds walls* instead of carving passages. It is also fractal — each room looks like a mini version of the whole maze.",
      legend: []
    },
    %{
      id: :origin_shift,
      name: "Origin Shift",
      title: "The Shifting Maze",
      family: "Rooted tree rewiring",
      summary:
        "Every cell points to a neighbour, and all arrows lead to one 'origin'. Move the origin one step and re-point the arrows — the maze is always perfect, and it never stops changing.",
      steps: [
        "Start from any perfect maze stored as arrows that all flow towards the origin.",
        "Make the origin point to a random neighbour.",
        "Make that neighbour point nowhere — it is the new origin.",
        "Repeat as many times as you like. One wall appears, one disappears, and the maze stays perfect."
      ],
      pseudo: """
      # every cell has next[cell]; next[origin] = nil
      repeat k times:
        n = random(neighbours(origin))
        next[origin] = n
        next[n] = nil
        origin = n
      """,
      time: "O(1) per shift",
      space: "O(n)",
      texture:
        "After enough shifts it looks like a uniformly random maze. Its superpower is that it can morph a maze live while someone is inside it.",
      fact:
        "Shared by CaptainLuma in 2024, it powers this game's Shifting Maze mode — just like the hedges in the Triwizard maze that move around the champions.",
      legend: [{7, "origin"}, {1, "cell"}]
    }
  ]

  @solvers [
    %{
      id: :bfs,
      name: "Breadth-First Search",
      title: "The Ripple Charm",
      family: "Graph search · shortest path",
      summary:
        "Explore in rings: first every cell one step away, then every cell two steps away, and so on, like a ripple spreading across the Black Lake.",
      steps: [
        "Put the start in a queue.",
        "Take the oldest cell out of the queue and add its unvisited neighbours to the back.",
        "Remember which cell you came from.",
        "When you reach the goal, follow those breadcrumbs back to the start."
      ],
      pseudo: """
      queue = [start]; parent[start] = nil
      while queue:
        cell = dequeue()
        if cell == goal: return trace_back(goal)
        for n in open neighbours(cell) not seen:
          parent[n] = cell; enqueue(n)
      """,
      time: "O(V + E)",
      space: "O(V)",
      texture:
        "Always finds the shortest path, even in mazes with loops — but explores in every direction equally.",
      fact: "BFS is how the game's Point Me spell knows where to send you.",
      legend: [{9, "in the queue"}, {8, "explored"}, {5, "path"}]
    },
    %{
      id: :dfs,
      name: "Depth-First Search",
      title: "The Reckless Seeker",
      family: "Graph search",
      summary:
        "Charge down one corridor as far as it goes. At a dead end, back up to the last junction and try the next way.",
      steps: [
        "Push the start on a stack.",
        "Move to any unvisited open neighbour and push it.",
        "If there is none, pop (back up).",
        "The stack itself is the path when you reach the goal."
      ],
      pseudo: """
      stack = [start]
      while top(stack) != goal:
        options = unvisited open neighbours(top)
        if options: push(random(options))
        else: pop()
      return stack
      """,
      time: "O(V + E)",
      space: "O(V)",
      texture:
        "Can get lucky or very unlucky. In a perfect maze it finds the only path; with loops it may find a long one.",
      fact: "This is basically what you do when you play a maze by hand.",
      legend: [{3, "current"}, {4, "on the stack"}, {8, "dead branch"}, {5, "path"}]
    },
    %{
      id: :astar,
      name: "A* Search",
      title: "The Marauder's Guess",
      family: "Informed (heuristic) search",
      summary:
        "Like BFS, but it peeks at the map: it prefers cells that are both close to the start and seem close to the goal.",
      steps: [
        "Score each cell f = g + h: g is steps taken so far, h is a guess of steps left (here, Manhattan distance).",
        "Always expand the cell with the lowest f from a priority queue.",
        "Update a neighbour whenever you find a shorter way to it.",
        "Stop when the goal is expanded."
      ],
      pseudo: """
      open = {start: h(start)}
      while open:
        cell = lowest f in open
        if cell == goal: return trace_back(goal)
        for n in open neighbours(cell):
          if g(cell)+1 < g(n):
            g(n) = g(cell)+1; parent[n] = cell
            open[n] = g(n) + h(n)
      """,
      time: "O(E log V)",
      space: "O(V)",
      texture:
        "Shortest path guaranteed (the heuristic never overestimates). Usually explores far fewer cells than BFS — compare the numbers!",
      fact: "A* was invented in 1968 for Shakey, the first robot that could plan its own route.",
      legend: [{9, "open set"}, {8, "closed set"}, {5, "path"}]
    },
    %{
      id: :wall_follower,
      name: "Wall Follower",
      title: "The Right-Hand Rule",
      family: "Local rule · no map needed",
      summary:
        "Put your right hand on the wall and never take it off. In a perfect maze you are guaranteed to reach the exit.",
      steps: [
        "At every step, try in order: turn right, go straight, turn left, turn around.",
        "Take the first direction that is not blocked.",
        "Keep going until you reach the goal."
      ],
      pseudo: """
      while cell != goal:
        for dir in [right, straight, left, back]:
          if open(dir): turn(dir); step(); break
      """,
      time: "O(V) in a perfect maze",
      space: "O(1) — you need no memory at all",
      texture:
        "Works for any 'simply connected' maze, but can loop forever if the goal is on an island or the maze has loops.",
      fact:
        "It works because a perfect maze's walls are all connected — following one traces the outline of the whole tree.",
      legend: [{3, "you"}, {8, "walked"}, {5, "path"}]
    },
    %{
      id: :dead_end_fill,
      name: "Dead-End Filling",
      title: "The Petrifying Spell",
      family: "Elimination",
      summary:
        "Find every dead end and fill it in, then fill the cells that become new dead ends. Whatever is left is the solution.",
      steps: [
        "Find every dead end (a cell with only one opening), other than start and goal.",
        "Fill it in, which may turn its neighbour into a new dead end.",
        "Keep filling until there are no dead ends left.",
        "The unfilled cells form the solution."
      ],
      pseudo: """
      queue = all dead ends except start, goal
      while queue:
        cell = pop(queue); fill(cell)
        for n in open neighbours(cell) not filled:
          if openings(n) == 1: push(n)
      """,
      time: "O(V)",
      space: "O(V)",
      texture:
        "Looks at the whole maze at once, rather than walking through it. Great for solving on paper!",
      fact:
        "You can do this with a pencil on a printed maze — it's how many people solve puzzle-book mazes quickly.",
      legend: [{6, "filled"}, {5, "path"}]
    }
  ]

  @concepts [
    %{
      title: "A maze is a graph",
      body:
        "Every cell is a node and every passage is an edge. Generating a maze means choosing which edges exist; solving one means finding a route between two nodes."
    },
    %{
      title: "Perfect mazes are spanning trees",
      body:
        "A perfect maze has exactly one path between any two cells — no loops, no unreachable corners. That is a spanning tree: with n cells it always has exactly n − 1 passages."
    },
    %{
      title: "Bias and texture",
      body:
        "Different algorithms choose different trees. Some create long corridors (low dead-end count), some create many short branches. Uniform algorithms like Wilson's pick every possible maze with equal probability."
    },
    %{
      title: "Search strategies",
      body:
        "A queue gives you breadth-first search (shortest paths), a stack gives you depth-first search, and a priority queue with a good guess gives you A*."
    }
  ]

  def generators, do: @generators
  def solvers, do: @solvers
  def concepts, do: @concepts
  def generator(id), do: Enum.find(@generators, &(&1.id == id))
  def solver(id), do: Enum.find(@solvers, &(&1.id == id))

  @doc "Find an algorithm by its string id (safe: never creates atoms)."
  def lookup(kind, id) when is_binary(id) do
    list = if kind == :solver, do: @solvers, else: @generators
    Enum.find(list, &(Atom.to_string(&1.id) == id))
  end

  @state_labels %{
    1 => "done",
    2 => "frontier",
    3 => "current",
    4 => "active",
    5 => "path",
    6 => "filled",
    7 => "origin",
    8 => "explored",
    9 => "queued"
  }
  def state_class(k), do: Map.get(@state_labels, k, "blank")
end
