# Spec: day flow and money
Status: built (2026-12-19). Branch: `feature/day-flow-and-money`.

## Goal

Customers stop running out of patience. A day becomes a clock instead: 5 minutes, with customers coming out in waves at set times. Between waves the elves are free to gather and fish. The day's job is to deliver to **every** customer before time runs out. If someone is still waiting, or still to come, when the clock runs out, the run is lost and the next one starts on Monday. If everyone is served before the clock runs out, the bell rings early.

The score becomes **money**: $10 a delivery, $12 for a hand-over. Money carries from day to day within a run and is lost with it. It's what a later spec will spend between days. The best record becomes the furthest day reached.

Three things go at the same time, by the user's call: the aim assist (and its toggle), the patience toggle, and the F3 distance view.

Design refs:
- the 2026-12-19 rows in `docs/project/decisions.md` ("day flow and money" as next);
- `docs/project/roadmap.md`, the unticked "Day flow and money" item;
- the gather-and-fight direction: longer gather-to-delivery loops, with deliveries in batches.

## Rules

Every number is a starting value to tune in play.

### The day
- **Length:** `DayPlan.day_length := 300.0` (s). The clock starts at "Go!" and counts down.
- **Waves:** `DayPlan.wave_times: PackedFloat32Array` (s after "Go!") and `DayPlan.wave_sizes: PackedInt32Array` (customers in each wave), the same length. The sizes are fixed, with no randomness. The day's customers are the sum of `wave_sizes`.
- **When a wave is due:** as many of its customers come out at once as there are free cottages, up to the wave's size. The rest join the next wave. Customers held over from the last wave come out one at a time as cottages free.
- **No patience:** customers wait until served. There's no ring, no giving up and no strikes.
- **Bell (early):** once every wave has come out and every customer has been served, the day ends at once as a pass ("Monday done!", or "Week done!" on the last day).
- **Out of time:** when the clock reaches 0 and not every customer was served (some still waiting, or still to come), the day ends and the run is lost: "Out of time!" (red). Waiting customers stay where they are, as at today's third strike.
- **When the day ends:** as today. No more customers, no new thieves, and the pests walk off.
- **The sun** follows the clock: `Day.day_progress()` is the time elapsed over `day_length` (0 during the countdown, 1 at time out, and also 1 at an early bell).

### Money
- `Deliveries.score` stays the variable's name, but it now means the team's money. It never goes below 0.
- **Pay** (the `points` table): "handed_over" 12, and "doorstep", "mailbox" and "lawn" 10 each. Everything else is 0: thieves, pests, "wrong_item", "wrong_house", "bonk", "eaten", "stolen". There's no window result (it goes with the aim assist).
- **Popups** show money: "+$12" in gold under the word. Nothing shows for a 0 result's money, but its word still pops ("Shoo!", "Stolen!").
- **Run:** money carries from day to day (`RunState.run_total`, as now). A lost run starts the next on Monday with $0.

### Best record
- **Furthest day:** the best is the most days finished in one run, with money as the tiebreak. It's saved in `user://board_best.cfg` under keys `best_days_<layout>` and `best_money_<layout>`, replacing `best_run_<layout>`. It's saved when a run ends: by a loss, or by "Week done!".
- The results screen shows it as "Best: 3 / 5 days", plus "New best!" when beaten.

