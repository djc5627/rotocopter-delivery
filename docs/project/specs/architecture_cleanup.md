# Spec: architecture cleanup
Status: built. Approved 2026-12-19 (the user approved the plan from the architecture review, and asked for all four parts to be built before one playtest at the end). Integration branch: `architecture`, off `main` after v0.14.0. Each part is its own branch off `architecture`, merged back into it when done; `architecture` goes to `main` after the playtest.

## Goal
Make the game easier to work on without changing how it plays. Remove the street prototype (cart, road, chunks) and the shelved handcart, shelf and pile. Drop the `Board`/`Greybox` prefixes that only told the board apart from the prototype. Split the elf into a few child nodes. Give the pest and the raider one shared base class.

**Every step is behaviour-neutral.** The tests that exist are the check. A test may change only because the code it calls moved or was renamed, or because the feature it tests was removed. Never loosen a check to make it pass.

Decisions (2026-12-19):
- Delete the handcart, `PackageShelf`, `PackagePile`, and the raider's loose-package mode (`BoardThief.takes_loose`, `ThiefSpawner.steals_loose`).
- Keep the board camera's unused zoom-to-fit toggle for now.
- Rename the prefixed classes after the removal (list in Part B).

## Rules for every step
- Move or rename a script by moving its `.uid` file with it and fixing every `res://` path that names it (scripts, scenes, `.tres`, tests). Then run `"$GODOT" --headless --path . --import` before the tests. The editor is closed for this work.
- Keep public methods that tests call. When code moves into a child node, `Elf` keeps a thin method with the same name that forwards to it.
- Exports stay where they are unless a step says otherwise. A moved export silently loses the values that scenes set for it.
- Comments and doc comments follow the code: delete or rewrite any that mention removed classes (Chunk, cart, Thrower, Home of the test ride, shelf, pile, handcart, takes_loose).
- About 200 lines of *new or changed* code per step; deletions don't count.

---

## Part A: remove the prototype and the shelved code (branch `feature/remove-prototype`)

### A1. Flatten the raider's scene (main session) [after: -]
- Files: `entities/hazards/board_thief/board_thief.tscn` (becomes standalone; copy the nodes, meshes and materials it needs from `thief.tscn`).
- Done when: `board_thief.tscn` doesn't reference `thief.tscn`, and an instanced BoardThief has the same value for every exported property, plus the same node tree and collision layers, as before. Check with a one-off headless script that dumps both (not committed).
- Tests: `tests/hazards/board_thief*_test.gd`, `raider_test.gd`, `thief_spawner_test.gd` pass unchanged.

### A2. Move delivery grading to the board (implementer) [after: -]
- Files: move `entities/homes/delivery.gd` and `entities/homes/delivery_zone.gd` (with their `.uid`s) to `systems/delivery/`. Fix every path that names them: `world/neighbourhood/greybox_home.gd`/`.tscn` if any, and scenes or tests that load them by path. Update doc comments so `Delivery.grade` and `DeliveryZone.get_lot()` talk about the board's home (GreyboxHome) only. `entities/homes/home.gd` and `home.tscn` stay for now (A5 deletes them); their references to the moved files must still resolve.
- Done when: nothing under `entities/homes/` is used by board code; all tests pass.
- Tests: no new tests; the whole suite passes.

### A3. Fold TouchControls into the board's touch controls (implementer) [after: -]
- Files: `ui/touch_controls/board_touch_controls.gd` (takes in what it inherits from `ui/touch_controls/touch_controls.gd`, and `extends` whatever the base extended), `ui/touch_controls/rotate_prompt.gd` (if it names `TouchControls`), `ui/touch_controls/board_touch_controls.tscn` if needed, `tests/ui/touch_logic_test.gd` (port it to `BoardTouchControls`, or move the checks that still apply into the board touch tests and delete it). Don't delete `touch_controls.gd`/`.tscn` yet: `levels/test_ride.tscn` still uses them until A5.
- Done when: `BoardTouchControls` no longer extends `TouchControls`; the phone controls behave the same.
- Tests: the board touch tests and the ported touch-logic checks pass.

### A4. Shared test helpers and the character tests off the test ride (implementer) [after: -]
- Files: `tests/test_base.gd` (add helpers, below), `tests/CLAUDE.md` (document them; `load_level()` now defaults to the board), `tests/characters/*_test.gd` except `mischief_test.gd`.
- Helpers on `GameTest`, each documented:
  - `flat(v: Vector3) -> Vector3` (y zeroed)
  - `make_world(size := Vector3(100, 1, 60)) -> Node3D` (a Node3D under `root` with a static floor at y=0, collision layer 1)
  - `add_scene(path: String, at: Vector3, parent: Node = null) -> Node` (instance, position, add)
  - `launch_package_at(target: Vector3, from: Vector3, angle_degrees := 45.0, parent: Node = null) -> Package` (instances `package.tscn`, launches it with `ThrowArc` so its arc comes down through `target`)
  - `until(condition: Callable, timeout: float) -> bool` (waits by physics frames; true if it became true in time)
  - `DEFAULT_LEVEL` becomes `res://levels/greybox_board/greybox_board.tscn`.
