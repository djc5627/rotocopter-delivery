# Spec: packing and cottages
Status: built. Branch: `feature/packing`.

## Goal
Customers now order a particular item: a lamp, a spore jar or a fishbowl, shown as a picture over their head and as a ticket in the post office. The post office is an open-front sorting room with low walls and no roof. Elves fetch the item from its bin, set it on the packing table, and hold the action button to pack it. The packed box goes onto the counter at the front, ready to deliver. A box can go to any customer who ordered that item. The fishbowl packs into a big box: it's slow to carry, short to throw, and too big for the mailbox. Homes shrink to small cottages to free up board space. Split (the default) and Open get the new post office; Far side and Winding are retired.

Why: in the board-layouts playtest, more walking wasn't more fun. The game needs more to do than carrying a package to its home (`docs/project/playtests.md`, `docs/project/ideas.md`). This is the game's version of *PlateUp!*'s order, cook, serve (`docs/design/gameplay.md`).

## Rules

**Items.** Three items, each a `DeliveryItem` resource: `id`, `display_name`, `color`, `big` (bool) and `model` (a small greybox scene).
- Lamp: yellow, small.
- Spore jar: green, small.
- Fishbowl: blue, big.

**Orders.**
- Each customer who comes out wants one item, picked at random from the spawner's `items` list by the spawner's own random generator. Each item is equally likely.
- The customer's floating "wanted" icon (the spinning package over their head, `Character/Wanted`) becomes a copy of that item's model.
- A customer with no item (no `items` on the spawner, e.g. older test scenes) wants any package, as now.

**Bins.**
- One `ItemBin` per item, along the post office's back wall. Each shows its item's model on top.
- An empty-handed elf in reach presses action to take a new unpacked item. The bins never run out.

**Unpacked items.**
- An unpacked item is a `Package` with `item` set and `packed = false`: no box, just the item's model, carried in the arms like a package.
- It can't be thrown, lobbed, handed over or posted.
- Pressing action while carrying one puts it on the packing table if the table is in reach and empty. Anywhere else, the elf sets it down loose at their feet (`set_down_distance = 0.6` m ahead).
- Customers never take one. One landing at a customer's is "wrong item" (below).

**Packing table.**
- Holds one unpacked item at a time.
- An empty-handed elf in reach holding action packs it. A ring over the table fills over `pack_time = 1.5` s for one elf. Each extra elf holding at the same time adds the same rate again, so two elves take 0.75 s.
- Letting go pauses the ring and keeps the progress. Pressing again carries on.
- When packing finishes, the item becomes a packed box of the same item, and goes into the counter's first free slot. If the counter is full, it drops loose in front of the table (`drop_offset = Vector3(0, 0, 0.9)` local).
- The table is then free for the next item. Holding on after finishing does nothing until the button is let go and pressed again.
- An empty-handed elf presses action with nothing on the table: nothing happens.

**Counter.**
- A `PackageCounter` at the post office's open front with `slot_count = 4` slots. Its slot code is taken from `PackageShelf`, but it makes no orders of its own.
- Its boxes are frozen and out of group "packages", as shelf packages are now.
- An empty-handed elf takes the nearest box in reach with action.
- `return_package(package)` (used for lost packages and the creek drain) puts the box back in a free slot. With none free, it drops the box loose in front of the counter.

**Boxes.**
- A packed box is sized by its item: small boxes as now, big boxes `big_box_scale = 1.6` times as large.
- It's paper coloured with a band in the item's colour and a small copy of the item on the lid, so it reads at a glance.
- Boxes have no address (`Package.address` stays null). Any customer who wants that item takes it.

**Delivering.**
- `Elf.goes_to(package, home)` becomes true only if the package is packed and the home's customer wants that item, or wants anything (no item).
- A wrong item gets the result "wrong_item": 0 points, popup "Wrong item!", and the customer shouts "Not mine!" (as `wrong_house` does today). The box stays where it fell.
- An elf carrying the wrong item up to a customer gets "Not mine!" with no hold, as with the wrong house today.
- A mailbox delivery hands the customer a fresh box of the same item.
- When a customer gives up, nothing vanishes. Their box is still good for the next customer who wants that item.

