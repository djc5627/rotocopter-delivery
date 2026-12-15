# Spec: day loop follow-ups (results fit, fair thieves, moving sun)
Status: built (round 2 too). Branch: `feature/day-loop`.

## Goal
Three changes from the first day-loop playtest (2026-12-15):

1. The results screen always fits on screen. In a short window
   (1136×745) its bottom, with Play again, was cut off.
2. A thief no longer walks out of the trees right next to an elf, who knocks
   it down before it gets anywhere. It picks a way in away from the elves,
   and a short warning shows where it will come out first.
3. The sun shows the day passing: low and warm at sunrise, high at midday,
   low and warm again at sunset, following the day bar.

Design: `docs/design/gameplay.md` ("A day"), the couch co-op goal (readable
on a TV, fair for casual players). Built on `docs/project/specs/day_loop.md`.

## Rules
### 1. Results fit
- The project stretches canvas items with aspect "expand", so the UI's
  shorter side is 648 px. The panel is about 880 px tall at its set sizes.
- After the panel is laid out, and whenever the viewport resizes, it is
  scaled down (never up) so it fits within `@export fit_margin = 0.92` of the
  visible width and height. The pop-in tweens to that fit scale, not to 1.
- Nothing else about the panel changes.

### 2. Fair thieves
- **Picking a way in:** when a thief is due, each way in is scored by the
  distance (x/z) from its gate to the nearest elf (group `players`). The
  spawner picks at random, with its own RNG, among the ways whose gate is at
  least `@export safe_distance = 4.0` (m) from every elf. If none is, it
  takes the way whose gate is farthest from the nearest elf. With no elves,
  every way can be picked, as now.
- **Warning:** the way is picked when the thief is due, then a warning shows
  at that way's gate for `@export warn_time = 1.2` (s) before the thief is
  sent from its edge. The warning is a big bobbing "!" (Label3D, billboard,
  no depth test, outlined, red-orange) above the gate, built in code by the
  spawner and freed when the thief is sent. It counts as the thief being on
  its way: no second thief can be due during it.
- If `enabled` is turned off during the warning, the warning carries on and
  the thief is still sent (as with a thief already out).
- `first_delay` and `interval` now run to the warning, not to the thief
  (the thief comes warn_time later).

### 3. Moving sun
- A new `DaySky` node drives the board's sun and sky from the BoardDay.
  Exports: `day: BoardDay`, `sun: DirectionalLight3D`,
  `world_environment: WorldEnvironment` (optional).
- **Time of day** `t` (0 sunrise, 1 sunset) follows `day.day_progress()`
  (0 in the countdown), and is 1 once the day has ended (either way).
  The shown `t` eases toward it: `t += (target - t) * (1 - exp(-delta / ease_time))`,
  `@export ease_time = 0.8` (s), so it never jumps when a customer is served.
- **Sun angle:** elevation `sunrise_elevation + (noon_elevation - sunrise_elevation) * sin(PI * t)`,
  with `@export sunrise_elevation = 25.0` and `@export noon_elevation = 60.0` (degrees).
  Yaw goes from `@export sunrise_yaw = -75.0` to `@export sunset_yaw = 75.0`
  (degrees), linearly in t. The sun's rotation is
  `Vector3(-deg_to_rad(elevation), deg_to_rad(yaw), 0)` (light shines along
  its -Z: at yaw 0 the light travels away from the camera, at -75 mostly
  towards +x, at +75 towards -x).
- **Colour:** "warmth" is `1 - sin(PI * t)` (1 at sunrise and sunset, 0 at
  noon). Sun colour lerps from `@export noon_color = Color(1, 0.95, 0.88)`
  to `@export sunrise_color = Color(1, 0.75, 0.55)` (t < 0.5) or
  `@export sunset_color = Color(1, 0.62, 0.42)` (t ≥ 0.5) by warmth. Sun
  energy lerps from 1.0 to `@export low_sun_energy = 0.85` by warmth.
- **Sky:** with a WorldEnvironment whose sky is a ProceduralSkyMaterial,
  DaySky duplicates the environment (deep) in `_ready` so the scene's
  resource is never changed, and lerps the sky's horizon colour from its
  starting value toward the current sun colour by `warmth * @export sky_tint = 0.35`.
- It never goes dark: no night.
- Readable on a TV comes first; the numbers above are starting values.

## Where it fits
- `ui/day_results/day_results.gd`: fit scale (step 1).
- `systems/thief/thief_spawner.gd`: way picking and the warning (step 2).
- `world/environment/day_sky.gd` (`class_name DaySky`, extends Node): new
  (step 3). Lives beside `sun.gd`; the board's `Sun` keeps its `Sun` script.
