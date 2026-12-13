# Spec: thief
Status: built. Branch: `feature/thief`.

## Goal
A package thief hides in the undergrowth beside the road. As the cart comes
close it pops out and scurries across the road to line up with the cart. If
it reaches the cart it knocks the elf off the cart, snatches a package from
the supply and runs off diagonally ahead with it. The elf tumbles onto the
road, the cart stops, and a moment later the elf hops back on: just in time
to chase the thief down and bonk it. The player beats it by swerving out of its
line (the cart steers sideways faster than it runs) or by bonking it with a
package. A bonked thief falls over and is gone for the lap; the bonk scores a
little mischief and refunds the package that hit it, and a thief carrying a
stolen package drops it on the ground, where the cart can ride over it to
get it back.
Design refs: `docs/design/cast.md` (troublemakers, "Package thief", starter
set item 3), roadmap Version 1 "Starter troublemakers".

## Rules
Thief (`Thief`), a small hooded ground critter:
- **Hidden:** waits crouched at its spot beside the road (see "Where it
  fits"), shown only as a slightly shaking bush/hood tip, not hittable
  (collision layer 0).
- **Ambush:** when the cart is still before the thief's spot along the road
  and within `@export ambush_range = 14.0` (m, along the road), it pops up
  (shouts "Hehe!") and becomes hittable.
- **Dash:** each frame it moves sideways across the road (along its spot's
  road-right axis, staying at its spot's distance along the road) toward the
  cart's sideways position at up to `@export dash_speed = 2.5` (m/s), facing
  the cart. It can go anywhere from its spot to the same distance beyond the
  other road edge. Starting value: the cart steers at 3.5 m/s, so a swerve
  beats it.
- **Grab:** if, while dashing, its flat distance to the cart is under
  `@export grab_range = 1.3` (m), it takes one package from the cart's
  supply (`Thrower.add_packages(-1)`), knocks the elf off the cart
  (`cart.knock_off(thief position)`, see "Knocked off the cart"), shouts
  "Mine!", shows a package held over its head, and starts fleeing. With an
  empty supply it still knocks the elf off, shouts "Bah!" and flees
  empty-handed. It grabs at most once.
- **Give up:** if the cart passes its spot (the thief is behind the cart's
  forward direction) without a grab, it shouts "Drat!" and flees.
- **Flee:** runs diagonally forward along the road (the cart's travel
  direction), angled `@export flee_angle = 25.0` (degrees) out toward the
  side of the cart it's on (left or right of the cart's centre line when it
  starts fleeing), at `@export flee_speed = 3.0` (m/s), for
  `@export flee_time = 5.0` (s), then disappears. Hittable while fleeing.
  Starting values: it's slower forward than the cart's cruise speed and
  stays near the road, so after being knocked off the player can catch up
  and bonk it beside and ahead of the cart.
- **Bonked** by a package (`bonk()`, while dashing or fleeing): falls over
  backwards (tips 90° away from the hit over 0.2 s, stays down), and after
  `@export down_time = 0.8` (s) disappears. If it was carrying a package it
  drops it: the package pops up out of its hands as a loose package on the
  ground that the cart can pick up like a missed throw. Returns true the
  first time, false if already down or gone. Not hittable once down.
- `respawn()`: back to hidden at its spot, nothing held. `is_active()`: true
  while dashing or fleeing (hittable). `is_carrying()`: true while holding a
  stolen package.

Scoring:
- A package that knocks the thief over scores `@export mischief_per_thief =
  5` (on `DeliveryTracker`, through `add_mischief()`) and refunds one
  package (`thrower.collect(1, point)`, so the HUD shows the +1). Counted in
  a new `DeliveryTracker.thieves_bonked`. Hitting a thief that's already
  down scores and refunds nothing.
- The package bounces off the thief like off a character.
- The cart touching the thief isn't a ram: there's no slowdown or bump;
  contact only matters through the grab.
- Thieves come back each lap, like birds and bundles.

Knocked off the cart (a general cart feature; only the thief uses it for
now, other troublemakers may later; see playtests "Getting slowed down
barely hurts"):
- `CartController.knock_off(from: Vector3)`: the elf (`Body/Elf`) tumbles
  off onto the road on the side away from `from` (an arc out about 1.2 m,
  spinning, ending lying on its side on the ground over about 0.4 s). The
  cart brakes to a stop at `@export knock_off_braking = 12.0` (m/s²) and
  ignores steering. Any throw being charged is cancelled without throwing,
  and the thrower can't start a charge while the elf is off.
- After `@export knock_off_time = 1.5` (s) the elf hops back into its seat
  (an arc back over about 0.3 s, restoring its exact rest transform), then
  the cart accelerates again normally from `min_speed`.
- `is_knocked_off()` is true from the knock until the elf is back in the
  seat. Calling `knock_off()` while already off does nothing. Signals:
  `knocked_off(from: Vector3)` and `climbed_back`.
- If `halt()` is called while the elf is off, it still climbs back, but the
  cart stays halted.
- `HitFeedback` gives a camera kick (`@export knock_off_kick_strength =
  1.0`) and a dust puff at the elf's landing spot on `knocked_off`.

Look: built from primitive meshes in the scene, about 1.8 m tall (scaled up after a playtest): a dark
purple hooded cloak (a cone over a squat capsule body), a shadowed face
(dark sphere) with two small glowing yellow eye spheres (unshaded), small
pale hands (spheres), a brown sack on its back. A `HeldPackage` box mesh
(package-coloured, about 0.35 m) over its head, hidden unless carrying.
While hidden only the hood tip shows above the ground (lower the whole
`Visual` by about 1.45 m) and it jiggles slightly.

## Where it fits
- `entities/hazards/thief/thief.gd` (`@tool`, `class_name Thief extends
  CharacterBody3D`, editor-guarded like `MushroomBird`) and `thief.tscn`.
  Root on `collision_layer = 16` while hittable (so packages' `landing_mask`
  finds it), 0 while hidden, down or gone; `collision_mask = 0`. A
  `CollisionShape3D` capsule (radius 0.77, height 1.98) centred 0.99 m up; a
  `Visual` Node3D with the meshes, `Visual/HeldPackage`. It moves by setting
  `global_position` (no physics). Joins group `&"thieves"` (not in the
  editor).
- `static func from_collider(collider: Object) -> Thief`, like
  `MushroomBird.from_collider`.
- `set_spot(spot: Transform3D, reach: float)`: `spot` is a world-space
  transform on the ground at the thief's road distance, its origin where it
  hides, its basis the road frame (`basis.x` = road right, `-basis.z` =
  road forward). `reach` is how far across the road it may dash, in metres
  from the spot. Until called, the spot is its own transform and reach is
  6 m. Ground height while dashing comes from the spot's origin height.
- Finding the cart: `get_tree().get_first_node_in_group(&"cart")` (already
  joined by `CartController`); may be null, then it stays hidden. "Along the
  road" distances use the spot's forward axis, not the cart's `progress`.
- Finding the supply: `Thrower` joins group `&"thrower"` in `_ready` (one
  line in `entities/player/thrower.gd`); the thief uses
  `get_first_node_in_group(&"thrower")`.
- Dropping a stolen package: a new `Thrower.drop_package(at: Vector3,
  land_at: Vector3) -> Package` instances `package_scene` into the level
  like a throw, launches it from `at` with a hop (3 m/s up) that lands at
  `land_at` (the thief passes the cart's lane at its own distance along the
  road, so a package dropped past the verge still lands where the cart can
  reach it), and adds it to `_loose` so riding over it picks it up. The
  package that knocked the thief over is marked spent, since it was
  refunded. It doesn't change the supply and doesn't emit `thrown` (so the tracker
  doesn't grade it).
- `entities/package/package.gd` `_fly()`: next to the bird branch, if
  `Thief.from_collider(hit.collider)` returns a thief, `_bonk_thief()`:
  `thief.bonk(self, point, hit_velocity)`, store in `_knocked_down`,
  `_bounce_off()`.
- `systems/delivery/delivery_tracker.gd` `_on_landed()`: first, if the
  collider is a thief: `thieves_bonked += 1`; if
  `package.knocked_someone_down()`: `add_mischief(mischief_per_thief,
  point)` and `thrower.collect(1, point)`; return. (The thief drops its own
  stolen package in `bonk()`.)
- `world/chunks/chunk.gd` `place_troublemakers()`: also handles each `Thief`
  under `Troublemakers`. Thieves get `@export road_distance`, `@export side`
  (-1 left, 1 right) and `@export edge_offset = 1.5` (m out from the road
  edge), emitting `placement_changed` like birds. Spot origin: that
  roadside point; basis: the road frame at `road_distance`; reach: road
  width plus `2 * edge_offset`.
- `systems/route/route_run.gd` lap start: also `respawn()` each `Thief`
  under `Troublemakers`.
- Tests in `tests/hazards/`. Until step 6 the level has no thieves: a test
  instances `thief.tscn` into the loaded level and calls `set_spot()`.
  Once step 6 adds thieves to the test chunk, tests that ride the route must
  not be thrown off by them: tests that need a clean road (e.g. counting
  packages) put their own thief at a `road_distance` the chunk's thieves
  don't use, or call `respawn()`-free checks only on their own thief.

## Steps
### 1. The thief: look, hide, ambush, dash, give up (implementer) [after: -]
- Files: `entities/hazards/thief/thief.gd`, `entities/hazards/thief/thief.tscn`,
  `tests/hazards/thief_test.gd`.
- Grab, flee details beyond "give up and disappear", and `bonk()` aren't
  part of this step (give up may use a simple flee that step 3 finishes).
- Done when: a thief instanced in the level and given a spot stays hidden
  and unhittable until the cart is within `ambush_range` before it, then
  pops up, becomes hittable and moves across the road toward the cart's
  sideways position, never faster than `dash_speed`; once the cart has
  passed it, it shouts "Drat!" and is gone after `flee_time`.
- Tests (`thief_test.gd`; stop the cart with `process_mode = DISABLED` and
  move it by hand, like `tests/hazards/mushroom_bird_test.gd`):
  - with the cart far back, it's hidden: `is_active()` false, collision
    layer 0 (fails if it's hittable from the start);
  - with the cart moved within `ambush_range` before it, it becomes active
    with layer 16;
  - with the cart held on the far side of the road, the thief's sideways
    position moves toward it, and over 0.5 s moves no more than
    `dash_speed * 0.5` plus a small margin (fails if it teleports or stands
    still);
  - with the cart moved just past it, it's no longer at its dash position
    after a moment and is hidden and inactive after `flee_time`.

### 2. Knocked off the cart (implementer) [after: -]
- Files: `entities/player/cart_controller.gd`, `entities/player/thrower.gd`
  (no charge while knocked off; cancel a charge on `knocked_off`),
  `ui/hit_feedback/hit_feedback.gd`, `tests/player/knock_off_test.gd`. No
  edit to `cart.tscn`: the elf is found as `$Body/Elf`.
- Done when: calling `knock_off()` on the cart throws the elf onto the road,
  stops the cart, blocks steering and throwing, and after `knock_off_time`
  puts the elf back in its seat and the cart drives on.
- Tests (`knock_off_test.gd`, driving the real cart in the level):
  - after `knock_off()`, `is_knocked_off()` is true, the `Elf` has moved
    away from its rest position to the side away from `from` and near the
    ground, and the cart's `speed` reaches 0 within about 1 s (fails if the
    cart keeps rolling or the elf stays seated);
  - steering input while off doesn't change the cart's sideways offset;
    a throw input while off doesn't throw (supply unchanged, no `thrown`);
    a charge in progress when knocked off is cancelled without a throw;
  - a second `knock_off()` while off doesn't restart the timer (it's back
    after `knock_off_time` from the first call);
  - after `knock_off_time` plus the hop, `is_knocked_off()` is false, the
    `Elf` transform equals its rest transform, `climbed_back` was emitted
    once, and the cart's speed rises again;
  - the camera rig got a kick on `knocked_off`.

### 3. Grabbing a package and fleeing (implementer) [after: 1, 2]
- Files: `thief.gd`, `thief.tscn` (if needed), `entities/player/thrower.gd`
  (group only), `tests/hazards/thief_grab_test.gd`.
- Done when: a dashing thief that gets within `grab_range` of the cart takes
  one package, knocks the elf off, shows the package held (`_show_held(true)`), shouts "Mine!",
  and flees diagonally ahead toward its side of the cart, disappearing
  after `flee_time`; with an empty supply it still knocks the elf off and
  flees with nothing.
- Tests (`thief_grab_test.gd`; put the thief's spot on the road right in the
  cart's lane a few metres ahead and let the cart drive into it):
  - the supply drops by exactly 1, and only once even if the cart stays
    near it (fails on 0 or 2+);
  - the cart `is_knocked_off()` right after the grab, and `knocked_off`
    was emitted exactly once;
  - `is_carrying()` is true and `HeldPackage` is visible;
  - while fleeing it ends up ahead of where it grabbed (along the road
    forward axis) and further out on the side of the cart it was on, and
    its speed is no more than `flee_speed` plus a small margin;
  - once the elf is back on and the cart drives at cruise speed, the cart
    gains on the fleeing thief along the road (the gap shrinks before
    `flee_time` ends; fails if the thief outruns the cart);
  - after `flee_time` it's hidden and inactive;
  - with `packages = 0` beforehand: supply stays 0 and `is_carrying()` is
    false, and it still flees.

### 4. Bonking the thief: mischief, refund, dropped package (implementer) [after: 3]
- Files: `thief.gd` (`bonk()`, fall over, drop), `entities/package/package.gd`,
  `entities/player/thrower.gd` (`drop_package()`),
  `systems/delivery/delivery_tracker.gd`, `tests/hazards/thief_bonk_test.gd`.
- Done when: a thrown package that hits an active thief knocks it over, it
  disappears after `down_time`, mischief rises by `mischief_per_thief`, the
  supply gets the thrown package back, and a carrying thief drops its
  package as a loose pickup.
- Tests (`thief_bonk_test.gd`, throwing like `tests/hazards/bird_bonk_test.gd`):
  - a package thrown at an active (dashing) thief makes `is_active()` false,
    and it's hidden after `down_time`;
  - mischief rises by exactly `mischief_per_thief`, `thieves_bonked` is 1,
    and the supply after the throw lands equals the supply before the throw
    (spent one, refunded one; fails if no refund);
  - a thief made to carry a package (let it grab first, as in step 3, and
    wait for the elf to climb back on before throwing), then
    bonked, leaves a loose `Package` near it that the cart picks up when
    driven over it (supply rises by 1 more);
  - a second package hitting the downed thief scores nothing (it isn't
    hittable: the package flies past or lands elsewhere; mischief unchanged).

### 5. Placing thieves on the road and lap respawn (implementer) [after: 4]
- Files: `world/chunks/chunk.gd`, `thief.gd` (placement exports),
  `systems/route/route_run.gd`, `tests/hazards/thief_place_test.gd`.
- Done when: a thief under the chunk's `Troublemakers` node is placed at its
  `road_distance` and `side`, hidden; thieves respawn when a lap starts.
- Tests (`thief_place_test.gd`): use the chunk's existing `Troublemakers`
  node (create it only if missing), add a thief, call
  `place_troublemakers()`:
  - its spot is on the chosen side, `edge_offset` past the road edge, at
    `road_distance` (compare with `chunk.frame_at()`);
  - its reach covers the far road edge;
  - bonk it (call `bonk()` on an active thief), then trigger a lap the way
    `tests/hazards/bird_place_test.gd` does: it's hidden again at its spot,
    not carrying.

### 6. Thieves in the test chunk (main session) [after: 5]
- Files: `world/chunks/test_chunk.tscn` (two thieves under `Troublemakers`,
  one on each side, at `road_distance`s clear of the birds and bundles, one
  shortly before a customer so dodging it competes with lining up a throw).
  Reload the scene in the editor. Check no existing test was relying on an
  empty road there: a grab now stops the cart for a moment, so tests that
  time a lap or count deliveries may need a thief-free stretch.
- Done when: thieves ambush the cart in play and the whole suite passes.
  Then the user playtests.

## Out of scope / open questions
- A "-1" pop at the cart on a grab, and a results-screen row for thieves:
  add after playtesting if it's missing.
- Other troublemakers (birds) knocking the elf off: the cart feature is
  ready for it; decide after playtesting the thief.
- The cart ramming the thief (knocking it over by driving at it).
- Thieves in chain reactions; sound; real models.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | ~61k tokens / 29 tool calls | after a look check: held package smaller, resting on the hood with its own hands (`_show_held()` hides the side hands); `hide_depth` 0.66 so the face doesn't poke out |
| 2 | godot-implementer | ~85k tokens / 35 tool calls | none; it also fixed a stopped cart speeding up when bumped (`_slow_by()`) |
| 3 | godot-implementer | ~70k tokens / 27 tool calls | none |
| 4 | godot-implementer | ~82k tokens / 30 tool calls | the dropped package hopped only 1 m sideways, so a thief bonked past the verge dropped it out of reach: it now lands in the cart's lane (`drop_package(at, land_at)`), with a test check |
| 5 | godot-implementer | ~61k tokens / 22 tool calls | none |
| 6 | main session | - | the level thieves broke 5 tests that need a clear road: new `GameTest.remove_thieves()` (finds them by class, since groups aren't joined yet when a test adds the level directly to root) |
