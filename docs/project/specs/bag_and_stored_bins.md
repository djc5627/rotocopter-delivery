# Spec: bag and stored bins
Status: approved (2026-12-19). Branch: `feature/bag-and-stored-bins`.

## Goal

This acts on the gather prototype's playtest (`docs/project/playtests.md`, 2026-12-19). That playtest found two problems: the post office bins still make items out of nothing, and carrying gathered items home one at a time is tedious.

After this spec, Wild is the only board, and everything that gets packed is gathered first:

- **The bag.** Each elf has a small bag that holds 3 items, shown as icons over their head. Gathered items go into the bag, not into the elf's arms.
- **Gathering.**
  - **Spores:** hold the button at the spore patch to harvest it, one spore per ring.
  - **Lamps:** walk over the lamp a beetle drops and it goes straight into the bag.
  - **Fishbowls:** fish at a spot on the creek bank with a one-button timing minigame. Hold to cast, wait for the bobber to dip, then press in time.
- **Depositing.** Walking into the post office room empties the bag into the matching bins.
- **Stored bins.** The post office bins only hold what was deposited. Each shows a count, starts every day empty, and never refills by itself. Packing works as now: take an item from a bin, pack it at the table, deliver the box.
- **Split and Open are retired:** deleted, with every test moved onto Wild.

Two playtests:
- **A** (after step 7): stored bins, the bag and harvesting, on Wild. Fishbowls are still bottomless.
- **B** (after step 9): fishing.

Design refs:
- the gather-and-fight direction (decisions.md, 2026-12-19);
- `docs/project/roadmap.md` "Next: gather and fight";
- `docs/design/gameplay.md` (jobs; a second button only if a job needs one).

## Rules

Every number is a starting value to tune in play.

### Stored bins (`ItemBin`)
- `@export var stored := false`. A stored bin holds a count that only `deposit()` raises and `take()` lowers. It has no cap and doesn't regrow, and `max_stock` and `regrow_time` are ignored.
- `@export var start_stock := 0`: what a stored bin holds at the start of each day.
- `deposit(count := 1)` adds to a stored bin and emits `stock_changed`. It does nothing on a bin that isn't stored.
- `stock()` returns the count for a stored bin. `can_take()` needs a count above 0.
- `reset_stock()` sets a stored bin back to `start_stock`, and a `max_stock` bin back to full. A bottomless bin is unchanged.
- **Day reset:** `Day` calls `reset_stock()` on every node in group `item_bins` when `day_started` fires. Stock never carries over to the next day.
- **Count:** a stored bin shows a Label3D child `Count` with its number, big enough to read from the couch (start at `font_size` 96 and `pixel_size` 0.01), above the bin and below the order board's tickets. It's greyed at 0. Bins that aren't stored hide it.

### The bag (`ElfBag`, a child node of the elf)
- **Size:** `@export var bag_size := 3` on Elf, which keeps tuning in one inspector, like the other exports. The bag holds DeliveryItems, one slot each, the fishbowl too.
- **Gathered items:** `Package.gathered := false`, a new var. `Pest._drop` sets it on the item it tosses. Harvesting and fishing put items straight into the bag, so they never make a package.
- **Walk-over:** an elf walking over a loose **gathered** package within `walk_pickup_range`, loose for `walk_pickup_delay`, puts its item into the bag and frees the package.
  - This works whether the elf's hands are full or not.
  - It needs a free slot. With a full bag the item stays on the ground until it fades.
  - The rule against picking up a package that's being eaten still holds.
  - A gathered item never goes into the hands, by walking over it or by a press.
  - Every other loose package, packed or not (an unpacked item from a bin that was set down or knocked loose), is picked up by hand as now, and only empty-handed. It never goes into the bag. This keeps unpacked items from bottomless bins out of the bag, so they can't take up a slot they could never be deposited from, and it leaves the existing carry tests alone.
- **Signal:** `bag_changed(items: Array[DeliveryItem])` on ElfBag.
- **Icons:** a row of `bag_size` slots floats 2.3 m over the elf, 0.35 m apart, facing the camera like the other markers. A full slot shows a copy of the item's model at 0.4 scale. An empty slot shows a faint disc. The row hides when the bag is empty.
- **Beetles ignore the bag.** An elf with only a bag is still not a target.
- **Lost:** a bag's contents aren't lost when a box is knocked out of the elf's arms. Nothing empties it except a deposit, or the day ending: at `day_started`, every elf in group `players` has its bag cleared, along with the bins.