- `levels/greybox_board/greybox_board.tscn`: a DaySky node wired to
  BoardDay, Sun and WorldEnvironment (step 4).

## Steps
### 1. Results fit the screen (implementer) [after: -]
- Files: `ui/day_results/day_results.gd`, `tests/ui/day_results_test.gd`.
- Done when: the panel is scaled to fit `fit_margin` of the visible rect,
  after the pop-in and after a viewport resize.
- Tests: after the results show and the pop-in ends, the panel's scaled
  height (size.y * scale.y) is at most the visible rect's height *
  fit_margin, and its scale is below 1 at the test's window size (fails if
  the fit is removed); with a huge viewport (or a tiny panel) the scale stays
  1 (fails if it scales up).

### 2. Fair thieves with a warning (implementer) [after: -]
- Files: `systems/thief/thief_spawner.gd`, `tests/hazards/thief_spawner_test.gd`.
- Done when: the rules in "Fair thieves" hold.
- Tests: with an elf standing on one gate, many sends never pick that way
  (fails with the old random pick); with elves near every gate, the farthest
  is picked; a warning node exists at the gate during warn_time and no
  thief yet, then the thief is out and the warning is gone; existing
  spawner tests still pass with the warn_time delay (read warn_time from the
  node rather than hard-coding it).

### 3. DaySky (implementer) [after: -]
- Files: `world/environment/day_sky.gd`, `tests/day/day_sky_test.gd`.
- Done when: the rules in "Moving sun" hold.
- Tests: in the countdown the sun is at sunrise elevation and yaw; at
  progress 0.5 (eased) it's near noon elevation and yaw 0 with the noon
  colour; after the day ends it eases to sunset (yaw near sunset_yaw, warm
  colour); a single served customer doesn't jump the sun in one frame; the
  scene's original Environment resource is unchanged. Use a small BoardDay
  setup like `tests/day/board_day_test.gd`.

### 4. Wire DaySky into the board (main session) [after: 3]
- Files: `levels/greybox_board/greybox_board.tscn`, `tests/board/day_board_test.gd`.
- Done when: the board's sun moves through the day.
- Tests: the board has a DaySky wired to its BoardDay and Sun.

## Round 2 (web playtest, 2026-12-15)
Feedback from playing the web build on a phone in landscape:

- **Results still cut off.** The panel is scaled to fit, but it sits in a
  CenterContainer that grows to the panel's unscaled minimum size (about
  880 px on a 648 px screen), so its centre is pushed down and the panel
  runs off the bottom. Step 1's test only checked the scaled height.
- **No sense of the sun on web.** The Compatibility renderer has no
  shadows (see `world/environment/sun.gd`), and the camera never sees the
  sky, so the moving light barely shows.
- **A thief gives up too easily.** Take the last package it could steal and
  it says "Drat!" and leaves at once.
- **Bonking a thief with a package should be worth more** than shoving it.

