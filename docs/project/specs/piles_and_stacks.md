# Spec: piles and stacks
Status: built (approved 2026-12-28). Branch: `feature/urgency` (not merged or released yet, and this replaces parts of it).

## Goal

Fetching and packing took too many steps: carry an empty box out, fill it, carry it back, tip it out, then fill another box and seal it. Now **a pile is a pile everywhere**. You carry up to three items on one another, as you do packages. Walking into the post office banks them. To pack, you pile what an order needs on a shelf slot or the table and hold one button, which boxes and seals it in one go. Open boxes are gone.

The first day gets simpler too. Firewood takes one log, and the net and the saw only work by themselves once you've bought that. They're the two upgrades in Monday's shop, so the week starts by hand and then goes the way you chose.

Follows [urgency](urgency.md) and [vision](../../design/vision.md). It answers the first playtest of `feature/urgency` (2026-12-28).

### Asked for by the user (2026-12-28)
- Firewood costs one log, to keep the first day simple.
- Stacks of packages feel really good, and stay as they are.
- Carrying things home was cumbersome, and filling an empty box out there was too much to manage.
- Items are carried in a stack just like packages, not in a bag, so it's one mechanic.
- No open boxes: items go straight on a shelf slot or the table, several to a slot, and holding the button boxes and seals them at once.
- To undo a pile, pick it up and drop it on the floor, and it goes back in the bins.
- The self-filling net and the saw are upgrades you choose between.

Agreed in the same chat, from Claude's suggestions: a stack is all items or all packages; one Grab lifts every loose item in front that fits; the net goes straight into the arms; walking in banks what you gathered, but not what you took from a bin; one item per press onto a slot; empty hands lift the whole pile; by hand, the net fills only while someone holds Use at it; the upgrade not bought can come back later, dearer; firewood loses its extra $4.

### Claude's own picks, to check
- **Monday's upgrades cost $80, not $100.** The best Monday makes about $136 once firewood pays less, so nobody can buy both. One that only just passes makes $50 to $80, so it may have to go without.
- **From Tuesday the other one is an upgrade like the rest:** it may turn up on any evening, at that evening's price ($150 and up). It isn't promised.
- **Grab at a bin with items in your arms takes another,** up to three. Today it would put the item down. So a recipe is fetched in one go.
- **A pile you lifted goes back at the bins too.** Between the bins and the shelf there's nearly always one of them in reach, so Grab would seldom drop anything on the floor there. So with a pile you lifted off a slot, Grab at any bin puts all of it back, each in its own. From the front of the shelf, dropping it on the floor works as you described.
- **Use throws the top item,** as now. A log thrown into the post office lands in its bin, so throwing home still works.
- **An item you just put down isn't picked up by your next Grab,** as with packages. Otherwise you could never put down three.
- **With no saw or net upgrade, "start it and leave" is gone until Tuesday.** Customers' patience is what hurries Monday.
- **All numbers are starting values.**

## Rules

### Firewood
- One log makes firewood. It pays like a single item: no `pay_bonus`.
- The other recipes don't change. A log on its own can now be sealed while it waits for its fishbowl. That takes a hold, and the bubble shows firewood, so nothing guards against it.

### Stacks of items
- An elf carries up to `Elf.stack_size` (3) items, of any mix, at the same speed as one (0.75 of walk speed). Never items and packages together.
- **Grab, empty-handed, at a loose item on the ground:** it and every other loose item in front (the facing cone) within `pickup_range`, nearest first, up to three. One behind the elf is taken alone. An item being eaten isn't taken.
- **Grab, holding items,** does the nearest in front of these:
  1. loose items on the ground: every one that fits goes on top, nearest first;
  2. a bin that has some: one more, on top. But if anything in the arms was lifted off a slot, any open bin takes them all back instead, each to its own (even an empty bin counts for this);
  3. a net with fish in it: as many as fit;
  4. a slot that's free, or has a pile of fewer than three: the top item goes on it.

  With none of those, the top one is set down. With three in the arms, only putting a lifted pile back, 4 and setting down are left.