### Deposit
- When an elf stands inside the post office's SafeZone rect (the `SafeZone` child of the node in group `post_office`), each item in its bag goes into an active, stored ItemBin of that item in group `item_bins`.
- An item with no such bin stays in the bag.
- One FloatingText per item type deposited pops over the elf, showing "+N" in that item's colour (DeliveryItem's colour). Several types are stacked 0.4 m apart.

### Harvesting (the spore patch)
- `@export var harvest := false` on ItemBin. A harvest bin can't be taken from by a press: `ElfReach.bin_in_reach` and `pick_target` skip it. Instead an elf **holds** the button at it.
- `@export var harvest_time := 0.8` (s), on ItemBin.
- **Hold:** an empty-handed elf within `pickup_range` holds the button. The bag needs a free slot and the bin needs stock.
  - A ProgressRing over the bin fills over `harvest_time`.
  - When full, it takes one item (`take()`, which runs the regrow clock as now) into the bag. Then it starts again while the button stays held.
  - It stops when the button is let go, the bag is full, the bin is empty, or the elf leaves reach.
  - Letting go resets the ring. Unlike packing, the progress isn't kept.
- **Order of a press:** a hazard in whack reach is whacked first (as now). The press that starts a harvest is the same press that would otherwise pick up or swing: with a harvest bin in reach and nothing to whack, a press starts the hold and doesn't swing.
- **Target marker:** the elf's target marker shows on a harvest bin it can harvest.

### Fishing (`FishingSpot`)
- A new prop, `world/props/fishing_spot/fishing_spot.tscn` (`class_name FishingSpot`, group `fishing_spots`).
  - It's a small wooden jetty plank on the bank, with a marker `Bobber` out over the water.
  - `@export var item: DeliveryItem` (fishbowl).
  - `@export var reach := 1.4` (m).
- **One elf at a time.** While an elf fishes, the spot is busy for everyone else.
- **Cast:** an empty-handed elf within `reach`, with a free bag slot, holds the button for `@export var cast_time := 0.5` (s), with a ProgressRing. The bobber, a small red and white ball, then lands at `Bobber`.
- **Wait:** a random wait between `@export var bite_min := 2.0` and `@export var bite_max := 5.0` (s). The bobber bobs gently.
- **Bite:** the bobber dips and a "!" pops over it, as the pest's alert does. The elf has `@export var bite_window := 0.6` (s) to press.
- **Outcomes:**
  - **Press in the window:** the fish is caught. One `item` goes into the bag, a "Caught!" popup shows, and the spot is free.
  - **Press before the bite:** reels in empty, "Too soon!" in grey.
  - **Window passes:** "Got away!" in grey.
- **Cancel:** walking out of `reach` cancels the fishing, with no popup.
- **Random numbers:** the wait comes from the spot's own `RandomNumberGenerator`, so it doesn't shift the level's other rolls (see CLAUDE.md, random numbers). Tests set `bite_min = bite_max`.
- **Hands:** fishing needs empty hands, and a press during the wait doesn't whack or swing. Fishing has its own press and hold handling, ahead of pick-up and swing in the elf's act order. Whack stays first.

### Wild (the only board)
- All three post office bins are active and stored, and start each day at 0. The spore patch has `harvest` on.
- In playtest A (step 7), the fishbowl bin stays bottomless (not stored) until fishing exists. Step 9 makes it stored.
- One FishingSpot sits on the village bank of the creek, clear of the bridge and the homes. Pick the spot in the editor: the village side is z < 0.8, and the bridge is at x -4.
- Elves can still be hit by the raider on the village side. That's unchanged.

### Retiring Split and Open
- The `split.tscn` and `open.tscn` layouts and `data/run/layouts/open_week.tres` are deleted. `split_week.tres` stays, since Wild uses it; renaming it is out of scope.
- `greybox_board.tscn` lists only Wild.
- The layout switch (hold N or D-pad) stays in code. With one layout it restarts the run on Wild. Removing it is out of scope.
- A saved choice of "split" or "open" falls back to the first layout, which `LayoutLoader._chosen_index` already does.
- Every test runs on Wild.

## Where it fits

