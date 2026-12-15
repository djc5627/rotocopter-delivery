# Spec: soft-lock delivery
Status: built. Branch: `feature/soft-lock-delivery`.

## Goal
On the greybox board, an elf picks up a package at the post office and delivers it with one button. Walking near a waiting customer highlights them, or their mailbox, or a bystander. The highlight's colour shows the chance the throw lands. Tap the button to throw. Stand at the customer's doorstep and hold it to hand the package over: slower, but sure. A miss has a known result: a doorstep miss breaks a window, and a mailbox miss lands on the lawn, where the customer walks out, grumbles and picks it up. Served customers fly off on their balloon, and a new customer comes out at another home a few seconds later, so a playtest can go on.

The test is whether a casual player delivers with one button and no explanation, and whether "walk up or throw?" feels like a choice.

Design refs: `docs/archive/couch-coop-redesign.md` ("Throwing", "Delivery tiers", "Odds instead of aim", "What makes handing over slow"), the greybox board spec `docs/project/specs/greybox_board.md`.

## Rules

### One button
Each elf has one action button: keyboard **Space** (player 1) or **Enter** (player 2), or **A** (joypad button 0) on the elf's own controller. What it does depends on the situation, checked in this order:

1. **Empty-handed at the post office pile** (within `pickup_range`): tap to pick up a package.
2. **Carrying, within `hand_over_range` of a waiting customer:** hold to hand it over. A progress ring fills over `hand_over_time`. Letting go, or walking out of range, cancels it. The elf can't throw in this range: up close, the button only hands over.
3. **Carrying, with a soft-lock target:** tap to throw at it.
4. **Carrying, no target:** tap to lob it `lob_distance` ahead, where it lands loose.

- Controller buttons are read per elf from its `joypad_id` (like its stick), never through a device -1 action. Otherwise one controller would act for both elves. The keyboard uses the actions `p1_act` and `p2_act`.
- The press that joins a controller to an elf doesn't also act. The elf ignores its button until it's released once after joining.
- On foot an elf carries 1 package. While carrying, it walks at `carry_speed_scale` of its walk speed. The package sits in its arms, visible from the camera.

Starting values, all on the elf (`entities/elf/elf.gd`):
- `@export pickup_range = 1.4` (m)
- `@export hand_over_range = 1.3` (m, elf to customer, flat)
- `@export hand_over_time = 1.5` (s)
- `@export lob_distance = 2.0` (m)
- `@export carry_speed_scale = 0.85`

