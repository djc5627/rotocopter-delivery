# Spec: several days in a run
Status: built. Branch: `feature/run-days`.

## Goal
The greybox board stops being a single day. A run is a work week of five
days, Monday to Friday, each a little busier than the last. A day plays as
now (countdown, customers in phases, the bell or three strikes), and the
countdown says which day it is. When a day ends with the bell, the results
screen says "Monday done!", shows the day's numbers and the run's total so
far, and its button starts the next day ("Start Tuesday"). Three strikes in
any one day ends the run: "Three strikes!", the run's total and how far it
got, and Play again starts a new run on Monday. Finishing Friday ends the run
with "Week done!". The best run total is saved.

Design: `docs/design/gameplay.md` ("Run loop", "A day", "Ramping up",
"Pressures and losing"); roadmap Version 2, "Several days in a run". Builds
on the day loop (`docs/project/specs/day_loop.md`). The design's run ends on
a Sunday finale with the Postmaster; for now a run is Monday to Friday with
no finale (the user's call, 2026-12-15).

## Rules
- **Days:** a run is the days of a `RunPlan` resource, in order. The
  greybox week (`data/run/greybox_week.tres`) has five, named Monday,
  Tuesday, Wednesday, Thursday, Friday.
- **Each day's numbers** come from its `DayPlan` (starting values, to tune
  in play; the current single day is roughly Tuesday):

  | Day | phase_customers | phase_waiting | patience_time (s) | thief first_delay / interval (s) | Customers |
  |---|---|---|---|---|---|
  | Monday | 3, 6, 2 | 1, 2, 2 | 45 | 25 / 25 | 11 |
  | Tuesday | 3, 8, 3 | 1, 3, 2 | 40 | 20 / 20 | 14 |
  | Wednesday | 3, 9, 3 | 2, 3, 2 | 38 | 18 / 18 | 15 |
  | Thursday | 4, 10, 3 | 2, 4, 2 | 36 | 16 / 16 | 17 |
  | Friday | 4, 12, 4 | 2, 4, 3 | 34 | 15 / 14 | 20 |

- **Run state** lives in `RunState`, a class with static vars and static
  funcs (like `PlayerJoin`'s controller memory), so it survives the scene
  reload between days without an autoload: whether a run is going, the day
  index (0-based), the run total before today, the run's seed, and each
  finished day's record (name, score, served, customers, strikes, thieves
  stopped).
  - `start_new_run(seed := 0)`: day 0, total 0, records cleared; seed 0
    picks a random seed (never 0).
  - `finish_day(record)`: adds the record and its score to the total.
  - `advance()`: next day index. `is_last_day(plan)`, `day_name(plan)`.
  - `day_seed()`: a seed for today from the run seed and the day index
    (e.g. `hash([seed, day_index])`, never 0), so a run replays the same.
  - `reset()` for tests.
- **Strikes reset each morning.** Each day starts with 0 strikes (as now);
  the third strike in a day ends the run.
- **Score:** the team score shown on the HUD is the run total. At the start
  of each day the board's BoardDeliveries starts at the run total before
  today, so everything that reads `deliveries.score` shows the run total.
  The day's own score is `deliveries.score - start`.
- **Starting a day:** a `BoardRun` node on the board, in `_ready`, starts a
  new run if none is going, then applies today's DayPlan before the day
  starts: the CustomerSpawner's phase_customers, phase_waiting,
  patience_time and spawn_seed (today's seed), the ThiefSpawner's
  first_delay and interval and spawn_seed (today's seed + 1), and the
  deliveries' starting score. The ThiefSpawner's countdown must use the
  new first_delay even though its `_ready` already ran: add
  `ThiefSpawner.set_delays(first, interval)`, which also resets the wait to
  `first` while no thief has come yet.
- **The countdown** shows the day's name above the number: the DayBanner
  gets a second, smaller line (`@export day_name_font_size = 64`) that shows
  `BoardRun.day_name()` while counting down and during "Go!", and hides
  after. With no BoardRun (tests, other levels) it stays hidden.
- **The day during play:** the HUD (BoardScore, with a `run: BoardRun`
  export) shows the day to the left of the day bar, mirroring "Bell" on the
  right: "Wednesday · 3/5" (day name, then day number / day count), same
  size and look as "Bell" (`@export day_gap = 12` px from the bar). With no
  BoardRun it's hidden.
- **Debug skip (for playtests):** a `RunDebugSkip` node on the board jumps
  ahead without playing the day.
  - Inputs: F2 on the keyboard, or both sticks pressed in together (L3 + R3)
    on any controller: the skip fires when the second stick goes down while
    the first is still held.
  - L3 and R3 also toggle aim assist and tilt-shift on their own
    (BoardCamera). The chord mustn't change them: BoardCamera ignores an
    aim_assist or tilt_shift press while the other stick is already held,
    and RunDebugSkip, when it fires, toggles back whichever of the two the
    first stick's press changed (or BoardCamera exposes a way to undo its
    last stick toggle; the implementer picks the simpler).
  - What it does: during a day (countdown or running), the day is recorded
    as finished with the numbers so far (as if the bell rang, no strikes
    added) and the next day starts at once (RunState.advance, scene
    reload, no results screen). On the last day it ends the day by the
    bell instead (`BoardDay.end_day(false)`), so "Week done!" shows. On the
    results screen between days it does what the button does.
  - `?day=N` in the web page's address starts a new run on day N (1-based,
    clamped to the plan) when the board first loads and no run is going.
  - `@export enabled = true`, on in every build for now (the game is in
    playtesting); turn it off before a public release (noted in
    Out of scope).
