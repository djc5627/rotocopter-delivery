# Spec: addressed packages
Status: built. Branch: `feature/addressed-packages`.

## Goal
Every package on the board belongs to one customer. When a customer comes
out, a package in their house's colour appears on a shelf at the post office.
Players walk along the shelf and pick the one they want, then take it to the
house with the matching roof. Handing it over, posting it or landing it on the
right lawn delivers it as now. At the wrong house the customer says "Not
mine!" and the package stays where it is, so a mistake costs time, not points.
This adds planning (which package, who takes which) and gives the post office
its own job. A button turns the patience rings off, so both can be tried in one
session.

Design refs: `docs/project/couch-coop-redesign.md` ("Packages": "To try:
addressed packages"), `docs/project/playtests.md` (v0.6.0 playtest: only one
role; try addressed packages).

## Rules
- **Address:** a package's `address` is a `GreyboxHome`, or null for an
  unaddressed package that any customer takes (the old pile, the route and
  every existing test keep working unchanged). An addressed package's box
  takes the house's address colour (`GreyboxHome.address_color()`, its
  `roof_color`). The string stays as it is.
- **Board colours:** the five board homes get five bold, clearly different
  roof colours (starting values: red, yellow, green, purple, teal). The post
  office roof turns a neutral slate grey so it doesn't read as an address.
  Neither elf colour (elf 1 orange, elf 2 blue) is used as an address colour,
  so Home4's orange roof changes.
- **Shelf:** a `PackageShelf` with `@export slot_count = 5` slots in a row,
  `@export slot_spacing = 0.9` (m), packages resting on top at
  `@export shelf_height = 0.8` (m). Its `spawner` export is the
  `CustomerSpawner`. On `customer_spawned` it puts a package addressed to that
  home in a free slot. With no free slot, the order waits in a queue and goes
  on the shelf when a slot frees. Shelf packages are frozen, collide with
  nothing and are **not** in group `packages`, so walking past doesn't pick
  them up.
- **Picking up:** an empty-handed elf pressing the action button takes the
  nearest shelf package within `pickup_range` (flat), or, as now, a package
  from a pile in reach, whichever is nearer. A taken package rejoins group
  `packages` and is carried as now. Its slot is free again.
- **Right house:** a carried package can only start a hand-over or mailbox
  hold on the customer whose home is its address (or on any customer if it's
  unaddressed). A throw that lands on the right lawn or porch is "lawn" (or
  "mailbox" with the soft lock), as now.
- **Wrong house:** pressing the button in hand-over or mailbox reach of
  another waiting customer starts no hold. That customer shouts "Not mine!"
  (`@export wrong_shouts`, no more than once every `@export
  wrong_shout_cooldown = 1.0` s per customer). A throw that lands on a waiting
  customer's lawn or porch (or hits them) at the wrong house gives the result
  "wrong_house": 0 points, popup "Not mine!" (grey), and the customer shouts.
  The package stays loose where it fell, for anyone to pick up again.
- **A customer gives up:** the package addressed to their home vanishes
  wherever it is: on the shelf (the slot frees), carried (out of the elf's
  hands) or loose on the ground. It shrinks away over `Package.shrink_time`.
  A served customer's package was already used up.
- **Patience toggle:** a new `patience` input action (keyboard P, controller
  D-pad up) switches `CustomerSpawner.patience_enabled` (default true) on
  every spawner. Off: patience doesn't count down and the rings are hidden.
  Back on: the count resumes where it stopped. The camera label shows
  "Patience on/off" next to the aim assist setting.
- Scores, hold times, yards and everything else are unchanged.

## Where it fits
- `entities/package/package.gd`: `var address: GreyboxHome` (setter tints
  the box mesh's material, with a per-package duplicate; null restores the
  paper colour). `func vanish()`: frozen, collisionless, out of group
  `packages`, shrinks the Mesh over `shrink_time`, then `queue_free`. Reuse
  the mailbox-catch shrink if it fits.
- `world/neighbourhood/greybox_home.gd`: `func address_color() -> Color`
  (returns `roof_color`).
- `entities/package_shelf/` (new): `package_shelf.gd` (`class_name
  PackageShelf`, group `package_shelves`), `package_shelf.tscn` (a long
  greybox table, a StaticBody3D on the ground layer, sized from the slots).
  API: `slot_position(i) -> Vector3`, `packages() -> Array[Package]` (on the
  shelf, by slot, null for empty), `nearest_in_reach(position, range) ->
  Package`, `take(package) -> Package` (removes it from its slot, ready for
  `Elf._pick_up`), `queued_count() -> int`.
- `entities/elf/elf.gd`: `_handle_act` also takes from shelves;
  `_customer_in_reach` / `_mailbox_customer_in_reach` skip customers whose
  home isn't the carried package's address. A new `_wrong_customer_in_reach()`
  sends the shout. `func drop_carried_silently()` (or similar) lets a
  vanishing package leave the elf's hands cleanly. `SoftLock.home_of(customer)`
  maps a customer to their home.
- `systems/delivery/board_deliveries.gd`: the address check in `_on_landed`
  (character hit and lawn/porch/mailbox grades), the "wrong_house" result in
  `points` (0), `popup_texts` and `popup_colors`. A customer who gave up has
  their package vanished. Connect `customer_gave_up` through a `spawner`
  export, or let the shelf do it: whichever keeps it in one place (state
  which in the code comments).
- `systems/delivery/customer_spawner.gd`: `patience_enabled`, group
  `customer_spawners`.
