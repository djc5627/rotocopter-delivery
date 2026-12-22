# Spec: crates and two buttons
Status: built (2026-12-21); round 2 built (2026-12-22, after the first playtest, see [Round 2](#round-2-after-the-first-playtest), which wins wherever it differs from the rules before it). Played and liked the same day. The tweaks that followed (boxes hold any mix, thrown items go in boxes, a carried box fills itself, no starting boxes, the fishbowl packs into a normal box, a roomier post office, a 3 px outline) win over this spec too: see `docs/project/decisions.md`. Branch: `feature/crates`, cut from `main` **after `feature/new-map` is merged**.

**Needs from the [new map](new_map.md):** `ChoppableTree`, `data/items/log.tres`, `DeliveryItem.packable` and the open post office stand. Don't start before they're on `main`.

## Goal

Step 2 of [the plan ahead](../roadmap.md#2-crates-and-two-buttons). One object, the **box**, goes through the whole loop, and an elf's hands hold one thing at a time. The bag and the post office's fixed bins go.

- Chop a log, turn it into a box at the table.
- Carry the empty box to the spore patch, set it down and harvest: spores hop into it, up to 3 of one kind.
- Carry it home and set it down anywhere. A set-down box is a bin: tap Grab to take one out, hold Grab to lift it all.
- Put one item in an empty box on the table, seal it, and it's a package to deliver.

Two buttons: **Grab** is for hands (pick up, put down, put in, give). **Use** is for work and for getting rid of things (whack, chop, harvest, fish, make and seal boxes, dump, throw).

Design refs: [roadmap](../roadmap.md#2-crates-and-two-buttons), [decisions](../decisions.md) (2026-12-21 rows), [mechanics](../../built/mechanics.md).

## Rules

### Words used here

- **Item**: one loose thing with no box (a log, a spore jar, a lamp, a fishbowl).
- **Open box**: a box with no lid, holding 0 to `box_capacity` items of one kind. An **empty box** is an open box with 0, and has no kind: it takes anything.
- **Package**: a sealed box with one item in it, ready to deliver. As today.

### The two buttons

| | Grab | Use |
|---|---|---|
| Controller | A | X |
| Player 1 keyboard | Space | F |
| Player 2 keyboard | Enter or numpad Enter | `/` or numpad 0 |
| Phone | right half of the screen, outer part | right half, inner part |

Any face button still joins a controller. The press that joins counts as neither button until it's released.

**Empty-handed**

| Target | Grab | Use |
|---|---|---|
| Beetle or raider in whack reach | - | Whack |
| Choppable tree in whack reach | - | Chop (same swing) |
| Spore patch, fishing spot | - | Hold to harvest; cast and reel in as today |
| Item on the ground | Pick it up | - |
| Box with items in it (ground or counter) | **Tap:** take one out. **Hold** `lift_hold_time`: lift the whole box | - |
| Empty box, or package (ground or counter) | Pick it up, on the press | - |
| Table with a log | Take the log back | Hold: make it a box |
| Table with an empty box | Take the box | - |
| Table with a box holding one item | Tap: take the item out. Hold: lift the box | Hold: seal it |
| Nothing | Nothing | Swing |

- Use checks in this order: whack, chop, harvest or fish, table work, swing. Grab picks the best of everything it could take, in front first, then nearest, as today.
- **Tap or hold:** at a box with items in it, nothing happens on the press. Letting go before `lift_hold_time` takes one item. Reaching `lift_hold_time` lifts the box, and the button then does nothing more until it's pressed again. If the box goes or the elf walks out of reach first, the press is dropped.
- **Nothing is picked up by walking over it.** Every pick-up is a Grab.

**Holding something**

Only things inside the facing cone (`facing_cone_degrees`) count here, so an elf can always turn away and put its load on the floor.

| Holding | Grab (first that applies) | Use |
|---|---|---|
| Item | 1. Put it in the best box or on the table in front, if it fits (below). 2. Set it down | Throw it |
| Open box with items | 1. Table in front (below). 2. Scoop up one loose item in front that fits. 3. Free counter slot. 4. Set it down | Dump it: everything tips out in front, and the empty box stays in hand |
| Empty box | The same | Throw it |
| Package | 1. Customer who ordered it in reach: hold to hand over. 2. Another waiting customer in reach: "Not mine!". 3. Free counter slot. 4. Set it down | Throw it |

- **Fits:** an open box takes an item if it's empty, or holds the same kind with room left. This goes for boxes on the ground and on the counter, but not one in another elf's arms.
- Items never go on the counter by themselves, only boxes and packages do.
- **Setting down** puts it `set_down_distance` ahead, upright. If another box or item already lies there, it goes to the nearest free spot at least `set_down_spacing` from any other, so boxes never overlap. Elves walk through set-down boxes, as they do through loose packages today.
- Setting a package down on a customer's lawn isn't a delivery. Only a throw or a hand-over is, as today.
- **Dumped items** land loose within about 1 m in front and stay there: they don't hop back into a box by themselves. After a dump, Use does nothing for `whack_cooldown`, so a double press doesn't throw the box too.
- **Throwing an item or an empty box** goes the same `free_throw_distance` as a package and knocks over a beetle or the raider the same way. It's never graded as a delivery, no customer catches it, and it lands loose.
- Mailbox holds move to Grab with the hand-over (Wild has none).

### The box

- Exports on `Package`: `@export box_capacity := 3`. On `Elf`: `@export lift_hold_time := 0.4` (s), `@export set_down_spacing := 0.7` (m), `@export box_catch_range := 1.8` (m).
- **It reads at a glance:** an open box is the paper box with no lid and flaps folded out. Its items stand in it in a row, sticking well out of the top, one model per item. A big stamp of the item's picture (`ItemPicture`) is on its two long sides. An empty box has no stamp.
- Carrying an open box slows an elf like a small package (`carry_speed_scale`), whatever is in it.
- Big items (the fishbowl) fit an open box like any other, their models shrunk to fit. The package becomes a big box when it's sealed, as today. *Superseded 2026-12-22: the fishbowl's package is the same size as the others.*
- An open box stays upright: it doesn't tumble when knocked loose or thrown.
- A box knocked out of an elf's arms keeps what's in it.
- Boxes and items on the ground last until someone picks them up. Only a beetle's lamp on the ground still goes after its `drop_lifetime` (20 s); in a box it lasts.

### The table

The table holds one thing: a log, or an open box with at most one item.

- **Grab at an empty table** puts on: a log; one log out of a box of logs; an empty box; or a box with exactly one packable item. Anything else pops "Needs a box!" over the table and stays in the elf's hands.
- **Grab at a table with an empty box on it** puts in one packable item, from the hands or out of the box in the hands. A log isn't packable, so it stays in the hands.
- **Making a box:** hold Use at a log for `craft_time` and it becomes an empty box, still on the table. One log makes one box.
- **Sealing:** hold Use at a box with one item for `pack_time`, and the package goes to the counter, or in front of the table if the counter is full, as today.
- Both use today's ring: letting go keeps the progress, and a second elf holding doubles the speed. Taking the thing off the table loses the progress.
- Exports on `PackingTable`: `@export craft_time := 1.5` (s). `pack_time` stays 1.5.
- **Mixing comes later.** Orders are single items until step 4 of the plan (recipes), so a box on the table takes one item for now. The rule to keep room for: the table is the only place a box may hold different kinds, and a mixed box only leaves it sealed or dumped out.

### Gathering

- Everything gathered goes through one rule: it hops into the best open box **standing on the ground** within `box_catch_range` (flat) of the elf that gathered it. A box of the same kind with room comes first, then an empty box, nearest first within each. With none, it lands loose on the ground beside what it came from.
- It applies to a harvested spore, a caught fish, a chopped log, and the lamp from a beetle that an elf **whacks**. A beetle knocked over by a throw drops its lamp on the ground.
- The box counts it at once. A copy of the item arcs into the box over `hop_time` (0.25 s) for show.
- Harvesting and fishing no longer need bag space, only empty hands.

### The post office

- The lamp, spore jar and fishbowl bins go. What's left on the stand is the table, the 3-slot counter and open floor (the orders are tickets on the screen since 2026-12-21).
- **The counter takes packages and open boxes.** A sealed package from the table still goes to the first free slot. With open boxes filling it, packages land in front of it.
- **The raider only steals sealed packages.** Open boxes on the counter are safe.

### Beetles

- **Beetles leave everything on the ground alone**, boxes and packages both: `@export eats_boxes := false` on `Pest`. The eating code stays, off, until the combat step decides its fate.
- They still chase and lunge at an elf **carrying** anything, and knock it loose. Nothing in the box is lost: pick it up again.

### Mornings

- A run starts with **no boxes, no logs and no stock**: Monday opens with chopping.
- **Boxes stay overnight, contents go.** The next morning every box is an empty box, where it was left. That includes open boxes, unsold packages, boxes on the counter (same slot) and on the table. One in an elf's arms is set down where the elf stands. Loose items are gone, and so is a log on the table.
- A package a customer has taken, or one the raider got away with, is gone for good.
- A new run and a map switch both start with no boxes.

### Creek, pond and lost boxes

- An open box that drains away, lands in the pond or gets lost off the board comes back like a package: to the counter, or loose in front of it, with what's in it. An item vanishes, as today.

### Seeing what's where

- **Contents bubble:** a white speech bubble, like the customers', over the box or package an elf is holding, and over the one its Grab would take. It shows one picture per item, up to 3. An empty box has none. One bubble per box, even with two elves at it.
- **Two markers:** today's cone floats over what Grab would take or put into. A second marker, a small diamond in the elf's colour, floats over what Use would act on. When both are on one thing (the table) they sit side by side.

## Where it fits

**Box state on `Package`** (`entities/package/package.gd`). Today "unpacked" is tested as `item != null and not packed`, so an empty open box (`item` null) would pass for a sealed package. Add `open: bool` and `count: int`, and keep `item` (the kind, null when empty) and `packed`. Exactly one of these is true:
- `is_item()`: `item != null and not packed and not open`
- `is_open_box()`: `open` (setting it true sets `packed` false)
- `is_sealed()`: `packed and not open` (a plain package with no item is sealed)

Contents are a kind and a count, never child `Package` nodes. Methods: `can_take_in(item) -> bool`, `take_in(item) -> bool`, `take_out() -> Package` (a new item, through `ItemBin.make_item`, lifetime 0), `empty_out()`, `seal()`. Signal `contents_changed`. Recipes will later turn kind and count into a list behind these same methods.

Every check that has to use them:

| Where | Today | Becomes |
|---|---|---|
| `DeliveryRules.goes_to` | unpacked never goes | only `is_sealed()` goes |
| `Thief.is_unpacked`, `stealable` | skips unpacked | only `is_sealed()` |
| `Pest.loose_packages` | skips unpacked | only `is_sealed()`; none with `eats_boxes` off |
| `Creek`'s drain, `Pond`'s, `LostPackages._return` | unpacked vanishes | `is_item()` vanishes, boxes come back |
| `PackingTable.place` | unpacked only | the table rules above |
| `Elf.is_carrying_unpacked`, `ElfHandOver.find_target`, `wrong_customer_in_reach` | unpacked: no hold | hold only when `is_sealed()` |
| `Package._fly` (a customer catching) | any package | only `is_sealed()` is caught; the rest drop at their feet |
| `Deliveries._on_package_thrown` | grades every throw | returns unless `is_sealed()` |

**Other code**
- `entities/elf/elf.gd`: `_update_act` becomes two buttons with `grab_pressed()`, `grab_held()`, `use_pressed()`, `use_held()`, `touch_grab`, `touch_use`; `_handle_act` splits into `_handle_grab` and `_handle_use`. Move the Grab side with boxes into a new child, `entities/elf/elf_grab.gd` (`class_name ElfGrab`, node "Grab"), like `ElfThrow`: `elf.gd` is already over 700 lines.
- `entities/elf/elf_reach.gd`: `grab_target()`, `put_target()`, `use_target()` replace `action_target()`.
- `common/utils/gathered.gd` (`class_name Gathered`, static): `give(elf, item, from: Vector3, lifetime := 0.0) -> Package`, the gathering rule above. Returns the box it went into or the loose item.
- Deleted: `entities/elf/elf_bag.gd`, `Package.gathered`, `Elf.bag_size`, `walk_pickup_range`, `walk_pickup_delay`, and `ItemBin`'s `stored`, `start_stock`, `deposit` and count label. **`ItemBin` stays:** the spore patch is one, and `make_item` is used by drops.
- `systems/run/box_keeper.gd` (`class_name BoxKeeper`, a node on the board) and `RunState.boxes`: each new day reloads the scene (`DayResults`, `RunDebugSkip`), so boxes are saved into `RunState` and put back. See step 10.
- `ui/box_bubbles/box_bubbles.gd` (`class_name BoxBubbles`): its own overlay, drawing the way `CustomerIcons.Bubble` does.

## Steps

The suite passes and the board is playable after every step.

### 1. Two buttons (main session) [after: -]
- Files: `project.godot` (`p1_act`/`p2_act` become `p1_grab`/`p2_grab`; add `p1_use`/`p2_use`; no device numbers baked in), `entities/elf/elf.gd`, `elf_reach.gd`, `elf_gather.gd`, `elf_hand_over.gd`, `systems/players/player_join.gd` (comment), `ui/touch_controls/touch_controls.gd` (only: the right half drives `touch_grab` for now), every test that presses `p1_act`/`p2_act` or `touch_act`.
- Today's mechanics, split over the buttons: Use whacks, chops, harvests, fishes, packs at the table, swings and throws. Grab takes from bins and counters, puts on the table, hands over and sets down (now packages too). The bag, bins and walking pick-ups stay until later steps.
- Mostly mechanical renames in about 25 test files, so commit those separately if the diff gets hard to read.
- Done when: a full day can be played with two buttons on keyboard and controller.
- Tests: `tests/elf/two_buttons_test.gd`:
  - Use next to a beetle whacks it, and Grab doesn't (and the other way round for a bin);
  - with a package, Use throws it and Grab sets it down at the feet (fails if either does the other);
  - near the right customer, holding Grab hands over and Use throws;
  - joining with X, or with A, triggers neither button until it's released.

### 2. Two buttons on the phone (implementer) [after: 1]
- Files: `ui/touch_controls/touch_controls.gd`, `tests/ui/touch_test.gd`.
- The right half splits into an outer (Grab) and an inner (Use) part, each with its own finger, ring and faint letter ("Grab", "Use"). Both work at once with the joystick.
- Done when: both buttons work by touch, tap and hold.
- Tests: a finger in each part sets only its own button (fails if either sets both); two fingers hold both; a tap that lifts before the next physics frame still presses; hiding the controls lets go of both.

### 3. The open box (implementer) [after: -]
- Files: `entities/package/package.gd`, `package.tscn` (flaps, stamps, item holders), `systems/delivery/delivery_rules.gd`, `systems/delivery/deliveries.gd`, `systems/delivery/lost_packages.gd`, `world/neighbourhood/creek.gd` (and `pond.gd` if it has its own drain), `entities/hazards/thief/thief.gd`, `entities/hazards/pest/pest.gd` (`loose_packages` only), `entities/elf/elf_hand_over.gd`, `tests/packing/open_box_test.gd`.
- State, methods, look, and the table of checks above. Nothing in the game makes an open box yet.
- Done when: an open box made in a test fills to 3 of one kind, shows them, and is treated as neither an item nor a package.
- Tests (`tests/packing/open_box_test.gd`):
  - an empty box takes a lamp, then refuses a spore jar, takes two more lamps and refuses a fourth;
  - after `take_out()` three times it's empty, has no kind, and takes a spore jar;
  - the number of models showing equals `count` at 0, 1 and 3;
  - exactly one of the three predicates is true for an item, an empty box, a filled box, a package and a plain package (fails if an empty box reads as sealed);
  - `goes_to` is false for an empty and a filled box, even for a customer who takes any package;
  - on the counter, an open box isn't in `Thief.stealable`, and a package next to it is;
  - an open box off the board comes back to the counter with its contents, and an item vanishes;
  - an empty box thrown at a waiting customer isn't caught, and `delivered` isn't emitted.

### 4. Grab and boxes (implementer) [after: 1, 3]
- Files: `entities/elf/elf_grab.gd` (new), `elf.gd`, `elf.tscn` (the node), `elf_reach.gd`, `entities/post_office/package_counter.gd` (placing at a slot), `tests/elf/grab_box_test.gd`, and the tests of what it replaces: `tests/elf/carry_test.gd`, `facing_pick_test.gd`, `tests/packing/counter_bin_test.gd`, `tests/elf/act_test.gd`.
- The Grab columns above except the table: tap and hold, putting in, scooping, the counter, setting down in a free spot, and no more walking pick-ups (gathered lamps still go in the bag until step 7). Both markers.
- Done when: with boxes placed in a test level, every Grab row above works.
- Tests (`tests/elf/grab_box_test.gd`):
  - a tap at a box of 3 gives one item and leaves 2; a hold of `lift_hold_time` gives the box with 3 (fails if the press acts at once, or the tap lifts);
  - after a lift, keeping the button held for another second changes nothing;
  - a tap on an empty box and on a package picks it up on the press;
  - walking over an item and a package for 2 s picks up neither;
  - holding a lamp in front of a box of lamps puts it in; in front of a box of spore jars, it's set down;
  - holding a box of 2 lamps, Grab at a loose lamp scoops it, and at a loose spore jar doesn't;
  - an open box goes on a free counter slot in front, and on the ground when the elf faces away;
  - two boxes set down on the same spot end up at least `set_down_spacing` apart.

### 5. Dump and throw (implementer) [after: 4]
- Files: `entities/elf/elf.gd`, `elf_throw.gd`, `entities/package/package.gd` (landing upright, dumping), `tests/elf/dump_test.gd`, `tests/elf/free_throw_test.gd`.
- Done when: Use dumps a filled box and throws anything else.
- Tests (`tests/elf/dump_test.gd`):
  - Use with a box of 3 leaves 3 loose items in front and an empty box in hand; a second press within `whack_cooldown` doesn't throw it, and one after does;
  - dumped items next to another open box stay on the ground;
  - a thrown log and a thrown empty box each knock over a beetle in the way;
  - a thrown log landing on a waiting customer's lawn emits no `delivered`, and a thrown package of what they ordered does.

### 6. Making and sealing boxes (implementer) [after: 4]
- Files: `entities/post_office/packing_table.gd`, `packing_table.tscn`, `entities/elf/elf_grab.gd`, `elf.gd`, `elf_reach.gd`, `tests/packing/box_table_test.gd`, `tests/packing/table_test.gd`, `big_box_test.gd`, `tests/board/board_test.gd` (its packing part).
- A `GameTest` helper is needed by board tests that pack: `make_open_box(item, count, at) -> Package`. The main session adds it to `tests/test_base.gd` before this step.
- Done when: a log becomes a box, the box takes one item, and sealing sends a package to the counter.
- Tests (`tests/packing/box_table_test.gd`):
  - holding Use at a log for `craft_time` leaves an empty box on the table (fails if it goes to the counter);
  - a box of 3 logs at the empty table puts one log on and leaves 2 in hand;
  - a spore jar at an empty table stays in the hands with a "Needs a box!" popup;
  - with an empty box on the table, a carried box of 3 spore jars puts in one and keeps 2, and a second Grab puts in no more;
  - a carried box with exactly 1 lamp goes on whole, and sealing it gives a lamp package on the counter;
  - an empty box on the table can't be sealed: `pack_time` of holding Use does nothing;
  - a log doesn't go into a box on the table;
  - letting go halfway keeps the ring; two elves take half the time;
  - sealing a fishbowl gives a big box. *Superseded 2026-12-22: a normal one.*

### 7. Gathering into boxes; the bag goes (implementer) [after: 4]
- Files: `common/utils/gathered.gd` (new), `entities/elf/elf_gather.gd`, `elf.gd`, `elf.tscn`, `elf_reach.gd`, `elf_bag.gd` (deleted, with its `.uid`), `entities/package/package.gd` (`gathered` removed), `world/props/fishing_spot/fishing_spot.gd`, `world/props/tree/choppable_tree.gd`, `entities/hazards/pest/pest.gd` (`_drop`; a whack passes the elf on), `systems/day/day.gd` (no bag to clear), `tests/elf/gather_box_test.gd`, `tests/elf/harvest_test.gd`, `tests/props/fishing_test.gd`, `tests/props/tree_test.gd`, `tests/hazards/pest_drop_test.gd`, `pest_drop_spawn_test.gd`, `pest_drop_pickup_test.gd`; delete `tests/elf/bag_test.gd` and `bag_deposit_test.gd`.
- Done when: no code mentions the bag, and all four kinds of gathering follow the one rule.
- Tests (`tests/elf/gather_box_test.gd`):
  - with an empty box beside the spore patch, three harvests fill it with 3 spore jars and none lie on the ground;
  - with no box in range, a harvest leaves a loose spore jar, and harvesting goes on;
  - a same-kind box farther off (but in range) beats a nearer empty one;
  - a full box and a box of lamps in range both refuse a spore jar, which lands on the ground;
  - a box in another elf's arms gets nothing;
  - a whacked beetle's lamp goes in the box, and still there after `drop_lifetime`; one knocked over by a throw lands on the ground;
  - a catch and a chopped log go in too.

### 8. The post office without bins (main session) [after: 6, 7]
- Files: `entities/post_office/post_office.tscn`, `levels/greybox_board/layouts/wild.tscn` (its bin overrides), `entities/post_office/item_bin.gd` and `.tscn` (stored code out), `tests/test_base.gd` and `tests/CLAUDE.md` (`bottomless_bins()` goes; `make_open_box` replaces it), `tests/board/post_office_test.gd`, `board_test.gd`, `tests/layouts/wild_test.gd`, `tests/packing/bin_stock_test.gd`, `counter_bin_test.gd`; delete `tests/packing/stored_bin_test.gd`.
- Reload the scenes in the editor afterwards (`scene_open(..., force_reload=true)` until `reloaded_from_disk: true`).
- Done when: a day can be played from the first log to the last delivery with no bins.
- Tests: the stand has a table, a counter and no `ItemBin`; the spore patch still regrows; and one end-to-end check on the board: from one log and one spore jar, two elves' worth of presses end in a hand-over worth $12.

### 9. Beetles and boxes (implementer) [after: 3]
- Files: `entities/hazards/pest/pest.gd` (`eats_boxes`), `tests/hazards/pest_leaves_boxes_test.gd`, `pest_eat_test.gd`, `pest_patrol_test.gd`, `pest_board_test.gd`, `tests/delivery/pest_score_test.gd` (set `eats_boxes = true` where they test eating).
- Done when: a beetle walks past boxes and still goes for a carrier.
- Tests: a package and a filled open box lie in its cone, outside any safe zone, for longer than `alert_time` plus the walk plus `eat_time`: both are whole and it's still patrolling (with `eats_boxes = true` the same set-up eats the package, which shows the check can fail); an elf carrying an open box is chased and hit, and the box lands loose with its contents.

### 10. Boxes overnight (main session) [after: 8]
- Files: `systems/run/run_state.gd` (`static var boxes: Array[Dictionary]`), `systems/run/box_keeper.gd`, `levels/greybox_board/greybox_board.tscn` (the node), `ui/day_results/day_results.gd` and `systems/run/run_debug_skip.gd` (call `save_boxes()` just before `RunState.advance()`), `tests/run/box_keeper_test.gd`.
- `save_boxes()` records one entry per box: where it stands (position and turn), or its counter slot, or the table. Taken at the reload, not at the bell, because elves can still move things after it. `RunState.start_new_run()` and `reset()` clear the list, which covers new runs and map switches.
- When the board is ready, `BoxKeeper` puts an empty box at each entry. A slot that no longer exists, or a taken spot, falls back to the ground in front of the counter.
- Done when: Tuesday starts with Monday's boxes, empty, in place.
- Tests (`tests/run/box_keeper_test.gd`):
  - save with a filled box on the ground, a package on counter slot 1, a box on the table and one in an elf's arms; reload the level: four empty boxes, the first within 0.1 m of where it was, and one in slot 1;
  - loose items and a log on the table don't come back;
  - a package a customer has caught isn't saved;
  - after `start_new_run()` the board has no boxes (fails if the list isn't cleared).

### 11. Contents bubbles (implementer; the main session adds the node to the board) [after: 4]
- Files: `ui/box_bubbles/box_bubbles.gd`, `tests/ui/box_bubbles_test.gd`. Main session: `levels/greybox_board/greybox_board.tscn`.
- Done when: walking up to a box shows what's in it, and walking away hides it.
- Tests: no bubble with no elf near; one with 3 pictures over a box of 3 in Grab reach; none over an empty box; it follows a carried box; two elves at one box give one bubble.

## Round 2: after the first playtest

Playtest, 2026-12-22: the markers were far too small to see. The box did two jobs that both wanted the tap (carry it out gathering, take things out of it at home), so it was never clear which button did what, and using boxes as bins at home was clunky. User's calls: **the box is only for gathering**, the bins come back, walking into the post office with a box empties it by itself, and an outline replaces the markers, with no labels.

### Rules

**Grab always moves a whole thing; Use always works or throws.** There's no hold-to-lift and no taking one item out of a box.

- **Box:** a tap picks up any box, full or empty, on the press. Gathering into a box nearby, putting a held item in a box in front, and scooping up a loose item that fits stay as they are. *Since 2026-12-22 a carried box takes in loose items near it with no press, in place of the scoop.* Boxes don't go on the table or the counter.
- **Use with anything in the arms throws it.** A box with items in it is thrown whole and lands upright with its contents. Dumping goes.
- **Bins:** four stored bins behind the table: lamp, spore jar, fishbowl, wood. They hold only what was put in them, show their count, and have no limit. Empty-handed Grab takes one item. The wood bin isn't a Grab target: the table uses its wood.
- **Stock resets each morning.** The wood bin starts each day with `start_stock` 3, the others with 0.
- **Auto-deposit,** inside the post office's own rectangle (its `SafeZone` node, 7 by 4 m; *now 7 by 5.6 m, 2026-12-22*):
  - a box carried in, or landing there, empties into the bins of its kind. The box stays in the arms, or where it lies;
  - a loose item carried in goes in its bin, unless the elf took it from a bin or the table and hasn't let go of it since;
  - a loose item lying there goes in its bin, so setting one down puts it back.
  - The bin counts it at once; a copy arcs over to the bin for show. Anything with no stored bin of its kind stays as it is.
- **Packing:** Grab puts a packable item on the empty table, and takes it back. Holding Use for `pack_time` seals it and takes **one wood** from the wood bin when it finishes. With no wood, a Use press pops "Needs wood!" and nothing fills.
- **Making a box:** holding Use at the empty table for `craft_time` takes one wood and puts an empty box in the arms of the elf who finished it. With no wood: "Needs wood!".
- Finishing either one needs a new press before the table does anything more, for every elf holding, so sealing never runs on into making a box.
- **The counter takes packages only.**
- **Mornings:** open boxes stay where they were left, empty. Then there are at least as many boxes as elves: any missing ones stand on the ground at the front of the post office. That covers Monday too. *Superseded 2026-12-22: no boxes are given out.* Unsold packages are gone, like loose items.
- An open box that's lost or drained comes back to the ground in front of the counter, with what's in it.

**Outline:** what Grab or Use is for gets a thick outline in the elf's colour, the same for both buttons, with a thin dark edge. With two elves at one thing, both colours show, one round the other. It shows through elves standing in front. What a package would be handed to (the customer) is outlined too. The cone and the diamond go.

### Steps

| Step | Files | Tests |
|---|---|---|
| 12. Bins and auto-deposit | `item_bin.gd`/`.tscn` (stored code back), `common/components/deposit_zone.gd`, `post_office.tscn` | `deposit_zone_test`: a carried box of 3 empties and stays in the arms; also one picked up inside, and one that lands there; not in the village's safe zone; not into the spore patch; an item from a bin stays in the hands, one from outside goes in; a set-down item goes back |
| 13. The table works with wood | `packing_table.gd`, `elf.gd`, `elf_reach.gd`, `elf_grab.gd` | `wood_table_test`: sealing takes one wood on finishing, not before; none and it pops "Needs wood!"; an empty table makes a box into the arms; two elves holding through a seal don't make a box; letting go keeps the ring |
| 14. One-tap boxes | `elf_grab.gd`, `elf_reach.gd`, `elf_throw.gd`, `elf.gd`, `package_counter.gd` | `grab_box_test`: a tap lifts a box of 3 whole on the press; Use throws it whole; a box never goes on the counter or table |
| 15. Starting boxes | `box_keeper.gd` | `box_keeper_test`: Monday has one per elf; a box left in the woods is still there, plus one; five stay five; an unsold package is gone. *Superseded 2026-12-22: no starting boxes, so Monday has none.* |
| 16. Outlines | `common/utils/outline_mesh.gd`, `entities/elf/elf_outline.gd`, `elf_reach.gd`, `box_bubbles.gd` | `outline_test`: follows Grab's and Use's targets, hides with none, survives its target being freed, two elves show two widths; looked at in the web renderer |
| 17. The whole loop | `box_loop_test` | from a starting box: gather, walk in, seal with one wood, hand over for $12, by presses only |

## Out of scope / open questions

- **Recipes:** several ingredients in one box, ticking them off on the order tickets, and undoing a mixed box: step 4 of the plan. So are box types.
- **Throwing boxes to a teammate** and carrying a stack: step 5 of the plan.
- **Hearts and enemy health:** step 3 of the plan. Until then a beetle only knocks things out of your hands.
- Wood: is the cost right? A package takes one wood, and so does an extra box. Monday has 10 customers and starts with 3 wood, so at least 7 logs.
- Round 2 questions (for the first hand playtest):
  - Does holding Use at the empty table at the start waste wood by accident?
  - Is 3 starting wood right?
  - Is the outline alone enough to tell which button does what?
  - Is the empty table's constant outline distracting?

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Two buttons | main session | - | the "both buttons at once" check couldn't fail at first: now done at a counter box. Not in the file list: `day_results.gd` (either button plays on). Until step 4 there's one target marker (Use's target first), and until step 5 Use does nothing with an unpacked item |
| 2. Two buttons on the phone | godot-implementer | 65k / 9 | none |
| 3. The open box | godot-implementer | 158k / 24 | none; stamps sit on the long flaps, folded over the sides, so the camera sees them |
| 9. Beetles and boxes | godot-implementer | 108k / 14 | none |
| 4. Grab and boxes | godot-implementer | 240k / 33 | stale comments; `make_open_box` added to `GameTest` |
| 5. Dump and throw | godot-implementer | 122k / 15 | none |
| 6. Making and sealing boxes | godot-implementer | 159k / 24 | stale docs in `delivery_item.gd` |
| 11. Contents bubbles | godot-implementer | 96k / 16 | bubble overlapped the markers over the table |
| 10. Boxes overnight | main session | - | built before step 8: nothing in it needed the bins gone. A box a raider was running off with comes back to the counter |
| 7. Gathering into boxes | godot-implementer | 227k / 33 | none; its free-spot search is close to `ElfGrab`'s, left as two |
| 8. The post office without bins | main session | - | plain `ItemBin`s that a press takes from still work (tests use them), but nothing on the board is one |
| 12. Bins and auto-deposit | godot-implementer | 176k / 22 | none |
| 13, 14, 15 and 17. The table with wood, one-tap boxes, starting boxes, the whole loop | godot-implementer | 334k / 40 | items from the table skipped boxes; a reference loop between PackingTable and Elf crashed Godot on quit |
| 16. Outlines | main session | - | - |