- **Ending a day:** when BoardDay ends, BoardRun records the day in
  RunState (score, served, customers, strikes, thieves stopped).
  - Bell on a day that isn't the last: the run goes on.
  - Bell on the last day: the run is won ("Week done!").
  - Third strike: the run is over ("Three strikes!").
- **The results screen** (DayResults, with a `run: BoardRun` export; with
  none it works as now):
  - Title: "Monday done!" (bell, not the last day), "Week done!" (bell on
    the last day), "Three strikes!" (run over).
  - Rows: Day score, Served ("11 / 14"), Strikes, Thieves stopped, Run total.
    At the end of the run (week done or three strikes) also Days ("3 / 5",
    days finished with the bell) and Best (best run total), with "New best!"
    when this run's total beats it.
  - The best run total is saved in `user://board_best.cfg`, section "board",
    key "best_run", only when the run ends. A total of 0 is never a best.
  - Button: "Start Tuesday" between days; "Play again" when the run is over.
    Its press (button, ui_accept or any elf's action, after arm_delay, as
    now) calls `RunState.advance()` or `RunState.start_new_run()`, then
    reloads the scene (reload_on_play_again).
- Controllers stay with their elves across every reload (PlayerJoin
  already does this).

## Where it fits
- `systems/run/day_plan.gd`: `class_name DayPlan extends Resource`:
  `@export day_name`, `phase_customers`, `phase_waiting`, `patience_time`,
  `thief_first_delay`, `thief_interval`.
- `systems/run/run_plan.gd`: `class_name RunPlan extends Resource`:
  `@export days: Array[DayPlan]`.
- `data/run/greybox_week.tres`: the five days above.
- `systems/run/run_state.gd`: `class_name RunState extends RefCounted`,
  static only.
- `systems/run/board_run.gd`: `class_name BoardRun extends Node`: exports
  `plan: RunPlan`, `day: BoardDay`, `spawner: CustomerSpawner`,
  `thief_spawner: ThiefSpawner`, `deliveries: BoardDeliveries`. Funcs:
  `day_name()`, `day_number()` (1-based), `day_count()`, `is_last_day()`,
  `day_start_score()`, `day_score()`, `is_run_over()` (three strikes),
  `is_week_done()`, `next_day_name()`. Signal `run_ended(won: bool)`.
  It must apply the plan before BoardDay starts the spawner (the spawner
  has auto_start off, so any time in `_ready` works).
- `systems/thief/thief_spawner.gd`: `set_delays()`.
- `ui/day_banner/day_banner.gd`: the day-name line.
- `ui/board_score/board_score.gd`: the day label left of the day bar.
- `systems/run/run_debug_skip.gd`: `class_name RunDebugSkip extends Node`,
  exports `run: BoardRun`, `results: DayResults`, `enabled`.
- `camera/board_camera.gd`: stick toggles ignore the L3 + R3 chord.
- `ui/day_results/day_results.gd`: run-aware titles, rows, best and button.
- `levels/greybox_board/greybox_board.tscn`: a BoardRun node wired to the
  week plan, BoardDay, spawner, thief spawner and deliveries; DayBanner and
  DayResults get `run`.

## Steps
### 1. Run data and RunState (implementer) [after: -]
- Files: `systems/run/day_plan.gd`, `systems/run/run_plan.gd`,
  `systems/run/run_state.gd`, `data/run/greybox_week.tres`,
  `tests/run/run_state_test.gd`.
- Done when: the week plan loads with five days and the table's numbers;
  RunState starts, records, advances and resets as the rules say.
- Tests: the week has 5 days named Monday to Friday, with Monday's and
  Friday's numbers as in the table; start_new_run gives day 0, total 0, a
  non-zero seed; finish_day adds the score to the total; advance moves to
  day 1; is_last_day is false on day 0 and true on day 4; day_seed differs
  between days and is the same for the same run seed and day; a fixed seed
  gives the same day seeds twice; reset clears it all.

### 2. BoardRun applies the day (implementer) [after: 1]
- Files: `systems/run/board_run.gd`, `systems/thief/thief_spawner.gd`
  (`set_delays`), `tests/run/board_run_test.gd`.
- Done when: a board-like test world with a BoardRun plays the plan's day:
  the spawner's numbers and seeds and the thief spawner's delays are
  today's, the score starts at the run total, and the day's end is
  recorded.