### The HUD (top of the screen)
- **Clock bar:** the day bar becomes a timer. It fills left to right with time elapsed, and the time left shows on it as "3:42". The day label "Monday · 1/5" stays on its left. During the countdown it reads the full time ("5:00"). (Changed in play, 2026-12-20: the "Bell" label was removed.)
- **Money:** where the score is now, "$120".
- **Customers left:** where the strikes were, centred under the bar: "4 customers left" (the day's customers not yet served), and "All served!" once it reaches 0.
- **No strikes** and no Missed count.

### Results screen
- **Title:** "Monday done!", "Week done!", or "Out of time!" (red).
- **Rows:** Money today, Served (for example "9 / 10"), Thieves stopped, Run money. When the run ends, add Days (for example "2 / 5") and Best.
- **Button:** "Start Tuesday", or "Play again" when the run is over.

### Removed
- **Aim assist:** `SoftLock` (`entities/elf/soft_lock.gd` and its node in `elf.tscn`), its odds, ring, target throws and window misses, the `aim_assist` input action, and its camera-label text. A carried box is thrown straight ahead (3.5 m, as with the assist off today), and a big box lobs 1 m.
  - `SoftLock.home_of()` (the home a customer waits at) is still needed by the hand-over and the mailbox hold. It moves to a static `Home.of_customer(character) -> Home`.
- **Patience toggle:** the `patience` input action (P, D-pad up), `CustomerSpawner.patience_enabled`, and the camera rig's `patience_on()`, `set_patience()` and label text.
- **F3 distance view:** the `DistanceDebug` node in `greybox_board.tscn`, its `distance_view` input action, and its touch debug button. The test helpers it holds (`counter_point`, `gate_point`, `label_text`) move to static functions on `WalkDistances` (`systems/board_layout/walk_distances.gd`), which stays for the layout tests. `distance_debug.gd` is deleted.
- **Kept:** `CustomerSpawner.lose_customer` and `customer_gave_up` stay for addressed packages (not used on the board), but `Day` no longer listens to them.

### Wild's week (`data/run/layouts/split_week.tres`, renamed `wild_week.tres`)
Waves at 0, 75, 150 and 225 s. Day length 300 s. Thief delays unchanged.

*Changed in play, 2026-12-20: the first wave moved to 30 s, so the first customers arrive after the elves have had a little time to gather. Changed in play again, 2026-12-21: the first wave is at 5 s, so the waves now come at 5, 90, 150 and 210 s (the wave sizes are unchanged). Waiting 30 s for the first customer felt too long. The times above are the spec's original (see [decisions](../decisions.md)).*

*Other playtest changes on this branch, after the spec (the rest of the decisions are in [decisions](../decisions.md)):*
- *2026-12-21: the day's beetles are already out on their routes at "Go!", not coming one at a time after the first customer. Ones that leave are still replaced every 6 s.*
- *2026-12-21: the customer's wanted item is a flat 2D speech bubble over the head (`CustomerIcons`, ui/customer_icons/), which replaces the 3D icon and its outline shader and blink. It's a white bubble with a thin dark edge, centred over the head on screen, and it pulses gently.*
- *2026-12-21: customers wear no cap (`customer_wears_cap` off). Bystanders keep theirs.*
- *2026-12-20: the order board's NEXT tickets show the whole next wave's orders, not just one, so elves can pack the wave ahead.*

| Day | Wave sizes | Customers |
|---|---|---|
| Monday | 2, 3, 3, 2 | 10 |
| Tuesday | 2, 3, 3, 3 | 11 |
| Wednesday | 3, 3, 3, 3 | 12 |
| Thursday | 3, 4, 3, 3 | 13 |
| Friday | 3, 4, 4, 3 | 14 |

`data/run/greybox_week.tres` (the board's fallback plan) gets the same week.

## Where it fits

- `systems/run/day_plan.gd`: drop `phase_customers`, `phase_waiting` and `patience_time`; add `day_length`, `wave_times` and `wave_sizes`. `customer_count()` sums `wave_sizes`.
- `systems/run/run.gd`: `_apply_day` copies the waves and `day_length`; there's no patience. `_on_day_ended(out_of_time)` ends the run on out of time.
- `systems/run/run_state.gd`: the record's "strikes" field goes. Money is `run_total`.
- `systems/run/run_debug_skip.gd`: no strikes. The skip ends the day as an early bell (a pass).
- `systems/delivery/customer_spawner.gd`: waves replace phases. Patience, rings, giving up by patience and `patience_enabled` go. `all_done` fires once every wave is out and every customer served. New: `wave_times`, `wave_sizes`, `customers_left() -> int`, and `held_over() -> int`.
- `systems/day/day.gd`: `day_length`, `time_left()`, a time-based `day_progress()`, and `out_of_time` (replacing `out_of_strikes`). `day_ended(out_of_time: bool)`. The strike signal and fields go.
- `systems/delivery/deliveries.gd`: money table, money popups, and the window code removed.
- `entities/elf/`: `elf.gd`, `elf.tscn` (the SoftLock node), `elf_throw.gd`, `elf_hand_over.gd`, `soft_lock.gd` (deleted).
- `world/neighbourhood/home.gd`: `static func of_customer(character) -> Home`.
- `camera/camera_rig.gd`: the aim and patience toggles and their label text go. Tilt-shift stays.
- `ui/hud/hud.gd`, `ui/day_results/day_results.gd`, `ui/day_banner/day_banner.gd`, `ui/touch_controls/touch_controls.gd` (no distances button).
- `world/environment/day_sky.gd` reads `day_progress()` (unchanged API).
- `project.godot`: remove the `aim_assist`, `patience` and `distance_view` actions.
- `levels/greybox_board/greybox_board.tscn`: the DistanceDebug node, and the spawner's phase props. `levels/greybox_board/layouts/wild.tscn`: the week's path.
- `systems/board_layout/walk_distances.gd`, `distance_debug.gd` (deleted).

## Steps

### 1. Remove the aim assist (implementer) [after: -]
- **Files:** delete `entities/elf/soft_lock.gd` (and its `.uid`) and `tests/elf/soft_lock_test.gd`; edit `elf.gd`, `elf.tscn`, `elf_throw.gd`, `elf_hand_over.gd`, `home.gd` (`of_customer`), `deliveries.gd` (window result, window shouts and `_break_window` go), and `camera_rig.gd` (the aim toggle and label). Update every test that touches the soft lock or windows (grep `SoftLock`, `soft_lock`, `window`). Tests that only switch it off just drop that line.
- **Done when:** no file mentions `SoftLock`, the elf throws straight ahead, the hand-over and mailbox hold still find a customer's home, and the full suite passes. The `aim_assist` action stays in `project.godot` until step 2, and nothing reads it.
- **Tests:**
  - `throw_test` / `free_throw_test` keep the straight throw (3.5 m) and the big-box lob (1 m).
  - A new check in `tests/neighbourhood/open_home_test.gd`: `Home.of_customer` finds a home through its customer slot, and through the customer spot when the slot is empty. Fails if it measures from the doorstep marker.
  - `hand_over_test` and `mailbox_hold_test` still pass.

### 2. Remove the patience toggle and the distance view (main session) [after: 1]
- **Files:**
  - `project.godot`: drop the `aim_assist`, `patience` and `distance_view` actions. Check `git diff project.godot`.
  - `camera_rig.gd`: drop `patience_on`, `set_patience` and the label text.
  - `customer_spawner.gd`: drop `patience_enabled`. Patience itself stays until step 4.
  - `greybox_board.tscn`: drop the DistanceDebug node. Reload it in the editor.
  - `touch_controls.gd`: drop the distances button.
  - `walk_distances.gd`: take over `counter_point`, `gate_point` and `label_text`, then delete `distance_debug.gd`.
  - Update `patience_test` (the toggle checks go), `touch_debug_buttons_test`, `board_test`, `post_office_test`, `layouts_test`, `walk_distances_test` and `counter_point_test`, so they call the `WalkDistances` statics. The checks of the view itself (labels, lines) go.
- **Done when:** F3, P and L do nothing; the phone's debug buttons have no distances button; the full suite passes.
- **Tests:** existing tests updated. `walk_distances_test` keeps its gate-point check against `WalkDistances.gate_point`.

### 3. Money (implementer) [after: 1]
- **Files:**
  - `deliveries.gd`: the points table becomes money, the popups show "+$12", and a 0 result shows only its word.
  - `hud.gd`: show "$120" instead of the score.
  - `day_results.gd`: label the rows "Money today" and "Run money", with values as "$…".
  - Tests that read points (`deliveries_test`, `hud_test`, `pest_score_test`, `stolen_test`, `open_delivery_test`, `mailbox_hold_test`, `wrong_house_test`, `orders_test`, `board_test`) read the values from `Deliveries.points` rather than hard-coding them. Where a test pins a value on purpose, it pins the spec's.
- **Done when:** a hand-over adds 12 and pops "+$12"; a lawn throw adds 10; a whacked beetle adds 0 and pops "Shoo!" with no money line; the HUD reads "$12" after one hand-over.
- **Tests:**
  - `deliveries_test`: hand-over 12, lawn 10, mailbox 10, and thief, pest, wrong item and stolen all 0.
  - `hud_test`: the label reads "$" + the score.
  - Each fails if the table isn't changed.

### 4. Waves, no patience (implementer, plus main session for `greybox_board.tscn`) [after: 2]
- **Files:**
  - `day_plan.gd`, `customer_spawner.gd` (waves replace phases; patience, rings and giving up by patience go), `run.gd` (`_apply_day`).
  - `data/run/greybox_week.tres` and `data/run/layouts/split_week.tres`: the week from the table above.
  - `tests/layouts/test_layout_a.tscn` and `test_layout_b.tscn`: their plan props.
  - Delete `tests/delivery/patience_test.gd`.
  - Rework the tests that set phases or patience (grep `phase_customers`, `phase_waiting`, `patience_time`) to set waves.
  - The main session removes the spawner's `phase_customers` and `phase_waiting` from `greybox_board.tscn` and reloads it.
  - This step is bigger than 200 lines, mostly test updates. That's allowed.
- **Done when:** a spawner with waves [0, 5] s and sizes [2, 3] puts 2 customers out at start and 3 more at 5 s. None of them gives up. `all_done` fires only once all 5 are out and served.
- **Tests** (`tests/delivery/waves_test.gd`, own world, two or more homes):
  - Wave 1 puts out its full size at start.
  - Wave 2 is due at its time, not before. Fails if it comes when a slot frees, as phases did.
  - With fewer free homes than a wave's size, the rest are held over (`held_over()`) and come out with the next wave.
  - Customers held over from the last wave come out as homes free.
  - A customer left waiting for 200 s is still waiting. Fails if patience remains.
  - `all_done` fires once, after the last customer is served, and not while one is held over.
  - `customers_left()` counts down as customers are served.

### 5. The clock and out of time (implementer) [after: 4]
- **Files:**
  - `day.gd`: the clock and out of time; strikes go.
  - `run.gd`: the run ends on out of time.
  - `run_state.gd`: no strikes in the record.
  - `run_debug_skip.gd`.
  - `day_results.gd`: title, rows, and the best as furthest day.
  - `day_banner.gd`: "Out of time!".
  - `board_layout.gd`: best keys, if it names them.
  - Tests: `day_test`, `day_sky_test`, `day_board_test`, `run_test`, `run_state_test`, `run_debug_skip_test`, `day_results_test`, `run_results_test`, `layout_loader_test`.
- **Done when:**
  - The day counts down from `day_length` after "Go!". At 0 with anyone unserved, it ends as out of time, and the run is lost ("Out of time!").
  - Serving the last customer of the last wave rings the bell early.
  - `day_progress()` follows time.
  - The best keeps the most days, with money as the tiebreak.
- **Tests:**
  - `day_test` uses a short `day_length` (e.g. 3 s):
    - time out with one customer waiting ends the day with `out_of_time`;
    - serving everyone early ends it without;
    - `time_left()` counts down;
    - `day_progress()` reaches 0.5 at half time.
  - `run_test`:
    - out of time ends the run (`run_ended(false)`);
    - the bell on the last day wins it;
    - money carries to the next day.
  - `run_results_test`:
    - 3 days beats a saved 2 with less money;
    - the same days with more money beats it;
    - fewer days never does.

### 6. HUD: clock, money and customers left (implementer) [after: 5]
- **Files:** `hud.gd` (the clock bar with "m:ss", money, customers left, strikes removed), `tests/ui/day_hud_test.gd`.
- **Done when:**
  - The bar fills with time and reads "3:42" with 222 s left, and "5:00" during the countdown.
  - "4 customers left" counts down as customers are served, and reads "All served!" at 0.
  - There are no strike marks.
- **Tests (`day_hud_test`):**
  - The bar's fill matches `day_progress()`.
  - The time text for 222 s left is "3:42", and for 59.5 s left it's "1:00" (rounded up).
  - The customers-left text after serving one of 3.
  - No node named after strikes remains.

### 7. Wild's week (main session) [after: 4]
- **Files:**
  - Rename `data/run/layouts/split_week.tres` to `wild_week.tres` with `git mv`. Its uid stays in the file.
  - Update the path in `levels/greybox_board/layouts/wild.tscn` and any test that names it, then reload Wild.
  - Check the waves match the table above.
  - `wild_test`: Wild's plan is `wild_week.tres`, five days, waves at 0/75/150/225 (now 5/90/150/210, see the note under Wild's week), with sizes from the table.
- **Done when:** the full suite passes and a day on Wild plays the waves.
- **Playtest.**

### 8. Docs (docs-keeper) [after: 7]
- **Mechanics:** the run, the day, scoring as money, customers without patience, the HUD and results; remove the aim assist, the patience toggle and F3.
- **Roadmap:** tick Day flow and money.
- **Decisions:**
  - the run is lost if any customer is unserved at time out (not a money target);
  - waves at set times;
  - $10 and $12;
  - money within a run;
  - the best is the furthest day;
  - aim assist, patience toggle and F3 view removed.

## Out of scope / open questions
- Spending money: a shop between days. A later spec.
- A hub world and progression across runs.
- Perks that change wave sizes.
- Showing the next wave's time on the HUD. Try it if waves feel like a surprise.
- A day's money target: dropped by the user in favour of serving everyone.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 194k / 108 | Reloaded `elf.tscn`; CLAUDE.md naming example changed from `soft_lock.gd`. `SoftLock.is_standing` moved into `elf_hand_over.gd`; reach is `Home.CUSTOMER_SPOT_REACH`; the elf's lob and miss exports went too. 91 passed. |
| 2 | main session (`project.godot`, `greybox_board.tscn`) + godot-implementer (scripts, tests) | 94k / 41 | None. Statics moved to `WalkDistances`; tests use the elf capsule radius and `walk_speed * carry_speed_scale`; `stolen_test` and `board_test` use a long patience instead of the toggle. 91 passed. |
| 3 | godot-implementer | 105k / 50 | None. Also renamed rows in `run_results_test` and `day_results_test`; HUD keeps `_shown_score`. The no-run "Score" and "Best" rows wait for step 5. 91 passed. |
| 4 | godot-implementer + main session (`greybox_board.tscn`) | 173k / 73 | None. The 200 s check is split into `waves_no_patience_test`. `day_board_test` pulls the waves forward for strikes, which step 5 drops. The patience ring is gone, so a customer with no item shows no marker; check this in play. 92 passed. |
| 5 | godot-implementer | 149k / 48 | None (the implementer's suite run, 92 passed, was not run again). `Day.strikes`/`max_strikes` are left as dead vars for step 6 to remove; `day_hud_test` was edited early. Stale comments remain in `day_sky.gd` and `hud.gd`. |
| 6 | godot-implementer | — | None. Added "1 customer left" (singular), a gold "All served!", and font-size exports. The no-day "Missed N" label is kept for `board_test`. 92 passed. |
| 7 | main session | — | `layouts_test` still mapped Wild to Split's week, so I dropped the mapping. `wild_test` checks the week. 92 passed. |