- **Put down:** an item this elf set down isn't for its Grab until it's been out of reach or out of the facing cone once (the rule packages have, `ElfReach.remember_put_down`).
- **Use, holding items,** throws the top one, as it throws a single item now.
- **A hit** scatters a stack of two or three. An item carried alone stays in the arms. A knock-out drops them all. Both as with packages.
- Chopping, harvesting, hauling, catching fireflies, whacking and the bell still need empty hands.

### Banking
- **Gathered items** in the arms of an elf inside the post office's zone go to their bins by themselves, with the arc loose ones make, `hop_stagger` apart. No press.
- An item is *gathered* once it's been lifted off the ground or out of the net. One taken from a bin or a slot isn't, so it stays in the arms while you pack, even if you step out and back in.
- An item with no open bin (a shut one, say) stays in the arms, and the rest still go.
- Loose items on the floor in there go to their bins, as now.

### Piles on slots
- Each shelf slot, and the table, holds **one package, or a pile of up to three items** in any mix.
- **Grab, holding items,** puts the top one on the pile. **Grab, empty-handed,** lifts the whole pile, in the order it was put down.
- **Hold Use at a pile that makes something** to box and seal it: `ItemSlots.seal_time` (1.0 s, 0.5 with the tape gun). The package stands on the slot. Two elves take half as long. Letting go keeps the progress; adding to the pile or lifting it loses that. All as an open box on a slot does today.
- **A pile that makes nothing** shakes when Use is pressed and nothing better is in reach.
- **Undo:** lift the pile, then either press Grab once at any bin, which puts all of it back, or turn to the open floor and set them down one press at a time. In the post office each then goes to its bin.
- Packing is only done on slots: loose items on the ground can't be sealed.
- **The table** is one more slot. No box pops up on it any more.
- **The bubble** over a pile you're for, or working at, works as it did over an open box: its items, or the recipe's picture once they make one, and green with a tick when somebody wants it. A stack of items in the arms has none.
- The raider still takes only packages.

### What goes
Open boxes, and with them: the free box on the table, filling a box from the ground or the net, plating, tipping out, throwing an item into a box, throwing an empty box, sealing on the ground.

A fragile package that breaks still spills its items on the ground.

### The net and the saw
- **The net by hand:** a press of Use throws it in, and it fills only while somebody holds Use there. Each elf adds a fish every `haul_time = 3.0` (s), so three take 9 s alone. Letting go keeps the fish and the progress.
- **Patient net** (upgrade): it also fills by itself, a fish every `fish_time = 6.0` (s), as it does now. Hauling adds to that.
- Everything else about the net stays: `net_size` 3, a full one keeps 14 s, it thrashes, the big fish.
- **Grab at it, empty-handed or holding items,** takes as many as fit into the arms. Any left stay in the net, which stays out.
- **Good bait** speeds up both `haul_time` and `fish_time`.
- **Trees by hand** are as now: hold Use, a log every 2.4 s.
- **Busy saw** (upgrade): the saw stands on its block and works as it does now. Without it there's no saw on the board, and a press at a tree only chops.

### Monday's shop
- Monday's evening always offers exactly the patient net and the busy saw, at $80.
- From Tuesday's, two are drawn from everything the run doesn't own, as now, with these two among them. The other prices don't change.

| Upgrade | Text on the card | Changes |
|---|---|---|
| Patient net | "Fills by itself." | `FishingSpot.fills_itself` on |
| Busy saw | "Cuts trees by itself." | `TreeSaw.active` on |

## Look
- **A stack of items:** the real models at their loose size, one on another, a little crooked and swaying as packages do. Each sits on the top of the one below, so a log lies flat across a fishbowl. The elf's hat stays in view from the game's camera.
- **A pile on a slot:** the models side by side: one in the middle, two in a row, three as a triangle with one in front. They shrink only as much as it takes to stay within a slot (0.8 m wide). Each has to read at a glance from the camera.
- **Boxing:** the ring over the pile, and at the end the package pops up in its place (`Package.pop_up`).
- **The two cards:** the net's floats with a fish inside, and the bow saw, made from the models on the board.
- **Placeholders:** no new sounds. The ones waiting for `/pick-sounds` stay on the roadmap's list.