### Rules
- **Results centred:** the panel is centred on the visible rect itself (no
  CenterContainer, or one that can't grow past the screen), so the whole
  scaled panel, Play again included, lies inside the screen at any size.
- **Day grade:** DaySky also tints the whole 3D picture by the time of day,
  so it shows with or without shadows. It builds its own CanvasLayer
  (`@export grade_layer = -1`, under every HUD layer, over the 3D) holding a
  full-screen ColorRect with a CanvasItemMaterial in multiply blend mode,
  mouse filter ignore. Its colour lerps from white to
  `@export sunrise_grade = Color(1.0, 0.85, 0.75)` (t < 0.5) or
  `@export sunset_grade = Color(1.0, 0.76, 0.62)` (t ≥ 0.5) by
  `warmth * @export grade_strength = 1.0`. Hidden when the colour is white
  (warmth 0). Starting values, to tune on a TV and a phone.
- **Thief lurks:** when a thief that isn't carrying anything has nothing to
  steal (where it now says "Drat!" and leaves), it goes to a lurk point
  beside the post office shelf (group `package_shelves`; the nearest shelf)
  and waits there, facing the shelf, shouting "Hmm…" when it arrives.
  - Lurk point: just past the end of the shelf's slots, along the shelf's
    length, on the end nearer the thief, `@export lurk_side_offset = 0.8`
    (m) past the last slot and `shelf_stand_off` in front. It must not stand
    in front of a slot.
  - While lurking, the moment something is stealable it goes for it
    (SEEKING, as now).
  - After `@export lurk_time = 15.0` (s) with nothing, "Drat!" and it leaves
    (as now). With no shelf, it leaves at once (as now).
  - It can be knocked down while lurking (way out: gate, then edge).
- **Thief bonk bonus:** a thief knocked over by a thrown package scores
  `"thief_bonk": 60` (3× the shove's 20), popup "Nice shot!" in the same
  green, instead of "thief". BoardThief.knock_down takes
  `by_throw := false` and its `knocked_down` signal gains a
  `by_throw: bool` argument; Package passes true. BoardDay counts
  "thief_bonk" as a thief stopped, like "thief".

### 5. Results centred (implementer) [after: -]
- Files: `ui/day_results/day_results.gd`, `tests/ui/day_results_test.gd`.
- Done when: the panel's on-screen rect (its scaled rect, from its global
  transform) lies inside the visible rect, centred, after the pop-in and
  after a resize to a short screen.
- Tests: the scaled rect's top and bottom are both inside the visible rect
  and its centre is within a few px of the screen's centre, on a short
  screen (fails with the CenterContainer that grows); the existing fit
  tests still pass.

### 6. Day grade (implementer) [after: -]
- Files: `world/environment/day_sky.gd`, `tests/day/day_sky_test.gd`.
- Done when: the grade rules hold.
- Tests: at sunrise the grade is the sunrise colour and visible; at noon
  it's white or hidden; after the day ends it eases to the sunset colour;
  its layer is below every other CanvasLayer the test makes at layer ≥ 0;
  grade_strength 0 keeps it white.

### 7. Thief lurks at the shelf (implementer) [after: -]
- Files: `entities/hazards/board_thief/board_thief.gd`,
  `tests/hazards/board_thief_test.gd`.
- Done when: the lurk rules hold.
- Tests: a thief whose target is taken with nothing else to steal goes to
  the lurk point (not in front of any slot) and doesn't leave; a package
  appearing on the shelf while it lurks is stolen; after lurk_time with
  nothing it leaves empty-handed; knocked down while lurking, it runs off
  by gate and edge. Read lurk_time from the node.

### 8. Thief bonk bonus (implementer) [after: 7]
- Files: `entities/hazards/board_thief/board_thief.gd`,
  `entities/package/package.gd`, `systems/delivery/board_deliveries.gd`,
  `systems/day/board_day.gd`, their tests
  (`tests/hazards/board_thief_stop_test.gd`, `tests/delivery/*`,
  `tests/day/board_day_test.gd`) as needed.
- Done when: a thrown package knocking a thief scores "thief_bonk" (60,
  "Nice shot!"), a shove still scores "thief" (20), and both count as
  thieves stopped.
- Tests: a thrown package hitting a thief scores 60 and "thief_bonk"; an
  elf's shove scores 20 and "thief"; BoardDay's thieves_stopped counts both.

## Round 3 (second web playtest, 2026-12-15)
Liked: the results fit on a phone, the thief lurking at the shelf, the tint.
To change:
- **Sunrise and sunset are too dark,** and they last too long: most of the
  day should be plain daylight.
- **No touch controls on the board.** The old TouchControls
  (`ui/touch_controls/`) drive the cart's actions and were never added to
  the greybox board.

### Rules
- **Brighter grade:** the grade is no longer a multiply. It's a warm colour
  blended over the picture (CanvasItemMaterial blend mix, or plain alpha)
  at `grade_alpha * warmth`, `@export grade_alpha = 0.22`, so dark areas
  lift a little and the picture doesn't get darker overall. sunrise_grade
  and sunset_grade become the overlay colours:
  `sunrise_grade = Color(1.0, 0.62, 0.42)`, `sunset_grade = Color(1.0, 0.5, 0.3)`
  (starting values). The sun keeps full energy all day:
  `low_sun_energy` defaults to 1.0. grade_strength stays as a multiplier.
- **Short sunrise and sunset:** warmth is 1 at t = 0, falls to 0 by
  t = `@export dawn_length = 0.1` (smoothstep), stays 0, then rises from 0
  at t = 1 − `@export dusk_length = 0.1` to 1 at t = 1 (smoothstep). The
  sun's elevation uses the same shape (sunrise_elevation when warmth is 1,
  noon_elevation when it's 0): `elevation = lerp(noon, sunrise, warmth)`.
  Yaw stays linear across the whole day. Sun colour and sky tint follow
  warmth as now.
- **Board touch controls:** a `BoardTouchControls` CanvasLayer (layer 50)
  in `ui/touch_controls/`, for player 1's elf (the Elf in group `players`
  with player_index 1).
  - Shown on the same devices and in the same way as TouchControls: web on
    iOS/Android, after a screen touch, or with `?touch` in the URL (mouse
    acts as a finger); hidden while a controller is in use; the portrait
    "turn your phone sideways" prompt pauses the game. Share this with
    TouchControls (extend it, or move the shared parts into a base both
    use); don't copy it.
  - **Joystick:** the left half of the screen (inside the safe insets). It
    appears where the thumb lands (VirtualJoystick in its floating/dynamic
    mode if its value can be read, otherwise a small drawn joystick of the
    same look: a ring and a knob, knob clamped to the ring's radius,
    `@export joystick_radius = 110.0` px). Its vector (length 0 to 1, up is
    negative y) moves the elf, with `@export joystick_deadzone = 0.15`
    applied in the joystick, not the input map.
  - **Action:** any touch on the right half holds the elf's action button
    for as long as that finger is down (a quick tap is a press; holding
    covers hand-overs and mailbox posts). A faint ring
    (`@export action_ring_radius = 70.0` px, white 25%, gold while held)
    shows under that finger. Multi-touch: one finger on each half works.
  - **The elf:** Elf gains `touch_move: Vector2` (added to move_input()
    before the length limit) and `touch_act: bool` (OR'ed into the held
    state in _update_act()). BoardTouchControls sets both on player 1's elf
    every physics frame, and clears them when hidden or when no finger is
    down.
  - The results screen's Play again works by the action half too (the elf's
    act_pressed). The Play again button still takes taps.