- `camera/board_camera.gd`: handles the `patience` action, label line.
- `levels/greybox_board/greybox_board.tscn`: the shelf replaces the pile by
  the post office; homes' roof colours; post office roof.
- `project.godot`: the `patience` action.

## Steps
### 1. Addressed packages and vanishing (implementer) [after: -]
- Files: `entities/package/package.gd`, `world/neighbourhood/greybox_home.gd`,
  `tests/delivery/address_test.gd` (new).
- Done when: `package.address = home` tints the box to `home.address_color()`
  (other packages keep their colour), `address = null` restores the paper
  colour, and `vanish()` shrinks the package away and frees it, out of group
  `packages` at once.
- Tests: the tint matches the roof colour (fails if the tint is missing or the
  material is shared, so check a second package is untouched); null restores
  it; after `vanish()` the package is out of group `packages` at once and freed
  after `shrink_time` plus a margin (fails if it lingers or is freed at once).

### 2. The package shelf (implementer) [after: 1]
- Files: `entities/package_shelf/package_shelf.gd`, `package_shelf.tscn`,
  `entities/elf/elf.gd` (picking up from shelves only),
  `tests/delivery/shelf_test.gd` (new).
- Done when: with a spawner wired, each spawned customer gets an addressed
  package in a free slot. A full shelf queues orders and fills the slot when
  one is taken. An elf at a slot pressing the button carries that package
  (nearest slot wins), and shelf packages aren't picked up by walking past.
- Tests: build a small scene (homes, spawner with `waiting_count` 3, shelf,
  elf) in the test. Check 3 packages on the shelf addressed to the 3
  customers' homes; `slot_count` 2 with 3 customers gives 2 on the shelf and
  1 queued, and after a take the queued one appears; the elf standing nearest
  slot 1 and pressing carries slot 1's package (fails if it takes slot 0);
  walking the elf along the shelf without pressing picks nothing up.

### 3. Right house, wrong house, giving up (implementer) [after: 2]
- Files: `entities/elf/elf.gd`, `systems/delivery/board_deliveries.gd`,
  `entities/package_shelf/package_shelf.gd` (if it owns the give-up cleanup),
  `tests/delivery/wrong_house_test.gd` (new), touching existing tests only if
  they break (they use unaddressed packages, so they shouldn't).
- Done when: holds only start at the right customer or mailbox; the wrong
  customer shouts "Not mine!" when pressed at; a throw onto the wrong lawn is
  "wrong_house" (0 points, "Not mine!" popup, the package stays loose); a
  right-lawn throw is "lawn"; a customer giving up vanishes their package from
  the shelf, from an elf's hands, and from the ground.
- Tests: an elf carrying home A's package beside home B's customer: no
  `hand_over_target()` after holding the full time, B shouts, B still waits;
  the same at B's mailbox; at A's customer the hand-over completes ("handed_over").
  Land a package addressed to A on B's lawn: result "wrong_house", score
  unchanged, the package still in group `packages` and B still waiting. Land
  it on A's lawn: "lawn". Make A's customer give up (set `patience_time`
  short) once with the package on the shelf, once carried and once loose:
  each time it's gone, the elf isn't carrying, and the slot is free. An
  unaddressed package still hands over to anyone (fails if the null check is
  missing).

### 4. On the board (main session) [after: 3]
- Files: `levels/greybox_board/greybox_board.tscn`, `tests/board/board_test.gd`.
- Done when: the shelf stands by the post office door in place of the pile,
  wired to the spawner. The five homes have distinct, bold roof colours, none
  matching an elf colour, and the post office roof is slate grey. Playing,
  customers' packages appear on the shelf in their colours.
- Tests (board_test): one shelf within 3 m of the post office door, its
  `spawner` set (node_paths); five distinct address colours (fails if two
  match); the pick-up-and-hand-over run now takes the package for a waiting
  customer from the shelf and hands it to that customer.

### 5. Patience toggle (main session) [after: 4]
- Files: `project.godot` (the `patience` action: P, D-pad up, device -1),
  `systems/delivery/customer_spawner.gd`, `camera/board_camera.gd`,
  `tests/delivery/patience_test.gd`.
- Done when: P / D-pad up stops patience counting and hides the rings on
  every spawner; pressing again resumes from where it stopped; the label
  shows the setting.
- Tests: with `patience_enabled` false, patience is unchanged after 2 s and
  the ring is hidden; turned back on, it counts down again from the same
  value; a fed `patience` action event flips it and the camera label says so.

## Out of scope / open questions
- Whether patience is still needed with addresses: decide after playtesting
  with the toggle.
- Symbols on packages and doors for colour-blind players (parked; add if
  colours alone don't read well).
- Several packages per customer, or carrying more than one (the handcart).
- The thief (the next feature).

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 46k / 15 | none |
| 2 | godot-implementer | 98k / 41 | none (it found a carried package can be walked out of an elf's hands; fixed in step 3) |
| 3 | godot-implementer | 125k / 44 | none; also fixed carried packages being walked out of an elf's hands. Open: soft lock still targets wrong houses; a `catches_throws` customer catches a wrong package |
| 4 | main session | - | yellow roof made purer: the first yellow was too close to elf 1's orange (caught by the colour test). Shelf at (2.4, 0, -4.4), beside the door, clear of the doorstep and mailbox |
| 5 | main session | - | P bound as a physical key, D-pad up fixed to device -1 by hand |