## Where it fits
- **A pile is a `Package`,** as an open box is: `Package` already keeps a mixed list of contents with sealing progress, the ring, the shake and what the contents make. `open` becomes `pile`, `is_open_box()` becomes `is_pile()`, `box_capacity` becomes `pile_size`, and it shows the models without a box. It only ever stands on a slot. An item alone on a slot is a pile of one.
- `ItemSlots`: `put_item(item: Package, i: int) -> bool` (makes or adds to the pile), `can_put_item(i: int) -> bool`, `take_pile(i: int) -> Array[Package]` (loose items, bottom first). `place()` and `take()` stay for packages. `plate()` goes. It must still never refer to `Elf`.
- The post office, in its own space: bins at z -2.3, the table and shelf at z 0.1, and the zone's front edge at z 2.25. An elf up against the front of the shelf who turns round sets things down at about z 1.4 to 2.1, inside the zone.
- `PackingTable` keeps only its one slot: `refill_time`, `pop_time`, `wants_box()` and `_make_box()` go.
- `Elf.can_stack()` takes items on items as well as packages on packages. `_arrange_load()` needs an item's own size, since `Package.box_size()` is zero for one.
- `Package.came_from` (enum `GROUND`, `BIN`, `SLOT`): where an elf last got an item. The net counts as `GROUND`, which is what *gathered* means above.
- `DepositZone` also looks in the arms of the elves (group `players`) standing in its zone. The elf gives up one that isn't on top through a new `Elf.give_up(package: Package) -> Package`.
- `FishingSpot`: `fills_itself := false`, `haul_time := 3.0`. `TreeSaw`: `active := false`, hidden and never sent to a tree while off.
- `RunBoosts` gets `SWITCHES`, beside `CHANGES`: upgrade id to the group and the bool it turns on.
- `Shop`: `FIRST_PAIR`, and `PRICES[0]` 80.
- Tests that need the net to fill or the saw to cut by themselves switch that on.

## Steps

### 1. Firewood from one log (implementer) [after: -]
- Files: `data/items/firewood.tres`, `entities/items/recipe_book.gd` (a lone log must reach the recipes), `entities/items/delivery_item.gd` (comments), `tests/packing/recipes_test.gd`, `tests/board/week_open_test.gd`, `tests/delivery/new_orders_test.gd`, `tests/elf/outline_test.gd`, any other test that makes firewood from two, and `docs/project/playtests.md` (what the user said after playing `feature/urgency`, from "Asked for by the user" above).
- Done when: a log alone seals into firewood, and two logs make nothing.
- Tests: one log makes firewood and two or three don't; it pays what a fishbowl pays; a surprise customer pays for one thing in it; the Fish Stump and the Mushroom Log still need their logs.

### 2. Stacks of items (main session) [after: 1]
- Files: `entities/elf/elf.gd`, `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `entities/package/package.gd` (an item's size), `ui/hearts/heart_rows.gd`, new `tests/elf/item_stack_test.gd`, `tests/elf/grab_box_test.gd`, `tests/elf/grab_slots_test.gd`, `tests/elf/stack_test.gd`.
- Open boxes still work until step 5: an item still goes in one in front.
- Done when: one press lifts three logs off the ground, and three presses at a bin take three. A quick picture from the game's camera, with three fishbowls in the arms facing four ways, shows the stack can work before anything is built on it (step 6 finishes it).
- Tests: four in front takes the nearest three; one behind is taken alone; a fourth is left; an item never goes on a package, nor the other way round; three presses standing still put down three; one being eaten stays; a hit scatters three and loses none, and leaves a single one; Use throws the top one; the speed is that of one item.

### 3. Banking, and the net into the arms (main session) [after: 2]
- Files: `common/components/deposit_zone.gd`, `entities/elf/elf.gd`, `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `entities/package/package.gd`, `world/props/fishing_spot/fishing_spot.gd`, `tests/packing/deposit_zone_test.gd`, `tests/props/fishing_test.gd`.
- Done when: pull in a full net, walk to the post office, and the bin reads 3 with no other press.
- Tests: three gathered go to their own bins; one from a bin stays, also after stepping out and back in; one from a bin that's set down outside and lifted again does go; a shut bin's stays while the others go; packages stay; with two in the arms a net of three gives one and keeps two; holding a package, the net is left alone.

