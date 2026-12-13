# Spec: greybox board
Status: approved. Branch: `feature/greybox-board`.

## Goal
The first test of the couch co-op redesign: can a whole neighbourhood fit on
one TV screen and still read well? Two players each walk a placeholder elf
around a small greybox board: a square with about five squat homes facing
inward, a bigger post office, paths, and trees around the edge. The existing
mushroom folk stand on the doorsteps and around the square at their current
size. The camera looks down at a fixed three-quarter angle. A button switches
it between showing the whole board and zooming to fit the two elves, and
another toggles a tilt-shift blur. Homes are tweakable in the inspector so
scales can be tried live.

Nothing else from the redesign is in yet: no packages, throwing, vehicles,
customers' patience or troublemakers.

The question it answers, played on the TV: do the characters read, do the
houses read as houses, and does the space feel like a place?

Design refs: `docs/project/couch-coop-redesign.md` ("The neighbourhood and
scale", "Camera", "Readability and intimacy", "First test: the greybox
board").

## Rules

### Players
- Two elves, player 1 and player 2. Each is a placeholder body (capsule) about
  the height of a mushroom folk of normal build, with a pointy hat and a flat
  ring on the ground under it, both in the player's colour (player 1 orange,
  player 2 blue).
- Each walks with its own controls (see "Controllers"): it moves in
  the direction its stick or keys point, **relative to the screen** (up is
  away from the camera), at up to `@export walk_speed = 4.0` (m/s), reaching
  it with `@export acceleration = 30.0` (m/s²) and stopping with the same.
  Stick input is analogue: half-tilted walks at half speed.
- It turns to face the way it's walking at `@export turn_speed = 12.0`
  (rad/s), and keeps facing that way when it stops.
- It's blocked by homes, the post office, the board's edge and the other
  elf, and slides along walls. It doesn't push or knock over characters:
  they block it too.
- Elves sit on their own new physics layer, "players", so nothing set up for
  the cart (pickups, bird rams) mistakes an elf for the cart.

### Controllers
- **Keyboard:** player 1 always uses W, A, S, D; player 2 always uses the
  arrow keys. Two people can test on one keyboard.
- **Controllers join by pressing a button.** Pressing any face button
  (A, B, X or Y) on a controller that isn't in use gives it to the
  lowest-numbered elf without a controller. Each controller drives one elf
  with its left stick (deadzone `@export stick_deadzone = 0.2`).
- A controller that disconnects frees its elf; pressing a button again on
  any free controller claims it.
- This avoids relying on the order the system numbers controllers, which can
  change on a Steam Deck when docking or reconnecting.

### Homes
- A greybox home is built from simple shapes: a box of walls, a roof (prism),
  a door on the front, two windows either side of it, a small doorstep in
  front of the door, and a mailbox post standing out by the path at the
  front-left.
