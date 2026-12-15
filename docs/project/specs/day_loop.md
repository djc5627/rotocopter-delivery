# Spec: day loop with strikes
Status: built. Branch: `feature/day-loop`.

## Goal
The greybox board stops running forever. It opens on a short countdown
("3, 2, 1, Go!"), then a day of a set number of customers comes out in a
rhythm: a trickle, a busy peak, then the last few. The bell rings once the
last customer is served or gone: "Day done!". Every customer lost (patience
ran out, or a thief got away with their package) is a strike, shown as three
marks at the top of the screen, under a day bar that fills as customers are
served or lost. The third strike ends the day at once:
"Three strikes!". Either way a short results screen follows with a big Play
again, which any elf's action button presses.

Design: `docs/design/gameplay.md` ("A day", "Pressure and losing"),
roadmap Version 1 ("A day", "Strikes"). The morning prep is a plain countdown
for now: there's nothing to prepare until the handcart exists.

## Rules
- **Countdown:** the board loads with the elves free to walk, no customers
  and no thieves. A big centre banner counts 3, 2, 1 (one number a second),
  then "Go!" for a moment, and the day starts.
  `@export countdown_time = 3.0` (s), `@export go_time = 0.8` (s, how long
  "Go!" shows).
- **Customers in a day:** a day is phases. Phase *i* has
  `phase_customers[i]` customers, and while they come at most
  `phase_waiting[i]` wait at once. A new one comes out `respawn_delay`
  (4 s, as now) after a waiting slot frees, as now; when a phase allows more
  at once than are waiting, the extra ones come out `respawn_delay` apart
  too, not all at once. The first customer comes out at "Go!".
  `@export phase_customers = [3, 8, 3]`, `@export phase_waiting = [1, 3, 2]`
  (starting values: 14 customers, roughly 3 to 4 minutes).
  With no phases (the default on CustomerSpawner) it keeps `waiting_count`
  waiting forever, exactly as today, so the existing tests and the test
  ride don't change.
- **The bell:** once every customer of the day has come out and none is
  still waiting (all served or given up), the day is done: "Day done!".
- **Strikes:** each customer who gives up is one strike (this already
  includes a thief getting away, which makes the customer give up). The
  third ends the day at once: "Three strikes!".
  `@export max_strikes = 3`.
- **When the day ends** (either way): no more customers come out, the
  waiting ones' patience stops (rings hidden), and no more thieves come; a
  thief already out carries on but nothing it does counts any more. Elves can
  still walk. After `@export results_delay = 2.0` (s) the results screen
  shows.
- **Patience toggle (P / D-pad up)** stays: with patience off, only thieves
  can cause strikes.