### 4. Piles on slots (main session) [after: 2]
- Files: `entities/package/package.gd`, `entities/post_office/item_slots.gd`, `entities/post_office/package_counter.gd`, `entities/post_office/packing_table.{gd,tscn}`, `entities/post_office/post_office.tscn`, `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf_pack.gd`, `ui/box_bubbles/box_bubbles.gd`, new `tests/packing/pile_test.gd`, `tests/packing/item_slots_test.gd`, `tests/packing/table_test.gd`, `tests/board/post_office_test.gd`, `tests/elf/seal_test.gd`, `tests/ui/box_bubbles_test.gd`, and tests that pack at the table. Delete `tests/packing/free_box_test.gd` and its `.uid`.
- The table stops making boxes here, since `open` becomes `pile`. The code for boxes in the field has nothing left to act on, and goes in step 5.
- Done when: a fishbowl and a log on one shelf slot become a Fish Stump with one hold of Use.
- Tests: a fourth item doesn't go on, and is set down; no item goes on a slot with a package; lifting gives back the same items in order; the seal takes `seal_time`, and half that with two elves; adding one loses the progress and letting go doesn't; two fishbowls shake and don't seal; the package can be lifted and handed over; the bubble shows the items, then the recipe, and is green only if it's wanted; the table stays empty when it's empty. On the real post office, from both sides: from the aisle, a pile lifted and one Grab at a bin has every item back in its own bin; from the front, turned round, three presses do. And with items from a bin in the arms, Grab at a bin takes one more.

### 5. No more open boxes (main session) [after: 3, 4]
- Files: `entities/post_office/package_counter.gd`, `entities/package/package.{gd,tscn}`, `entities/elf/elf.gd`, `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf_throw.gd`, `entities/elf/elf_pack.gd`, `common/utils/gathered.gd`, `common/components/deposit_zone.gd`, `systems/delivery/lost_packages.gd`, `world/neighbourhood/creek.gd`.
- Delete, with their `.uid`: `tests/packing/open_box_test.gd`, `tests/elf/scoop_test.gd`, `tests/elf/tip_out_test.gd`, `tests/elf/throw_into_box_test.gd`. First move any check in them that isn't about open boxes.
- Mostly deleting, so it's over the usual 200 lines. The other tests that use an open box are changed to piles or to loose items.
- Done when: `grep -rniE "open_box|tip_out|scoop|field_seal|box_pull|plate\(" --include=*.gd` over the game's own code finds nothing, and the board plays a whole order with real presses.
- Tests: Use at a loose item on the ground doesn't seal it; a thrown item in the post office goes to its bin; a broken fragile Fish Stump spills a fishbowl and a log. `box_loop_test` becomes the whole loop: gather three, walk in, pile, seal, hand over.

### 6. The look of stacks and piles (main session) [after: 5]
- Files: `entities/package/package.{gd,tscn}`, `entities/elf/elf.gd`, `tests/packing/pile_test.gd`, `tests/elf/item_stack_test.gd`.
- Done when: pictures from the game's camera, on Forward+ and Compatibility, show 1, 2 and 3 of each kind and a mix, in the arms facing four ways and on the shelf and the table. The hat stays in view and every item can be told apart.
- Tests: a pile's models stay within a slot and don't overlap; each item in the arms rests on the one below, with no gap over 5 cm.

### 7. The net by hand (implementer) [after: 3]
- Files: `world/props/fishing_spot/fishing_spot.gd`, `systems/run/run_boosts.gd` (good bait on both times), `tests/props/fishing_test.gd`, `tests/props/big_fish_test.gd`, `tests/run/upgrades_test.gd`, `tests/ui/station_bubbles_test.gd`, `tests/props/jetty_look_test.gd`.
- Done when: one hold of Use from a net on the jetty gives three fish in 9 s, and nothing swims in when nobody holds.
- Tests: no fish in 20 s with nobody there; let go halfway and come back, and the progress is kept; two elves take half as long; with `fills_itself`, one every 6 s with nobody there and one every 2 s with one hauling.