**Big boxes.**
- Carried at `big_carry_speed_scale = 0.3` of walk speed (small boxes keep `carry_speed_scale`, 0.5).
- Soft-lock targets further than `big_throw_range = 4.0` m (flat) are ignored, so a big box only throws up close. Its lob lands `big_lob_distance = 1.0` m ahead.
- It doesn't fit the mailbox:
  - mailboxes are never a soft-lock target;
  - there's no mailbox hold;
  - a mailbox zone that a big box lands in counts as a lawn landing.
- Hand-overs at the door work as for small boxes.

**Order board.**
- An `OrderBoard` on the post office's back wall shows one ticket per waiting customer, oldest on the left, up to `max_tickets = 6`.
- Each ticket is a small panel in that customer's roof colour, with a copy of the item's model on it.
- A ticket goes when its customer is served or gives up.

**Thief.**
- It steals packed boxes from the counter, and loose boxes that have lain for `loose_delay`, as now. Never from bins or the table, and never unpacked items.
- With nothing to steal, it lurks by the counter, as it does by the shelf now.
- A box it escapes with has no address, so no customer is lost. The "stolen" result (0 points, red popup) and the `escaped` signal stay. Its cost is the work of packing it again.
- An addressed package (handcart tests) still makes its customer give up.

**Lost packages and the creek.**
- `LostPackages` and the creek's drain send boxes back with `PackageCounter.return_package`. An unpacked item that gets lost or drains just vanishes; the bins never run out.

**Cottages.**
- Every home on Split and Open becomes a cottage: `width = 1.6`, `depth = 1.5`, `wall_height = 1.2`, `roof_height = 1.4` (a tall roof in the address colour).
- The yard keeps its depth (`yard_depth` 3 on Split, 4.0 on Open). Door, two windows, doorstep, mailbox, fenced yard and gate all still fit.

**Post office room.**
- A sorting room about 7 m wide and 4 m deep, with no roof.
- Low walls on three sides (back and both ends) from hedge pieces: `height = 0.8`, `thickness = 0.3`, in the old post office's wall colour.
- The front (the side towards the homes) is open across its full width, so there's no doorway to squeeze through; the 4.2 m counter leaves about 1.25 m of walk gap at each side.
- Inside: the three bins along the back wall, the order board on the back wall above them, the packing table in the middle, and the counter along the open front.
- In group "post_office" (a Node3D, no longer a GreyboxHome).

**Weeks (starting values, to tune).**
- `split_week.tres` and `open_week.tres` keep their waiting counts and thief times, with patience 15 s longer each day: Mon 70, Tue 65, Wed 63, Thu 61, Fri 59.

## Where it fits
- `entities/items/`: `delivery_item.gd` (class `DeliveryItem`, Resource), `models/lamp.tscn`, `models/spore_jar.tscn`, `models/fishbowl.tscn`.
- `data/items/`: `lamp.tres`, `spore_jar.tres`, `fishbowl.tres`.
- `entities/package/package.gd` and `package.tscn`:
  - new `item: DeliveryItem` and `packed := true`, plus `is_big()` (item and item.big and packed);
  - the look: a box (sized and banded) when packed, the item's model when unpacked;
  - a Package with `item = null` looks and acts exactly as now.
- `entities/post_office/` (new):
  - `item_bin.gd` and `.tscn` (`ItemBin`, group "item_bins");
  - `packing_table.gd` and `.tscn` (`PackingTable`, group "packing_tables", with a `ProgressRing` from `common/components/`);
  - `package_counter.gd` and `.tscn` (`PackageCounter`, group "package_counters");
  - `order_board.gd` and `.tscn` (`OrderBoard`).
- `entities/elf/elf.gd`:
  - `_handle_act`: counter boxes and bins join shelf, cart and pile in the nearest-wins pick-up;
  - carrying an unpacked item: place on the table or set down;
  - the table's packing hold;
  - `goes_to` item check;
  - big-box speed, range, lob and no mailbox.