- `entities/post_office/item_bin.gd` and `item_bin.tscn`: `stored`, `start_stock`, `deposit()`, `reset_stock()`, `harvest`, `harvest_time`, and the `Count` Label3D.
- `entities/elf/elf_bag.gd` (`class_name ElfBag`, Node, a child of `elf.tscn`, like ElfReach): its items, `add(item) -> bool`, `has_room()`, `items()`, `clear()`, `bag_changed`, the icons, and the deposit check.
- `entities/elf/elf_gather.gd` (`class_name ElfGather`, a child of `elf.tscn`): the harvest hold and the fishing input. `Elf._handle_act` and `_physics_process` forward to it, so `elf.gd` doesn't grow much.
- `entities/elf/elf.gd`: `bag_size`, and the walk-over path in `_physics_process`: unpacked loose items go to the bag, packed boxes go to the hands.
- `entities/elf/elf_reach.gd`: skips harvest bins in `bin_in_reach`/`pick_target`, and adds `gather_target()` (a harvest bin or fishing spot in reach).
- `world/props/fishing_spot/`: `fishing_spot.tscn` and `fishing_spot.gd`.
- `systems/day/day.gd`: on `day_started`, `call_group("item_bins", "reset_stock")`, and clear the ElfBag of every node in group `players`.
- `entities/package/package.gd`: `gathered`. `entities/hazards/pest/pest.gd`: `_drop` sets it.
- `common/utils/floating_text.gd`, `common/components/progress_ring.gd`: reused.
- `levels/greybox_board/layouts/wild.tscn`, `levels/greybox_board/greybox_board.tscn`: wiring. The PostOffice already has `[editable path="PostOffice"]`, so the bin overrides survive editor saves.
- `tests/test_base.gd`: `start_id` becomes `"wild"`, plus a helper `bottomless_bins()` (see step 1).

## Steps

### 1. Move the tests onto Wild (implementer) [after: -]
- Files: `tests/test_base.gd`, and every test that fails once `LayoutLoader.start_id = "wild"`. `tests/CLAUDE.md` gets a line on the helpers. Don't touch layout scenes.
- Add helpers to `GameTest`:
  - `bottomless_bins()`: every ItemBin under the post office becomes active and bottomless (`max_stock = -1`, and from step 3 also `stored = false`), as on Split.
  - `clear_village_safe_zone()`: frees Wild's `VillageSafeZone`, for pest tests that need beetles on the village side.
  - `no_pest_drop()`: clears the PestSpawner's `drop_item` and every pest's, so a knocked-over beetle gets up again as on Split. This is for tests of getting up, `down_time` and going back to the route.
  - Tests that pack call `bottomless_bins()`. Tests that used Home5, or Split's routes or spots, are changed to use Wild's.
- Measured before writing this: with `start_id = "wild"`, 4 tests fail.
  - `day_board_test`: it expects the plan of Split's week.
  - `pest_lunge_test` and `pest_patrol_test`: the beetles are inside the village safe zone.
  - `walk_distances_test`: Wild has 4 homes.

  Packing tests passed because Wild's bins weren't stored yet. Step 7 is when `bottomless_bins()` starts to matter.
- Done when: the whole suite passes with `start_id = "wild"`. No test loads Split or Open except `layouts_test` and `layout_loader_test`, which are left for step 2.
- Tests: no new behaviour. Each changed test still checks what it checked before. Note in the Log any check that was dropped or loosened, and why.

### 2. Delete Split and Open (main session) [after: 1]
- Files:
  - `greybox_board.tscn`: layouts = [wild].
  - Delete `layouts/split.tscn`, `layouts/open.tscn`, `data/run/layouts/open_week.tres`, and their `.uid` files, through godot-ai or the editor.
  - `tests/layouts/layouts_test.gd` and `layout_loader_test.gd`: rewritten for one layout.
  - `tests/layouts/wild_test.gd`: drop `_check_other_layouts`.
  - Comments that name Split or Open.
- Done when: the game starts on Wild, holding N restarts it on Wild, and nothing references the deleted files (`grep -ri 'split.tscn\|open.tscn\|open_week'`).
- Tests:
  - `layouts_test`: the list is exactly ["wild"].
  - `layout_loader_test`: a saved choice of "split" loads Wild without an error, and `switch_to(0)` reloads Wild.

### 3. Stored bins (implementer) [after: 2]
- Files: `item_bin.gd`, `item_bin.tscn` (the `Count` Label3D), `systems/day/day.gd`, `tests/test_base.gd` (`bottomless_bins` clears `stored`), new `tests/packing/stored_bin_test.gd`.
- Done when: a stored bin starts at `start_stock`, `deposit` raises the count and `take` lowers it, it never regrows, it can't be taken from at 0, the label shows the count, and a new day resets it.
- Tests (`stored_bin_test`):
  - A stored bin with `start_stock` 0: `can_take()` is false and `take()` is null. This fails if stored is ignored.
  - `deposit(2)` makes `stock()` 2, then two takes work and a third is null. This fails if deposit or take don't count.
  - After 30 s, nothing has regrown. This fails if the regrow clock runs for stored bins.
  - The `Count` label text matches the stock after each change. It's hidden on a bottomless bin.
  - `reset_stock()` brings a stored bin back to `start_stock` and a `max_stock` bin back to full. Emitting `Day.day_started` does the same, which fails if Day doesn't call it.
  - Picking from a stored bin with stock gives an unpacked item in hand (the existing path).

