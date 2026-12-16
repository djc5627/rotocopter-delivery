# Spec: board layouts
Status: built. Branch: `feature/board-layouts`.

## Goal

The board is open and plain, and every home is a few steps from the counter, so the only way to make a day busy is to add customers fast, and it feels frantic. This feature makes layouts cheap to build and to swap, so we can try boards where trips are longer and routes matter: winding, branching lanes lined with hedges, gaps and throw-over shortcuts, a far side, and a creek that carries you and packages along.

- A **layout** is its own scene, built by dragging kit pieces in the editor: hedges, fence runs, path strips, gates, creek pieces and bridges, plus the post office, shelf and 5 homes.
- Holding **N** on the keyboard or **D-pad right** on a controller for a second switches to the next layout and starts a fresh run. The corner stamp shows the layout's name, the last pick is remembered, and each layout keeps its own best run.
- Each layout has its own week of pacing, starting calmer than today's.
- **F3** shows the walking distance and carrying time from the counter to each home's gate, measured around obstacles.
- Four starting layouts: **Open** (today's board), **Far side**, **Winding** and **Split** (two neighbourhoods across a creek, with one bridge).

The camera stays fixed at today's zoom; the board stays 24 × 18 m and fits one screen ([gameplay.md](../../design/gameplay.md#the-neighbourhood): "busier, not bigger"). Perks wait until layouts create needs for them.

## Rules

**Walls (hedge and fence run)**
- Elves can't walk through them. Packages fly over them: they're for throw-over shortcuts. Both are on the fences layer (8), so the board thief hops them like yard fences. Packages don't collide with the fences layer (their landing mask leaves it out, as with yard fences), so they fly over and can't get stuck on top.
- Hedge: `@export length = 3.0` (m), `height = 0.9` (m), `thickness = 0.6` (m), green.
- Fence run: same script, `height = 0.45`, `thickness = 0.08`, the yard fence colour.

**Path strip:** decoration only, no collision. `@export length = 4.0`, `width = 1.4` (m), the path colour, 1 cm above the ground.

**Gate:** a gap piece with two posts and a door. No collision on the door; it swings open (90°) while an elf (group "players") is within `@export open_range = 1.2` (m) and closes otherwise, over `@export swing_time = 0.25` (s). `@export width = 1.2` (m). Posts are fences-layer boxes, so a gate placed between two hedges makes a walk-through gap.

**Creek piece:** a straight water strip, flowing along its local −Z. Pieces are placed and rotated, and chained (overlapping a little) for bends.
- `@export length = 4.0`, `width = 1.6` (m), `push_speed = 1.5` (m/s).
- **Elves** inside it are pushed along the flow at `push_speed`, on top of their own walking: faster with it, slower against it, drifting when crossing. Carrying makes no difference.
- **Loose packages** (on the ground or settling, not flying, held or on the shelf) drift along the flow at `push_speed`, and can be picked up anywhere along it.
- **Drain:** the board's edge walls would otherwise stop packages (and elves) where a creek runs off the board. A piece with `@export drain = false` set to true is the creek's last piece: a loose package that reaches its downstream end (within 0.3 m) vanishes, and its order goes back to the shelf if its customer still waits (`PackageShelf.return_order`, as LostPackages does). Elves are simply stopped by the edge wall there.
- **The board thief** wades across and is pushed sideways at `push_speed`, so a getaway over water is slower. No pathfinding.
- Where pieces overlap, a body takes the push of one piece per frame (the strongest), never the sum.
- An animated stripe on the water shows the flow direction. No collision: it's walkable.

**Bridge:** a plank deck across a creek, flush with the ground (no collision, no ramps). Elves on it get no push; packages under it still float. `@export length = 2.4`, `width = 1.4` (m). Group "bridges", with `covers(point: Vector3) -> bool`.

**Layouts and switching**
- The layout list order is Split, Open, Far side, Winding. The first run of the game uses Split (the default, changed after playtesting: Split was the one liked most). `LayoutLoader.start_id` (test-only) picks another layout for a test.
- Next layout: action `next_layout` (key N, D-pad right; any device), held for `@export switch_hold = 1.0` (s) so a stray press on the couch doesn't restart the run. Previous layout: action `previous_layout` (key B, D-pad left), the same hold. Both wrap round the list. It saves the choice to `user://board_layout.cfg`, calls `RunState.start_new_run(run.new_run_seed)` (RunState is an autoload and survives a reload) and reloads the board: a new run, Monday, score 0.
- The corner stamp reads e.g. `v0.12.0 · abc1234 · Winding`.
- Best run per layout: the results screen saves under `best_run_<layout id>` (e.g. `best_run_winding`), except Open, which keeps the existing `best_run` key so today's best carries over.
- Tests never read the saved choice: they always get the board's default (Split), unless a test sets `LayoutLoader.start_id`.

**Pacing:** each layout has its own week (`data/run/layouts/<id>_week.tres`), all starting as today's greybox week made calmer: every day's peak (middle) `phase_waiting` is 1 lower (at least 1), `patience_time` is 10 s longer, and `thief_first_delay` and `thief_interval` are 5 s longer. Customer counts stay the same. These are starting values for the playtest. Patience is the same for every home (patience that grows with distance is an idea for later).

**Walk distances (F3)**
- From the counter (1 m in front of the shelf's middle) to each home's gate (the middle of its yard's front edge, or 1 m in front of the doorstep for a home without a yard).
- Measured on a grid over the board (`@export cell = 0.25` m): a cell is blocked if a sphere of the elf's radius at 0.5 m height touches the world (1) or fences (8) layers. Breadth-first with diagonal steps (8 neighbours); creeks are walkable and their push is ignored.
- A label over each home: `14.5 m · 9.7 s`, the time at carrying speed (read from an elf's `walk_speed * carry_speed_scale`). "no path" in red if unreachable. F3 toggles; works in every build; measured once when shown.

## Where it fits

```
world/neighbourhood/            # existing: greybox_home, board_edge
  layout_wall.gd                # class LayoutWall (@tool StaticBody3D), shared by:
  hedge.tscn  fence_run.tscn
  path_strip.gd/.tscn           # class PathStrip (@tool MeshInstance3D)
  gate.gd/.tscn                 # class LayoutGate (@tool Node3D)
  creek.gd/.tscn                # class Creek (@tool Area3D), group "creeks"
  bridge.gd/.tscn               # class Bridge (@tool Node3D), group "bridges"
systems/board_layout/
  board_layout.gd               # class BoardLayout (Node3D): root of every layout scene
  layout_loader.gd              # class LayoutLoader (Node): picks, instances, applies, switches
  walk_distances.gd             # class WalkDistances: static grid search
  distance_debug.gd             # class DistanceDebug (Node3D): F3 labels
levels/greybox_board/layouts/
  open.tscn  far_side.tscn  winding.tscn  split.tscn
data/run/layouts/
  open_week.tres  far_side_week.tres  winding_week.tres  split_week.tres
```

**BoardLayout** (root of a layout scene) exports:
- `id := "open"`, `display_name := "Open"`;
- `plan: RunPlan`;
- `steal_area: Rect2`, `thief_edges: PackedVector3Array`, `thief_gates: PackedVector3Array` (board space; the ThiefSpawner sits at the origin);
- `elf_spawns: Array[NodePath]` or child Marker3Ds named `ElfSpawn1`, `ElfSpawn2` (pick one; markers are easier to drag).

Its children are the layout's own things: `Paths`, `PostOffice` (a GreyboxHome in group "post_office"), `PackageShelf`, `Homes` (5 GreyboxHomes, the same 5 roof colours as today), `Bystanders`, `Obstacles` (kit pieces), and the elf spawn markers.

**The board scene** (`levels/greybox_board/greybox_board.tscn`) keeps the common parts: WorldEnvironment, Sun, Ground, BoardEdge, CustomerSpawner, LostPackages, BoardDeliveries, ThiefSpawner, BoardDay, BoardRun, DaySky, the elves, PlayerJoin, BoardCamera, the HUD and touch controls. New: `LayoutLoader` (first child) and an empty `Layout` Node3D that the loader fills.

**LayoutLoader**
- `@export layouts: Array[PackedScene]`, `@export layout_parent: Node3D`, `@export run: BoardRun`, `@export thief_spawner: ThiefSpawner`, `@export elves: Array[Node3D]` (or finds group "players").
- `static var use_saved_choice := true`; `tests/test_base.gd` sets it to false.
- In its `_ready` (it runs before the systems' `_ready`, being the first child): reads the choice, instances that layout under `layout_parent`, sets `run.plan`, the thief spawner's `steal_area`/`edges`/`gates`, moves the elves to the spawn markers, and calls `set_detail(display_name)` on the BuildStamp autoload.
- `current() -> BoardLayout`, `next_layout()` (saves, starts a new run in RunState, reloads), and the `next_layout` hold in `_physics_process`.

**Existing code that changes**
- `PackageShelf.spawner` and `LostPackages.shelf`: when the export is null, find the first node in group "customer_spawners" / "package_shelves" (they're now in different scenes).
- `CustomerSpawner._find_homes` already searches its owner's whole tree, which includes the instanced layout; check it finds the homes in the layout and still skips the post office.
- `Elf`: `add_push(push: Vector3)`, keeping the strongest push this frame; `_physics_process` adds it to the velocity for `move_and_slide` only, and clears it, so it never builds up in the walking velocity.
- `BoardThief`: `add_push(push: Vector3)`, the same rule, moving it by `push * delta` each frame.
- `DayResults._best_key()`: `"best_run_" + layout id` when a LayoutLoader is found (group "layout_loaders") and the layout isn't Open; `best_run` otherwise.
- `BuildStamp`: an instance method `set_detail(text: String)` (the autoload is a node) that appends ` · text` to the label.
- `project.godot`: input action `next_layout` (N, D-pad right, device −1).

## Steps

### 1. Walls, path strips and gates (implementer) [after: -]
- Files: `world/neighbourhood/layout_wall.gd`, `hedge.tscn`, `fence_run.tscn`, `path_strip.gd`, `path_strip.tscn`, `gate.gd`, `gate.tscn`; tests below.
- All `@tool`, rebuilding their mesh and shape when an export changes (like GreyboxHome). In the editor: no motion or groups (gate stays closed).
- Done when: each piece can be dropped into a scene, resized in the inspector, and behaves as in Rules.
- Tests: `tests/layouts/kit_test.gd`
  - An elf walking straight at a hedge stops short of it (fails if the layer or shape is wrong).
  - A package lobbed with `Package` arc math from 2 m behind a hedge to a point 3 m past it lands past it (fails if the hedge is too tall or packages hit it).
  - A board thief walking at a hedge starts a hop (fails if the hedge isn't on layer 8).
  - A gate swings open with an elf within `open_range` and closes when it leaves; an elf walks through the gap between its posts.

### 2. Layout loader (implementer) [after: -]
- Files: `systems/board_layout/board_layout.gd`, `layout_loader.gd`; `entities/package_shelf/package_shelf.gd`, `systems/delivery/lost_packages.gd`, `ui/day_results/day_results.gd`, `ui/build_stamp/build_stamp.gd`, `tests/test_base.gd`; test scenes `tests/layouts/test_layout_a.tscn`, `test_layout_b.tscn` (a post office, a shelf, 2 homes each, different positions and different `plan`s); tests below.
- Done when: a scene with a LayoutLoader and two test layouts loads the first, applies its plan, thief settings and spawns, and `next_layout()` switches to the second.
- Tests: `tests/layouts/layout_loader_test.gd`
  - The loaded layout's homes are the spawner's homes, and the post office isn't one.
  - `run.plan` is the layout's plan, and the thief spawner's steal area is the layout's.
  - The elves stand on the spawn markers.
  - The shelf finds the spawner and LostPackages finds the shelf with their exports empty.
  - The best key is `best_run_<id>` (and `best_run` for id "open"), and the stamp ends with the display name.
  - Switching resets the run: advance RunState to day 2 with a score, take the switch path (with the reload stubbed, e.g. an export `reload_on_switch`), and RunState is back on Monday with 0.
  - Holding the action for less than `switch_hold` doesn't switch.
  - With `use_saved_choice` false, a saved choice of the second layout is ignored. Write and delete a temp cfg path (an export on the loader) so the user's real choice is never touched.

### 3. Split the board into systems + Open (main session) [after: 2]
- Files: `levels/greybox_board/greybox_board.tscn`, new `levels/greybox_board/layouts/open.tscn`, `data/run/layouts/open_week.tres`, `project.godot` (input action), `tests/board/board_test.gd`, `day_board_test.gd`, `kiosk_board_test.gd` (update node paths to go through the layout).
- Move Paths, PostOffice, PackageShelf, Homes and the bystanders into `open.tscn`, unchanged in position. Steal area, edges and gates move to the layout. LayoutLoader lists only Open for now.
- Done when: the game plays as before, with calmer pacing; N and D-pad right reload it; the stamp says `· Open`.
- Tests: the full suite passes. `kiosk_board_test` checks the counter and homes through `LayoutLoader.current()`.

### 4. Walk distances on F3 (implementer; main session adds the node to the board) [after: 3]
- Files: `systems/board_layout/walk_distances.gd`, `distance_debug.gd`; tests below. Then `greybox_board.tscn` gets a `DistanceDebug` node (main session).
- Done when: F3 shows a label over each home with metres and carrying seconds.
- Tests: `tests/layouts/walk_distances_test.gd`
  - In open ground, the distance between two points 6 m apart is within 5% of 6 m (fails if diagonals are missing or the cell scale is wrong).
  - With a hedge across the straight line and a gap at one end, the distance is longer than straight and matches the detour within 10%.
  - A point boxed in by hedges reports no path.
  - The label time equals distance / (walk_speed × carry_speed_scale) read from the elf.

### 5. Far side and Winding (main session) [after: 1, 3, 4]
- Files: `levels/greybox_board/layouts/far_side.tscn`, `winding.tscn`, `data/run/layouts/far_side_week.tres`, `winding_week.tres`, the loader's list in `greybox_board.tscn`.
- **Far side:** the post office in a back corner, homes spread so the farthest gate is about 20 m+ of walking.
- **Winding:** hedge-lined lanes that branch, with 2–3 gaps or gates and at least two spots where a lawn can be reached by a throw over a hedge but not walked to directly.
- Check each with F3: no "no path", and the walk distances are recorded in the Log.
- Tests: `tests/layouts/layouts_test.gd` loads every listed layout and checks: 5 homes with the 5 roof colours, a shelf, a post office, every home reachable from the counter, every shelf slot inside the steal area, the elves' spawns not inside an obstacle.

### 6. Creek and bridge (implementer) [after: 1]
- Files: `world/neighbourhood/creek.gd`, `creek.tscn`, `bridge.gd`, `bridge.tscn`, `entities/elf/elf.gd` (`add_push`), `entities/hazards/board_thief/board_thief.gd` (`add_push`), `entities/package/package.gd` only if loose packages need a hook to drift; tests below.
- Done when: in a test scene with a creek, elves, packages and the thief behave as in Rules.
- Tests: `tests/layouts/creek_test.gd`
  - An elf walking with the flow covers more ground in 2 s than one walking against it; one standing still drifts along the flow at about `push_speed`.
  - Pushes don't build up: after leaving the creek, the elf's speed is back to `walk_speed` within a few frames.
  - On a bridge over the creek, a standing elf doesn't drift.
  - A loose package drifts along the flow; a flying or held one doesn't.
  - Two overlapping pieces push at `push_speed`, not double.
  - A board thief crossing the creek ends up displaced downstream.
  - A loose package reaching the end of a `drain` piece vanishes and its order is back on the shelf while its customer waits; at a non-drain end it isn't removed.

### 7. Split, with the creek (main session) [after: 5, 6]
- Files: `levels/greybox_board/layouts/split.tscn`, `data/run/layouts/split_week.tres`, the loader's list.
- Two little neighbourhoods (3 homes and 2, or the post office's side and the far side) with a creek between them running off the board at one end (its last piece a `drain`), and one bridge. Wading is the other way across.
- Tests: `layouts_test` covers it once listed; check F3 distances and record them in the Log.

## Out of scope / open questions

- Patience that grows with the walk distance (kept as an idea, see Rules).
- Pathfinding for the thief or customers; the thief hops walls and wades creeks.
- More than 5 homes, new roof colours, bigger boards or camera changes.
- The thief's hop is 0.6 m high, lower than a hedge: it may look like it clips through. If it does, raise `hop_height` in step 1 or 5.
- Curved creeks (straight pieces only).
- The key and button: L and D-pad up were suggested, but L already toggles aim assist and D-pad up toggles patience, so this uses N and D-pad right, held for 1 s.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Walls, path strips, gates | implementer | 91k / 30 | None. Found that packages never touch layer 8, so the Rule about packages landing on hedges was corrected. |
| 2. Layout loader | implementer | 96k / 54 | None. RunState is a static class, not an autoload. The loader finds elves by class, because they join "players" after its _ready. set_detail replaces, not appends. |
| 3. Board split + Open | main session | n/a | The 3 board tests now find the post office, shelf and plan through the layout. All 4 week files were made at once (same calmer week). |
| 4. Walk distances on F3 | implementer + main session (board node) | 70k / 18 | None. Uses Dijkstra (diagonals cost √2) instead of plain BFS, with no corner-cutting. Open: 6.4 / 11.4 / 6.4 / 11.4 / 8.3 m. |
| 5. Far side and Winding | main session | n/a | Far side: 6.6 / 9.9 / 21.7 / 25.2 / 18.8 m (one long hedge down the middle). Winding: 6.6 / 17.4 / 22.2 / 10.5 / 31.0 m (two long hedges, a gate and two gaps; throw-overs onto Home2's and Home3's lawns). layouts_test also checks the thieves' ways in don't pass through a building. |
| 7. Split | main session | n/a | A creek across the middle (z 0 to 1.6) flowing off the right edge, draining at its last piece, with a bridge at x −4. Two homes on the counter's side, three across. Distances (bridge or wading): 6.8 / 13.5 / 6.8 / 13.5 / 9.3 m. |
| 6. Creek and bridge | implementer | 112k / 28 | None. Packages drift at about 1.37 m/s (ground friction). Thieves on a bridge get no push either. |