### 8. The saw as an upgrade (implementer) [after: 5]
- Files: `world/props/saw/tree_saw.gd`, `tests/props/saw_test.gd`, `tests/layouts/wild_test.gd`, `tests/ui/station_bubbles_test.gd`.
- Done when: with `active` off there's no saw to see and a press at a tree only chops.
- Tests: off, it's hidden, has no bubble and no logs come by themselves; turned on, it's on its block and works as before.

### 9. Monday's shop (main session) [after: 7, 8]
- Files: `systems/run/shop.gd`, `systems/run/run_boosts.gd`, `data/upgrades/patient_net.tres`, `data/upgrades/busy_saw.tres`, `data/upgrades/models/patient_net.tscn`, `data/upgrades/models/busy_saw.tscn`, `tests/run/shop_test.gd`, `tests/run/upgrades_test.gd`, `tests/ui/evening_shop_test.gd`.
- Done when: Monday's shop shows the two cards, and the one bought works on Tuesday and to the end of the week. A picture of the shop shows both cards read well.
- Tests: Monday offers exactly the two for every seed; from Tuesday the one not bought turns up on some seeds and one that's owned never does; each turns on its own thing and not the other's; a new run has neither; $80 buys one.

### 10. Measure and tune (main session) [after: 1 to 9]
- Files: `data/run/layouts/wild_week.tres`, this spec, `docs/project/playtests.md`.
- With a scripted elf at real speeds: one fishbowl, one firewood, a Fish Stump, and three fishbowls taken out as a stack, each by hand and with its upgrade. Then the scripted weeks at 14, 18 and 22 s an order from [urgency](urgency.md) step 14 again, if the times moved them.
- **Patience:** compare one fishbowl by hand, from the table to the nearest customer, with the old 20 s (the net still on the jetty). If it's quicker, every day's patience comes down by the same share, rounded to 5 s. If it isn't, nothing changes.
- **The limit:** in the scripted weeks, 14 s an order still wins the week, and 22 s still passes Monday and Tuesday. If the cut breaks that, take less off. The minimums never change.
- Done when: the times are in `playtests.md` beside the old ones, patience is set by the rule above, and the playtest list there is rewritten for one playtest of all of it.

After the last step: the docs-keeper, with these decisions to log: open boxes gone, piles and stacks, one-log firewood, the net and the saw as upgrades. It should also mark the urgency spec's box and net rules as replaced.

## Out of scope / open questions

**For the playtest**
- Does fetching and packing feel light now?
- Is Monday busy enough, with nothing running by itself?
- Is the net or the saw always the one to take? The favourite tomorrow is the place's item, but Wednesday and Thursday want firewood and fishbowls.
- Does hauling for 9 s feel like work, or like waiting?
- Does Grab ever put an item on a slot when you meant to take one from a bin, or the other way round?
- Does anybody seal a log by mistake?

**Not in this**
- Carrying more than three, as an upgrade.
- A reason for the table to differ from the shelf (packing faster, say).
- The idea in `docs/design/progression.md` of a sawmill that makes boxes: overtaken, and left for the user.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 107k / 14 | None |
| 2 | main | | The first jars test took one at a time by lowering `stack_size`, until step 5 rewrites it |
| 3 | main | | `Elf.take_new_item()` puts a fish in the arms. Items from a bin that regrows count as gathered: only a stored bin's are `BIN` |
| 4, 5 | main | | Built and committed together: turning `open` into the pile removes open boxes in one move, and splitting it would have meant converting every test twice. `Package.item` is null for a pile. `ItemSlots` and `ItemBin` load the package scene instead of preloading it, as the scripts now lead back to each other |
| 6 | main | | A single log blended into the shelf, so logs always point to the front, three of them in one row. The third thing nests closer, so three stay bigger. `pile_room` is 0.8 by 0.8 m |
| 7 | implementer | 100k / 14 | None in the net. `StationBubbles`' docs said the net works by itself |
| 8 | implementer | 72k / 9 | None. The block is part of the saw's model, so it's hidden too |
| 9 | main | | A Monday evening leaves out one already owned, which only a test or a debug skip can cause |
| 10 | main | | One fishbowl by hand takes 23 s, not under the old 20, so by the rule patience stays. Three in one trip are 11 to 13 s quicker. The times are in [the playtest notes](../playtests.md) |