### Soft lock
- Candidates: waiting customers (`Character.wants_package()`), the mailbox of a home whose customer is waiting, and bystanders (characters that aren't customers, standing up). Served customers, characters lying down and other elves are never targets.
- A candidate counts if it's within `lock_range` and inside a cone of `lock_angle` either side of the elf's facing. The best is the one with the smallest `distance × (1 + angle / lock_angle)`, so facing matters more than being slightly closer.
- While carrying, the target gets a ring on the ground under it (a customer or bystander) or around the post (a mailbox). The ring is coloured by the odds: green at `odds_green` or above, yellow at `odds_yellow` or above, red below. Each elf draws its own ring. Two elves locking onto one target show two rings.
- Empty-handed, nothing is highlighted.

Starting values, on the soft lock (`entities/elf/soft_lock.gd`):
- `@export lock_range = 8.0` (m)
- `@export lock_angle = 50.0` (degrees either side)
- `@export odds_green = 0.75`, `@export odds_yellow = 0.45`

### Odds
The chance a throw lands, from 0 to 1:

`odds = base(kind, distance) × (1 − moving_penalty × speed / walk_speed)`

- `base` falls linearly from `near_odds` at `near_distance` or closer to `far_odds` at `lock_range`. Per kind:

| Kind | near_odds | near_distance | far_odds |
|---|---|---|---|
| Doorstep (a customer) | 0.9 | 2.0 m | 0.25 |
| Mailbox | 0.98 | 3.0 m | 0.6 |
| Bystander | 0.9 | 2.0 m | 0.4 |

- `@export moving_penalty = 0.3`: throwing at full walking speed loses 30% of the odds.
- A doorstep throw never reaches 100%. Even a throw from right next to the doorstep can break a window. Up close, handing it over is the sure option.
- These numbers are exports on the soft lock, grouped per kind.

### The throw
- **The roll decides the result, and the flight only shows it.** At the moment of the throw, roll the elf's `RandomNumberGenerator` against the odds, then aim the package at a point decided by the result:

| Target | Hit | Miss |
|---|---|---|
| Doorstep (customer) | The customer's chest: they catch it (`Character.catch`) | A window of their home, which breaks |
| Mailbox | The mailbox zone: caught, a mailbox delivery | A point on their lawn, `miss_scatter` (m) from the mailbox, toward the home |
| Bystander | Their body: a bonk | A point `miss_scatter` beside them on the ground |

- The launch uses `ThrowArc.launch_velocity` with **no carried velocity** (movement already lowers the odds) at `throw_angle`. The arc must not be blocked on the way: fences aren't on the package's `landing_mask`, and the angle is high enough to clear a customer's head for a window miss. A forced hit must always end in a catch, mailbox catch or bonk, and a forced miss must always end at the window or the lawn.
- Packages are the existing `Package` scene (`entities/package/package.tscn`) and use its flight, bonk, catch and mailbox code.
- Seeding: the elf's `RandomNumberGenerator` is seeded from `@export throw_seed = 0` (0 = randomize). `var forced_roll := -1.0` (tests only): when 0 or above, it's used instead of the roll.
- `@export throw_angle = 50.0` (degrees), `@export miss_scatter = 1.2` (m).

### Delivery results
A board-side system grades every package an elf throws, lobs or hands over:

| Result | When | What happens |
|---|---|---|
| **Handed over** | A hold completes | The customer takes it (`Character.catch`, same as a doorstep hit) and floats off on their balloon |
| **Doorstep** | A throw hits a waiting customer | The same as handed over |
| **Mailbox** | A package is caught by a waiting customer's mailbox | That customer cheers and floats off on their balloon |
| **Lawn** | A package lands loose on a waiting customer's lawn (a mailbox miss or a lob) | The customer walks out, grumbles, picks it up and floats off (`Character.claim`) |
| **Broken window** | A doorstep miss | The window shows as broken, the customer shouts angrily and keeps waiting |
| **Bonk** | A package hits a bystander | Their existing knock-down and reaction |

- Each result pops a big floating word over where it happened ("Handed over!", "Doorstep!", "Mailbox!", "Lawn…", "Window!"), readable from the couch. There's no score total yet: scoring belongs with the day loop.
- A window stays broken until the customer at that home is served. It's not repaired.

### Customers coming and going
- The board keeps `waiting_count` customers waiting. When one is served (it floats off on the balloon), a new customer comes out on the doorstep of a random free home after `respawn_delay`. A free home has no customer waiting and isn't the post office.
- Customers face out from their doorstep and wave, as now.
- The random home comes from the spawner's own `RandomNumberGenerator` (`@export spawn_seed = 0`, 0 = randomize).
- `@export waiting_count = 3`, `@export respawn_delay = 4.0` (s).

### Homes: delivery targets and yards
`GreyboxHome` gains:
- **A mailbox zone:** a `DeliveryZone` of kind MAILBOX on the mailbox post (the targets layer), so packages are caught by it in flight.
- **Doorstep and lawn zones:** a PORCH `DeliveryZone` over the doorstep, and a LAWN zone over the front yard, so `Delivery.grade` works on greybox homes.
- **Windows that break:** the two front windows get `break_window(index)` and `repair_windows()`. A broken window shows as dark with jagged white cracks (a different mesh or material is enough). `get_window_points()` gives each window's middle in world space, for misses to aim at.
- **An optional fenced front yard:** `@export has_yard = true`. With it, a low fence (`@export yard_depth = 2.2` m out from the front wall, `@export fence_height = 0.45` m) runs round the front of the lot, with a gate gap of `@export gate_width = 1.0` m in front of the door. The mailbox moves to the fence line beside the gate. Without a yard, the mailbox stays where `mailbox_offset` puts it. The fence blocks elves and characters (layer 8, "fences", which is on their masks), but not packages, which fly over it.
- **A customer slot:** `var customer: Character` (null when no one's waiting), set by the spawner.

## Where it fits
- `project.godot`: actions `p1_act` (Space, physical) and `p2_act` (Enter and Keypad Enter, physical), device -1; layer 8 named "fences".
- `entities/elf/elf.gd`: the one-button logic, carrying, hand-over hold, throw and lob. It gains the signals `package_thrown(package: Package, target: Dictionary)` and `package_handed_over(package: Package, customer: Character)`. Its collision mask adds layer 8.
- `entities/elf/soft_lock.gd` (`class_name SoftLock`, a Node3D child of the elf in `elf.tscn`): picks the target, works out the odds, and draws the ring. Its public API is `target() -> Dictionary` with `kind`, `node`, `point` and `odds`, empty when there's no target, plus `static func odds_for(kind, distance, speed, walk_speed)` so tests can check the formula without a scene.
- `entities/elf/hand_over_ring.gd` (or part of the elf scene): the progress ring over the customer during a hold.
- `entities/package_pile/package_pile.gd` (`class_name PackagePile`, Node3D with a few stacked greybox boxes): infinite packages, in group `package_piles`. Its API is `take() -> Package`, which instantiates a package.
- `world/neighbourhood/greybox_home.gd`: zones, windows, yard and the customer slot, as above.
- `systems/delivery/board_deliveries.gd` (`class_name BoardDeliveries`, Node): connects to every elf's signals and to each package's `landed` signal. It grades the landing with `Delivery.grade`, finds the home's customer, does what the results table says, and shows the popup. Signal `delivered(result: String, home: GreyboxHome, position: Vector3)`.
- `systems/delivery/customer_spawner.gd` (`class_name CustomerSpawner`, Node): `@export character_scene`. It finds the `GreyboxHome`s (excluding nodes in group `post_office`), spawns and places customers, and listens for them leaving to respawn.
- `entities/characters/character.gd`: only a small public `serve_by_mailbox()` (has_package, cheer, deploy the balloon) and, if the existing hooks aren't enough, a `left` signal for when the balloon carries them off. Don't restructure it.
- `levels/greybox_board/greybox_board.tscn`: the pile at the post office, the BoardDeliveries and CustomerSpawner nodes, the yards and layout changes. The hand-placed customers are removed (the spawner makes them), and the bystanders stay.

## Steps

### 1. Action button and fence layer (main session) [after: -]
- Files: `project.godot`, `entities/elf/elf.gd`, `systems/players/player_join.gd`, `tests/elf/act_test.gd`.
- Add `p1_act` and `p2_act` (physical keys, device -1) and layer 8 "fences". Fix up after godot-ai: physical keycodes, device -1, the autoload order.
- In the elf:
  - `act_pressed()` (this physics frame) and `act_held()` read `p%d_act` or, with a joypad, button 0 on `joypad_id` only.
  - The swallow-until-released after joining.
  - Layer 8 on the collision mask.
- Done when: each elf's button is read on its own, and the join press doesn't act.
- Tests:
  - Space fires P1's act and not P2's.
  - Enter fires P2's and not P1's.
  - Two elves with joypads 0 and 1: button 0 on device 1 acts only for elf 2.
  - After joining with A, act isn't pressed until A is released and pressed again.
  - Mask includes layer 8.

### 2. Greybox home targets and yard (implementer) [after: -]
- Files: `world/neighbourhood/greybox_home.gd`, `tests/neighbourhood/greybox_home_targets_test.gd`.
- Done when: a home has the mailbox, porch and lawn zones; breakable windows; and an optional fenced yard with a gate.
- Tests:
  - `Delivery.grade` at the doorstep returns GOOD for this home; at the lawn, SLOPPY; at the mailbox zone, PERFECT.
  - A ray from above hits the mailbox zone on layer 4.
  - `break_window(0)` changes that window's look and `repair_windows()` restores it.
  - `get_window_points()` gives 2 points on the front wall.
  - With `has_yard`, there are fence bodies on layer 8 and none on layer 1. The gate gap lines up with the door, so a ray along the path through the gate hits nothing. The mailbox is at the fence line.
  - Without `has_yard`: no fence, and the mailbox is at `mailbox_offset`.
  - Rebuilding after an export change keeps one set of zones.

### 3. Package pile and carrying (implementer) [after: 1]
- Files: `entities/package_pile/package_pile.gd`, `package_pile.tscn`, `entities/elf/elf.gd`, `elf.tscn`, `tests/elf/carry_test.gd`.
- Done when: an empty-handed elf taps act at the pile and carries a package in its arms, walks at `carry_speed_scale`, and a tap with nothing targeted lobs it `lob_distance` ahead, where it lands loose.
- Tests:
  - Act out of `pickup_range` does nothing.
  - In range, it picks up exactly one, and a second tap at the pile doesn't take another.
  - The carried package follows the elf.
  - Top speed while carrying is about `walk_speed × carry_speed_scale`.
  - A lob lands about `lob_distance` ahead and is loose (not held, not spent).
  - Holding act at the pile doesn't pick up repeatedly.
- Note: no soft lock yet; every carried tap is a lob. Step 5 adds targets in front of the lob.

### 4. Soft lock and odds (implementer) [after: 2]
- Files: `entities/elf/soft_lock.gd`, `entities/elf/elf.tscn` (add the SoftLock child), `tests/elf/soft_lock_test.gd`.
- Done when: the soft lock picks the right target and shows its odds as a coloured ring, while the elf carries a package.
- The test builds its own little scene: an elf, a GreyboxHome with a customer and a bystander. It sets a `carrying` flag directly, or uses a stub, because step 3 may be built in parallel.
- Tests:
  - `odds_for` matches the table at near, middle and far distances for each kind.
  - Moving at full speed takes off 30%.
  - Doorstep odds stay below 1 at 0 m.
  - A customer straight ahead wins over a mailbox off to the side.
  - Turning to face the mailbox switches the target.
  - Targets: behind the elf, none; beyond `lock_range`, none; a served customer or a downed bystander, none; another elf, never.
  - The ring is green, yellow or red per the thresholds.
  - No ring while empty-handed.

### 5. Throw with odds, and hand-over (implementer) [after: 3, 4]
- Files: `entities/elf/elf.gd`, `entities/elf/hand_over_ring.gd` (if separate), `entities/characters/character.gd` (`serve_by_mailbox()` only), `tests/elf/throw_test.gd`, `tests/elf/hand_over_test.gd`.
- Done when: a tap throws at the target, with the roll deciding hit or miss and the flight showing it. Within `hand_over_range` of a waiting customer, holding for `hand_over_time` hands the package over.
- Throw tests (use `forced_roll`):
  - Forced 0 (a hit) at a doorstep customer: they catch it (`has_package`).
  - Forced 0.99 (a miss) at a customer: the package ends at a window point and nothing catches it.
  - Hit at a mailbox: the package is caught by the mailbox zone.
  - Miss at a mailbox: it lands loose within 0.5 m of the expected lawn point.
  - Hit at a bystander: they go down.
  - Each succeeds while the elf moves at full speed, so carried velocity isn't added.
  - Over a yard fence: a hit at a doorstep customer still catches (the fence doesn't block).
  - `package_thrown` is emitted with the target.
- Hand-over tests:
  - Holding at 1 m for `hand_over_time` hands it over, and the customer has it.
  - Releasing at half time cancels, and the elf still carries it.
  - Walking out of range cancels.
  - In hand-over range a tap never throws.
  - `package_handed_over` is emitted.

### 6. Delivery results and customer spawner (implementer) [after: 2, 5]
- Files: `systems/delivery/board_deliveries.gd`, `systems/delivery/customer_spawner.gd`, `entities/characters/character.gd` (a `left` signal if needed), `tests/delivery/board_deliveries_test.gd`, `tests/delivery/customer_spawner_test.gd`.
- Done when: every result in the table happens, with its popup, and the board keeps `waiting_count` customers waiting.
- BoardDeliveries tests:
  - Hand-over → "Handed over", customer served.
  - Mailbox catch → "Mailbox", customer served.
  - Lawn landing → "Lawn", customer walks to it and is served.
  - Doorstep miss → the window breaks, the customer still waits, "Window".
  - Bystander bonk → "Bonk".
  - Each emits `delivered` once.
  - A package landing on a home with no waiting customer isn't a delivery.
- CustomerSpawner tests:
  - Starts with `waiting_count` customers on distinct free doorsteps, facing out.
  - Never on the post office.
  - Serving one makes a new one appear after `respawn_delay` (not before) at a free home.
  - The same `spawn_seed` gives the same homes.
  - The home's `customer` slot is set and cleared.
  - Broken windows are repaired when the home's customer is served.

### 7. The board (main session) [after: 1–6]
- Files: `levels/greybox_board/greybox_board.tscn`, `tests/board/board_test.gd`.
- Changes:
  - Add a PackagePile at the post office door, and the BoardDeliveries and CustomerSpawner nodes. Remove the hand-placed customers.
  - Put the post office in group `post_office`.
  - Turn on yards, keeping every yard inside the board and clear of the paths: move or turn Home5, and shift the paths as needed.
  - Reload the scene in the editor.
- Done when: in the board, an elf can walk to the pile, pick up, and deliver to a spawned customer by each route.
- Tests: update the board test for the spawned customers:
  - 3 waiting after start, on distinct doorsteps.
  - Every yard fence is inside the board edge.
  - The pile is within 3 m of the post office door.
  - A scripted run: P1 walks to the pile, picks up, walks to a customer's doorstep, holds act, and the customer is served and a new one appears after the delay.

## Out of scope / open questions
- Passing to a teammate (the other elf catching).
- Score, combos, strikes, patience rings, the day loop.
- The handcart and vehicles, so carrying more than 1.
- Obstacles lowering the odds.
- Repairing windows other than when the customer is served.
- The knock-and-come-to-the-door version of hand-over. This build only holds next to a customer already on the doorstep.
- Character look changes (faces under caps): a separate test.
- The balloon lift-off is from the old story. It's kept for now as the served reaction, and may change with the character look.
- Touch controls.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Action button and fence layer | main session | ~12 tool calls | `player_join.gd` needed no change: the elf's `joypad_id` setter swallows the join press |
| 3. Package pile and carrying | implementer (parallel with 2) | ~64k tokens / 23 tool calls | none; added `throw_angle` early, and the pile has a small collision box |
| 2. Greybox home targets and yard | implementer (parallel with 1, 3) | ~65k tokens / 30 tool calls | none; added `DeliveryZone.get_lot()` (Home or GreyboxHome) for `Delivery.grade`, and a smaller mailbox zone so it can't catch doorstep throws through the gate |
| 4. Soft lock and odds | implementer | ~90k tokens / 19 tool calls | walking up a path, the nearer mailbox by the gate stole the lock: added `mailbox_weight = 1.6` and a path-approach check. The editor's file index had dropped four board classes; touching them and rescanning fixed the test runs |
| 5. Throw with odds, and hand-over | implementer | ~134k tokens / 38 tool calls | none; the throw traces its arc and raises the angle if something else would catch it first. `serve_by_mailbox` takes a fresh package for the balloon. Lobs emit `package_thrown` too, and a hand-over needs a fresh press inside range |
| 6. Delivery results and customer spawner | implementer | ~129k tokens / 36 tool calls | none; new elves are picked up by checking the group each frame (`node_added` didn't fire for instanced elves), a lob onto the step counts as lawn, and character.gd only gained a `shout_angrily()` wrapper |
| 7. The board | main session | ~30 tool calls | the four side homes faced the trees and Home5 faced away from the camera (from the first greybox): turned them to face the board, moved Home5 to z 5.2 and shortened the front path. Direct test runs need `--fixed-fps 60` like the runner |
