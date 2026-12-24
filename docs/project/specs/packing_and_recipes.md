# Spec: packing by hand and recipes
Status: built, waiting for the user's playtest. Branch: `feature/packing-recipes`, cut from `main`.

## Goal

The first two parts of [step 4 of the plan ahead](../roadmap.md#4-recipes-and-box-types). The fancy box is a later round.

Today a box is a backpack that fills itself, and packing makes a second box at the table. After this there is one kind of box, and it's where you build an order. You decide what goes in, and you can seal it anywhere.

- Catch a fish, put it in a box on the bank, seal the box there and carry it straight to the customer.
- Or bring the fish home, set it on the shelf, and put a box down on it: the fish goes in the box.
- One player packs while the other sorts the shelf and delivers.
- Some customers want a **recipe**, made of two items in one box: a **Glowing Tank** (fishbowl + lamp) or a **Mushroom Log** (spore jar + log).

Design refs: [gameplay](../../design/gameplay.md), [visual style](../../design/visual-style.md), [mechanics](../../built/mechanics.md#the-post-office), [decisions](../decisions.md).

### Asked for by the user (2026-12-23)
- Boxes stop pulling things in. Only what a player puts in goes in.
- Use on a carried box with something in it tips it out.
- Boxes seal anywhere, faster at the table and the shelf than on the ground.
- Sealed packages don't go to the shelf by themselves. The shelf is storage that players use, for items, boxes and packages.
- A box put down on an item at the table or shelf takes that item in ("plating").
- Nothing is taken out of an elf's hands at the post office. Only what's dropped, thrown or tipped out there goes to the bins.
- A few set recipes, each with its own picture, starting on Monday. What goes in one shows on the order ticket and on a board at the post office.
- The bubble over a box gets a tick when it matches an order.
- A box that makes nothing won't seal, and a package can't be reopened.
- Overnight, only empty boxes stay, and one left on the shelf comes back on the shelf.

### Changes to earlier decisions, to approve with this spec
- **A carried box no longer fills itself,** and gathered things no longer hop into a box nearby. They land on the ground (both from 2026-12-22).
- **Walking into the post office no longer empties a box or your hands** (2026-12-22).
- **A box with something in it can't be thrown,** so it's no longer a weapon. Items, packages and empty boxes still are.
- **Wood pays for the box, not the sealing.** Making a box costs 1 wood and sealing is free. A package still costs 1 wood in all, but a Mushroom Log uses 2, since a log goes in it.
- **A new box appears on the table,** not in the elf's arms, and **a sealed package stays where it was sealed.**
- **Any item, box or package can stand on the table or the shelf,** logs too. Until now the table took only packable items and the shelf only packages.
- **Grab takes logs out of the wood bin,** which it couldn't.
- **The raider may find less to steal.** It only takes packages from the shelf, and until now every package went there. Now one can go straight from the table or the field to its customer.
- **A box can hold different kinds anywhere,** and the box's bubble gets the tick, not the order ticket (the roadmap said the ticket).

## Rules

All numbers are starting values.

### Words used here
- **Slot:** one place to stand something: the table has one, the shelf has five.
- **Product:** what a box's contents make. One lamp, spore jar or fishbowl makes itself. Exactly a recipe's ingredients, in any order, make that recipe. Anything else, a lone log too, makes nothing.

### Grab

| Hands | In front of | Grab |
|---|---|---|
| Empty | Anything on a slot or the ground | Take it, whole |
| Empty | A bin, the wood bin too | Take one item out |
| Item | An open box with room, on a slot or the ground | Put it in |
| Item, box or package | An empty slot | Stand it there |
| Open box with room | A slot with an item on it | The item goes in the box, and the box stands on the slot |
| Anything | None of these | Set it down on the ground |

- Holding something, only what's in front counts, nearest first, as today. A package's customer still comes before any slot.
- **Plating is for slots only.** On the ground, a box set down beside an item doesn't take it in.
- A box that's full, or an item facing a slot that's taken by an item or a package, can't go there. It's set down on the ground.
- **Superseded 2026-12-23 (playtest):** a hand-over is now one press of Grab from 2.0 m, with no hold (it was a 2.5 s hold from 1.3 m). A package set down with Grab within 2.0 m of the customer it's for is a lawn delivery, which reverses the rule that setting a package down isn't a delivery. See [decisions](../decisions.md).
- Items from a bin follow the same rules as any other item. `Elf.carries_from_stock` is deleted.

### Use

- **Holding an open box with something in it:** tip it out. Everything lands loose on the ground ahead, by the same free-spot rule as gathered things (`Gathered.drop`), and the empty box stays in the arms. That rule must skip the box in the arms, which still counts as lying loose, or it pushes the items off to one side.
- **Holding anything else:** throw it, as today. An empty box is thrown.
- **Empty-handed,** in this order:
  1. Whack an enemy in reach.
  2. The best of these in reach, in front first, then nearest: a tree to chop, something to harvest or fish at, a box that makes a product, a table where a box can be made.
  3. An open box in reach whose contents make nothing: it shakes, and nothing else happens. An empty box isn't counted.
  4. Swing.
- So at the pond, face the box to seal it and face the water to fish. While an elf is fishing, every Use still goes to the fishing.

### Sealing
- Hold Use at a box that makes a product. A ring fills over the box, and the box becomes a package of that product where it stands. It's free.
- `Package.field_seal_time = 2.5` (s) on the ground, inside the post office too. `ItemSlots.seal_time = 1.0` (s) on the table or shelf.
- Each extra elf holding adds the same rate again. Letting go pauses it and keeps the progress. Picking the box up, or changing what's in it, loses it.
- A finished job needs a new press from every elf, as today. Being hit stops the hold (`stop_work`).
- Sealing a recipe pops its name over the package, in its colour ("Glowing Tank!"). Single items pop nothing.

### Making a box
- Hold Use at the table when it's empty or has a loose item on it, for `PackingTable.craft_time = 1.0` (s, was 1.5). It takes 1 wood from the wood bin.
- The new open box stands on the table. If an item was there, the box is made around it.
- With no wood, "Needs wood!" pops up, as today. The table does nothing for Use while a package or an empty box is on it.

| On the table | Use |
|---|---|
| Nothing | Make a box |
| An item | Make a box around it |
| An empty box | Nothing |
| A box with a product in it | Seal it |
| A box that makes nothing | It shakes |
| A package | Nothing |

### Post office
- **To the bins:** loose items lying in the post office's zone go to their bins, whether they were set down, thrown or tipped out. Nothing in an elf's arms, in any box or on a slot does.
- **Throwing an item at a box** still works outside the post office, on the ground and in a teammate's arms, but only within `Package.box_pull_range = 0.8` (m, was 1.5). Inside the post office's zone a thrown item always goes to its bin.
- **Shelf:** `slot_count = 5` (was 3), `slot_spacing = 0.9` (m, was 1.05).
- **Lost and drained packages** still come back to a free shelf slot. Open boxes still come back to the ground in front of it.
- **The raider** still takes only sealed packages, and only from the shelf. One on the table is safe.

### Overnight
- Every open box comes back empty where it was left, and one on a slot comes back on that slot. Items and packages are gone, wherever they were.

### Recipes and orders

| Recipe | Made of | Pays |
|---|---|---|
| Glowing Tank | fishbowl + lamp | $20 handed over, $18 thrown |
| Mushroom Log | spore jar + log | $20 handed over, $18 thrown |

- The extra $8 is `DeliveryItem.pay_bonus`: 0 on single items, 8 on recipes. The popup shows the full amount.
- How many of each wave's orders are recipes is set per day (`DayPlan.recipe_counts`, paired with `wave_sizes`):

| Day | Customers per wave | Recipes per wave | Recipes |
|---|---|---|---|
| Monday | 2, 3, 3, 2 | 0, 0, 1, 1 | 2 of 10 |
| Tuesday | 2, 3, 3, 3 | 0, 1, 1, 1 | 3 of 11 |
| Wednesday | 3, 3, 3, 3 | 0, 1, 2, 1 | 4 of 12 |
| Thursday | 3, 4, 3, 3 | 1, 1, 2, 1 | 5 of 13 |
| Friday | 3, 4, 4, 3 | 1, 2, 2, 2 | 7 of 14 |

- Which orders in the wave, and which recipe, are picked at random from the day's seed.
- The number of customers and the length of the day don't change. If days become too hard to finish, change these first.

### What the screen says
- **Box bubble:** it shows the items in the box. Once they make a recipe, it shows the recipe's picture instead. If a waiting customer or a NEXT order wants what's in it, the bubble turns green with a tick. Packages get the tick too.
- **Recipe tickets** have a paper tab under the card with the two ingredients' stickers. On a NEXT ticket the word NEXT goes under the tab. Single-item tickets don't change.
- **Customers' bubbles** show the recipe's picture alone.

## Look

- **Glowing Tank:** a chunky rectangular tank with a rough wooden rim and base, the orange fish inside and a warm lit lamp glowing in the middle. A box shape, so it's never mistaken for the round fishbowl. Colour: navy, about (0.2, 0.24, 0.5).
- **Mushroom Log:** a short fat log lying down, with three big spotted mushrooms growing out of its top in different sizes. The mushrooms set it apart from a plain log from above. Colour: pink, about (0.95, 0.5, 0.66).
- Both colours stay clear of the items (amber, yellow-green, teal, brown), the roofs (red, yellow, green, purple) and the hats (orange, blue).
- **Recipe board:** a crooked plank board on two posts at the post office, with a row per recipe: its sticker, then its two ingredients' stickers. Stickers at least 0.5 m across, so they read on the TV.
- **Slot highlight:** a free slot is outlined by itself, not the whole shelf. Each slot's worn patch becomes its own mesh to outline.
- **Shake:** the box rocks side to side for 0.3 s.
- Placeholders: until step 10, recipes use their first ingredient's model.
- No new sounds. Sealing, putting in and tipping out use today's.

## Where it fits

- **`entities/items/delivery_item.gd`:** `@export var ingredients: Array[DeliveryItem]` (empty for a single item) and `@export var pay_bonus := 0`. A recipe is a `DeliveryItem`, so `Character.wanted_item`, `DeliveryRules.same_item`, stickers, bubbles, tickets and `PackageLook` work with it as they are.
- **`entities/items/recipe_book.gd`** (`class_name RecipeBook extends Resource`) and **`data/items/recipe_book.tres`**: `@export var recipes: Array[DeliveryItem]`, and `static func product_of(contents: Array[DeliveryItem]) -> DeliveryItem`. This is the only place that decides what a box makes. Load the `.tres` when first asked, not with `preload`, so scripts and resources don't load each other in a circle.
- **`entities/package/package.gd`:** `seal()` also works on an open box with a product: `item` becomes the product. Don't do it by setting `packed` or `open`, which keep only the first item in the box. The box also holds its own sealing: `work_seal(delta, seconds)`, `seal_progress()`, `seal_job()` and its `ProgressRing`, so the table, shelf and ground share one copy. Build the ring on the first seal, as `_make_health_bar` does, not on every package.
- **`entities/post_office/item_slots.gd`** (`class_name ItemSlots extends Node3D`, group `item_slots`): the shared base of `PackageCounter` and `PackingTable`. It has the slots, `can_place(thing, i)`, `place(thing, i)`, `plate(box, i)`, `take(thing)`, `things()`, `slot_node(i)` (what to outline when it's free) and `seal_time`. Freezing and unfreezing what stands there, now written twice, moves here.
  - `PackageCounter` keeps its public functions, since the raider, the creek, `LostPackages` and `WalkDistances` use them. `add_package` and `return_package` still refuse open boxes.
  - `PackingTable` keeps `craft_time`, `wood()` and making boxes. The log stays not `packable`: `wood()` finds the wood bin by that.
- **`entities/elf/elf_pack.gd`** (`class_name ElfPack`, node `Pack` on the elf): the Use hold for making and sealing, moved out of `elf.gd` (`_update_packing`). `Package` and `ItemSlots` must not refer to `Elf`: that makes Godot crash on quitting (see `PackingTable.work`).
- **`entities/elf/elf_reach.gd`:** `put_target()` returns the box or item on a slot, or a free slot's `slot_node`, never the whole shelf, so the outline and the bubble show the right thing. `use_target()` follows the order under [Use](#use).
- **`common/components/deposit_zone.gd`:** loose items only. **`common/utils/gathered.gd`:** always `drop()`. `box_for`, `Elf.box_catch_range` and `ElfGrab.sweep` are deleted.
- **`systems/delivery/customer_spawner.gd`:** `recipe_counts`. Every order still takes its roll from today's generator. A second generator, seeded from the day, then swaps some for recipes, so other seeded rolls don't move. Which wave an order belongs to comes from its number in the day, not from the wave that's out when it's queued, since orders are queued ahead and customers can be held over. A missing `recipe_counts` entry is 0: tests set `wave_sizes` alone.
- **`systems/delivery/deliveries.gd`:** the bonus has to reach both the money and the popup, which each read `points` today.

## Steps

Every step leaves the whole suite passing, so each one rewrites the old tests named in it.

### 1. Recipes and what a box makes (implementer) [after: -]
- Files: `entities/items/delivery_item.gd`, `entities/items/recipe_book.gd`, `data/items/recipe_book.tres`, `data/items/glowing_tank.tres`, `data/items/mushroom_log.tres` (placeholder models), `entities/package/package.gd`.
- Done when: a box holding a fishbowl and a lamp seals into a Glowing Tank package.
- Tests: `tests/packing/recipes_test.gd`: both recipes in either order; one single item; a lone log, a fish with two logs, two fish and an empty box make nothing and don't seal; the sealed package's `item` is the recipe, not its first ingredient (fails if sealing goes through `packed`).

### 2. Shared slots (implementer) [after: -]
- Files: `entities/post_office/item_slots.gd`, `package_counter.gd`, `packing_table.gd`, `shelf_model.gd` (a mesh per worn patch).
- Done when: items, boxes and packages can stand on any slot from code, and nothing plays differently yet: `ElfReach.put_target` still offers elves only what it does today.
- Tests: `tests/packing/item_slots_test.gd`: each kind placed and taken, with its collisions and group back; a taken slot refuses; plating puts the item in the box; a full box doesn't plate. `counter_bin_test` still passes unchanged, and `add_package` still refuses an open box.

### 3. Grab: slots and plating (implementer) [after: 2]
- Files: `entities/elf/elf_grab.gd`, `elf_reach.gd`, `elf.gd` (`carries_from_stock` goes), `common/components/deposit_zone.gd` (stops taking things from an elf's arms, which `carries_from_stock` guarded).
- Done when: every row of the Grab table works by button (except the wood bin, in step 6), and one slot is outlined, not the shelf.
- Tests: `tests/elf/grab_slots_test.gd`: a check per row; a box set down beside an item on the ground stays empty; a package in front of its customer still starts the hand-over with a free slot in reach. Rewrites `grab_box_test`, `outline_test`, `table_test`, `wood_table_test`, `deposit_zone_test`, `bin_size_test` and `box_loop_test` where they expect the old rules (the loop sets its full box down in the post office to empty it).
- Until step 4, Use at the table works only when it's empty or has a loose packable item on it, as today. With a log, a box or a package there it does nothing. Otherwise a log could be sealed, or a wood spent on nothing.

### 4. Use: making and sealing (main session) [after: 1, 3]
- Files: `entities/elf/elf_pack.gd`, `elf.tscn` (node `Pack`), `elf.gd`, `elf_reach.gd`, `entities/package/package.gd`, `entities/post_office/packing_table.gd`.
- Done when: the table under [Making a box](#making-a-box) holds, and a box can be sealed on the ground, the shelf and the table.
- Tests: `tests/elf/seal_test.gd`: ground takes `field_seal_time` and a slot `seal_time`; two elves take half as long; letting go keeps progress and picking up loses it; a finished job needs a new press; a hit stops it; beside the fishing spot, facing the box seals and facing the water casts; a box that makes nothing shakes and stays open. Rewrites `wood_table_test`, `table_test`, `two_buttons_test`, `items_test`, `box_loop_test`.
- `elf.tscn` has an uncommitted editor re-save. Ask the user what to do with it before editing.

### 5. Tipping out (implementer) [after: 4]
- Files: `entities/elf/elf_throw.gd`, `elf.gd`.
- Done when: Use with a loaded box empties it onto the ground ahead and the box stays in the arms.
- Tests: `tests/elf/tip_out_test.gd`: three items land ahead of the elf, apart, and none inside something solid; the box is still held and empty; an empty box is thrown; in the post office the items end up in their bins. Rewrites `throw_load_test`.

### 6. Boxes stop pulling things in (implementer, the scene line by the main session) [after: 4, 5]
- Files: `common/utils/gathered.gd`, `common/components/deposit_zone.gd`, `entities/elf/elf_grab.gd`, `elf.gd`, `entities/package/package.gd`, `entities/post_office/post_office.tscn` (`hand_out` on for `WoodBin`).
- After step 5, since tipping out is then the only way to get logs from a box to the wood bin.
- Done when: nothing goes in a box unless a player puts or throws it in, and boxes keep their contents in the post office.
- Tests: rewrites `gather_box_test` (a spore jar, fish, log and lamp land on the ground with an open box in the old range), `throw_into_box_test` (the new range, and a throw inside the post office goes to the bin with a box beside it), `deposit_zone_test` (a box carried in and one lying there keep their items), `post_office_test`, `wild_test`, `fishing_test`, `tree_test`, `box_loop_test`.

### 7. Boxes overnight (implementer) [after: 2]
- Files: `systems/run/box_keeper.gd`, `systems/run/run_state.gd`.
- Done when: a box left on a slot comes back there, empty.
- Tests: `box_keeper_test`: one on the shelf's last slot, one on the table and one on the ground each come back empty in place; an item and a package on the shelf don't.

### 8. Recipe orders and pay (implementer) [after: 1]
- Files: `systems/delivery/customer_spawner.gd`, `systems/run/day_plan.gd`, `run.gd`, `data/run/greybox_week.tres`, `systems/delivery/deliveries.gd`, `ui/customer_icons/customer_icons.gd` (preload the recipes' stickers).
- Done when: each day has the recipe counts above, and a recipe pays $20 or $18.
- Tests: `tests/delivery/recipe_orders_test.gd`: counts per wave for every day; the same seed gives the same orders; the other orders are the ones that seed gave without recipes; a lone fishbowl is refused by a customer who wants a tank; both prices, in the money and the popup.

### 9. Bubble tick and ticket ingredients (implementer) [after: 8]
- Files: `ui/box_bubbles/box_bubbles.gd`, `ui/order_tickets/order_tickets.gd`.
- Done when: a matching box's bubble is green with a tick, and recipe tickets show two ingredients.
- Tests: `box_bubbles_test`: a tick for a waiting order and for a NEXT one, none once that customer is served, the recipe's picture when complete. `order_tickets_test`: a tab only on recipe tickets, and NEXT under it with no overlap.
- Review: a picture at 1152x648, to check the tabs read and cover nothing that matters.

### 10. The two recipe models (main session) [after: 1]
- Files: `entities/items/models/glowing_tank.tscn`, `mushroom_log.tscn`, the two recipe `.tres`.
- Show the user a mock of both, as models and stickers beside today's items, before they go in.
- Done when: both match [Look](#look) from the game's camera, on Forward+ and Compatibility.
- Tests: `items_test`: both models load and fit in a box.

### 11. The shelf and the recipe board (main session) [after: 4, 6, 10]
- Files: `entities/post_office/post_office.tscn`, `recipe_board.gd`, `recipe_board.tscn`.
- Shelf: five slots 0.9 m apart is 4.5 m. Move it to about x 1.5, so the gap to the table is about 1.35 m. At today's place and spacing, five slots would leave 0.68 m for a 0.64 m elf.
- Board: built from `RecipeBook`, so a new recipe adds a row. Where it stands is settled in a picture. It can't block the way to a bin or hide one.
- Done when: both match [Look](#look) from the game's camera, on Forward+ and Compatibility.
- Tests: `post_office_test`: five slots, an elf-wide gap on both sides of the table, the whole shelf inside the safe zone and Wild's `steal_area`, a board row per recipe. `box_loop_test`: a Glowing Tank from two bins to a customer, for $20.

## Out of scope / open questions

**Out of scope:** the fancy box, three-item recipes, carrying a stack, passing packages, shelf upgrades, and boxes of 3 wood for building (which will need its own product).

**For the playtest:**
- Is packing a real job now, or just more presses? A day has the same clock and customers but more work in each order.
- Is gathering too slow with nothing pulled in: three spore jars are three trips to the box, and logs come one at a time?
- Does the raider still matter, or do packages skip the shelf? If they do, let it take from the table too.
- Do lamps get lost? A beetle's lamp always lands on the ground now, and fades after 20 s if nobody picks it up.
- Does wood run short, now that Mushroom Logs use it too?
- Is it clear which way to face to seal a box beside the pond or a spore rock?
- Do players seal in the field, or still bring everything home?
- Are five slots enough, and does the shelf really split the work between two players?
- Can you tell what goes in each recipe without being told?

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 72k / 10 | None. `open_box_test` also rewritten (a box of one fishbowl now seals). Godot warns at exit that `delivery_item.gd` is still in use, from its array of its own class; no crash in 18 runs |
| 2 | implementer | 152k / 20 | `thief_test`: looks in `things()`, since `packages()` now lists sealed packages only |
| 10 | main session | - | Built early, while step 2 ran. The user asked for every step before testing, so no mock was shown first |
| 3 | implementer | 210k / 30 | None. `item_slots_test` and `open_box_test` also rewritten: anything stands on any slot now |
| 7 | implementer | with 8 | None. A box whose slot is gone or taken lands on the ground in front |
| 8 | implementer | 173k / 26 (with 7) | The counts also went into `data/run/layouts/wild_week.tres`, the week the Wild map really plays |
| 4 | main session | - | `packable` no longer matters at the table: a box can be made round a log too |
| 9 | implementer | 104k / 11 | The phone controls' debug buttons moved down (`buttons_top` 126): a recipe's NEXT ticket reached them |
| 11 | main session | - | Built before 5 and 6, which do not touch the shelf. Board at (-5.15, 0.55), 0.8 m left of the table |
| 5 | implementer | 213k / 31 (with 6) | What is tipped out in the post office stays inside its zone, so nothing lands out of the bins' reach |
| 6 | implementer | with 5 | None. The zone is in group `deposit_zones`, which is how a thrown item knows it is in the post office |
