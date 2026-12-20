# Spec: gather prototype (the Wild layout)
Status: built (2026-12-19). Branch: `feature/gather-prototype`, started from `main` once the architecture cleanup is merged.

## Goal

A first, small test of the new direction: less work inside the post office, more reason to go out, and fighting as a choice. On a new **Wild** layout, the creek splits the board. The village side (post office, two homes) is safe. The far side is the wild, where beetles live.

The prototype has two parts, with a playtest after each.

**Part 1: spores come from the wild.** The post office has no spore bin. Spores grow in a **spore patch** on the wild side: it holds 3 and regrows one every 10 s. An elf fetches one and carries it back across the creek past the beetles to pack it. The question: does one player go out while the other stays in?

**Part 2: a deliberate whack, and beetles drop lamps.** Walking into a beetle no longer knocks it over. Instead, an empty-handed press **whacks** whatever beetle or raider is in front, with a wide, forgiving reach and a little hop. A beetle knocked over by an elf (a whack or a thrown box) **drops a lamp** and scurries off the board, and a new one comes later. The post office has no lamp bin either. The question: does choosing to fight feel better than being harassed, and is it worth it?

Of the three items, the fishbowl still comes from its bin, spores are gathered, and lamps come from fighting.

Out of this prototype: customers without houses, a second action button, materials as currency, and between-day choices (see the end).

Design refs: the direction agreed on 2026-12-19 (Stardew-style split: one player in, one out; gathering; optional combat with drops; two buttons at most; every system shallow and working alike). `docs/design/gameplay.md` (jobs), `docs/design/cast.md` (troublemakers, "easy to hit", "always telegraph").

**Names.** This is written for the code after the architecture cleanup (`docs/project/specs/architecture_cleanup.md`): `Thief` (was `BoardThief`, group `thieves`), `Hazard` (the base of `Pest` and `Thief`, with `is_active()` and `knock_down(direction, by_throw)`), `Run`, `Deliveries`, `Home`, and the elf's pieces (`ElfReach`, `ElfHandOver`, `ElfThrow`). If a name differs when this is built, use the class that has that role.

## Rules

Every number is a starting value to tune in play.

### Part 1

**Item bins that switch off and run out** (`ItemBin`)
- `@export var active := true`. An inactive bin is hidden, its body collides with nothing, it isn't in group `item_bins`, and `take()` returns null. A layout switches off a post office bin by overriding this on its `PostOffice` instance's child.
- `@export var max_stock := -1`. -1 is bottomless, as now. 0 or more: the bin holds that many, starts full, `take()` takes one, and with none left `take()` returns null.
- `@export var regrow_time := 10.0` (s). Below `max_stock`, one comes back every `regrow_time`. The clock starts when it drops below full, and doesn't run while full.
- `can_take() -> bool`: active, has an item, and bottomless or has one left. An elf's press only considers bins that `can_take()`, so an empty patch never wins the facing-first pick or shows the target marker.
- `stock() -> int` (-1 when bottomless).
- **Stock display:** if the bin has a child node `Stock`, its first `stock()` children are visible and the rest hidden. A bottomless bin leaves them all visible.
- `@export var show_model := true`. False hides the item model on top (the patch shows its caps instead).
- `signal stock_changed(stock: int)`.