### 4. The bag (implementer) [after: 3]
- Files: new `entities/elf/elf_bag.gd`, `elf.tscn` (the child node and the icon row), `elf.gd` (`bag_size` and the walk-over split), `elf_reach.gd` (keeps gathered items out of the hand path), `package.gd` (`gathered`), `pest.gd` (`_drop` sets it), `systems/day/day.gd` (clears bags), `tests/hazards/pest_drop_pickup_test.gd`, new `tests/elf/bag_test.gd`.
- Done when: walking over a loose gathered item bags it, even while carrying; every other package still goes to the hands; a full bag leaves gathered items on the ground; and the icons show the contents.
- Tests (`bag_test`):
  - Walk over a loose gathered lamp: the bag has 1, the elf's hands are empty, and the lamp is freed.
  - Carrying a box, walk over a gathered lamp: the bag gains it and the box is still carried. This fails if the bag needs empty hands.
  - Walk over a loose packed box, and over an unpacked item that isn't gathered: each goes to the hands, not the bag. This fails if the bag takes everything.
  - With 3 bagged, walk over a fourth gathered item: it stays loose on the ground and the hands stay empty. A press on it doesn't pick it up either.
  - A beetle's drop is gathered (`Pest._drop` sets the flag). Update `pest_drop_pickup_test`: its pickup now goes to the bag.
  - Icons: the visible slot models match the bag's items, and the row is hidden when empty.
  - A pest doesn't target an elf whose only load is a bagged item: put a pest facing the elf within `spot_range` and check it stays on its route.
  - `Day.day_started` empties the bag.

### 5. Deposit (implementer) [after: 4]
- Files: `elf_bag.gd`, new `tests/elf/bag_deposit_test.gd`.
- Done when: entering the post office room empties the bag into the matching stored bins, with a "+N" popup. Items with no stored bin of their own stay in the bag.
- Tests:
  - With the lamp and spore bins made stored (from `bottomless_bins()`, then set `stored = true`), put a lamp and a spore jar in the bag outside the room and walk in. The lamp bin and spore bin each go up by 1, and the bag is empty. This fails if the deposit misses an item or the room check is wrong.
  - With the fishbowl bin bottomless, a bagged fishbowl stays in the bag after walking in.
  - Standing just outside the room deposits nothing.
  - A FloatingText appears.

### 6. Harvest the spore patch (implementer) [after: 5]
- Files: `item_bin.gd` (`harvest`, `harvest_time`, a ProgressRing child added in code), `elf_reach.gd`, new `entities/elf/elf_gather.gd`, `elf.tscn`, `elf.gd` (forwarding), `world/props/spore_patch/spore_patch.tscn` (`harvest = true`), and `tests/packing/bin_stock_test.gd` plus any test that takes from the patch by a press. New `tests/elf/harvest_test.gd`.
- Done when: holding at the patch bags one spore per `harvest_time`, and stops at a full bag, an empty patch, a let-go or leaving reach. A press never takes a spore into the hands.
- Tests:
  - Hold for 2.5 × `harvest_time`: the bag has 2 and the patch has 1. This fails if the ring doesn't repeat or takes too fast.
  - Let go at 0.5 × `harvest_time` and hold again: there's still nothing at 0.9 × `harvest_time` after the second press. This fails if progress is kept.
  - A full bag: holding takes nothing.
  - A tap (press and release) puts nothing in the hands.
  - A beetle in whack reach: the press whacks and doesn't start a harvest.
  - The target marker is on the patch while it can be harvested.

### 7. Wild: stored bins, the bag and harvesting (main session) [after: 6]
- Files: `wild.tscn` (LampBin and SporeJarBin active and stored, with start 0; FishbowlBin bottomless) and `tests/layouts/wild_test.gd`, plus any test that packs a lamp or spore jar on Wild and now needs `bottomless_bins()`. The spore patch already harvests (step 6 set it in `spore_patch.tscn`). After editing, reload Wild in the editor (`force_reload`) and check the overrides survived.
- Done when: on Wild, lamps from beetles and spores harvested from the patch go into the bag, are deposited, and are then packed. The bins show counts and start each day at 0.
- Tests (`wild_test`): LampBin and SporeJarBin are active and stored with stock 0 at the start of a day; FishbowlBin is bottomless; the spore patch has `harvest` on.
- **Playtest A.**

