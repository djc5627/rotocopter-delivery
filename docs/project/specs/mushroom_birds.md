# Spec: mushroom birds
Status: built. Branch: `feature/mushroom-birds`.

## Goal
Mushroom birds hover at head height beside the road, drift back and forth
across it, and stop to stare at the cart as it comes close. They're a moving
obstacle and they block throws: a package aimed at a customer behind a bird
hits the bird instead. Bonk one with a package and it tumbles out of the air,
gone for the lap, for a little mischief. Ride into one and the cart slows
down hard while the bird squawks and flutters away.
Design refs: `docs/design/cast.md` (troublemakers, "Mushroom birds", starter
set item 4), roadmap Version 1 "Starter troublemakers".

## Rules
Bird (`MushroomBird`):
- Hovers `@export hover_height = 1.4` (m) above its start point, bobbing by
  `@export bob_height = 0.12` (m) at `@export bob_rate = 2.5` (Hz), wings
  flapping at `@export flap_rate = 6.0` (Hz).
- Wanders between its two beat points (set by the chunk, see "Where it
  fits") at `@export wander_speed = 1.2` (m/s), pausing `@export pause_time
  = 1.5` (s) at each end, facing where it's going.
- **Stare:** while the cart is ahead of it on the road (not yet passed) and
  within `@export stare_range = 10.0` (m, flat distance), it stops where it
  is and turns to face the cart. Once the cart has passed it (the bird is
  behind the cart's forward direction) or is out of range, it goes back to
  wandering.
- **Bonked** by a package (`bonk()`): tumbles: falls with the package's flat
  direction at `@export tumble_speed = 4.0` (m/s) plus `@export tumble_lift =
  2.0` (m/s) up, spinning, under gravity, for `@export tumble_time = 0.7`
  (s), then disappears. Returns true the first time, false if it's already
  tumbling or gone. While tumbling or gone it isn't hit by packages or the
  cart (collision layer 0).
- **Rammed** by the cart (`ram()`): shouts "SQUAWK!" (like `Character._shout`),
  flies up and away from the cart at `@export flee_speed = 6.0` (m/s) for
  `@export flee_time = 0.8` (s), then disappears. Not hit by anything while
  fleeing or gone.
- `respawn()`: back at its beat start, wandering, visible and hittable.
- `is_active()`: true while hovering/wandering/staring (hittable).

Scoring and the cart:
- A package that knocks a bird down scores `@export mischief_per_bird = 5`
  (on `DeliveryTracker`) through `add_mischief()`. Hitting a tumbling bird
  scores nothing (`bonk()` returns false). Counted in a new
  `DeliveryTracker.birds_bonked`.
- The package bounces off a bird exactly as it bounces off a character.
- The cart running into an active bird slows by `@export bird_slowdown =
  0.5` (fraction of speed, on `CartController`, never below `min_speed`),
  with the same bump as a character ram, and emits a new signal
  `rammed_bird(bird: MushroomBird, position: Vector3)`. No mischief.
- Birds come back each lap, like package bundles.

Look: built from primitive meshes in the scene: a red-and-white spotted
mushroom cap as the body (a flattened sphere with white dot spheres), a
short pale stalk-like body under it, a small orange cone beak, two flat box
wings either side that flap (rotate about the body's forward axis), two
black dot eyes. About 0.7 m wide overall.

## Where it fits
- `entities/hazards/mushroom_bird/mushroom_bird.gd` (`class_name
  MushroomBird extends CharacterBody3D`) and `mushroom_bird.tscn`. Root
  CharacterBody3D with `collision_layer = 16` (the "characters" layer, so the
  cart's `Hitbox` (mask 16) and packages' `landing_mask` (includes 16) already
  detect it, with no change to `cart.tscn`), `collision_mask = 0`; a
  `CollisionShape3D` sphere of radius 0.45 at the body; a `Visual` Node3D
  holding the meshes (bob and tumble move this or the root; wings are
  `Visual/WingLeft`, `Visual/WingRight`). It moves itself by setting
  `global_position` (no physics collisions needed). Joins group
  `&"mushroom_birds"`.
- `static func from_collider(collider: Object) -> MushroomBird`, like
  `Character.from_collider` (`entities/characters/character.gd:274`).
- `set_beat(start: Vector3, end: Vector3)`: world-space ground points; it
  hovers `hover_height` above them. Until called, start = end = its own
  position (so a bird dropped into a test just hovers in place).
- Finding the cart: `CartController` joins group `&"cart"` in `_ready`; the
  bird uses `get_tree().get_first_node_in_group(&"cart")` (may be null; then
  it never stares).
- `entities/package/package.gd` `_fly()`: before the `Character` check, if
  `MushroomBird.from_collider(hit.collider)` returns a bird, call
  `_bonk_bird()`, which calls `bird.bonk(self, point, hit_velocity)`, stores
  the result in `_knocked_down`, and bounces like `_bonk()` (share the
  bounce code rather than copy it), then emits `landed`.
- `systems/delivery/delivery_tracker.gd` `_on_landed()`: first, if the
  collider is a bird: `birds_bonked += 1`, and if
  `package.knocked_someone_down()`, `add_mischief(mischief_per_bird, point)`;
  return.
- `entities/player/cart_controller.gd` `_on_hitbox_body_entered()`: first, if
  `MushroomBird.from_collider(body)` returns an active bird: `bird.ram()`,
  apply `bird_slowdown`, the bump, `rammed_bird.emit(...)`; return.
- `world/chunks/chunk.gd`: a new public `place_troublemakers()`, called next
  to `_place_characters()` (both places), places each `MushroomBird` under a
  `Troublemakers` child node. Birds get `@export road_distance` (m along the
  road) and `@export side` (-1 left, 1 right) like characters, and
  `@export edge_offset = 1.0` (m out from the road edge). Beat start: that
  roadside point; beat end: the same distance out from the *other* edge, so
  it wanders right across the road. In the editor, adding/removing a child of
  `Troublemakers` re-places them, like `Characters`.
- `systems/route/route_run.gd` `_on_cart_reached_end()`: also call
  `respawn()` on each `MushroomBird` under the chunk's `Troublemakers` node.
- Tests in `tests/hazards/`. A test that needs a bird instances
  `mushroom_bird.tscn` into the loaded level itself (until step 5 there are
  none in the level) and calls `set_beat()`.

## Steps
### 1. The bird: look, hover, wander, stare (implementer) [after: -]
- Files: `entities/hazards/mushroom_bird/mushroom_bird.gd`,
  `entities/hazards/mushroom_bird/mushroom_bird.tscn`,
  `entities/player/cart_controller.gd` (only `add_to_group(&"cart")`),
  `tests/hazards/mushroom_bird_test.gd`.
- `bonk()` and `ram()` aren't part of this step.
- Done when: a bird instanced in the level hovers at `hover_height`, bobs,
  flaps, wanders between its beat points pausing at each end, and stops and
  faces the cart when it comes within `stare_range` ahead of it.
- Tests (`mushroom_bird_test.gd`; stop the cart with
  `process_mode = DISABLED` and move it by hand where needed):
  - hovers at about `hover_height` above its beat start (fails if it sits on
    the ground);
  - with a beat set, it reaches the end point, then comes back towards the
    start (fails if it stands still);
  - with the cart placed within `stare_range` and before the bird, it stops
    moving and faces the cart (check position unchanged over 0.5 s and its
    forward points at the cart within ~20°; fails if it keeps wandering);
  - with the cart moved past the bird, it starts moving again.

### 2. Bonking a bird with a package (implementer) [after: 1]
- Files: `mushroom_bird.gd` (`bonk()`, tumble, `is_active()`, `respawn()`),
  `entities/package/package.gd`, `systems/delivery/delivery_tracker.gd`,
  `tests/hazards/bird_bonk_test.gd`.
- Done when: a thrown package that hits a bird knocks it tumbling, it
  disappears after `tumble_time`, the package bounces off, and mischief goes
  up by `mischief_per_bird`.
- Tests (`bird_bonk_test.gd`, throwing like `tests/characters/mischief_test.gd`):
  - a package thrown at a bird makes `is_active()` false and the bird
    tumbling, then hidden after `tumble_time`;
  - mischief rises by exactly `mischief_per_bird` and `birds_bonked` is 1;
  - a waiting customer standing right behind the bird on the throw's line
    still wants their package afterwards (the bird blocked it; fails if the
    package passes through);
  - `respawn()` makes it active and visible again at its beat start.

### 3. The cart rams a bird (implementer) [after: 2]
- Files: `mushroom_bird.gd` (`ram()`, flee), `cart_controller.gd`,
  `tests/hazards/bird_ram_test.gd`.
- Done when: riding into a bird slows the cart by `bird_slowdown`, the bird
  shouts and flies off, disappears, and scores no mischief.
- Tests (`bird_ram_test.gd`): put an active bird in the cart's path a few
  metres ahead (on the road, at hitbox height) with the cart driving:
  - `rammed_bird` fires once and the cart's speed right after is about
    `speed_before * (1 - bird_slowdown)` (fails if unchanged);
  - the bird is no longer active, and is hidden after `flee_time`;
  - mischief is unchanged.

### 4. Placing birds on the road and lap respawn (implementer) [after: 2]
- Files: `world/chunks/chunk.gd`, `mushroom_bird.gd` (placement exports),
  `systems/route/route_run.gd`, `tests/hazards/bird_place_test.gd`.
- Done when: a bird under the chunk's `Troublemakers` node is placed at its
  `road_distance` and `side` and wanders across the road; birds respawn when
  a lap starts.
- Tests (`bird_place_test.gd`): add a `Troublemakers` node and a bird to the
  level's `TestChunk` at runtime, call `place_troublemakers()`:
  - beat start is on the chosen side, `edge_offset` past the road edge, at
    `road_distance` (compare with `chunk.frame_at()`); beat end is on the
    other side (fails if both on one side);
  - bonk it (call `bonk()`), then trigger a lap the way
    `tests/route/` tests do (or call the route's handler): it's active again.

### 5. Birds in the test chunk (main session) [after: 3, 4]
- Files: `world/chunks/test_chunk.tscn` (a `Troublemakers` node with three
  birds at spread-out `road_distance`s, at least one near a customer so it
  blocks throws). Reload the scene in the editor. Don't commit the
  unrelated `Bundle1`/`Bundle2` edits already in that file.
- Done when: the birds wander across the road in play and the whole test
  suite passes. Then the user playtests.

## Out of scope / open questions
- Flying alongside the cart and dive-bombing (cast.md's other behaviours).
- Birds as part of chain reactions; a results-screen row for birds.
- Sound; real models.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | Opus | 55.4k / 16 calls / 3.7 min | None. |
| 2 | Opus | 62.6k / 23 calls / 5.4 min | None by model. Spec fix on both: tumble_time 0.9 → 0.7 (Opus flagged the bird sinking into the road). |
| 3 | Opus | 62.5k / 33 calls / 4.3 min | None. Test drives at max_speed so the clamp can't hide a missing slowdown. Flagged: bird_slowdown always hits min_speed at cruise; hitbox only overlaps the bird by ~0.2 m; no camera kick or OOF for bird rams. |
| 4 | Opus | 54.6k / 16 calls / 3.1 min | None. Made the bird `@tool` (with editor guards) unprompted, so the @tool chunk can place it in the editor. |
| 5 | Main session (same on both) | ~25k of main-session context, including two test fixes | Spec gaps: the step-4 tests made their own Troublemakers node, which clashed once the chunk had one. The birds shifted the fixed random sequence, which showed mischief_test's 10 s wait was too short when a folk chases its cap (it now waits from the folk's own timings). |