- Its sizes are inspector settings, and the home rebuilds in the editor when
  they change:
  - `@export width = 3.0`, `depth = 2.5`, `wall_height = 1.9`,
    `roof_height = 1.1` (m). A mushroom folk is about 1.8 m to the top of
    the cap, so the walls are about one character tall and the roof tops
    the home out at about one and a half (the miniature-village scale).
  - `@export door_height = 1.4`, `door_width = 0.7` (m).
  - `@export doorstep_depth = 0.8` (m).
  - `@export mailbox_offset = Vector3(-1.6, 0, 1.8)` (m, from the home's
    origin at the front wall's centre).
  - `@export wall_color`, `roof_color`, `door_color` (colours).
- Local space: the front wall faces +Z, with the home's origin at the
  ground in the middle of the front wall. A `Doorstep` Marker3D sits in the
  middle of the doorstep, facing out (+Z), for a customer to stand on.
- The walls, roof and mailbox post collide; the doorstep is flat and walkable.
- The post office uses the same home, larger: width 5.0, depth 3.5, wall
  height 2.6, roof height 1.4, with its own colours. (Starting values.)

### The board
- A flat square of ground, `24 × 18` m (starting value), with the post office
  in the middle of the back (far) side, homes around the other three sides
  facing inward toward the square, and a lighter path ring in front of the
  homes. Five homes: two on the left side, two on the right, one at the front
  (near) side, set off-centre so it doesn't block the view of the square.
  The near-side home faces away from the camera, which shows how a home's back
  reads.
- Trees ring the board, just outside the ground's edge: simple cone-on-cylinder
  pines in the game's colours (green cones, red trunks), scattered in two or
  three loose rows with random sizes from a fixed seed, so they look the
  same every time. An invisible wall along the ground's edge keeps the elves
  on the board.
- Characters (the existing `Character`), all standing (`Routine.STAND`):
  - A customer (`is_customer = true`) on the doorstep of three of the five
    homes, facing out. They wave with the package icon as usual.
  - Three bystanders around the square.
- Sky, fog and sun copied from the test ride, with fog pushed back so it
  doesn't hide the board.
- The board is the project's main scene on this branch.

### Camera
Two modes, switched while playing with the `camera_mode` action:
- **Whole board (fixed).** Looks at the board's centre at a fixed angle:
  `@export pitch = 55.0` (degrees down from horizontal),
  `@export yaw = 0.0` (degrees; 0 looks along -Z, from the near side),
  `@export fov = 40.0` (degrees), and a distance worked out so the whole
  board (its ground rectangle) fits the screen with
  `@export margin = 1.0` (m) to spare. The fit uses the viewport's current
  aspect ratio and is worked out again when the window is resized, so a
  16:9 TV and the Steam Deck's 16:10 screen both frame the board tightly. It
  doesn't move otherwise.
- **Zoom to fit.** Same angle and field of view. Looks at the middle of the
  two elves and moves in or out so both stay on screen with
  `@export fit_margin = 3.0` (m) around them, never closer than
  `@export min_distance = 10.0` (m) and never further than the whole-board
  distance. It follows smoothly, with `@export follow_sharpness = 4.0`.
  Its look-at point is kept inside the board so it never shows much past the
  edge.
- **Tilt-shift**, toggled with the `tilt_shift` action, off at the start:
  blurs what's well in front of and well behind the camera's look-at point,
  using the camera's depth-of-field blur. `@export tilt_shift_band = 6.0`
  (m, how far either side of the look-at point stays sharp) and
  `@export tilt_shift_amount = 0.12` (blur amount).
- A label in the top-left corner, large enough to read from a couch, shows
  the current settings, e.g. "Camera: whole board · Tilt-shift: off
  (Select / C: camera, R3 / T: tilt-shift)". It can be hidden with
  `@export show_label = true`.

## Where it fits

```
entities/elf/elf.gd, elf.tscn                     # class_name Elf (CharacterBody3D)
systems/players/player_join.gd                    # class_name PlayerJoin (Node)
world/neighbourhood/greybox_home.gd, .tscn        # class_name GreyboxHome (@tool, Node3D)
world/neighbourhood/board_edge.gd, .tscn          # class_name BoardEdge (@tool, Node3D)
camera/board_camera.gd, board_camera.tscn         # class_name BoardCamera (Node3D)
levels/greybox_board/greybox_board.tscn           # the board level
tests/elf/elf_test.gd, join_test.gd
tests/neighbourhood/greybox_home_test.gd, board_edge_test.gd
tests/camera/board_camera_test.gd, tilt_shift_test.gd
tests/board/board_test.gd
```

- **Input (project.godot).** New actions:
  - `p1_left`, `p1_right`, `p1_up`, `p1_down`: keys A, D, W, S only.
  - `p2_left`, `p2_right`, `p2_up`, `p2_down`: the arrow keys only.
  - Controllers aren't in these actions: an elf reads its own controller's
    stick directly (see Elf), so no device number is baked into the map.
  - `camera_mode`: key C and the joypad Back / Select button (any device).
  - `tilt_shift`: key T and the right stick click (any device).
  The old actions (`steer_left`, `throw_left`, ...) stay for the test ride.
- **Physics layer (project.godot):** layer 7 named "players" (value 64).
- **Elf** (`Elf`, `CharacterBody3D`): `@export player_index = 1` (1 or 2)
  picks the keyboard actions (`"p%d_left" % player_index`, ...) and
  `@export color` the colour (set per elf in the level).
  `var joypad_id := -1` is the controller driving it (-1 for none). Its move
  input is the keyboard vector (`Input.get_vector()` on its actions) plus,
  if it has a controller, that controller's left stick
  (`Input.get_joy_axis(joypad_id, ...)`, with `stick_deadzone`), clamped to
  length 1. It turns that into a world direction using the active camera's
  yaw (flat), so up is always away from the camera. Joins group `players`.
  `collision_layer` is the "players" layer (64); `collision_mask` is the
  world (1), characters (`Character.CHARACTER_LAYER`, 16) and other elves
  (64). Characters only collide with the world, so they block an elf
  without being pushed by it.
- **PlayerJoin** (`systems/players/player_join.gd`, `class_name PlayerJoin`,
  a `Node`): handles a face-button press (`InputEventJoypadButton`,
  `JOY_BUTTON_A`..`JOY_BUTTON_Y`, pressed) from a controller no elf has, and
  gives it to the elf in group `players` with the lowest `player_index`
  and `joypad_id == -1`. Listens to `Input.joy_connection_changed` and sets
  the elf of a disconnected controller back to -1. Emits
  `joined(elf: Elf, joypad_id: int)` and `left(elf: Elf)`.
- **GreyboxHome** (`@tool`, `Node3D`): builds its meshes and collision
  shapes as children in code from its exports, rebuilding when one changes
  (same pattern as `Chunk`). Keeps a `Doorstep` `Marker3D`. Not in the
  `homes` group (that belongs to the delivery code of the test ride).
- **BoardEdge** (`@tool`, `Node3D`): `@export size = Vector2(24, 18)`,
  `@export tree_rows = 3`, `@export tree_spacing = 2.2` (m),
  `@export tree_seed = 7`, `@export wall_height = 3.0`. Scatters pine trees
  (a `MultiMeshInstance3D` each for cones and trunks is fine) in the rows
  just outside the rectangle centred on its origin, and adds four invisible
  `StaticBody3D` walls along its edge. Trees have no collision (the walls do
  the job).
- **BoardCamera** (`Node3D` with a `Camera3D` child and a `CanvasLayer`
  label): `@export board_size = Vector2(24, 18)` and its centre is its own
  origin. Finds the elves through the `players` group. Handles
  `camera_mode` and `tilt_shift` in `_unhandled_input`. `kick()` isn't
  needed yet. Public: `mode` (enum `Mode { WHOLE_BOARD, ZOOM_TO_FIT }`),
  `tilt_shift_on`, `whole_board_distance()`.
- **The level** (`levels/greybox_board/greybox_board.tscn`): `WorldEnvironment`
  and `Sun` (from the test ride), `Ground` (a `StaticBody3D` with a plane
  mesh and a box shape, on layer 1), `Paths` (flat meshes, no collision),
  `BoardEdge`, `PostOffice` and `Homes/Home1..5` (`GreyboxHome`),
  `Characters` (the `Character` scene instances), `Elf1`, `Elf2`,
  `BoardCamera`. `project.godot`'s `run/main_scene` points at it. Tests keep
  using `levels/test_ride.tscn` by default (`GameTest.DEFAULT_LEVEL`), so
  existing tests are unaffected.
- **Characters outside a chunk:** `Character._ready` already calls
  `set_beat()` from its own transform when no chunk has placed it, and
  `Routine.STAND` means no beat, so a `Character` dropped into the board
  just stands where it's put. Nothing in `character.gd` should need changing;
  if something does, stop and report it.

## Steps

### 1. Input actions and layer (main session) [after: -]
- Files: `project.godot`.
- Done when: the ten new actions exist with the keys and buttons above
  (`camera_mode` and `tilt_shift` joypad events with `"device": -1`), and
  physics layer 7 is named "players". Old actions untouched
  (`git diff project.godot` shows only additions).
- Tests: none of its own; later steps' tests use these actions.

### 2. The elf (implementer) [after: 1]
- Files: `entities/elf/elf.gd`, `entities/elf/elf.tscn`,
  `tests/elf/elf_test.gd`.
- Done when: an `Elf` in a scene with a camera walks with its player's keys,
  or its controller's stick if it has one, relative to the camera; turns to
  face its way; stops when released; and is blocked by static bodies.
- Tests (`elf_test.gd`, building its own small scene: a floor, a `Camera3D`
  looking along -Z, two elves, a wall; simulate keys with key events, not
  injected actions):
  - Holding D moves player 1 toward +X and turns it to face +X. Fails if
    movement ignored input or facing didn't follow.
  - Holding W moves player 1 toward -Z (away from the camera); with the
    camera turned 90 degrees, W moves it along the camera's flat forward
    instead. Fails if movement isn't camera-relative.
  - After releasing, it stops within `walk_speed / acceleration` s plus a few
    frames. Fails if it coasts on.
  - Holding D doesn't move player 2, and holding the right arrow moves
    player 2 but not player 1. Fails if both read the same actions.
  - With `joypad_id` set, a left-stick motion event for that device
    (`Input.parse_input_event` with an `InputEventJoypadMotion`) moves it,
    and the same event from another device doesn't. Stick values inside
    `stick_deadzone` don't move it. If `parse_input_event` turns out not to
    update `Input.get_joy_axis` headless, read the stick through a small
    overridable method and test that instead, and say so in the report.
  - Walking into the wall for 2 s leaves it in front of the wall, not
    through it.
  - Its speed (from `velocity`) never goes over `walk_speed`.

### 3. Controllers join by button (implementer) [after: 2]
- Files: `systems/players/player_join.gd`, `tests/elf/join_test.gd`.
- Done when: pressing a face button on a free controller gives it to the
  lowest-numbered elf without one; disconnecting frees that elf.
- Tests (two elves in group `players` and a `PlayerJoin`; feed
  `InputEventJoypadButton` events through `Input.parse_input_event` or call
  its input handler directly):
  - Button A on device 3 gives elf 1 `joypad_id` 3; button A on device 5
    then gives elf 2 device 5. Fails if it uses device order instead of who
    pressed.
  - Pressing again on device 3 changes nothing (no elf gets it twice, elf 2
    keeps 5).
  - A third controller pressing when both elves have one changes nothing.
  - A non-face button (e.g. Back) or a release doesn't claim.
  - Calling the `joy_connection_changed` handler with device 3 disconnected
    sets elf 1 back to -1 and emits `left`; device 7 pressing A then claims
    elf 1.

### 4. Greybox home (implementer) [after: -]
- Files: `world/neighbourhood/greybox_home.gd`,
  `world/neighbourhood/greybox_home.tscn`,
  `tests/neighbourhood/greybox_home_test.gd`.
- Done when: a `GreyboxHome` shows walls, roof, door, windows, doorstep and
  mailbox at its export sizes, rebuilds when one changes (also in the
  editor), and its walls block movement.
- Tests:
  - The wall collision's height and width match `wall_height` and `width`;
    after changing `wall_height` and waiting a frame, they match the new
    value. Fails if it doesn't rebuild.
  - The `Doorstep` marker is in front of the front wall (local z > 0,
    within `doorstep_depth`), at x = 0, facing +Z.
  - The mailbox post is at `mailbox_offset`.
  - A ray cast straight down onto the doorstep hits nothing above ground
    height + 0.2 m (walkable); a ray cast at the walls at 1 m height hits
    them.

### 5. Board edge (implementer) [after: -]
- Files: `world/neighbourhood/board_edge.gd`,
  `world/neighbourhood/board_edge.tscn`,
  `tests/neighbourhood/board_edge_test.gd`.
- Done when: a `BoardEdge` rings its rectangle with pine trees in rows
  outside it, the same each time for the same seed, and four invisible
  walls stop things leaving.
- Tests:
  - Every tree instance lies outside the rectangle (by at least
    `tree_spacing * 0.25`) and within `tree_rows * tree_spacing + 1` m of it.
  - Two edges with the same seed place trees in the same positions; a
    different seed doesn't. Fails if it uses the global random generator.
  - A ray from the centre outward in each of the four directions hits a wall
    within `size / 2 + 0.5` m.
  - Changing `size` and waiting a frame moves the walls to the new edge.

### 6. Board camera (implementer) [after: 1]
- Files: `camera/board_camera.gd`, `camera/board_camera.tscn`,
  `tests/camera/board_camera_test.gd`.
- Done when: in whole-board mode the camera frames the whole board rectangle
  tightly and doesn't move; in zoom-to-fit it follows the elves' middle and
  keeps them in view; `camera_mode` switches between them.
- Tests (its own small scene with two stand-in `Node3D`s in group `players`,
  so it doesn't depend on step 2):
  - Whole board: all four corners of the board rectangle are in the
    camera's frustum (`Camera3D.is_position_in_frustum`).
  - **Tight fit:** with the camera moved in to 0.9 × `whole_board_distance()`
    along its view line, at least one corner is outside the frustum. Fails if
    the camera sits much further back than needed.
  - In whole-board mode the camera's position doesn't change when the
    players move.
  - Changing the viewport size to a different aspect ratio and waiting a
    frame changes `whole_board_distance()`, and all corners are still in the
    frustum.
  - Pressing `camera_mode` switches to zoom-to-fit and back.
  - Zoom to fit, players 2 m apart near the centre: the camera ends up at
    `min_distance` from its look-at point. Players moved to opposite corners:
    it pulls back, both stay in the frustum, and the distance never goes past
    `whole_board_distance()`. Fails if it doesn't follow or zooms past the
    limit.
  - The look-at point stays inside the board rectangle when one player is
    at the edge.

### 7. Tilt-shift and the label (implementer) [after: 6]
- Files: `camera/board_camera.gd`, `camera/board_camera.tscn`,
  `tests/camera/tilt_shift_test.gd`.
- Done when: `tilt_shift` toggles a depth-of-field blur around the look-at
  point; the label shows the current mode and tilt-shift state and the
  buttons for each, and hides with `show_label = false`.
- Tests:
  - Off at the start: the camera's attributes have far and near blur off.
    Pressing `tilt_shift` turns both on, with the far blur starting at the
    camera's distance to the look-at point plus `tilt_shift_band` (within
    0.1 m); pressing again turns them off.
  - In zoom-to-fit, when the camera moves, the blur distances follow the new
    look-at distance.
  - The label's text names the current mode and tilt-shift state, and
    changes after each toggle.
  - With `show_label = false` the label isn't visible.

### 8. The board level (main session) [after: 3, 4, 5, 7]
- Files: `levels/greybox_board/greybox_board.tscn`, `project.godot`
  (`run/main_scene`), `tests/board/board_test.gd`.
- Done when: pressing Play opens the board; two people can walk their elves
  around it on one screen, by keyboard or by pressing a button on a
  controller to join; customers stand on three doorsteps waving; bystanders
  stand around the square; the camera switches and tilt-shift toggles.
- Tests (`load_level("res://levels/greybox_board/greybox_board.tscn")`):
  - Two `Elf` nodes in group `players` with player indices 1 and 2, and a
    `PlayerJoin`.
  - Five homes and a post office (`GreyboxHome`s), and three customers,
    each within 0.5 m of a home's `Doorstep` marker.
  - In whole-board mode both elves, the post office and every home are in
    the camera's frustum.
  - Holding A for 8 s takes player 1 to the left edge and no further than
    the board edge (inside `size.x / 2`).
  - No script errors from the characters standing outside a chunk (the
    runner fails on any).
  - `run/main_scene` is the board (`ProjectSettings.get_setting`).

## Out of scope / open questions
- Packages, throwing, the soft lock and its odds, vehicles, customers'
  patience, strikes, troublemakers (thief and birds are placed by a chunk and
  aren't dropped into the board), the post office's job, scoring and the HUD.
- More than two players. Controllers can join and leave the two elves, but
  there's no join screen, and both elves are always on the board.
- Roofs fading when an elf walks behind a home (try after looking at the
  board; the near-side home is there to show whether it's needed).
- Real elf model and animation.
- Touch controls and the web build: the board is for the TV. The web deploy
  from this branch shows the board with no touch controls.
- Merging this branch makes the board the game's main scene; decide at merge
  whether that's wanted or whether the test ride stays the main scene on
  `main` until the redesign is further along.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Input actions and layer | main session | ~15 tool calls | godot-ai wrote device 0 joypad events, layout keycodes and reordered autoloads; fixed by hand to device -1, physical keys, original order |
| 2. The elf | implementer | ~59k tokens / 16 tool calls | none |
| 3. Controllers join by button | implementer | ~44k tokens / 10 tool calls | none |
| 4. Greybox home | implementer (parallel with 5, 6) | ~55k tokens / 16 tool calls | none |
| 6. Board camera | implementer (parallel with 4, 5) | ~59k tokens / 16 tool calls | none; tests compare 16:9 vs 4:3 (16:10 frames the same as 16:9 here) and run the tight-fit check at 4:3 |
| 5. Board edge | implementer (parallel with 4, 6) | ~62k tokens / 22 tool calls | none; watch in step 8 whether near-side trees hide the front of the board from the camera |
| 7. Tilt-shift and the label | implementer | ~51k tokens / 21 tool calls | none; added `tilt_shift_transition = 4.0` (blur fade-in distance) |
| 8. The board level | main session | ~25 tool calls | moved elf 1 to a clear lane so walking left reaches the edge; fixed the path to the post office door |