### 8. Fishing spot (implementer) [after: 7]
- Files: new `world/props/fishing_spot/fishing_spot.tscn` and `fishing_spot.gd`, `elf_gather.gd`, `elf_reach.gd` (`gather_target` includes spots). New `tests/props/fishing_test.gd`, which places a FishingSpot in the test itself; `wild_test` checks the real one in step 9.
- Done when: the cast, the wait, the bite window, and each outcome work as in Rules, and one elf at a time can fish.
- Tests (`bite_min = bite_max = 1.0`, `bite_window` read from the node):
  - Hold for `cast_time`, wait 1.0 s, then press inside the window: the bag gains the item. This fails if the window is missed or the item isn't bagged.
  - A press at 0.5 s: no item, and the spot is free again.
  - No press: after `bite_window`, no item, and the spot is free.
  - Walking out of reach mid-wait cancels it.
  - A second elf can't cast while the first fishes.
  - Carrying a box, or with a full bag, holding doesn't cast.
  - Fishing doesn't change the global random rolls: call `randf()` after a fishing round and compare it with a run where no spot exists. This fails if the spot uses the global RNG.

### 9. Wild: fishing (main session) [after: 8]
- Files: `wild.tscn` (FishingSpot placed on the village bank; FishbowlBin stored, with start 0) and `wild_test.gd`. Reload in the editor.
- Done when: every Wild item is gathered: spores harvested, lamps from beetles, and fish caught.
- Tests (`wild_test`): one FishingSpot, with `item` = fishbowl, inside the village safe zone; FishbowlBin stored at 0.
- **Playtest B.**

### 10. Docs (docs-keeper) [after: 9]

## Out of scope / open questions
- Beetles caring about the bag (chasing, spilling). Try it if the bag feels too safe.
- Stock carrying over between days, as a first step toward progression.
- Renaming `split_week.tres`, and removing the layout switch now that there's one board.
- Roaming customers (the next spec, after playtest B).
- Phone controls: harvest and fishing use the existing hold-to-act button. Check it after playtest B.
- How patience copes with empty bins at the start of a day: tune after playtest A.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Tests onto Wild | godot-implementer | 109k / 42 | None. Checks changed to fit Wild: board_test 5 homes and colours became 4 and the deep-yard minimum 3.5 became 3.0 (3.5 only held on Open); day_board_test accepts any `*_week.tres` (Wild plays `split_week`); walk_distances counts the board's homes. wild_test's Split/Open check went here rather than step 2. |
| 2. Delete Split and Open | main session | - | layout_loader_test needed no rewrite (it uses its own test layouts); the saved-"split" fallback and `switch_to(0)` checks went into layouts_test on the real board. pest_board_test switched to index 1, now `switch_to(0)`. |
| 3. Stored bins | godot-implementer | 65k / 30 | None. Added `empty_count_color` (the grey at 0). The no-regrow check waits 4 × a 0.3 s `regrow_time` rather than 30 s. The implementer has no godot-ai tools, so the main session reloads edited scenes. |
| 4. The bag | godot-implementer | 107k / 37 | None. pest_drop_pickup_test no longer packs the drop (a gathered lamp can't reach the hands); it checks the drop is bagged. Icon row turns to the camera's yaw only; its height, spacing, scale and disc are exports on ElfBag. |
| 5. Deposit | godot-implementer | 58k / 15 | None. Deposits every frame while inside (not only on entering), so a kept item goes in once its bin is stored. Popup height 2.7 m and font 64 are exports on ElfBag. |
| 6. Harvest the spore patch | godot-implementer | 102k / 30 | None. Beyond the spec: the marker leaves the patch with a full bag, and walking out of reach and back needs a new press. Two elves on one patch share one ring. |
| 7. Wild: stored bins, bag, harvest | main session | - | layouts_test now allows a pest-drop item and a spore patch alongside a bin of the same item (deduped ids). No packing test needed `bottomless_bins()` beyond board_test. |
| 8. Fishing spot | godot-implementer | 84k / 30 | None. Once an elf is fishing, `whack_target()` is null and `gather_target()` is its own spot, so every press reels in (no `elf.gd` change). Cancels silently on let-go mid-cast, leaving reach, carrying, or a full bag; a full bag at the catch shows "Got away!". |
| 9. Wild: fishing | main session | - | Spot at (4, 0, -0.6), turned to face the creek; its `Bobber` moved from 2.2 m to 1.8 m out so it lands mid-creek, not on the far bank. wild_test checks the bobber is in the water. |
