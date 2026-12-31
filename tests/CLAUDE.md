# Writing tests

Rules for `tests/**/*_test.gd`. The basics (where tests go, fixed 60 fps and seed, updating tests after tuning) are in the root `CLAUDE.md`; `tests/test_base.gd` documents the API.

- A test `extends GameTest`, which is a `SceneTree`, not a Node. Call `get_nodes_in_group()`, `root`, `create_timer()` directly; there is no `get_tree()`.
- `load_level()` instances the board (`levels/greybox_board/greybox_board.tscn`) under `root`; pass a path for another level. Wait a few frames (`await wait_frames(3)`) before reading nodes so `_ready` has run.
- Boards load the Wild layout. Board tests undo Wild's differences with `GameTest` helpers, called once the level is in the tree: `clear_village_safe_zone()` frees Wild's `VillageSafeZone` so beetles can work the village side, and `pests_get_up()` has a beaten beetle get up again instead of going up in smoke. `disable_pests()` turns pests off for tests that aren't about them.
- A test that doesn't need the whole board builds its own scene with the `GameTest` helpers:
  - `make_world(size)`: a Node3D under `root` with a static floor (layer 1) whose top is at y=0.
  - `add_scene(path, at, parent)`: instances a scene, positions it, adds it (so `_ready` sees its position). Set exports that `_ready` reads (like `Character.is_customer`) by instancing it yourself instead.
  - `make_pile(items, at, parent)`: a pile of items on a bare slot of its own at `at`. `put_on(slots, i, items)` puts them on a slot of a shelf or table.
  - `launch_package_at(target, from, angle_degrees, parent)`: throws a fresh `package.tscn` whose arc comes down through `target`. Use a low angle for a quick, flat throw at something moving.
  - `until(condition, timeout)`: waits physics frames until `condition` is true; returns whether it was in time.
  - `flat(v)`: `v` with y zeroed.
- Record results with `check(label, ok, detail)`. Put the actual value in `detail` so a failure says what happened, e.g. `check("customer still waiting", spawner.waiting_customers().has(customer), "%.1f s of patience left" % spawner.patience_left(customer))`.
- Read tuned values from the node (`elf.hand_over_range`, `pest.eat_time`) instead of hard-coding them, so inspector tuning doesn't break tests.
- **Make sure a check can fail.** Before asserting something is *not* true, put the game in the state where it would be: for example "the box wasn't eaten" only means something once a pest has had time to reach it and eat it, so wait at least that long first. A check that can't fail passes forever and proves nothing. When writing a new test, break the behaviour once (or flip the expectation) and see it fail.
- The runner fails a test on any `SCRIPT ERROR`, even if every check passed, because a script error abandons the rest of `run()`.
- Godot itself sometimes crashes (exit 139) while it quits, after a test that has loaded the copter's part models: up to about 1 run in 5 (`copter_strip_test`, `copter_test`), with everything freed. If every check had passed, the runner passes the test and says so. A crash before `FAILURES: 0` still fails.
- After adding a script with a new `class_name`, run `"$GODOT" --headless --path . --import` before the tests, or they fail with a parse error about an unknown type. A fresh worktree needs this once too.
- Simulate walking with key events, not injected `p1_left`/`p1_up`/... actions: in the editor, the user's plugged-in controller sends stick noise that releases injected actions. Button actions (`p1_grab`, `p1_use`) are fine to inject.

## Tests run in parallel

`run_tests.sh` runs each test in its own Godot process, up to `TEST_JOBS` at a time (default: the CPU count, at most 12), in no fixed order. The full suite takes about 20 s. Keep it that way:

- **Independent:** a test must not depend on another test having run, or on its state or files.
- **Own files only:** a file a test writes gets a name unique to that test under `user://` (e.g. `user://<test_name>_choice.cfg`), deleted at the start and the end of the test. Never use the game's real save path (such as `LayoutLoader`'s `user://board_layout.cfg`): point the node's `save_path` export at the test's own file. `GameTest` already turns off `LayoutLoader.use_saved_choice`.
- **Never write under `res://` or `.godot/`**, and use no fixed network ports or other machine-wide state: two tests running at once would collide.
- **Short:** the suite ends when its slowest test does, and none takes more than about 2 s today. Split a test that needs much longer rather than growing one.
