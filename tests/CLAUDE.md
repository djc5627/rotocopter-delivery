# Writing tests

Rules for `tests/**/*_test.gd`. The basics (where tests go, fixed 60 fps and seed, updating tests after tuning) are in the root `CLAUDE.md`; `tests/test_base.gd` documents the API.

- A test `extends GameTest`, which is a `SceneTree`, not a Node. Call `get_nodes_in_group()`, `root`, `create_timer()` directly; there is no `get_tree()`.
- `load_level()` instances the board (`levels/greybox_board/greybox_board.tscn`) under `root`; pass a path for another level. Wait a few frames (`await wait_frames(3)`) before reading nodes so `_ready` has run.
- A test that doesn't need the whole board builds its own scene with the `GameTest` helpers:
  - `make_world(size)`: a Node3D under `root` with a static floor (layer 1) whose top is at y=0.
  - `add_scene(path, at, parent)`: instances a scene, positions it, adds it (so `_ready` sees its position). Set exports that `_ready` reads (like `Character.is_customer`) by instancing it yourself instead.
  - `launch_package_at(target, from, angle_degrees, parent)`: throws a fresh `package.tscn` whose arc comes down through `target`. Use a low angle for a quick, flat throw at something moving.
  - `until(condition, timeout)`: waits physics frames until `condition` is true; returns whether it was in time.
  - `flat(v)`: `v` with y zeroed.
- Record results with `check(label, ok, detail)`. Put the actual value in `detail` so a failure says what happened, e.g. `check("quota met", not route.is_fired(), "%d of %d" % [route.delivered(), route.minimum_deliveries])`.
- Read tuned values from the node (`route.minimum_deliveries`, `results.show_delay`) instead of hard-coding them, so inspector tuning doesn't break tests.
- **Make sure a check can fail.** Before asserting something is *not* true, put the game in the state where it would be: for example `is_fired()` is only ever true after the bell, so call `route.finish()` first. A check that can't fail passes forever and proves nothing. When writing a new test, break the behaviour once (or flip the expectation) and see it fail.
- The runner fails a test on any `SCRIPT ERROR`, even if every check passed, because a script error abandons the rest of `run()`.
- After adding a script with a new `class_name`, run `"$GODOT" --headless --path . --import` before the tests, or they fail with a parse error about an unknown type. A fresh worktree needs this once too.
- Simulate steering with key events (A/D), not injected `steer_left`/`steer_right` actions: in the editor, the user's plugged-in controller sends stick noise that releases injected actions. Trigger and button actions are fine to inject.