- Tests (build a small world like `tests/day/board_day_test.gd`, with a
  two-day plan made in code; `RunState.reset()` first):
  - with no run going, a run starts on day 0 and the spawner has day 0's
    phases, patience and a non-zero seed; the thief spawner's first thief
    is due at day 0's first_delay (fails without set_delays);
  - set RunState to day 1 with a run total of 500: day 1's numbers apply,
    `deliveries.score` starts at 500, and a delivery makes day_score() its
    points only;
  - ending the day by the bell records the day (served, strikes, score) and
    the total; on the last day is_week_done() is true and run_ended(true)
    fires; ending by three strikes gives is_run_over() and run_ended(false).

### 3. The day on the countdown and the HUD (implementer) [after: 2]
- Files: `ui/day_banner/day_banner.gd`, `ui/board_score/board_score.gd`,
  `tests/ui/day_hud_test.gd`.
- Done when: with a BoardRun, the banner shows the day's name above the
  count and "Go!", and hides it after; the HUD shows "Monday · 1/5" left of
  the bar all day; with no BoardRun neither shows.
- Tests: the day-name line reads the BoardRun's day_name() while counting
  down and is hidden once the day runs; the HUD's day label reads
  "<name> · <n>/<count>" and sits left of the bar (its right edge left of
  the bar's left edge); with no BoardRun both are hidden throughout.

### 4. Run-aware results (implementer) [after: 2]
- Files: `ui/day_results/day_results.gd`, `tests/ui/day_results_test.gd`
  (keep its no-run checks), a new `tests/ui/run_results_test.gd`.
- Done when: the titles, rows, best and button follow the rules.
- Tests (`best_path` set to a test file, reload off):
  - the bell on day 1 of 2: "Monday done!", Day score and Run total rows,
    no Best row, button "Start Tuesday", pressing it advances RunState to
    day 1 and doesn't start a new run, and saves no best;
  - the bell on the last day: "Week done!", Days "2 / 2", Best and "New
    best!", best_run saved; button "Play again" starts a new run;
  - three strikes on day 1 of 2: "Three strikes!", Days "0 / 2", the total
    saved as best when it beats the old one and is above 0;
  - with no BoardRun the old single-day screen is unchanged.

### 5. Debug skip (implementer) [after: 4]
- Files: `systems/run/run_debug_skip.gd`, `camera/board_camera.gd`,
  `tests/run/run_debug_skip_test.gd`, `tests/player/` camera toggle tests
  if they need updating.
- Done when: the skip rules hold.
- Tests (a small world with a two- or three-day plan, reload replaced by a
  flag or signal the test can see):
  - F2 during day 1 of 3 records day 1 and advances RunState to day 2, with
    no results screen; pressing it during the countdown does the same;
  - on the last day F2 ends the day by the bell ("Week done!" path);
  - L3 held then R3 pressed (joypad button events through
    Input.parse_input_event, device 0) fires the skip, and aim assist and
    tilt-shift end as they were before the chord (fails without the undo);
  - L3 alone still toggles aim assist; R3 alone still toggles tilt-shift;
  - with enabled off nothing happens;
  - the `?day=N` parse is a static func (string in, day index out) tested
    directly: "?day=3" → 2, "?day=99" → last, "?day=0" and "" → no change.

### 6. The board plays a week (main session) [after: 3, 4, 5]
- Files: `levels/greybox_board/greybox_board.tscn`,
  `tests/board/day_board_test.gd`, `tests/board/board_test.gd` if needed.
- Done when: the board starts a run on Monday, each "Start <day>" goes to
  the next, and the week ends on Friday or on three strikes.
- Tests: the board has a BoardRun with the week plan, wired to its day,
  spawner, thief spawner and deliveries, and DayBanner, BoardScore and
  DayResults point at it; it has a RunDebugSkip wired to the BoardRun and
  DayResults; with `RunState.reset()` the board's first day is Monday with
  Monday's phases. Tests that load the board call `RunState.reset()` first
  so one test's run doesn't leak into the next.

## Out of scope / open questions
- The Sunday finale and the Postmaster; Saturday and Sunday.
- Tips, perks and other between-day choices; the newspaper; the hub.
- A new home, path or troublemaker on later days.
- Fewer customers for fewer players (Version 2's player-count scaling).
- Quitting a run part-way (there's no menu yet; closing the game drops it).
- Turning the debug skip off for a public release.
- Losing on a late day throws the run away; long-term progression (currency
  earned per run, spent between runs) is what will soften that later.
- Whether the day's own best still matters (only the best run is kept).

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 41k / 15 | none |
| 2 | godot-implementer | 62k / 15 | public `CustomerSpawner.set_seed()` instead of poking its RNG |
| 4 | godot-implementer | 57k / 20 | none |
| 3 | godot-implementer | 63k / 36 | none |
| 5 | godot-implementer | 75k / 18 | none |
| 6 | main session | - | - |