- `entities/elf/soft_lock.gd`: skip mailboxes, and targets beyond `big_throw_range`, for a big box.
- `entities/characters/character.gd`: `wanted_item: DeliveryItem` (set by the spawner); the `Wanted` icon shows its model.
- `systems/delivery/customer_spawner.gd`: `@export var items: Array[DeliveryItem] = []`, picked per customer.
- `systems/delivery/board_deliveries.gd`:
  - the "wrong_item" result (points 0, text "Wrong item!", red);
  - the mailbox serve keeps the item;
  - `_wrong_house` stays for addressed packages.
- `entities/hazards/board_thief/board_thief.gd`: counter instead of shelf; no customer lost for an unaddressed box.
- `systems/delivery/lost_packages.gd`, `world/neighbourhood/creek.gd`: return to the counter.
- `systems/board_layout/distance_debug.gd`: `counter_point(counter)` (1 m in front of the counter's middle).
- `systems/board_layout/board_layout.gd`: doc only (post office room, counter instead of shelf).
- `levels/greybox_board/layouts/split.tscn` and `open.tscn`: rebuilt as above.
  - `far_side.tscn`, `winding.tscn`, `data/run/layouts/far_side_week.tres` and `winding_week.tres` are deleted.
  - `greybox_board.tscn`'s loader lists Split and Open.
- `PackageShelf` stays in the code for the shelved handcart and its tests, but no map uses it.

## Steps

### 1. Items and boxes (implementer) [after: -]
- Files: `entities/items/delivery_item.gd`, `entities/items/models/{lamp,spore_jar,fishbowl}.tscn`, `data/items/{lamp,spore_jar,fishbowl}.tres`, `entities/package/package.gd`, `entities/package/package.tscn` (if the look needs nodes), `tests/packing/items_test.gd`.
- Done when: setting `item` and `packed` on a Package shows the item's model (unpacked) or a box with the item's band and lid model, big boxes `big_box_scale` larger; `item = null` looks as before.
- Tests (`items_test.gd`):
  - the three .tres load with distinct ids and colours, and only the fishbowl is big;
  - an unpacked lamp shows the lamp model and no box; packed, a box and the band in the lamp's colour (fails if the look doesn't switch);
  - a packed fishbowl's box is `big_box_scale` times a lamp's (read the export);
  - `is_big()` is true only for a packed fishbowl;
  - a Package with no item has its old box size and paper colour.

### 2. Counter and bins (implementer) [after: 1]
- Files: `entities/post_office/package_counter.gd` and `.tscn`, `entities/post_office/item_bin.gd` and `.tscn`, `entities/elf/elf.gd`, `tests/packing/counter_bin_test.gd`.
- Done when:
  - an elf takes an unpacked item from a bin, and a box from the counter;
  - carrying an unpacked item, the action button sets it down loose and never throws;
  - `return_package` fills a slot, or drops in front when full.
- Tests (in a small scene: floor, elf, counter, a bin):
  - action at the bin gives an unpacked item of the bin's item, and the bin still offers more;
  - action with it (no table) sets it down loose about `set_down_distance` ahead, with no `package_thrown` (fails if it throws);
  - a box added to the counter is frozen and out of "packages"; taking it puts it in the elf's arms and back in the group;
  - with the bin and the counter both in reach, the nearer one wins;
  - `return_package` with a free slot puts the box in it; with all slots full it lies loose in front.