**The spore patch** (`world/props/spore_patch/spore_patch.tscn`)
- An `ItemBin` with `item` = the spore jar, `max_stock = 3`, `regrow_time = 10.0`, `show_model = false`.
- Greybox look: a low mound (about 1.2 m across, 0.2 m tall, mossy green) with a `Stock` node holding 3 mushroom caps (the spore jar's colour), so you can see how many are left.
- Its body is about the mound's size, so elves walk round it and pick from it like a bin.
- Bright colours, not dark: dark is for enemies.

**The Wild layout** (`levels/greybox_board/layouts/wild.tscn`, `id = "wild"`, `display_name = "Wild"`)
- A copy of Split: the creek across the middle and the one bridge at x = -4.
- **Homes:** Home1 and Home3 on the village side, and Home2 and Home4 in the wild's corners. Home5 (front middle) goes, and the spore patch stands about where it was, clear of the front edge and of the other homes' yards.
- **Post office:** its `SporeJarBin` has `active = false`. Lamp and fishbowl bins stay in Part 1.
- **Items:** the same three (lamp, spore jar, fishbowl).
- **The village is safe:** a `SafeZone` covers the whole board behind the creek, from the back edge to the creek's middle line, from side to side. Pests never step into a safe zone and lose track of anything inside one, so beetles stay in the wild and stop chasing at the creek. The raider ignores safe zones, as now.
- **Beetles:** three two-point beats, all in the wild (4–7 m each, outside yards with a 0.5 m margin). One passes in front of the patch, so the patch is guarded. `pest_edges` stay at the wild side's edges, away from the village.
- **Run plan:** Split's (`data/run/layouts/split_week.tres`) for now.
- **Order:** first in the board's layout list, so it's the default. A saved choice of another layout still wins; hold N (or D-pad right) to switch.

### Part 2

**The whack** (`Elf`)
- An **empty-handed press** whacks. It replaces the walk-into knock-over: walking into a beetle or the raider does nothing now, and `knock_range`, `_update_knocks()` and `knock_loose_grace` go.
- **Target:** the nearest active `Hazard` (groups `pests` and `thieves`) within `@export whack_range = 1.5` (m, flat) and inside `@export whack_cone_degrees = 140.0` (full width) around the way the elf faces.
- **Priority:** a target to whack beats anything to pick up or pack (bin, patch, counter, table, loose box). The target marker shows over the beetle or raider when a press would whack it (`action_target()` returns it).
- **What it does:** `knock()` on the target (knocks it over away from the elf, `by_throw = false`, and leans into it), so the score is the same as today ("Shoo!" +10 for a beetle; the raider's as now).
- **Swing:** every whack, and a press with nothing to whack or pick up, is a visible swing: the elf leans forward (`_lean`) and hops about `@export whack_hop = 0.3` (m) forward over about 0.1 s, blocked by walls like normal walking.
- **Cooldown:** `@export whack_cooldown = 0.4` (s) after any swing, during which a press can't whack or swing again. Picking up and packing still work (changed while building: blocking every press broke a quick pick-up right after a miss).
- **Carrying:** a press never whacks. A carrier fights by throwing the box (a thrown box still bonks beetles and the raider) or by setting it down. A beetle's touch or lunge still knocks a carried box loose.
- **Phone:** nothing new: the touch action button is the same press.

**Beetles drop lamps and flee** (`Pest`)
- `@export var drop_item: DeliveryItem` (null: none, as today). `@export var drop_lifetime := 20.0` (s). `@export var flee_speed := 3.5` (m/s).
- With a `drop_item`, a beetle **knocked over by an elf** (a whack, or a thrown box: any `knock_down`) drops one unpacked item of it. It's tossed out of the beetle to land loose about 1 m away (away from the elf), lies there for `drop_lifetime` and then shrinks away as packages do, unless someone picks it up. Picking it up (by a press, or by walking over it) works like any loose unpacked item.
- Then, after `fall_time` plus a short beat (0.5 s) on its back, it gets up and **flees**: it walks to its nearest edge at `flee_speed` (the day-end `leave()`, faster) and is freed. It can't be whacked, bonked or lunge while fleeing.
- With no `drop_item`, nothing changes: it lies down for `down_time` and comes back (Split and Open).
- The `PestSpawner` already tops up to the day's maximum after a beetle is gone (one every `spawn_interval`, 6 s), so a fled beetle is replaced.
- Unpacked items aren't eaten (as now), so a dropped lamp is safe from beetles but can be knocked out of a carrier's arms.
- Making the item: the same code as `ItemBin.take()`. Share it as `static func ItemBin.make_item(item: DeliveryItem, scene: PackedScene, lifetime: float) -> Package`.

**The layout passes the drop on**
- `BoardLayout`: `@export var pest_drop: DeliveryItem` (null by default).
- `LayoutLoader._apply` sets `PestSpawner.drop_item` from it, and `PestSpawner` sets `drop_item` on each beetle it sends.
- Wild: `pest_drop` = the lamp, and the post office's `LampBin` has `active = false`. Only the fishbowl bin is left in the post office.

## Where it fits

- `entities/post_office/item_bin.gd`, `item_bin.tscn`: `active`, `max_stock`, `regrow_time`, `show_model`, `can_take()`, `stock()`, `stock_changed`, the `Stock` display, `make_item()`.
- `world/props/spore_patch/spore_patch.tscn` (no script: it uses `item_bin.gd`).
- The elf's bin lookup (`ElfReach` after the cleanup; `_bin_in_reach` or similar before) skips bins that can't `can_take()`.
- `levels/greybox_board/layouts/wild.tscn`, `levels/greybox_board/greybox_board.tscn` (`LayoutLoader.layouts`, Wild first).
- `entities/elf/elf.gd` (the press dispatch, the whack and its exports, removing the walk-into knock), `entities/elf/elf_reach.gd` (whack target in the facing-first pick and the marker).
- `entities/hazards/pest/pest.gd` (`drop_item`, `drop_lifetime`, `flee_speed`, the drop and the flee).
- `systems/pests/pest_spawner.gd` (`drop_item`, passed to each beetle).
- `systems/board_layout/board_layout.gd` (`pest_drop`), `layout_loader.gd` (passes it on).
- Uses as-is: `SafeZone` / `SafeZones`, `Hazard.knock_down`, `Pest.leave()`, `Deliveries` scoring, the target marker, `Package` lifetime and shrink.

## Steps

### Part 1: spores from the wild

### 1. Bins that switch off and run out (implementer) [after: -]
- Files: `entities/post_office/item_bin.gd`, `item_bin.tscn` (if needed), the elf's bin lookup (`entities/elf/elf_reach.gd` or `elf.gd`), new `world/props/spore_patch/spore_patch.tscn`, new `tests/packing/bin_stock_test.gd`.
- Done when: a bin with `max_stock = 3` gives three items, then nothing, then one more after `regrow_time`; an inactive bin can't be taken from and isn't in `item_bins`; the patch's caps show its stock; an elf facing an empty patch with a bottomless bin behind it takes from the bin.
- Tests (`bin_stock_test.gd`; a bin or the patch placed in the board with `disable_pests()`):
  - **Stock:** three `take()`s return items, the fourth returns null, and `stock()` goes 3, 2, 1, 0. Fails if the stock doesn't count down.
  - **Regrow:** after emptying it, `stock()` is 0 just before `regrow_time` and 1 just after (wait with `wait_seconds`); it stops at `max_stock`.
  - **Bottomless:** a bin with the default `max_stock` gives 10 items in a row.
  - **Inactive:** `active = false` gives null from `take()`, `can_take()` false, not in group `item_bins`, hidden.
  - **Caps:** the patch shows 3 visible caps full, 1 after two takes.
  - **Elf skips empty:** an empty-handed elf facing an empty patch, with a bottomless bin within reach behind it, presses and is carrying the bin's item. Fails if empty bins still win the pick.
  - Existing bin tests (`tests/packing/`, `tests/elf/facing_pick_test.gd`) still pass.

### 2. The Wild layout (main session) [after: 1]
- Files: new `levels/greybox_board/layouts/wild.tscn`, `levels/greybox_board/greybox_board.tscn` (layout list), `tests/layouts/layouts_test.gd` and `tests/hazards/pest_board_test.gd` if they list layouts by name, new `tests/layouts/wild_test.gd`.
- Done when: Wild is the first layout; the post office has no active spore bin; the patch is in the wild; beetles patrol only the wild and never cross the creek; a full day can be played.
- Tests (`wild_test.gd`):
  - **No spore bin:** with Wild loaded, no active `ItemBin` in `item_bins` has the spore jar item except the patch, and the patch is on the far side of the creek (z greater than the creek's).
  - **Village is safe:** every point of the village side (a grid over it) is inside `SafeZones.contains`, and every beat point and pest edge isn't (0.5 m margin).
  - **Beetles stay out:** start the day, spawn a customer, put a carrying elf just across the bridge on the village side near a beetle; over 5 s no beetle ends a frame on the village side.
  - **Homes:** four homes (two on each side of the creek), and none where Home5 was.
  - The board test's checks on routes (inside the board, outside safe zones) cover Wild too.
- Pause here: playtest Part 1.

### Part 2: the whack, and lamps from beetles

### 3. The whack (implementer) [after: 2]
- Files: `entities/elf/elf.gd`, `entities/elf/elf_reach.gd`, `tests/hazards/pest_lunge_test.gd`, `pest_eat_test.gd`, `thief_stop_test.gd` (was `board_thief_stop_test.gd`), any other test that relies on walking into a beetle or raider, new `tests/elf/whack_test.gd`.
- Done when: walking into a beetle or the raider does nothing; an empty-handed press whacks one in front within `whack_range` and the cone; the whack beats picking up; a press with nothing in reach swings; the cooldown holds; a carrier's press never whacks.
- Tests (`whack_test.gd`, in the board with spawners off and a beetle or raider placed by hand):
  - **Walk-into gone:** an empty-handed elf walking into a beetle it faces for 1 s leaves it active.
  - **Whack:** an empty-handed elf facing a beetle at 1.3 m presses, and the beetle is DOWN; "pest" is scored. The same for the raider.
  - **Out of reach or cone:** a beetle at 1.8 m in front, or 1.0 m directly behind, isn't knocked over by a press.
  - **Priority:** with a beetle and a bin both in reach in front, the press knocks the beetle over and the elf stays empty-handed; `action_target()` is the beetle beforehand.
  - **Swing:** a press with nothing in reach moves the elf forward about `whack_hop` (±0.15 m) with no input.
  - **Cooldown:** a second press within `whack_cooldown` on a beetle that's up again (or a second beetle) does nothing; after it, it works.
  - **Carrying:** a carrier facing a beetle at 1 m presses: the beetle isn't knocked over (the press throws or starts a hold as before).
  - Update the old walk-into checks in the pest and thief tests to press instead; keep every other check. Read ranges from the node.

### 4. Beetles drop items and flee (implementer) [after: 3]
- Files: `entities/hazards/pest/pest.gd`, `entities/post_office/item_bin.gd` (`make_item`), `systems/pests/pest_spawner.gd`, `systems/board_layout/board_layout.gd`, `systems/board_layout/layout_loader.gd`, new `tests/hazards/pest_drop_test.gd`.
- Done when: a beetle with a `drop_item` knocked over by a whack or a thrown box drops one loose unpacked item and then flees off the board; without one it behaves as today; the spawner passes its `drop_item` on and tops up after a beetle flees; a layout's `pest_drop` reaches the spawner.
- Tests (`pest_drop_test.gd`):
  - **Drop on whack:** a beetle with `drop_item` = the lamp, whacked: within 1 s there's one loose unpacked lamp within 2 m of it. Fails if none or more than one.
  - **Drop on throw:** the same with a thrown box (point blank, as `pest_eat_test` does).
  - **Flees:** after the knock it's LEAVING within `fall_time` + 1 s, moves at about `flee_speed`, and is freed at an edge; it can't be whacked meanwhile.
  - **No drop item:** a beetle without one, whacked, drops nothing and is active again after `down_time`.
  - **Drop vanishes:** a dropped lamp nobody touches is gone after `drop_lifetime` (+ a little).
  - **Pick up:** an elf walking over the dropped lamp carries it, and can put it on the packing table.
  - **Spawner:** a spawner with `drop_item` set gives it to each beetle it sends; after one flees and is freed, a new one comes within `spawn_interval` + 1 s.
  - **Layout:** a test layout with `pest_drop` set gives the spawner that item after `LayoutLoader` applies it.

### 5. Wild without the lamp bin (main session) [after: 4]
- Files: `levels/greybox_board/layouts/wild.tscn` (`pest_drop` = lamp; the post office's `LampBin` `active = false`), `tests/layouts/wild_test.gd`.
- Done when: in Wild the only post office bin is the fishbowl's, and beetles drop lamps.
- Tests (`wild_test.gd`): no active lamp bin in Wild; the spawner's `drop_item` is the lamp; Split and Open still have all three bins and no `pest_drop`.
- Pause here: playtest Part 2.

### 6. Docs (docs-keeper) [after: 5]
- `docs/built/mechanics.md` (Wild layout, the patch and bin stock, the whack replacing the walk-into knock-over, drops and fleeing), `docs/project/decisions.md` (the direction and each decision above, user's calls of 2026-12-19), `docs/project/roadmap.md`, `docs/project/ideas.md` (the parked items below), README status. `docs/design/` is the user's and isn't edited.

## Out of scope / open questions

- **Customers without houses** (stand around the map; throw it near them or hand it over), with no mailboxes, yards or delivery tiers. Its own spec, after this prototype.
- **A second action button** (Hands and Use). Whether the whack moves to its own button depends on Part 2.
- **Materials as the only currency**, and what dropped and gathered things are spent on between days. Not decided.
- Gathering by whacking (the patch is a press for now).
- Several hits to knock a beetle over; beetles that go after customers or elves.
- Whether the raider should also flee and drop something.
- Patience for longer fetch trips, and a Wild run plan of its own: tune after the playtest.
- Phone controls get nothing new; a second button would need a second touch area.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Bins that switch off and run out | godot-implementer | 63k / 22 | none (patch collider made 0.6 m tall so elves walk round it; regrow keeps running while a bin is off) |
| 2. Wild layout | main session | - | Wild first made every board test load it: GameTest now sets `LayoutLoader.start_id = "split"`; layouts, post office and safe zone tests allow 4 homes, an off bin and a safe village |
| 3. The whack | godot-implementer | 137k / 37 | cooldown blocks only whacks and swings, not picking up (carry_test pressed twice quickly); comments rewrapped; also updated `stolen_test` |
| 4. Beetles drop items and flee | godot-implementer | 132k / 37 | none (comment rewrap); tests split in three files; toss distance and flee beat are constants |
| 5. Wild without the lamp bin | main session | - | layouts test counts a layout's pest drop as covering its item |
| 6. Docs | docs-keeper | 173k / 54 | code comments and README line 19 fixed by hand; the cooldown let a beetle in reach block a pickup, against the spec, so `_handle_act` now falls through to picking up (no new test); Wild's post office got `[editable path="PostOffice"]`, since editor saves were dropping the bin overrides; roadmap marks both parts playtested |
