# Spec: the bell, bigger boxes and the split stump
Status: built (2026-12-29), not yet played. Branch: `feature/urgency`.

## Goal
From the user's third play of `feature/urgency` (2026-12-29), which they liked. Four changes:

- **No more waiting around.** With nobody waiting, ring the bell to call the next customers early, for a little money.
- **Boxes you can see from the sofa.** They're bigger, with more of the item's colour, on a darker shelf.
- **The stump is where things are packed,** and nowhere else. Moving the finished box is part of the job.
- **The stump stands in the middle,** with a short shelf on either side, so no bin is a long walk away.

The user picked the looks from mocks: box B at 1.4 times, and layout 1.

![Box B, bottom left](bell_and_stump/box_looks.jpg)

![The layout, with box B](bell_and_stump/layout.jpg)

## Rules

### The bell
- **It does two jobs.** With nobody left today it ends the day, as now. With nobody waiting at a door and a wave still to come, it calls that wave.
- **Holding:** `DayBell.ring_time = 2.0` s stays for both, and two elves still take half as long. Letting go loses the progress.
- **A progress ring** fills over the bell during the hold: the same `ProgressRing` that sealing and harvesting use.
- **It works with full hands,** items or packages, when the bell is in front, in reach and can be rung. Use then rings, and doesn't throw. When it can't be rung, Use with full hands throws, as now.
- **When it can't be rung,** an empty-handed press shakes it and says how many are left, as now ("3 to go!").
- **It sways gently while it can be rung,** so people notice. `idle_swing = 6.0` (degrees).
- **"Nobody waiting"** counts the gold customer: with them at their door, it can't be rung. If they haven't come out yet, it can.
- **What a call does:** the whole next wave comes out at once. The other waves keep their own times, so calling never squeezes the rest of the day, and the next lull can be called too. The gold customer keeps their own time.
- **No free home:** a called customer whose cottage is still busy (somebody is going back in or floating off) comes out as soon as a home frees, not with the next wave.
- **The first wave can't be called.** It comes 5 s after "Go!".
- **If the wave comes by itself during a hold,** the hold ends and pays nothing.
- **Bonus:** `Deliveries.call_bonus = 5` ($) for each customer called, paid at once and popped up over the bell ("+$10"). It counts as today's money. The most it can add is $30 on Monday and $70 on Friday.
- **Sound:** the hand bell that plays at "Go!", when a hold finishes, for both jobs. The counter bell stays quiet for customers who were called, so the two don't play over each other. A wave that comes by itself still plays it.

### The stump and the shelves
- **Only the stump packs.** Holding Use at a pile on a shelf no longer boxes it up: a press shakes it, as a pile that makes nothing does.
- **Shelves still hold boxes and loose items.** Items can be parked there, and piled up as now.
- **A finished box stays on the stump** until somebody takes it. Nothing hops to a shelf by itself. The user wants to try moving boxes as part of the work.
- **Use at the stump works with items or packages in your arms** when the pile there makes something: it packs, and doesn't throw. Without this, somebody who brings three spore jars would put one on the stump and then throw the second by mistake.
- **Putting down** stays as it is: what doesn't fit on the stump stays in the arms.
- `seal_time` (1.0 s, 0.5 with the tape gun) stays.

### The layout
In the post office's own space. The bins don't move.

| What | x | z | Slots |
|---|---|---|---|
| Left shelf | -3.15 | 0.1 | 2, 1.1 m apart |
| Stump | -0.55 | 0.1 | 1 |
| Right shelf | 2.05 | 0.1 | 2, 1.1 m apart |
| Bell | 3.95 | 0.1 | |

- That's four shelf slots, down from five. The biggest wave is four.
- An elf can walk through on both sides of the stump: the gaps are about 0.9 m, and an elf is 0.64 m wide.
- **Lost and drained packages** go to the first shelf with a free slot. With both full they drop loose in front of one, as now.

