# Spec: board thief
Status: built. Branch: `feature/board-thief`.

## Goal
A hooded thief sneaks out of the trees, walks to the post office shelf (or a
package left lying on the ground), takes a package and runs for the trees with
it held over its head, so everyone sees whose package it is. Any elf can stop
it: empty-handed, press the action button beside it to shove it over; or throw
a package at it. It drops what it stole. If it gets away, that customer gives
up at once and counts as missed. So one player has a reason to stay near the
post office while the other delivers, without fixed roles.

Design refs: `docs/project/couch-coop-redesign.md` ("Jobs": Defending;
"Troublemakers"), `docs/project/playtests.md` ("Only one role on the board").
The cart game's thief (`entities/hazards/thief/`) and its tests stay as they
are: only its look is reused.

## Rules
All numbers are starting values for playtesting.

- **Coming in:** one thief at a time, from one of four places on the board's
  edge: the middle of the left or right side, or front left or front right.
  It pops out of the trees, shouts "Hehe!" and walks in at `@export
  walk_speed = 2.2` (m/s; an elf walks 4.0, or 3.4 carrying). It can be
  stopped from that moment.
- **How often:** the first comes `@export first_delay = 20.0` s after the
  start, then one `@export interval = 20.0` s after the last one is gone. If
  there's nothing to steal when its time comes, it waits until there is.
- **What it goes for:** the nearest to it (flat) of the packages on a shelf
  and the packages lying loose on the ground for at least `@export
  loose_delay = 1.0` s, inside `steal_area`. Never one in an elf's arms, in
  the air, or one a customer has claimed. If its target is taken or vanishes,
  it picks again at once. With nothing left it shouts "Drat!" and leaves
  empty-handed.
- **Taking it:** within `@export grab_range = 0.5` m of where it stands to
  take it, it stops and rummages for `@export grab_time = 1.0` s. Then the
  real package is over its head, in its house colour, and it shouts "Mine!".
  If the package goes while it's rummaging, it picks another.
- **Running off:** it leaves the way it came in, at `@export flee_speed =
  2.8` m/s, so players can see where it's headed and catch up.
- **Guarding doesn't scare it.** It comes whether or not an elf is near the
  shelf. Elves and the thief don't block each other.
- **Shove:** an empty-handed elf pressing the action button with a thief
  within `@export shove_range = 1.5` m (flat) knocks it over, away from the
  elf. Facing doesn't matter. This comes before taking a package from the
  shelf. The elf leans into it briefly. Carrying, the button does what it does
  now.
- **Throw:** a package that hits the thief knocks it over the same way and
  bounces off, staying loose, so it can be picked up and delivered. It never
  counts as a lawn or wrong-house landing.
- **Knocked over:** it tips over, and a stolen package drops loose where it
  was, still addressed, to be picked up by walking over it. After `@export
  down_time = 1.2` s it gets up and runs off the way it came, empty-handed.
  It steals nothing more and can't be hit again.
- **Getting away:** on reaching the edge with a package, the package is gone
  for good and its customer gives up at once and counts as missed, like
  running out of patience. A package with no address just disappears. If the
  customer is already gone, nothing more happens.
- **The customer gives up while the thief has their package:** it vanishes
  from the thief's hands, as it does from an elf's, and the thief runs on.
- **Score and popups:** knocking it over is the new result "thief", "Gotcha!"
  +20. Getting away with a package is "stolen", "Stolen!", 0 points, in red.
  The price is the lost customer.
- Patience, hand-overs, scores and everything else are unchanged. Patience
  keeps running while the thief has the package. With the patience toggle off,
  a thief getting away still loses the customer.