### 3. Packing table (implementer) [after: 2]
- Files: `entities/post_office/packing_table.gd` and `.tscn`, `entities/elf/elf.gd`, `tests/packing/table_test.gd`.
- Done when: an item put on the table packs while elves hold action, and goes to the counter or the floor.
- Tests:
  - action with an unpacked item in reach of an empty table puts it on the table, and the elf's hands are free;
  - a second item can't be placed while one is there; it's set down instead;
  - holding for half of `pack_time` fills about half the ring; letting go keeps it, and holding on finishes it;
  - two elves holding finish in about half the time (fails if the rate doesn't add);
  - the finished box is packed with the same item, and lands in a counter slot;
  - with the counter full it drops loose about `drop_offset` in front;
  - holding on after finishing doesn't start the next item.

### 4. Orders (implementer) [after: 1]
- Files: `systems/delivery/customer_spawner.gd`, `entities/characters/character.gd`, `entities/elf/elf.gd`, `systems/delivery/board_deliveries.gd`, `tests/packing/orders_test.gd`.
- Done when:
  - customers want an item, shown over their head;
  - only a packed box of that item serves them (thrown, lobbed, handed over or posted);
  - a wrong one gets "wrong_item".
- Tests (customers from a spawner with the three items and a fixed seed):
  - every customer has a `wanted_item` from the list, and over 30 spawns each item comes up;
  - the Wanted icon holds that item's model;
  - a matching packed box handed over serves them;
  - the wrong item handed over gets "Not mine!" and no hold;
  - an unpacked item of the right kind doesn't serve them;
  - a wrong box thrown onto their lawn is graded "wrong_item" with 0 points and stays loose;
  - a mailbox post gives them a fresh box of their item;
  - when a customer gives up, a box of their item lying loose is still there;
  - a spawner with no items makes customers that take any package (the old tests keep passing).

### 5. Big boxes (implementer) [after: 4]
- Files: `entities/elf/elf.gd`, `entities/elf/soft_lock.gd`, `systems/delivery/board_deliveries.gd`, `tests/packing/big_box_test.gd`.
- Done when: a big box carries at `big_carry_speed_scale`, only locks targets within `big_throw_range`, lobs `big_lob_distance`, and can't use mailboxes.
- Tests:
  - walking for 1 s with a big box covers about `walk_speed * big_carry_speed_scale`, and less than with a small box;
  - a customer 6 m away is a target with a small box but not a big one;
  - a lob lands about `big_lob_distance` ahead;
  - at a mailbox, a big box gets no mailbox target and no hold, and a hand-over at the door works;
  - a big box landing in a mailbox zone is graded "lawn", not "mailbox".

### 6. Thief, lost packages and the creek use the counter (implementer) [after: 2]
- Files:
  - `entities/hazards/board_thief/board_thief.gd`;
  - `systems/delivery/lost_packages.gd`;
  - `world/neighbourhood/creek.gd`;
  - `systems/board_layout/distance_debug.gd`;
  - the tests that build these with a shelf (`tests/delivery/stolen_test.gd`, `lost_packages_test.gd`, `tests/hazards/board_thief*_test.gd`, `tests/layouts/creek_test.gd`), moved to a counter where they test the board.
  - The handcart tests keep the shelf.
- Done when:
  - the thief steals from the counter and lurks there;
  - escaping with an unaddressed box loses no customer;
  - lost and drained boxes go back to the counter;
  - unpacked items vanish instead.
- Tests:
  - the thief walks to the counter, takes a box, escapes, and `stolen` is graded with no customer giving up;
  - an addressed package stolen still makes its customer give up;
  - with an empty counter it lurks beside it;
  - a box left on a roof goes back to a counter slot;
  - a box drifting into the drain goes to the counter;
  - an unpacked item in the drain just vanishes;
  - F3's counter point is 1 m in front of the counter.

### 7. Order board (implementer) [after: 4]
- Files: `entities/post_office/order_board.gd` and `.tscn`, `tests/packing/order_board_test.gd`.
- Done when: the board shows a ticket per waiting customer, oldest first, in their roof colour with their item.
- Tests:
  - three waiting customers make three tickets in the order they came out, each with the home's roof colour and the item's model;
  - serving the middle one removes its ticket and closes up the row;
  - a customer giving up removes theirs;
  - more than `max_tickets` waiting shows only `max_tickets`.

### 8. Cottages (implementer) [after: -]
- Files: `world/neighbourhood/greybox_home.gd` (only if something doesn't fit), `tests/homes/cottage_test.gd`.
- Done when: a GreyboxHome at the cottage sizes (width 1.6, depth 1.5, wall 1.2, roof 1.4, yard_depth 3) has a door, two windows, a doorstep, a mailbox on the fence beside the gate, and its zones, with nothing overlapping.
- Tests:
  - two windows exist and don't overlap the door;
  - the gate gap is clear (a ray through it hits nothing on layer 8);
  - the mailbox stands on the fence line, clear of the gate gap and the walls;
  - the porch, lawn and mailbox zones exist;
  - a customer on the doorstep is clear of the walls;
  - the default-size home is unchanged.

### 9. Split's post office and cottages (main session) [after: 3, 5, 6, 7, 8]
- Files:
  - `levels/greybox_board/layouts/split.tscn`;
  - `data/run/layouts/split_week.tres`;
  - `systems/board_layout/board_layout.gd` (doc);
  - `tests/layouts/layouts_test.gd`;
  - `tests/board/board_test.gd`;
  - `tests/board/kiosk_board_test.gd`, rewritten as `tests/board/post_office_test.gd`.
- Done when: Split plays the full loop: order, bin, table, counter, delivery. Its homes are cottages, and its week has the longer patience.
- Tests:
  - layouts_test: Split's room has three bins (one per item), a table, a counter and an order board; every cottage gate and the counter are reachable;
  - post_office_test: the room is open at the front (a walk from the counter out to a gate exists); bins, table and counter are all in reach from inside;
  - board_test: the end-to-end hand-over goes bin, table, counter, customer of the matching item.

### 10. Open's post office, retire Far side and Winding (main session) [after: 9]
- Files:
  - `levels/greybox_board/layouts/open.tscn`;
  - `data/run/layouts/open_week.tres`;
  - `levels/greybox_board/greybox_board.tscn` (loader list);
  - delete `far_side.tscn`, `winding.tscn`, `far_side_week.tres`, `winding_week.tres`;
  - `tests/layouts/layouts_test.gd` (`EXPECTED_IDS` = split, open).
- Done when: Open matches Split's post office and cottages, and the switch cycles Split and Open only.
- Tests: layouts_test passes for both; the full suite passes.

## Out of scope / open questions
- Fragile items, choosing a box size, soggy boxes in the creek, extra packing steps (tape, labels).
- Taking an item back off the table before it's packed.
- Real models and icons for the items; these are greybox.
- Whether a stolen box should cost more than the work of packing it again (today: nothing else).
- Tuning: patience, the week, `pack_time`, the big box's numbers.
- Removing `PackageShelf` with the handcart, if the handcart is dropped for good.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Items and boxes | godot-implementer | 69.5k / 29 | none |
| 2. Counter and bins | godot-implementer | 107k / 38 | none (added a set-down guard so the elf does not walk the item straight back up) |
| 3. Packing table | godot-implementer | 87k / 25 | none |
| 4. Orders | godot-implementer | 122k / 38 | none (wanted icon shows for customers with an item even though the spawner hides the plain one) |
| 5. Big boxes | godot-implementer | 106k / 37 | none (big box also lobs 1 m with the soft lock off; carry pose moved out and down) |
| 6. Thief, lost packages, creek | godot-implementer | 142k / 48 | none (counter first, shelf fallback until the maps are rebuilt; F3 check in tests/packing/counter_point_test.gd) |
| 7. Order board | godot-implementer | 66k / 15 | none |
| 8. Cottages | godot-implementer | 65k / 29 | none (mailbox and its zone moved to fit a cottage fence) |
| 9. Split's post office and cottages | main session (+ godot-implementer for the tests, 106k / 35) | – | one reusable `entities/post_office/post_office.tscn` room instead of per-layout nodes; 7 m wide so the counter leaves 1.25 m walk gaps; table moved to z 0.15 after the reach test; `BoardLayout.items` applied by the loader |
| 10. Open's post office, retire Far side and Winding | main session | – | committed with step 9 (the layout tests cover both maps) |