### Bigger boxes
- **Size:** 0.84 x 0.59 x 0.67 m (1.4 times today's 0.6 x 0.42 x 0.48). The sticker grows with it: `sticker_size = 0.7`.
- **Loose items don't change,** in looks, collision or spacing. Today they share the box's collision shape, so they need their own at the old size.
- **In the arms,** a box is held further out, so its back sits where today's does, clear of the face.
- **Big boxes** (`DeliveryItem.big`) aren't used by any item now. `big_box_scale` goes from 1.6 to 1.25, so one still fits a slot.

## Look
Follow `docs/design/visual-style.md` and the mocks above.

- **Box:** cream card (0.97, 0.89, 0.73), with flaps in the item's colour as now. A band of the item's colour, a little darker, goes all round the sides, about a third of their height and just below the middle. The band replaces the small coloured corners.
- **A fragile box** keeps its red tape and cracked label over the band. The Fragile card's picture (`data/cards/models/fragile.tscn`) gets the same cream card.
- **Shelf:** dark, cool wood, about (0.25, 0.17, 0.17), with no pale worn patches showing. Nails stay. A free slot still gets its outline when it's what Grab is for.
- **No placeholders.**

## Where it fits
- `CustomerSpawner`:
  - `can_call_wave() -> bool`: started, not stopped, the first wave is out, a wave is still to come, and nobody waits for a package.
  - `call_wave() -> int`: does what `_update_waves` does when a wave is due, and returns the wave's size. Since `_waves_out` goes up, that wave's own time then does nothing.
  - Held-over customers of a called wave come out as homes free. The sound in `_put_out` is skipped for called ones.
- `DayBell`: `can_call: bool`, set by `Day._update_bells()` beside `left`. `can_ring()` is true for either job. `job()` says which one (none, call, end), and `ElfPack._job_at()` uses it, so a hold started for one never finishes the other. It still emits `rung`, and must never refer to `Elf`.
- `Day._on_bell_rung()`: ends the day with nobody left, else calls the wave, then has `Deliveries` pay for it.
- `Deliveries.pay_call(count: int, at: Vector3)`: adds the money and pops it. It plays no delivery sound and doesn't emit `delivered`, so nobody counts as served.
- `Sfx`: a new id `bell_rung`, with `files` set to `go`'s file.
- `ItemSlots.packs() -> bool`: false, and true on `PackingTable`. `ElfReach.seal_target()` and `useless_pile_in_reach()` read it.
- `ElfReach`: a target for Use while carrying: the bell or the stump's pile, with the same checks as empty-handed. `Elf._handle_use()` tries it before the throw, `ElfPack._can_go_on()` no longer needs empty hands, and the outline shows it.
- `PackageCounter`: a static way to find the shelf a package comes back to, used by `LostPackages` and `Creek.drain_package` (the pond uses that too).
- The second shelf is a second `PackageCounter` in `post_office.tscn`: `PackageCounter` stays the right one, and `PackageCounterLeft` is new. Code and tests that take "the" shelf from group `package_counters` need checking: the raider's lurk point, `walk_distances.gd`, and the board tests.

## Steps

### 1. Calling a wave (implementer) [after: -]
- Files: `systems/delivery/customer_spawner.gd`, `systems/delivery/deliveries.gd`, `common/audio/sfx.gd`, new `tests/delivery/call_wave_test.gd`.
- Done when: `call_wave()` brings the next wave out at once, and `pay_call()` adds and pops the money.
- Tests: can't be called before the first wave, with one waiting, with the gold one waiting, after the last wave or once stopped; can with nobody waiting; the called wave doesn't come again at its own time; the next one still comes at its own; customers without a free home come out when one frees, before the next wave; the counter bell is quiet for a called wave and plays for one that comes by itself; the money goes up by the bonus for each customer, and `delivered` isn't emitted.

### 2. The bell's two jobs, its ring and full hands (main session) [after: 1]
- Files: `entities/post_office/day_bell.gd`, `systems/day/day.gd`, `entities/elf/elf.gd`, `entities/elf/elf_pack.gd`, `entities/elf/elf_reach.gd`, `tests/day/day_bell_test.gd`, `tests/elf/outline_test.gd`.
- Done when: with three packages in the arms and nobody waiting, one 2 s hold calls the next wave, the ring fills, the hand bell plays and "+$10" pops.
- Tests: a call takes `ring_time`, and two elves take half; the ring shows the progress and hides when let go; a hold for a call never ends the day, also when the wave comes by itself or the last customer leaves meanwhile; with full hands it rings and nothing is thrown; with full hands and somebody waiting Use still throws; ending the day works as before; one `bell_rung` for each. The old check that a full-handed Use at the bell throws is turned round.
- Pictures: the ring over the bell, from the game's camera, on Forward+ and Compatibility.

### 3. Only the stump packs (main session) [after: 2]
- Files: `entities/post_office/item_slots.gd`, `entities/post_office/packing_table.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf.gd`, `tests/elf/seal_test.gd`, `tests/packing/pile_test.gd`, `tests/packing/table_test.gd`, `tests/board/box_loop_test.gd`, `tests/board/recipe_loop_test.gd`, and other tests that seal on a shelf.
- Done when: a pile on a shelf shakes, and the same pile on the stump is boxed up.
- Tests: holding Use at a shelf's pile never seals it, for longer than `seal_time`; at the stump with two jars in the arms it seals the third and keeps both; with a pile that makes nothing on the stump and full hands, Use throws; a finished box stays on the stump; the tape gun still halves it.

### 4. Two shelves and the stump between them (main session) [after: 3]
- Files: `entities/post_office/post_office.tscn`, `entities/post_office/package_counter.gd`, `systems/delivery/lost_packages.gd`, `world/neighbourhood/creek.gd`, `systems/board_layout/walk_distances.gd`, `entities/hazards/thief/thief.gd` if its lurk point is blocked, and the tests that use the board's shelf: `tests/board/`, `tests/layouts/`, `tests/delivery/lost_packages_test.gd`, `tests/run/new_morning_test.gd`, `tests/packing/pile_test.gd`.
- Done when: the board looks like the layout mock, and an elf walks through both gaps.
- Tests: an elf walks from the path to the bins on each side of the stump; every shelf slot is in the raider's steal area and can be reached by it; a lost and a drained package go to the second shelf when the first is full, and loose with both full; its lurk points are clear of the stump and the bell.
- Reload the scene in the editor afterwards.

### 5. Bigger boxes and the dark shelf (main session) [after: 4]
- Files: `entities/package/package.tscn`, `entities/package/package.gd`, `entities/package/package_look.gd`, `entities/post_office/shelf_model.gd`, `entities/elf/elf.gd`, `data/cards/models/fragile.tscn`, `ui/box_bubbles/box_bubbles.gd` (heights), and tests with the old size.
- Check what else goes by the box's size: the raider's and customers' arms, set-down spacing for boxes, a throw's landing, beetles eating one, and the ring and bubble over it.
- Done when: pictures from the game's camera match the mock, on Forward+ and Compatibility: every item and recipe on the shelves, a fragile one, one and three in the arms facing four ways, one loose on the grass, the tan path and the forest ground, one carried by the raider, and one caught by a customer.
- Tests: the size, and the sticker's; neighbours on a shelf don't touch; a loose item's collision and set-down spacing are what they were; three set down together don't overlap; a throw still reaches a customer at `free_throw_distance`.

### 6. Docs (docs-keeper) [after: 5]
- `docs/built/mechanics.md`, `roadmap.md`, `decisions.md`, `playtests.md`, `README.md` and this spec's status.

## Out of scope / open questions
- **Ideas for later,** from the user: buying more stumps and shelves, as *PlateUp!* sells counters. Goes in `ideas.md`.
- **For the playtest:**
  - Is moving each finished box off the stump good work, or a chore? If it's a chore, the box could hop to a free shelf slot.
  - Does one stump hold up three or four players?
  - Are four shelf slots enough?
  - Is $5 a customer worth the walk, without calling being the only right move?
  - Does a stack of three hide the elf too much when it faces the camera?
- `docs/design/gameplay.md` isn't edited here: design docs need the user's go-ahead.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 85,892 tokens / 12 tool calls | No second call while called customers are still to come out |
| 2 | main session | not counted | None recorded |
| 3 | main session | not counted | None recorded |
| 4 | main session | not counted | The board test now checks the raider's ways in at its own width |
| 5 | main session | not counted | Pictures checked on Forward+ and Compatibility; the free slot's outline changed after them |
| 6 | docs-keeper | 253,115 tokens / 42 tool calls | None |

### Built differently
- `ItemSlots.packs()` is true by default, and `PackageCounter` overrides it to false. The spec had it the other way round.
- The raider's ways in on Wild moved right, to `thief_gates` x -5.5 (in `levels/greybox_board/layouts/wild.tscn`), since a cottage stood between the old one and the left shelf.
- A carried package's contents bubble is hidden while its elf works at the bell or a pile, since it covered the progress ring.
- Lost and drained packages go to the first shelf with a free slot (`PackageCounter.for_return()`). With both full, they drop loose in front of the first.
- `Elf.box_set_down_spacing` is 1.0 m between two boxes, 0.7 m between two items, and halfway for a box and an item. Spots in reach to pick things up again are preferred.
- A free slot is outlined as one box-sized place (`ShelfModel.slot_place`), not three plank patches.
- Loose items keep the old collision size (`Package.ITEM_SIZE`).