## Where it fits
- `entities/hazards/board_thief/` (new):
  - `board_thief.tscn`: a scene inheriting `entities/hazards/thief/thief.tscn`
    with the script replaced and the root's `collision_layer` 0. Adds
    `BonkZone`, an Area3D on physics layer 5 ("characters", `Character.CHARACTER_LAYER`),
    mask 0, capsule radius 0.9, height 2.0, centred 1.0 m up: packages hit it, elves
    walk through it. `thief.tscn` isn't edited.
  - `board_thief.gd`: `class_name BoardThief extends CharacterBody3D`, group
    `board_thieves`. It moves by setting `global_position` (no collisions).
    States: `ENTERING` (edge to gate), `SEEKING`, `TAKING`, `FLEEING` (to the
    gate, then the edge), `DOWN`. Doesn't extend `Thief`, whose logic is all
    about the cart and road.
  - API: `start(edge: Vector3, gate: Vector3, steal_area: Rect2)`,
    `is_active() -> bool` (can be knocked over), `carried_package() ->
    Package`, `drop_carried() -> Package`, `knock_down(direction: Vector3) ->
    bool` (false if not active), `static from_collider(collider) -> BoardThief`
    (the body or its BonkZone), `static stealable(tree, area, loose_delay) ->
    Array[Package]`.
  - Signals: `knocked_down(position)`, `escaped(position)` (only with a
    package), `gone` (just before it's freed, however it left).
- Moving in straight lines: between the homes' front walls the board is open,
  so inside `steal_area` every straight line is clear of buildings. Each way in
  is an `edge` point at the trees and a `gate` point inside, with a clear line
  between them. It hops over yard fences (a small hop of the Visual when a ray
  on layer 8 finds one just ahead), and steers sideways round `Character`s
  within 1 m. At a shelf it stands 0.7 m out along the shelf's +Z from the slot.
- Taking a shelf package: `PackageShelf.take()` (the queue refills the slot),
  then out of group `packages`, frozen and touching nothing. Restore its
  collisions and group before `Package.release()` when it drops, with
  `lifetime` left as it was. `release()` sets layer 2 and mask 1 itself.
- `entities/package/package.gd`: `_fly` checks `BoardThief.from_collider`
  before `Thief`, calls `knock_down` and `_bounce_off`, and doesn't set
  `_spent`.
- `entities/elf/elf.gd`: `_handle_act`, empty-handed, shoves first. New
  `_thief_in_reach()`, `shove_range`, and a short lean tween on `Visual`.
- `systems/delivery/customer_spawner.gd`: `lose_customer(home) -> bool`. The
  give-up part of `_update_patience` moves into a shared private function, so
  `missed`, `customer_gave_up` and the shrink-away are the same. False if
  no one is waiting there. On escaping, the thief calls it on every node in group
  `customer_spawners`, after freeing its package.
- `entities/package_shelf/package_shelf.gd`: `_on_customer_gave_up` also takes
  the package out of a thief's hands (group `board_thieves`).
- `systems/delivery/board_deliveries.gd`: watches group `board_thieves` as it
  does `players`; results "thief" and "stolen"; `_on_landed` returns early for
  a thief collider (the `knocked_down` signal scores it, for shoves and throws
  alike).
- `systems/thief/thief_spawner.gd` (new): `class_name ThiefSpawner extends
  Node3D`. Exports: `enabled = true`, `thief_scene`, `first_delay`,
  `interval`, `spawn_seed = 0` (its own RandomNumberGenerator, so other rolls
  don't shift), `edges` and `gates` (PackedVector3Array, paired by index, local
  to the node), `steal_area` (Rect2, x by z). Defaults for the board:
  edges (-12, 0, 0), (12, 0, 0), (-5.5, 0, 9), (5.5, 0, 9);
  gates (-9, 0, 0), (9, 0, 0), (-5.5, 0, 6.2), (5.5, 0, 6.2);
  `steal_area` x -9 to 9, z -5 to 6.2. API: `current_thief() -> BoardThief`.
- `levels/greybox_board/greybox_board.tscn`: a `ThiefSpawner` at the origin.

## Steps
### 1. The thief steals and gets away (implementer) [after: -]
- Files: `entities/hazards/board_thief/board_thief.gd`, `board_thief.tscn`,
  `tests/hazards/board_thief_test.gd` (new).
- Done when: started with an edge, gate and area, it walks in, takes the
  nearest stealable package, carries the real one over its head, leaves the
  way it came and is freed with the package. `knock_down` and `lose_customer`
  come in later steps.
- Tests (own small world with a shelf, as in `tests/delivery/shelf_test.gd`):
  takes the shelf package nearest to it (fails if it takes slot 0 always); a
  loose package nearer than the shelf is taken instead; one loose for less than
  `loose_delay`, one in an elf's arms and one outside the area are left alone;
  the target taken while it rummages makes it take another; with none left it
  leaves empty-handed and `escaped` isn't sent; the carried package keeps its
  address and is out of group `packages`, so an elf beside it doesn't pick
  it up; at the edge `escaped` and `gone` are sent once and both are freed.

### 2. Stopping it (implementer) [after: 1]
- Files: `board_thief.gd`, `entities/elf/elf.gd`, `entities/package/package.gd`,
  `tests/hazards/board_thief_stop_test.gd` (new).
- Done when: a shove or a thrown package knocks it over, the stolen package
  drops loose and it runs off empty-handed.
- Tests: an empty-handed press in range knocks it over, just out of range
  doesn't; at the shelf with a thief in range the press shoves and takes no
  package, and without a thief it takes one; a carrying elf's press doesn't
  shove; a thrown package knocks it over and isn't spent; the stolen package is
  back in group `packages` with its address and an elf walking over it
  picks it up; a second hit returns false and sends no signal; it's freed
  without `escaped`; the old `Thief` tests still pass.

### 3. What it costs (implementer) [after: 2]
- Files: `board_thief.gd`, `systems/delivery/customer_spawner.gd`,
  `entities/package_shelf/package_shelf.gd`,
  `systems/delivery/board_deliveries.gd`,
  `tests/delivery/stolen_test.gd` (new).
- Done when: an escape loses the customer, a give-up empties the thief's
  hands, and both results score and pop up.
- Tests: escaping with home A's package makes only A's customer give up,
  with `missed` up by exactly 1, and no second package for A left; the same
  with `patience_enabled` off; an unaddressed package loses nobody; A giving up
  mid-flight empties the thief's hands and `missed` goes up once, not twice;
  "thief" adds its points once for a shove and once for a throw; a package
  bouncing off a thief on a waiting customer's lawn gives "thief" only, not "lawn".

### 4. Thieves keep coming (implementer) [after: 3]
- Files: `systems/thief/thief_spawner.gd`, `tests/hazards/thief_spawner_test.gd`
  (new).
- Done when: thieves come one at a time on the timings above.
- Tests: none before `first_delay`, one just after; never two at once; the next
  comes `interval` after `gone`; with nothing to steal none comes, and one does
  once there is; `enabled` off sends none; the same seed picks the same ways in.

### 5. On the board (main session) [after: 4]
- Files: `levels/greybox_board/greybox_board.tscn`, `tests/board/board_test.gd`.
- Done when: thieves come on the board and can be stopped or get away.
- Tests (board_test): one spawner, with as many edges as gates; every line
  edge to gate, gate to each shelf slot and gate to gate is clear of the world
  layer 1 m up (fails if a home or the shelf is in the way); a thief started
  early steals from the real shelf and gets away, and its customer is
  missed. The other runs turn the spawner off so a thief can't disturb them.

## Out of scope / open questions
- Does it really divide up the work, or does one player just wait? If so, try
  two thieves, or ones that go for the ground more.
- Is losing the customer too harsh for a casual player? The softer choice was a
  replacement package after about 12 s.
- Fewer thieves with one player, and more as the day goes on (needs a day).
- A thief that snatches from an elf's hands; traps and other defences.
- A thief on/off button like the patience toggle: only the `enabled` export
  for now.
- A proper shove animation, and sounds.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 128k / 17 | none |
| 2 | godot-implementer | 105k / 19 | a throw from inside its hit zone (point blank) passed through it: added a start-of-flight check in package.gd and a test |
| 3 | godot-implementer | 118k / 47 | none |
| 4 | godot-implementer | 65k / 25 | none |
| 5 | main session | - | gate on the steal area's far edge counted as outside (Rect2.has_point): test grows the area slightly |