- **Results screen:** title "Day done!" (warm) or "Three strikes!" (red),
  then big rows: Score, Served (served / the day's customers, e.g. "11 / 14"),
  Strikes ("2 / 3"), Thieves stopped, and Best (the best score on this
  device), with "New best!" when this day's score beats it. A big "Play
  again" button. Pressing it,
  `ui_accept`, or any elf's action button (`Elf.act_pressed()`) reloads the
  board, but only `@export arm_delay = 0.8` (s) after the screen appears,
  so a press in flight at the bell doesn't skip it.
- **Best score:** kept in `user://board_best.cfg` (ConfigFile, section
  "board", key "best"). Saved when the results show, if the score beats it.
  "New best!" only for a score above 0 that beats the old best.
- **Play again keeps the controllers:** each elf keeps the controller it had,
  so no one presses A to join again. A controller that's no longer
  connected is forgotten.
- **Served** counts the results "handed_over", "doorstep", "mailbox" and
  "lawn" from BoardDeliveries. **Thieves stopped** counts "thief".
- **Top of the screen:** a **day bar** across the top, above the score: a
  wide strip (`@export bar_width = 520` px, `@export bar_height = 18` px,
  outlined) that fills from left to right with the share of the day's
  customers served or lost, with a "Bell" label at its right end. Empty
  during the countdown. Under the score, the strikes as three big letter
  X's: struck ones red, the rest dim grey (a plain "X" so any font has it).
  The newest one pops when struck. With no day wired (test ride, old tests)
  there's no bar and BoardScore shows "Missed N" as now.
- **Customers still waiting at the third strike** stay on their doorsteps,
  with no patience ring, until the board reloads.

## Where it fits
- `systems/delivery/customer_spawner.gd` (CustomerSpawner): day mode.
  - `@export auto_start := true`: off, no customer comes until `start()`.
  - `@export phase_customers := PackedInt32Array()`,
    `@export phase_waiting := PackedInt32Array()`, paired by index; empty
    means endless with `waiting_count`.
  - `func start()`: starts spawning (no-op if already started).
  - `func stop()`: no more spawns, pending ones dropped; waiting customers'
    patience stops and rings hide. They stay on their doorsteps and can
    still be served (it doesn't count for anything after the end).
  - `func day_customers() -> int`: sum of `phase_customers` (0 = endless).
  - `var spawned_count := 0`: customers that have come out.
  - `signal all_done`: emitted once, with phases, when `spawned_count`
    reached `day_customers()` and no one is waiting any more (served or
    gave up). Never emitted without phases or after `stop()`.
  - The respawn logic becomes one "top up" each physics frame: the target
    is the current phase's waiting count (the phase of customer number
    `spawned_count`); while waiting + pending is below the target and
    spawned + pending is below the day's total, add a pending spawn with
    `respawn_delay`. `start()` spawns the first phase's target at once.
    Endless mode: target `waiting_count`, no total, so it behaves as today.
- `systems/day/board_day.gd` (new, `class_name BoardDay`, extends Node).
  - Exports: `spawner: CustomerSpawner`, `thief_spawner: ThiefSpawner`,
    `deliveries: BoardDeliveries`, `countdown_time`, `go_time`,
    `max_strikes`, `results_delay`.
  - `enum State { COUNTDOWN, RUNNING, OVER }`, `var state`.
  - In `_ready`: if wired, `thief_spawner.enabled = false` (its first_delay
    then counts from the day's start, since its countdown pauses while
    disabled). The spawner must have `auto_start` off (the level sets it).
  - Counts down in `_physics_process`; at zero: `spawner.start()`,
    `thief_spawner.enabled = true`, state RUNNING, `day_started`.
  - `func countdown_left() -> float`, `func start_now()` (skips the
    countdown; for tests), `func end_day(out_of_strikes: bool)` (public so
    tests can end it).
  - Listens to `spawner.customer_gave_up` → `strikes += 1`,
    `strike_added(strikes)`; at `max_strikes` → `end_day(true)`. Ignored
    unless RUNNING.
  - Listens to `spawner.all_done` → `end_day(false)`.
  - Listens to `deliveries.delivered` → `served`, `thieves_stopped` (only
    while RUNNING).
  - `end_day`: state OVER, `spawner.stop()`, `thief_spawner.enabled =
    false`, emits `day_ended(out_of_strikes)`, then after `results_delay`
    emits `results_due`. Only once.
  - `func customers_to_go() -> int`: day customers − served − strikes from
    customers (not below 0).
  - `func day_progress() -> float`: 0 before the day starts, then
    1 − to_go / day customers (1 at the bell).
  - Signals: `day_started`, `strike_added(strikes: int)`,
    `day_ended(out_of_strikes: bool)`, `results_due`.
- `ui/day_banner/day_banner.gd` (new, `class_name DayBanner`, CanvasLayer,
  built in code like BoardScore). Export `day: BoardDay`. Shows the
  countdown numbers and "Go!", then hides; on `day_ended` shows "Day done!"
  or "Three strikes!" until `results_due`. Big, outlined, centred.
  `func banner_text() -> String` (empty when hidden) for tests.
- `ui/board_score/board_score.gd`: export `day: BoardDay`; with it, the
  day bar and the strike marks replace "Missed". `func strikes_text()` (e.g.
  "XX-" for 2 of 3: "X" struck, "-" not, for tests) and
  `func bar_fill() -> float` (the bar's shown share, for tests; -1 with no
  bar).
- `ui/day_results/day_results.gd` (new, `class_name DayResults`,
  CanvasLayer, built in code). Exports `day: BoardDay`,
  `deliveries: BoardDeliveries`, `arm_delay`,
  `best_path := "user://board_best.cfg"`,
  `reload_on_play_again := true`. Shows on `results_due`.
  `signal play_again`. `func is_showing()`, `func title_text()`,
  `func stat_text(label)`, `func is_new_best()`. Play again emits
  `play_again`, then (if `reload_on_play_again`)
  `get_tree().reload_current_scene()`.
- `systems/players/player_join.gd` (PlayerJoin): remembers each elf's
  controller across a reload in a `static var` (player_index → joypad id),
  set when a controller joins, erased when it disconnects. In `_ready`
  (deferred, since elves join "players" in their own `_ready`) it gives each
  elf its remembered controller if that controller is still connected
  (`Input.get_connected_joypads()`) and no other elf has it, emitting
  `joined`. `static func forget_all()` clears it (tests). The elf already
  ignores a held A until it's released, so the Play again press doesn't act.
- `levels/greybox_board/greybox_board.tscn`: a `BoardDay` node, a
  `DayBanner`, a `DayResults`; CustomerSpawner `auto_start = false` with the
  phases; BoardScore's `day` wired.

## Steps
### 1. Customer spawner day mode (implementer) [after: -]
- Files: `systems/delivery/customer_spawner.gd`,
  `tests/delivery/day_spawner_test.gd` (new).
- Done when: the spawner can wait for `start()`, follow phases to a fixed
  total, signal `all_done`, and `stop()`; with no phases it behaves as
  before (all existing tests pass unchanged).
- Tests (`day_spawner_test.gd`, own world like `customer_spawner_test.gd`:
  a floor and a row of homes, small `respawn_delay` and phases such as
  `[2, 3, 1]` / `[1, 2, 1]` to keep it short):
  - `auto_start` off: no customer after a few seconds; after `start()` the
    first phase's count waits. Fails if it spawns on ready.
  - Phase 1 (waiting 1): serving the customer brings the next after
    `respawn_delay`, never two at once. Fails if the phase limit is ignored.
  - Phase 2 (waiting 2): two wait at once, the second coming
    `respawn_delay` after the first (not the same frame).
  - The total: after serving everyone, `spawned_count` equals
    `day_customers()`, no more come out, and `all_done` fired once. Fails
    if it keeps spawning or never signals.
  - A give-up counts towards the total too (set a short `patience_time`
    on one run, or call `lose_customer`), and `all_done` still fires.
  - `stop()`: no further spawn after `respawn_delay`, the waiting
    customer's patience doesn't go down and its ring is hidden, and
    `all_done` never fires.
  - Endless (no phases): replacing a served customer still works (one
    quick check; the old tests cover the rest).

### 2. BoardDay (implementer) [after: 1]
- Files: `systems/day/board_day.gd` (new), `tests/day/board_day_test.gd`
  (new).
- Done when: a BoardDay counts down, starts the spawner and thief spawner,
  counts strikes, served and thieves stopped, and ends the day on the bell
  or the third strike.
- Tests (own world: homes, a CustomerSpawner with `auto_start` off and
  short phases, a ThiefSpawner, a BoardDeliveries, a BoardDay wired to
  them; `countdown_time` read from the node):
  - Before the countdown ends: no customers, thief spawner disabled,
    state COUNTDOWN. Just after: customers out, thief spawner enabled,
    state RUNNING, `day_started` fired.
  - A customer giving up (`lose_customer`) adds a strike and emits
    `strike_added(1)`.
  - The third strike ends the day with `day_ended(true)`, state OVER, the
    spawner stopped (no new customer after `respawn_delay`), thief spawner
    disabled; a fourth give-up adds no strike.
  - Serving everyone (with fewer than 3 strikes) ends it with
    `day_ended(false)`; `served` counts them. Fails if all_done isn't wired.
  - A "thief" result on BoardDeliveries (emit `delivered` by hand) adds to
    `thieves_stopped`; one after the end doesn't.
  - `results_due` fires `results_delay` after the end, not before, and
    only once.
  - `customers_to_go()` goes down by one for a serve and for a strike.

### 3. Banner and strike marks (implementer) [after: 2]
- Files: `ui/day_banner/day_banner.gd` (new),
  `ui/board_score/board_score.gd`, `tests/ui/day_hud_test.gd` (new).
- Done when: the countdown and end words show in the middle of the screen,
  and the top of the screen shows the day bar and strikes when a day is wired.
- Tests (a BoardDay with stub-light wiring from step 2's test, or a
  BoardDay whose state is driven with `end_day` and `lose_customer`):
  - The banner reads "3" at the start, "2" after one second, "Go!" right
    after the countdown, and is hidden after `go_time`.
  - After `end_day(true)`: "Three strikes!"; after `end_day(false)` (a new
    day): "Day done!".
  - `strikes_text()` is "---" at the start and "X--" after one strike.
  - `bar_fill()` is 0 before the day starts and goes up after a serve and
    after a strike (to 1 / total and 2 / total), reading the total from the
    spawner. With no day wired, `bar_fill()` is -1 and "Missed N" still
    shows as before (`missed_text()`), so `tests/ui/score_test.gd` passes
    unchanged.

### 4. Results screen (implementer) [after: 2]
- Files: `ui/day_results/day_results.gd` (new),
  `tests/ui/day_results_test.gd` (new).
- Done when: the screen appears on `results_due` with the title and stats,
  and Play again works from an elf's action button after `arm_delay`.
- Tests (`reload_on_play_again` off, `best_path` in `user://` with a
  test-only name, deleted at the start; listen for `play_again`):
  - Hidden during the day; shown after `results_due`.
  - Title "Three strikes!" after `end_day(true)`, "Day done!" otherwise.
  - Stats: Score, "Served" as "served / total", "Strikes" as "n / 3",
    "Thieves stopped", "Best".
  - Best: with no file, a score of 120 shows "New best!" and Best 120, and
    the file then holds 120. A second results screen (a fresh DayResults
    on the same path) with 80 shows Best 120 and no "New best!". A score
    of 0 is never a new best.
  - An elf's action press (simulate via `Input.action_press("p1_act")`
    with an Elf in the world, or the elf's own act) before `arm_delay`
    does nothing; after it, `play_again` fires once.

### 5. Controllers kept across Play again (implementer) [after: -]
- Files: `systems/players/player_join.gd`,
  `tests/elf/join_memory_test.gd` (new; see `tests/elf/join_test.gd`
  for how it fakes a joypad press with `handle_event`).
- Done when: after a reload, each elf has the controller it had, if it's
  still connected.
- Tests (`forget_all()` at the start and end):
  - Joining controller 0 to elf 1 remembers it: a fresh PlayerJoin with
    fresh elves in a new world gives elf 1 joypad 0 after a frame, and
    emits `joined`. Headless has no real joypads, so make the
    "is it connected" check go through a small overridable function (or
    an injectable list) the test can fake. Fails if nothing is restored.
  - A controller reported disconnected is forgotten: a fresh PlayerJoin
    gives no elf that controller.
  - A remembered controller that isn't connected now isn't given out.

### 6. Into the board (main session) [after: 3, 4, 5]
- Files: `levels/greybox_board/greybox_board.tscn`,
  `tests/board/board_test.gd`, `tests/board/day_board_test.gd` (new).
- Done when: playing the board shows the countdown, a day of 14 customers
  with strikes, and the results with Play again.
- Edit: add BoardDay (wired to the CustomerSpawner, ThiefSpawner and
  BoardDeliveries), DayBanner and DayResults; CustomerSpawner
  `auto_start = false` and the phases; BoardScore `day`. Reload the scene
  in the editor (`scene_open force_reload`).
- `board_test.gd`: it expects three customers at the start. Call
  `day.start_now()` first, and expect the first phase's waiting count
  (read `spawner.phase_waiting[0]`) instead of three where it counts.
  Keep the thief spawner disabled after starting the day.
- `day_board_test.gd`: on the real board, no customers before the
  countdown ends and one after; three `lose_customer` calls show
  "Three strikes!" and then the results screen. Point DayResults'
  `best_path` at a test file so the test doesn't touch the real best.

## Out of scope / open questions
- The real morning prep (loading up, the handcart): later, with the
  handcart.
- Several days, the newspaper and between-day choices: Version 2.
- How many customers suit one, two or four players: "Up to 4 players" item.
- Whether anything besides a lost customer is a strike (a broken window?).
- A bell sound and music: no audio yet.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 57k / 17 | none (it chose to refuse lose_customer after stop(), so a thief escaping after the end sends no one home) |
| 2 | godot-implementer | 68k / 20 | none |
| 3 | godot-implementer | 65k / 31 | none |
| 4 | godot-implementer | 62k / 16 | none |
| 5 | godot-implementer | 38k / 8 | none |
| 6 | main session | - | none |