- Port each character test so it builds its own world (`make_world`), places `entities/characters/character.tscn` directly (position, `set_beat()`, `routine`), and hits it with `launch_package_at` instead of the cart's Thrower. Keep every check whose behaviour exists on the board. A test (or check) that only tests road behaviour (road placement, `PACE_ACROSS`, the knock bias along `road_forward`, being rammed by the cart) is deleted; list what you deleted and why.
- Don't change the existing tests' private helpers (`_flat` and so on) outside `tests/characters/`; later steps may adopt the shared ones.
- Done when: no test in `tests/characters/` loads `test_ride.tscn` or names `Thrower`, `CartController` or `Chunk`; the character tests pass.
- Tests: the ported tests themselves. Break one behaviour (e.g. skip `catch()`) to see a ported check fail.

### A5. Delete the prototype (implementer, then main session) [after: A1, A2, A3, A4]
- Implementer files:
  - Delete (with `.uid`s): `entities/player/` (all), `world/chunks/` (all), `entities/hazards/thief/` (all), `entities/hazards/mushroom_bird/` (all), `entities/homes/home.gd`, `home.tscn` (and the folder if it's empty), `entities/bundle/` (all), `systems/route/` (all), `systems/delivery/delivery_tracker.gd`, `ui/hud/`, `ui/results/`, `ui/route_banner/`, `ui/debug/`, `ui/delivery_feedback/`, `ui/hit_feedback/`, `ui/touch_controls/touch_controls.gd`/`.tscn`, `ui/touch_controls/touch_action_button.gd`, `camera/camera_rig.gd`/`.tscn`.
  - Delete tests: `tests/player/` (all), `tests/route/` (all), `tests/hazards/thief_*_test.gd`, `thief_test.gd`, `bird_*_test.gd`, `mushroom_bird_test.gd`, `tests/homes/close_test.gd`, `delivery_test.gd`, `home_test.gd`, `mailbox_column_test.gd`, `tint_test.gd` (keep `cottage_test.gd`), `tests/ui/juice_test.gd`, `score_test.gd`, `tests/characters/mischief_test.gd`. Before deleting a test, check whether it covers board behaviour that no other test covers; if so, say so in the report instead of deleting it.
  - Strip prototype-only code from shared scripts: `entities/package/package.gd` (`_bonk_bird`, `_bonk_thief`, `pick_up(cart)`, the `Thief`, `MushroomBird` and `Thrower` branches); `entities/characters/character.gd` (road placement exports and setters, `placement_changed`, `PACE_ACROSS` and anything only it uses, `road_forward` and the knock-forward bias, `ram()`, `can_be_rammed()`, Chunk/cart doc comments); `world/neighbourhood/board_edge.gd`, `greybox_home.gd`, `customer_spawner.gd` and others: comments naming the removed classes. Grep for every removed class name and `"homes"` afterwards.
- Main session: delete `levels/test_ride.tscn`; remove the input actions `steer_left`, `steer_right`, `accelerate`, `brake`, `throw_left`, `throw_right` from `project.godot`; check `export_presets.cfg` and `.github/` for references.
- Done when: `grep -rE "CartController|Thrower|Chunk|MushroomBird|RouteRun|DeliveryTracker|PackageBundle|test_ride|camera_rig" --include=*.gd --include=*.tscn --include=*.tres --include=*.godot .` (outside `addons/`, `docs/`) finds nothing, the import is clean, and all tests pass.

### A6. Delete the handcart, shelf, pile and loose stealing (implementer) [after: A5]
- Files: delete `entities/handcart/`, `entities/package_shelf/`, `entities/package_pile/` (with `.uid`s) and `tests/handcart/`, `tests/delivery/shelf_test.gd`. Edit `entities/elf/elf.gd` (handle, cart load/assist/take, shelf and pile pickups, the Handcart export group and `push_*`, `is_pushing`/`pushed_cart` and their uses), `entities/hazards/board_thief/board_thief.gd` (shelf/cart stealing and lurking, `takes_loose`, `loose_delay` if only it uses it), `systems/thief/thief_spawner.gd` (`steals_loose`), `entities/package/package.gd` (`_into_handcart`, cart catch), `entities/post_office/package_counter.gd` (doc), `systems/delivery/lost_packages.gd` (the shelf fallback; the counter path stays), `world/neighbourhood/creek.gd` and `systems/board_layout/distance_debug.gd` (shelf lookups), `entities/elf/soft_lock.gd` if it names them, the physics-layer comment for `cart_catch` (layer 9) wherever it's set in code. Tests: `tests/layouts/test_layout_a.tscn`, `test_layout_b.tscn` (drop shelf/handcart nodes), and every test the grep below finds: rewrite each check to use the counter where the behaviour still exists (stealing, lost packages, wrong house), and delete checks of removed behaviour.
- `project.godot`'s layer-9 name ("cart_catch") stays for the main session to clear.
- Done when: `grep -rE "Handcart|handcart|PackageShelf|package_shel|PackagePile|package_pile|takes_loose|steals_loose|cart_catch"` outside `addons/` and `docs/` finds only `project.godot`; all tests pass.

### A7. Docs (main session) [after: A6]
Run docs-keeper on the branch: retire the prototype sections of `docs/built/mechanics.md`, the handcart section, the shelf and pile mentions; add decisions rows (prototype retired; handcart, shelf, pile and loose stealing removed). Then merge into `architecture`.

---

## Part B: drop the prototype-era prefixes (branch `feature/rename-classes`, main session)

A scripted rename: files and folders (with `.uid`s), `class_name`, every use in `.gd`, `.tscn` and `.tres`, scene node names that match the class, groups, and test file names. Then import and run all tests.

| From | To | Files |
|---|---|---|
| `BoardThief` | `Thief` | `entities/hazards/board_thief/board_thief.*` → `entities/hazards/thief/thief.*`; group `board_thieves` → `thieves`; tests `board_thief*_test.gd` → `thief*_test.gd` |
| `GreyboxHome` | `Home` | `world/neighbourhood/greybox_home.*` → `world/neighbourhood/home.*` |
| `BoardDeliveries` | `Deliveries` | `systems/delivery/board_deliveries.gd` → `deliveries.gd` |
| `BoardTouchControls` | `TouchControls` | `ui/touch_controls/board_touch_controls.*` → `touch_controls.*` |
| `BoardScore` | `Hud` | `ui/board_score/board_score.gd` → `ui/hud/hud.gd` |
| `BoardDay` | `Day` | `systems/day/board_day.gd` → `day.gd` |
| `BoardRun` | `Run` | `systems/run/board_run.gd` → `run.gd` |
| `BoardCamera` | `CameraRig` | `camera/board_camera.*` → `camera/camera_rig.*` |

Kept: `BoardLayout`, `BoardEdge` and `levels/greybox_board/` ("board" is the game's word for the map, and the level is the greybox). Docs-keeper then updates the names in `docs/built/` and `CLAUDE.md`; specs and decisions history keep their old names.

---

## Part C: split the elf (branch `feature/elf-split`)

The pattern is `SoftLock`: a child node of the elf (in `elf.tscn`) with a `class_name`, its own state, and an `elf` reference. Tuning exports stay on `Elf`; the pieces read them from the elf. `Elf` keeps the public methods tests call, forwarding to the piece.

### C1. DeliveryRules (implementer) [after: B]
- Files: new `systems/delivery/delivery_rules.gd` (`class_name DeliveryRules`, static only): `goes_to(package, home, customer = null)`, `same_item(a, b)`, `shout_not_mine(customer, shouts, cooldown)`, moved from `Elf`, plus `NOT_MINE_META`. Update callers (`elf.gd`, `deliveries.gd`, `soft_lock.gd`, `package_counter.gd` and the like, tests that call `Elf.goes_to`).
- Done when: `Elf` has none of these; all tests pass.

### C2. ElfReach (implementer) [after: C1]
- Files: new `entities/elf/elf_reach.gd` (`class_name ElfReach extends Node`), a child node `Reach` in `entities/elf/elf.tscn`, `entities/elf/elf.gd`. It moves: the `_*_in_reach()` pickup finders (counter, bin, table), `_pick_target`, `action_target`, `_best_in_reach`, `_reach_score`, `_loose_package_in_reach`, the target marker (`_make_target_marker`, `_update_target_marker`, `target_marker_target`), `BEHIND_PENALTY`. `Elf` keeps `action_target()` and `target_marker_target()` as forwards.
- Done when: `elf.gd` has no reach-search code; all tests pass.

### C3. ElfHandOver (implementer) [after: C2]
- Files: new `entities/elf/elf_hand_over.gd` (`class_name ElfHandOver extends Node`), child `HandOver` in `elf.tscn`, `elf.gd`. It moves: `_find_hold_target`, `_update_hand_over`, `hand_over_progress`, `hand_over_target`, `is_at_mailbox`, `_hold_time`, `get_hand_over_ring`, `_stop_greeting`, the three customer-in-reach finders, `_post`, `_hand_over`, the ring, and its state vars. `package_handed_over` and `package_mailed` stay as signals on `Elf` (the piece emits them through the elf). `_handle_act` arms the hold through the piece.
- Done when: `elf.gd` has no hold code; all tests pass.

### C4. ElfThrow (implementer) [after: C3]
- Files: new `entities/elf/elf_throw.gd` (`class_name ElfThrow extends Node`), child `Throw` in `elf.tscn`, `elf.gd`. It moves: `_throw_at`, `_lands_at`, `_plan_throw`, `_launch_velocity`, `_lob`, the RNG, `AIM_TOLERANCE`, `ANGLE_STEP`, `MAX_THROW_ANGLE`, `WINDOW_EDGE_SHIFT`, `MAILBOX_TARGETS_LAYER`. `forced_roll` and `throw_seed` stay on `Elf` (tests set them), and the piece reads them. `package_thrown` stays on `Elf`.
- Done when: `elf.gd` keeps movement, input, the act dispatch, carrying, knocks, packing and colour (built: 692 lines, most of the rest is its header doc and exports); all tests pass.

---

## Part D: a base class for the pest and the raider (branch `feature/hazard-base`)

### D1. FloatingText (implementer) [after: C]
- Files: new `common/utils/floating_text.gd` (`class_name FloatingText`, static `spawn(parent: Node, text: String, at: Vector3, color: Color, font_size: int, outline_color := Color(0.15, 0.12, 0.18)) -> Label3D`): the rising, fading, self-freeing billboard label. Use it in `Character._shout`, `Thief._shout` and the popups in `Deliveries` where the motion is the same. Any one whose motion differs (rise, timing) passes its own values or keeps its own code; don't change how they look.
- Done when: those shouts go through `FloatingText`; all tests pass.

### D2. Hazard base (implementer) [after: D1]
- Files: new `common/base/hazard.gd` (`class_name Hazard extends Node3D`; built so, since the pest's root is a Node3D), `entities/hazards/pest/pest.gd`, `entities/hazards/thief/thief.gd`. Into the base go the code the two share: `add_push` and the creek push, `_move_to`, `_steer`, `_hop_if_fenced`, `_face`, `_tipped`, the pop-out-of-the-ground and hop offsets, `_flat`, `static from_collider(collider) -> Hazard` (BonkZone), the virtual `is_active()` and `knock_down(direction, by_throw := false) -> bool`, the `knocked_down` and `gone` signals, and the exports they read (same names and defaults). A virtual `_is_blocked(point) -> bool` (false in the base) carries the pest's safe-zone check; the pest keeps `_slide` and its safe-zone logic. Where the two copies differ, keep each one's behaviour (a hook or a parameter), not one of them.
- Exports keep their names, so the values set in `pest.tscn` and `thief.tscn` still apply. Check this with a before/after dump of both scenes' exports.
- Done when: the shared code lives only in `Hazard`; all tests pass unchanged.

### D3. Use the base (implementer) [after: D2]
- Files: `entities/package/package.gd` (one `_hazard_thrown_into` and one `_bonk_hazard` instead of the thief/pest pairs), `entities/elf/elf.gd` (`knock()` takes a `Hazard`), `systems/delivery/deliveries.gd` (`_watch_thief`/`_watch_pest` share the `knocked_down` wiring; scoring results stay as they are).
- Done when: no code checks for `Pest` and `Thief` side by side where `Hazard` would do; all tests pass.

### D4. Docs (main session) [after: D3]
docs-keeper on each branch before it merges into `architecture` (A7 covers Part A). Then a full test run on `architecture`.

## Out of scope
- Any change to how the game plays or looks.
- Constants for group names; splitting `character.gd`, `package.gd`, `greybox_home.gd`, the spawner or the UI scripts; moving other tests onto the shared helpers (they can adopt them as they're touched).

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| C1. DeliveryRules | godot-implementer | - | none |
| C2. ElfReach | godot-implementer | - | none |
| C3. ElfHandOver | godot-implementer | - | none |
| C4. ElfThrow | godot-implementer | - | stale comment in deliveries.gd |
| D1. FloatingText | godot-implementer | - | none |
| D2. Hazard base | godot-implementer | - | none |
| D3. Use the base | godot-implementer | - | restored the thief-first order for a throw starting inside both |
