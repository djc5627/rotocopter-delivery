# Spec: the handcart and a smaller post office
Status: shelved (built, then taken off the board after playtest). Branch: `feature/handcart`.

> **Shelved.** The handcart was built on this branch, then taken off the board after the December 2026 playtest: it was bulky and clunky, got stuck on things, had a bigger hitbox, and no longer fit through the fence gaps. With the shelf this close and customers arriving constantly, there was no reason to stock up. The code, scene and tests stay in the repo, unused, so it can come back as one node. The kiosk and lost-packages parts stay on the board. See [decisions](../decisions.md).

## Goal
The board gets a handcart, the first answer to carrying being slow
([gameplay.md](../../design/gameplay.md#on-foot-and-vehicles): "a mobile
depot, not a ride"). An empty-handed elf grabs its handle, pushes it to a busy
corner and parks it. Packages go in by walking up and pressing, or by throwing
one in. Each package sits in its own spot on the cart, one at each corner, so
taking one out works like the shelf: walk up to the package you want and
press. A parked cart is fair game for the board thief, so where you leave a
loaded cart is a real choice.

The back of the board is redone. The big post office shrinks to a small kiosk
against the board's back edge, with the package shelf as its front counter,
so nothing can land behind it. The corner that needed an invisible wall opens
up, and the wall goes. A general safety net returns a package that ends up
out of reach (on a roof, off the board) to the shelf.

Roadmap: Version 2, "The handcart: push it, park it, take packages from it".
Ideas it closes: "Level revamp: the post office" and "Packages that can't be
reached" (`docs/project/ideas.md`).

## Rules

**The cart**
- One handcart on the board, starting parked, empty, beside the counter.
- A flat bed with four slots, one at each corner of the bed. A package in a
  slot sits frozen on the bed (like a shelf package: no collisions, not in
  group "packages", tinted by its address as usual).
- `@export slot_count` is fixed at 4 corners; `@export bed_size =
  Vector2(1.0, 1.0)` (m, x by z), `@export bed_height = 0.6` (m),
  `@export handle_length = 0.5` (m, how far the grip sticks out behind the bed).
  The back of the cart (+Z in its own space) has the handle; the elf pushes
  it towards its own -Z.

**Pushing**
- Empty-handed, within `@export handle_range = 0.6` (m, flat) of the grip
  point, the action button grabs the cart. Grabbing wins over taking a cart
  package, but not over shoving a thief.
- While pushing: the elf walks at `@export push_speed_scale = 0.7` of
  walk_speed (carrying one package is 0.5) and turns at
  `@export push_turn_speed = 5.0` (rad/s). The cart stays in front of the elf,
  grip at its hands, and moves as one body with it: walls, homes, fences,
  characters and other elves block the cart as they block the elf.
- While pushing, the button only parks: no throws, shoves, taking or loading.
  A press parks the cart where it is, facing the way it faces.
- Only one elf pushes a cart. A cart being pushed can't be grabbed, loaded,
  taken from or stolen from; thrown packages pass through it.
- A parked cart blocks elves like a wall and is solid to packages (they
  bounce off its sides); only its catch zone above the bed takes them in.

**Loading and taking**
- Carrying, next to a parked cart with a free slot (any free slot within
  pickup_range, flat), a press puts the package in the free slot nearest the
  elf. It comes after a hand-over or mailbox hold in reach, but before
  "Not mine!" and before throwing.
- A package thrown or lobbed into the catch zone above the bed (descending)
  lands in the free slot nearest where it came down. With no free slot it
  bounces off like any obstacle.
- Throw assist: a free throw or lob whose landing point is within
  `@export cart_throw_assist = 1.0` (m, flat) of a parked cart's bed centre
  (with a free slot) is aimed at the bed centre instead. Throws at a soft-lock
  target are unchanged.
- Empty-handed, a press takes the nearest package in reach (flat distance from
  the elf to the package, within pickup_range) across the shelf, any parked
  cart and the pile. Standing at a corner of the cart takes that corner's
  package.

**The thief**
- A package in a parked cart is stealable, like a shelf package, if it is
  inside the steal area. The thief stands `shelf_stand_off` out from the cart,
  on the slot's side (outward from the bed centre through the slot).
- If the cart is grabbed while the thief is going for or rummaging at one of
  its packages, the thief loses that target and picks again at once.
- Lurking stays by the shelf only.

**Customers giving up**
- When a customer gives up, a package addressed to that home in a cart
  vanishes too, and its slot frees (as on the shelf, in arms, or loose).

**Lost packages (safety net)**
- A loose package (landed, not held, not spent, not flying) that rests more
  than `@export max_height = 1.0` (m) above the ground (a roof, the kiosk), or
  outside the board's area, for `@export return_delay = 3.0` (s) vanishes,
  and its order goes back on the shelf (into the queue if the shelf is full),
  addressed to the same home, if that customer is still waiting. If not, it
  just vanishes.

**The kiosk (board layout)**
- The post office becomes a kiosk: 4.8 m wide, 2 m deep, 2.0 m walls, 1.0 m
  roof, slate-grey roof as now, its back wall on the board's back edge
  (z = -9), front wall at z = -7, centred at x = 0.
- The package shelf stands against the kiosk's front wall as its counter,
  centred on it (its back face touching the wall), five slots as now.
- The invisible wall behind the shelf (BehindShelf) and its test are removed:
  with the kiosk at the edge, every spot on the ground is reachable.
- The cart starts parked at (3.9, 0, -6.2), handle towards the camera (+Z).
- The path to the post office is shortened to meet the counter.

All numbers are starting values for playtesting.

## Where it fits
- `entities/handcart/handcart.gd` (class_name `Handcart`, extends
  `StaticBody3D`, world layer 1) and `handcart.tscn`: greybox bed (box), two
  wheels (cylinders), a handle bar, a `CollisionShape3D` "Shape" for the body,
  a `CatchZone` `Area3D` on its own "cart_catch" layer (9, added to `Package.landing_mask` and the landing marker's; lobs clear the mailbox "targets" layer, so the zone can't share it) above the bed, and four
  slot markers (Node3D "Slot0".."Slot3"). Group `"handcarts"`.
  - API: `packages() -> Array[Package]`, `nearest_in_reach(from, reach) ->
    Package`, `take(package) -> Package` (as `PackageShelf.take`: collisions
    and group back), `load_package(package) -> bool` (into the free slot
    nearest the package; false if full), `free_slot_in_reach(from, reach) ->
    int`, `has_room() -> bool`, `is_parked() -> bool`, `pusher() -> Node3D`,
    `grip_position() -> Vector3`, `bed_center() -> Vector3`,
    `grab(elf: CharacterBody3D) -> bool`, `park() -> void`,
    `remove_addressed(home: GreyboxHome)`,
    `static from_collider(collider: Object) -> Handcart` (the cart for its body
    or catch zone).
  - Signals: `grabbed(elf)`, `parked()`, `package_loaded(package)`,
    `package_taken(package)`.
  - Pushing (`grab`): the cart's body shape is moved onto the elf as a second
    `CollisionShape3D` (so `move_and_slide` moves them as one), the cart's own
    body is switched to no layer, and the cart follows the elf's transform
    each physics frame at its grip offset. `park()` gives the shape back, puts
    the cart on the ground where it is and restores its layer.
- `entities/package/package.gd`: in flight, a collider that is a handcart's
  catch zone calls `Handcart.catch(package, point)`: if it has room the
  package is loaded (and stops flying), else it bounces as off a wall.
- `entities/elf/elf.gd`: `_handle_act()` grows the grab / park / load / take
  rules above; pushing state (`pushed_cart() -> Handcart`, `is_pushing()`);
  `top_speed()` uses push_speed_scale; turning uses push_turn_speed; free
  throws and lobs apply the throw assist. Exports in a "Handcart" group.
- `entities/hazards/board_thief/board_thief.gd`: `stealable()` also lists
  packages in parked handcarts (group `"handcarts"`); `_stand_point()` and the
  shelf lookups handle a cart; a package whose cart was grabbed stops being
  stealable.
- `entities/package_shelf/package_shelf.gd`: on `customer_gave_up` also calls
  `remove_addressed(home)` on every handcart; a new `return_order(package)`
  vanishes a lost package and re-queues its home's order if that customer is
  still waiting.
- `systems/delivery/lost_packages.gd` (class_name `LostPackages`, extends
  `Node`): exports `shelf: PackageShelf`, `board_area: Rect2` (x/z,
  default `Rect2(-12, -9, 24, 18)`), `max_height`, `return_delay`. Watches
  group `"packages"` each physics frame; tracks how long each has been out of
  reach. Signal `package_returned(package)`.
- `levels/greybox_board/greybox_board.tscn`: kiosk (the PostOffice node's
  overrides and position), shelf position, Handcart instance, LostPackages
  node (shelf wired), path, BehindShelf removed.
- Tests in `tests/handcart/` (new) and `tests/board/`.

## Steps

### 1. The handcart (implementer) [after: -]
- Files: `entities/handcart/handcart.gd`, `entities/handcart/handcart.tscn`,
  `entities/package/package.gd` (the catch-zone branch),
  `tests/handcart/handcart_test.gd`.
- Done when: a Handcart in a test world holds up to four packages at its
  corners, loads into the nearest free slot, gives a package back through
  `take()`, catches a package launched into its catch zone, bounces one when
  full, and `grab()` / `park()` move its shape onto a CharacterBody3D and back.
- Tests (`handcart_test.gd`, its own world: floor, a Handcart, packages from
  `package.tscn`, a plain CharacterBody3D standing in for the elf):
  - load four packages: each in a different slot, frozen, out of group
    "packages", positions at the bed's corners; a fifth `load_package()`
    returns false. Fails if slots overlap or the cart overfills.
  - `nearest_in_reach()` from beside each corner returns that corner's
    package; from 3 m away returns null.
  - `take()` gives the package back its collisions and the group, and frees
    its slot (a new load goes into that slot).
  - a package launched to come down over the bed lands in the nearest free
    slot (not flying, `package_loaded` emitted); with the cart full, a launched
    package doesn't load and ends up loose on the ground.
  - `grab(body)`: body has a second shape, cart body layer is 0,
    `is_parked()` false; moving the body moves the cart with it; `park()`
    restores the layer and shape, `is_parked()` true, cart on the ground.
  - `from_collider()` finds the cart from its body and its catch zone.

### 2. Elves push, park, load and take (implementer) [after: 1]
- Files: `entities/elf/elf.gd`, `tests/handcart/handcart_elf_test.gd`.
- Done when: the rules under Pushing and Loading and taking hold for an Elf.
- Tests (`handcart_elf_test.gd`, its own world with an Elf, a Handcart, a
  wall, a PackageShelf with a CustomerSpawner as other elf tests build them;
  drive the elf with key events or `touch_move`, press with the act action):
  - empty-handed at the grip, a press grabs (`is_pushing()`); top speed is
    walk_speed × push_speed_scale (read both from the elf).
  - walking into the wall while pushing: neither the cart nor the elf passes
    through (cart's bed stays on the near side).
  - a press while pushing parks it; the elf can walk away and the cart stays.
  - carrying, a press at the grip doesn't grab (the elf keeps the package).
  - carrying beside the parked cart, a press loads into the nearest free slot.
  - standing at each corner, a press takes that corner's package.
  - a free throw from free_throw_distance facing the cart lands in a slot;
    one aimed 0.8 m to the side of the bed (inside cart_throw_assist) still
    does; one aimed 2 m to the side doesn't.
  - another elf can't grab a cart that's being pushed.

### 3. The thief and giving up with carts (implementer) [after: 1]
- Files: `entities/hazards/board_thief/board_thief.gd`,
  `entities/package_shelf/package_shelf.gd`,
  `tests/handcart/handcart_thief_test.gd`.
- Done when: the thief steals from a parked cart but not a pushed one, drops
  its target when the cart is grabbed, and a customer giving up clears their
  package from a cart.
- Tests (`handcart_thief_test.gd`, world as in the board thief's tests plus a
  Handcart in the steal area):
  - `BoardThief.stealable()` lists a parked cart's packages; after `grab()`
    it doesn't.
  - a thief sent in with only a cart package to take walks to the cart's side
    and leaves with that package.
  - grabbing the cart while it walks there makes it pick again (lurk or
    another target), and the cart keeps the package.
  - a customer giving up: their package in the cart vanishes and its slot is
    free; another home's package stays.

### 4. Lost packages go back to the shelf (implementer) [after: -]
- Files: `systems/delivery/lost_packages.gd`,
  `entities/package_shelf/package_shelf.gd` (`return_order`),
  `tests/delivery/lost_packages_test.gd`.
- Done when: the Lost packages rule holds.
- Tests (its own world: floor, a block 2 m tall, a shelf with spawner and a
  waiting customer, LostPackages wired to the shelf):
  - a loose package resting on the block: still there just before
    return_delay, gone after it, and the shelf has a package for the same
    home again.
  - a package resting on the ground stays (wait past return_delay).
  - a package outside board_area is returned.
  - a lost package whose customer is no longer waiting vanishes and nothing
    is re-queued.
  - with the shelf full, the order goes into the queue (`queued_count()`).

### 5. The kiosk board (main session) [after: 1, 2, 3, 4]
- Files: `levels/greybox_board/greybox_board.tscn`,
  `tests/board/behind_shelf_test.gd` (removed),
  `tests/board/kiosk_board_test.gd` (new).
- Done when: the board plays with the kiosk, the counter shelf, a parked
  handcart and LostPackages, and the invisible wall is gone.
- Tests (`kiosk_board_test.gd`, the real board):
  - the post office is 4.8 × 2 m, its back on the board's back edge; the
    shelf touches its front wall.
  - no BehindShelf node.
  - a Handcart is on the board, parked and empty, within 3 m of the shelf.
  - a LostPackages node wired to the board's shelf.
  - rays cast down with the package mask behind Home3's fence (the old
    corner) land on the ground (it's reachable now).
  - the existing board tests still pass.

## Out of scope / open questions
- The handcart's physical comedy (wobbling, tipping on bumps, spilling).
- Untimed morning prep: there are no packages before the day starts yet.
- A thief that targets a cart being pushed, or knocks the pusher off.
- A second cart, or a bigger cart as a perk.
- Whether the thief should lurk by a loaded cart.
- Touch controls need nothing new: the action button does it all.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. The handcart | godot-implementer | 97k / 31 | none |
| 2. Elves push, park, load, take | godot-implementer | 105k / 33 | Cart catch zone moved to its own layer 9 (lobs clear the mailbox layer, so unassisted throws passed through); added a no-assist throw check |
| 3. Thief and giving up | godot-implementer | 88k / 27 | none |
| 4. Lost packages | godot-implementer | 77k / 24 | none |
| 5. Kiosk board | main session | - | Widened the thief spawner's steal area to z -7.5 so the counter and cart stay stealable; moved the kiosk's mailbox post beside it so it doesn't block the counter; cart-to-shelf distance measured from the shelf's end slot |
