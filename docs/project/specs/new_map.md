# Spec: the new map
Status: built. Branch: `feature/new-map`.

## Goal

Step 1 of [the plan ahead](../roadmap.md#1-the-new-map). Wild is rebuilt as a board in zones, so each job has its own place and the board reads at a glance on the TV:

- **Town** (front-left): the four cottages round a little square, where every customer waits.
- **Woods** (back-left): a safe resource. Elves whack trees to chop logs and carry them home by hand, one at a time.
- **Danger zone** (back-right): the spore patch, guarded by two beetles, bordered by an L-shaped creek with two bridges. Beetles never leave it.
- **Pond** (front-right): still water you can't walk in, with the fishing spot on its bank. The creek flows into it.
- **Post office** (the middle): an open stand with no walls, about 6.5 by 3 m, with a 3-slot counter.

Logs have no use yet: elves can chop and carry them, and that's all. The next spec, [crates](crates.md), turns them into boxes and removes the bins, so this one builds no log pile. Customers still order lamps (beetle drops), spore jars and fishbowls. The camera stays fixed on the whole board.

Design refs: [roadmap](../roadmap.md#the-plan-ahead), [decisions](../decisions.md) (2026-12-21 rows), [mechanics](../../built/mechanics.md) (Wild, the post office, pests, safe zones).

## Rules

### Chopping trees

- A **choppable tree** (`ChoppableTree`, group `choppable_trees`) stands in the woods. An empty-handed press whacks it when it's the whack target: the same reach and cone as a beetle (`Elf.whack_range` 1.5 m, `whack_cone_degrees` 140), the same swing, hop and `whack_cooldown`. A beetle or the raider in reach still comes first; a tree comes before harvesting, fishing and picking anything up. A carrier never chops.
- Each whack shakes the tree. Every `hits_per_log` whacks drop one log, tossed out to land `log_toss` m from the trunk, away from the elf.
- After `logs_per_tree` logs it's a **stump**: short, not a target, and not shown by the target marker. It grows back to a full tree `regrow_time` s later. Every tree is full again at the start of a day.
- The target marker shows over a tree a press would chop, at the usual 1.4 m height.
- Exports on `ChoppableTree`: `@export hits_per_log := 3`, `@export logs_per_tree := 2`, `@export regrow_time := 20.0` (s), `@export log_toss := 0.8` (m), `@export shake_time := 0.2` (s), `@export shake_degrees := 6.0` (deg). All starting values.

### Logs

- A new `DeliveryItem`, `data/items/log.tres`: id `log`, display name "Log", brown, not big, with a simple model (a short brown cylinder lying on its side, `entities/items/models/log.tscn`).
- A dropped log is a loose **unpacked** item (`ItemBin.make_item`), **not** `gathered`: it never goes into the bag. An empty-handed elf takes it into its hands, by a press or by walking over it, like any loose unpacked item. It never ages (lifetime 0).
- Carrying a log slows the elf as any small item does. A log is never thrown: like every unpacked item, a press sets it down.
- **Logs aren't packed:** `DeliveryItem` gets `@export var packable := true`; the log sets it false. A packing table doesn't take an item that isn't packable, so a press with a log next to only a table sets it down.
- Customers never order logs: Wild's `items` stays lamp, spore jar and fishbowl.

### The pond

- A new kit piece, `Pond` (`world/neighbourhood/pond.tscn`): a round patch of still water, `@export var radius := 2.4` (m), in the creek's colours without the flow stripe.
- Its bank is solid for elves: a cylinder on the **fences layer** (layer 8), like a hedge, so elves walk round it and packages still fly over and land on the water (a package's mask is world and characters only). Beetles and the raider don't collide with anything (they steer in straight lines), so the layout keeps their routes away from it.
- `contains(point: Vector3, margin := 0.0) -> bool`: true when the point's flat distance from the pond's centre is within `radius + margin`. Tests and the drain use it.
- A package that lands in it (comes to rest, or touches the ground, where `contains` is true) is treated like one reaching the creek's drain: a packed box goes back on the counter (or loose in front of it if the counter is full), and an unpacked item vanishes.
- The fishing spot stands on its bank with its bobber out over the water. `FishingSpot` needs no change; only its comment, which says "creek bank", is updated.

### Ground patches

- A new kit piece, `GroundPatch` (`world/neighbourhood/ground_patch.tscn`): a flat coloured rectangle laid 0.01 m over the ground, no collision, walkable. `@export var size := Vector2(8, 6)` (m), `@export var color := Color(0.3, 0.45, 0.25)`.
- Wild uses one under the woods (darker green) and one under the danger zone (a dark, dusky purple-grey). Path strips run through the town square to the post office and from the post office to each bridge.

### The post office stand

- `post_office.tscn` loses its three walls. What's left, in local space (the stand faces +z, towards the front):
  - The three bins in a row along the back (z -1.2): lamp, spore jar and fishbowl, 1.5 m apart (x -1.5, 0, 1.5). They stay stored, for the bag's deposits, until the crates spec removes them.
  - The order board on a thin post behind the bins (z -1.5), at the height it has now. A greybox post mesh, 0.1 m thick, reaching the board's bottom. *Superseded 2026-12-21 (playtest): the board is off the map; the orders are tickets in the top-right corner of the screen.*
  - The packing table in the middle (z 0.1).
  - The package counter at the front (z 1.3), `slot_count = 3`.
  - The safe zone sized to the stand, about 7 by 3.6 m. It's also what walking-in deposits use.
- Everything else about the bins, table, counter and board works as now.

### The Wild layout

Positions are board space (x -12 to 12, z -9 at the back to 6.2 at the front) and are starting values: tune them by eye in the editor, keeping the zones and the rules below.

- **Post office** at about (0, 0, -3), facing the front. Both elf spawns on the stand, about (-1.2, 0, -2.4) and (1.2, 0, -2.4).
- **Town:** the four cottages round a square centred about (-7, 0, 3), all open (no yard, fence or mailbox), customers 1 m out from the door as now, keeping their roof colours. Doors face into the square; the camera side (the front) is left open so no door faces away from the camera. For example: Home1 on the west side facing +x, Home2 and Home3 on the north side facing the front, Home4 on the east side facing -x, kept clear of the post office. The three bystanders stand in the square.
  - **No two lawns overlap.** Each open cottage's invisible lawn (`yard_depth`, 3 m today) is what grades a throw as lawn or wrong house, so the cottages are spaced so their lawn rects don't overlap; if the square can't fit that, lower `yard_depth` on Wild's cottages (2.5 m at the least).
  - Nothing important sits where the camera crops the board's sides and front: today's homes at x ±9.3 are known to be fully on screen, so keep cottages, customer spots, the fishing spot and the pond inside about x ±10.
- **Woods:** about x -12 to -3.5, z -9 to -2, on its ground patch. Five choppable trees spread out with room to walk between them.
- **Danger zone:** about x 4 to 12, z -9 to -2.5, on its ground patch.
  - The creek runs down its left side (x about 4, from the back edge to z about -2.5) and then along its front (z about -2.5) to x about 8.5, where its last piece runs into the top of the pond and drains. It's made of the existing 4.2 m creek pieces, overlapping at the corner.
  - **Two bridges:** one on the left side, from the woods (about z -6.5), and one on the front, from the post office (about x 5.5).
  - The spore patch near its middle, about (8.5, 0, -6).
  - **Two beetle beats** round the spore patch, for example (6, -7.8) to (11, -7.8) and (11, -4.2) to (6, -4.2).
  - `pest_edges` on the danger zone's own board edges, for example (8, 0, -10) and (12.5, 0, -6), so beetles come and go without crossing a safe zone. `pest_drop` stays the lamp.
- **Pond:** centred about (8.5, 0, 0.5), radius 2.4, so its top edge meets the creek's front run. The fishing spot on its left bank, about (5.6, 0, 0.5), facing the water (+x).
- **Safe zones:** everywhere but the danger zone. `VillageSafeZone` covers the left part of the board (x -12.5 to 4, every z), and a new `PondSafeZone` covers the front-right (x 4 to 12.5, z -2.5 to 6.5). The post office keeps its own.
- **The raider** comes in through the town: `thief_edges` and `thief_gates` on the left edge (about z 3) and the front edge (about x -6). `steal_area` covers the post office stand and its approaches.
- The old full-width creek, its single bridge, Home2 and Home4's places across it, and the three street beats are gone.

## Where it fits

- `world/props/tree/`: `choppable_tree.gd` (`class_name ChoppableTree`, extends `Node3D`, group `choppable_trees`) and `choppable_tree.tscn`. Greybox: a trunk cylinder and a cone or sphere crown, a short stump mesh, a small StaticBody trunk on the world layer so elves walk round it. Methods: `chop(from: Vector3) -> Package` (one whack: shakes, counts, returns the dropped log or null), `is_choppable() -> bool`, `reset()` (full again; called at the start of a day: find how stored bins reset and hook the same signal or call).
- `entities/elf/elf_reach.gd`: `chop_target() -> ChoppableTree` (nearest choppable tree in whack range and cone, like `whack_target`); `action_target()` and the target marker include it after the whack target.
- `entities/elf/elf.gd`: `_handle_act()` chops after the hazard whack (same cooldown, swing and lean). Keep the doc comments at the top in step.
- `entities/items/delivery_item.gd`: `packable`. `data/items/log.tres`, `entities/items/models/log.tscn`.
- `entities/post_office/packing_table.gd`: `place()` refuses an item that isn't packable.
- `world/neighbourhood/pond.gd` (`class_name Pond`) / `pond.tscn`, `world/neighbourhood/ground_patch.gd` (`class_name GroundPatch`) / `ground_patch.tscn`. Reuse the creek's drain logic for the pond (move it to a static helper if it's private to `Creek`).
- `entities/post_office/post_office.tscn` (shared scene) and `levels/greybox_board/layouts/wild.tscn` (the layout).
- Tests: `tests/props/tree_test.gd`, `tests/neighbourhood/pond_test.gd`, `tests/layouts/wild_test.gd`, `tests/test_base.gd` (`clear_village_safe_zone`), and whichever old tests pin Wild's old coordinates.

## Steps

### 1. Logs and choppable trees (implementer) [after: -]
- Files: `data/items/log.tres`, `entities/items/models/log.tscn`, `entities/items/delivery_item.gd` (`packable`), `entities/post_office/packing_table.gd`, `world/props/tree/choppable_tree.gd` + `.tscn`, `entities/elf/elf_reach.gd`, `entities/elf/elf.gd`, `tests/props/tree_test.gd`.
- Done when: a tree placed in a test level is chopped by three presses into a log, gives two logs, then is a stump that grows back after `regrow_time`; the elf walks over a log and carries it; a log can't be put on a packing table.
- Tests (`tests/props/tree_test.gd`, a tree added by the test, no layout change needed):
  - two presses drop nothing, the third drops one log within about `log_toss` of the trunk, on the far side from the elf (fails if every press drops one, or none);
  - the log is unpacked, not `gathered`, and walking over it puts it in the hands, not the bag (fails if it's bagged);
  - after `logs_per_tree` logs the tree is a stump, `is_choppable()` is false and presses swing at nothing; after `regrow_time` it's choppable again (fails if it never regrows or never stops);
  - a press within `whack_cooldown` of the last does nothing to the tree;
  - with a beetle and a tree both in reach, the press whacks the beetle;
  - a carrying elf's press doesn't chop;
  - the target marker shows over a choppable tree in reach, and not over a stump;
  - with an empty table in reach, a press with a log sets it down and the table stays empty, while a lamp goes on it (fails if logs pack).

### 2. The pond and ground patches (implementer) [after: -]
- Files: `world/neighbourhood/pond.gd` + `.tscn`, `world/neighbourhood/ground_patch.gd` + `.tscn`, `world/neighbourhood/creek.gd` (only if the drain logic needs sharing), `world/props/fishing_spot/fishing_spot.gd` (comment only), `tests/neighbourhood/pond_test.gd`.
- Done when: a pond in a test level blocks an elf walking into it, takes a packed box thrown into it back to the counter, and a fishing spot on its bank still fishes.
- Tests (`tests/neighbourhood/pond_test.gd`):
  - an elf walking straight at the pond stops at the bank, `contains` false for its position (fails if it walks in);
  - `contains` is true at the centre and just inside `radius`, false just outside;
  - a packed box thrown into it ends up on the counter; an unpacked item thrown or dropped into it vanishes;
  - a fishing spot on its bank, bobber over the water, completes a catch;
  - a ground patch has no collision: an elf walks across it at full speed.

### 3. The post office as an open stand (main session) [after: -]
- Files: `entities/post_office/post_office.tscn`, `levels/greybox_board/layouts/wild.tscn` (only its PostOffice overrides: drop their `index=` attributes so they still find LampBin, SporeJarBin and FishbowlBin), `tests/board/post_office_test.gd` and any packing test that pins the old room's positions.
- The stand stays where the room is now (0, 0, -6) in this step, so the game still plays on the old map.
- Done when: the stand has no walls, three bins in a row, the board on its post, the table, a 3-slot counter; deposit by walking in still works; the suite passes.
- Tests: update `post_office_test.gd` to the stand: no walls; the three bins and their order; the counter has 3 slots; walking onto the stand with a bagged spore deposits it. Reload the scenes in the editor afterwards (`scene_open(..., force_reload=true)`).

### 4. The new Wild layout (main session) [after: 1, 2, 3]
- Files: `levels/greybox_board/layouts/wild.tscn`, `tests/layouts/wild_test.gd`, `tests/test_base.gd`.
- Build the layout as in Rules (zones, creek, two bridges, pond, trees, patches, paths, beats, edges, safe zones, the raider's ways in, spawns), checking it from the board camera on the TV-sized window.
- `clear_village_safe_zone()` frees both `VillageSafeZone` and `PondSafeZone` (the layout's own zones, not the post office's).
- After hand-editing `wild.tscn` with the editor open, reload it with `scene_open(path, force_reload=true)` until it returns `reloaded_from_disk: true`.
- Done when: the board plays a full day on the new map; from the board camera every cottage, customer spot, the fishing spot, the spore patch and the post office stand are fully on screen (check with an editor or game screenshot for yourself; don't send it unless asked); and `wild_test.gd` passes.
- Tests: rewrite `wild_test.gd` for the new map, reading positions from the layout's nodes where it can:
  - four homes, all inside a safe zone, all open, and no two homes' lawn rects overlap (sample points of each lawn with `yard_contains` against the others); no point of the danger zone (the danger ground patch's rect) is inside a safe zone; every beat point and pest edge is outside every safe zone;
  - the spore patch is in the danger zone; the fishing spot's bobber is over the pond (`Pond.contains`);
  - five choppable trees, all inside `VillageSafeZone`;
  - two bridges, each over a creek piece;
  - both elf spawns are on the post office stand (inside its safe zone);
  - the post office's bins are stored and at 0 at the start of a day;
  - the week and wave checks it has now stay as they are.

### 5. Old tests on the new map (implementer) [after: 4]
- Files: whichever tests fail because they pinned Wild's old coordinates (likely `tests/hazards/safe_zones_test.gd`, `pest_board_test.gd`, `pest_drop_*`, `raider_test.gd`, `thief_spawner_test.gd`, `tests/elf/harvest_test.gd`, `bag_deposit_test.gd`, `tests/delivery/*`, `tests/layouts/creek_test.gd`). Tests only; no game code.
- Run the suite, and for each failure caused by the move, keep the test's intent and read the positions it needs from the layout's nodes (the bridge, the spore patch, a home, the post office's safe zone) rather than new hard-coded numbers. A failure that looks like a real bug is reported, not loosened.
- Done when: the whole suite passes.

## Out of scope / open questions

- **Beetles don't threaten elves yet.** They only go after carriers and loose boxes, and in the danger zone there are rarely either, so the guard is mostly for show until combat (step 3 of the plan) gives elves hearts and beetles attacks. Whacking them still drops lamps.
- Crates, two buttons, and logs into boxes: step 2 of the plan.
- The camera stays fixed. If the zones feel cramped in the playtest, try the zoom-to-fit mode or a bigger board next.
- Whether the raider's way in through the town works, and whether 3 counter slots are enough: playtest.

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Logs and choppable trees | godot-implementer | 123k / 18 | None. A loose log is picked up only by walking over it, like every loose item, not by a press too. Added `systems/day/day.gd` (the day-start reset) and `ElfReach` skipping tables for a log |
| 2. The pond and ground patches | godot-implementer | 96k / 11 | None |
| 3. The post office as an open stand | main session | - | Bins at z -1.35, counter at z 1.5 and board at z -1.85, not -1.2, 1.3 and -1.5: the spec's gaps (0.5 m) were too narrow for an elf (0.64 m wide). Safe zone 7 by 4 m to match |
| 4. The new Wild layout | main session | - | From the board camera the order board hid the woods' path and the side bridge at z -6.5, so both are at z -8.1. The danger patch runs right up to the safe zones' edges (x 4.05, z -2.55). Added a test that a box drifts down the whole creek to the counter |
| 5. Old tests on the new map | main session | - | Small enough to do directly: fixed spots moved 3 m with the post office, the raider's gates checked as in the town, and the steal area checked to cover the counter instead of the gates |
