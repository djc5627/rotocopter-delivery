# Spec: day loop follow-ups (results fit, fair thieves, moving sun)
Status: built. Branch: `feature/day-loop`.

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