### 9. Brighter, shorter sunrise and sunset (implementer) [after: -]
- Files: `world/environment/day_sky.gd`, `tests/day/day_sky_test.gd`.
- Done when: the grade and warmth rules above hold.
- Tests: warmth is 1 at t = 0 and 1, 0 for t in [dawn_length,
  1 − dusk_length] (sample several), and between at t = dawn_length / 2;
  the grade rect isn't in multiply mode and its alpha is grade_alpha ×
  warmth; sun energy stays 1 at the ends by default; elevation is noon
  elevation at t = 0.5 and 0.3; the existing ease, layer and
  resource-unchanged checks still pass. Read lengths from the node.

### 10. Board touch controls (implementer) [after: -]
- Files: `ui/touch_controls/board_touch_controls.gd` (+ `.tscn` if it
  needs one), `ui/touch_controls/touch_controls.gd` (only to share code),
  `entities/elf/elf.gd` (touch_move, touch_act), a new
  `tests/ui/board_touch_test.gd`; `tests/ui/touch_logic_test.gd` must still
  pass.
- Done when: the touch rules hold for player 1's elf.
- Tests (with always_show / forced on, feeding InputEventScreenTouch and
  InputEventScreenDrag through Input.parse_input_event or the node's input
  handler): a drag on the left half moves player 1's elf that way (its
  move_input) and lifting stops it; a drag within the deadzone doesn't
  move it; a touch on the right half makes act_held() true until it lifts
  and act_pressed() true once; player 2's elf is untouched; one finger on
  each half at once works; with a controller in use the controls hide and
  clear the elf's touch input.

### 11. Add the touch controls to the board (main session) [after: 10]
- Files: `levels/greybox_board/greybox_board.tscn`,
  `tests/board/day_board_test.gd`.
- Done when: the board has BoardTouchControls; on a phone the board plays
  with a thumb on each half.
- Tests: the board has a BoardTouchControls.

## Out of scope / open questions
- Night, street lights, stars.
- Thieves picking by where the packages are.
- A sound for the thief warning (no audio yet).

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 51k / 18 | none (also refits after the centre container re-sorts, which reset the scale to 1) |
| 2 | godot-implementer | 50k / 18 | "!" font 220 → 160 (about 1.6 m tall); added look exports (height 2.2 m, bob) |
| 3 | godot-implementer | 43k / 12 | none |
| 4 | main session | - | none |
| 5 | godot-implementer | 41k / 17 | none |
| 6 | godot-implementer | 50k / 26 | none |
| 7 | godot-implementer | 67k / 15 | none (lurk_time counts from arriving; a near-miss restarts it) |
| 8 | godot-implementer | 50k / 23 | none |
| 9 | godot-implementer | 49k / 18 | none |
| 10 | godot-implementer | 79k / 23 | none (drew its own joystick: VirtualJoystick exposes no vector; added idle rings as a hint) |
| 11 | main session | - | none |
