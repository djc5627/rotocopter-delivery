# Spec: the race, round 3: the growing week
Status: built (2026-12-24), awaiting a playtest. Branch: `feature/race` (carries on from [round 2](race_round_2.md)).

## Goal

The week grows. Monday is a small, safe map with two things to order. Each evening you pick one of two cards, and it changes the days to come: a new place, a new kind of order, or Friday's trouble. No week opens everything, so no two weeks play the same. Each day also hides a side job or two worth a star, and stars pay for upgrades in the evening shop.

It replaces round 2's steps 7 to 12 and comes from [the brainstorm](../ideas.md#a-growing-map-and-bonus-stars-brainstorm) of 2026-12-24. Everything needed to build it is in this file: where it differs from the two older race specs, this one counts. It's built in one go, then playtested.

**What the playtest answers:** does the week feel like it's growing, and is picking a card a real choice?

### Asked for by the user (2026-12-24)
- The map starts smaller, never empty, and opens up over the week. By Friday not everything is open.
- Spores and beetles are one place with one thing to order. The other choice is a firefly glade guarded by one big moth. Every week has some combat.
- Cards: fragile boxes, a three-part order, "Surprise me!". On Friday: more enemies, rush hour or a short day.
- Fragile: a sealed box breaks if it's thrown and lands on the ground. Thrown at a customer who catches it, it's fine. What was inside spills out.
- Stars are for side jobs, partly hidden, not for serving more: beat the guard, catch the big fish, chop the old tree, and knock the raider over (thrown or whacked) while he has a package.
- A bell ends the day, and only works once everyone's been served.
- Stock resets every night, as now.
- Meeting the minimum earns the day's part as scrap, and the gold customer makes it the fine one.
- Three quick screens in the evening: results, card, shop. No mocks before the build.

### Defaults approved with this spec
**These changed something the user had picked or agreed to:**
- **Friday's trouble pays cash on Thursday evening,** to spend in the shop straight after. This replaces the rewards on the cards as first offered: the guard's star no longer pays double, and deliveries on the short day don't pay more. There's no shop on Friday, so money earned that day buys nothing.
- **Small beetles give nothing when beaten.** They're only in the way of the spores and the guard, and the guard's star is the reward. The other choice is a few dollars each.
- **The big fish gives three fishbowls,** not a golden one, which would turn into a normal one in its bin.

**Claude's own picks:**
- **Customers reach for a throw** in a fragile week. Without that, a throw would need fine aiming.
- **A gold order for Monday:** the Fish Stump (fishbowl + log), as neither recipe there is now can be made on Monday.
- **Only a throw breaks a fragile box.** One set down, knocked out of an elf's arms or dropped by the raider is fine.
- **You have to pick a card,** but can ignore the shop.
- **The Best record** is the best copter, then the most stars, then the most money.
- The minimums (5, 6, 7, 8, 9) and each day's number of customers stay as they are.
- All numbers below are starting values.

## Rules

# The week

### Cards
- An evening offers two cards and one is picked. It counts from the next morning to the end of the week.

| Evening | The two cards |
|---|---|
| Monday | Beetle rocks, firefly glade |
| Tuesday | Fragile boxes, and one of the two new orders, by the run's seed |
| Wednesday | The two left of these three: fragile boxes, three-part order, Surprise me! |
| Thursday | Two of Friday's three troubles, by the run's seed |

- The same seed and the same picks always give the same cards.
- A lost run, "Start over" or a new run forgets every card.

### The back-right corner
What stands behind the creek is one of three:
- **Overgrown** (Monday, and any run with no place picked): brambles fill it. Nobody and nothing gets in: a wall 3 m high stands on the creek's far bank and across both bridges, so throws bounce back too. No beetles and no guard.
- **Beetle rocks:** the danger zone as it is today, with 2, 3, 3 and 4 beetles from Tuesday to Friday, and the guard. Small beetles drop nothing.
- **Firefly glade:** fireflies to catch, the big moth, and no small enemies.

### The firefly glade
- `FireflyGlade.count = 6` fireflies drift about at 0.8 m/s, never leaving the glade.
- An elf within `Firefly.shy_range = 1.6` (m) makes one dart away at 2.6 m/s for `dart_time = 1.5` (s). Then it rests for 1 s, still and brighter, before it can dart again. (Elves walk at 3 m/s.)
- An empty-handed press of Use catches the nearest one within `Firefly.catch_range = 1.4` (m) in the whack cone. A moth in whack reach is whacked first. It drops one lamp on the ground, as harvesting does.
- A caught one comes back `return_time = 8` (s) later at a random spot in the glade, away from the elves. Its generator is its own.
- **The big moth** has the guard's numbers and moves, with its own model. Its beat goes through the middle of the glade.

### What customers order
A place brings one item and one recipe. Monday's two items are there all week, so there are never more than three single items.

| | Monday | Beetle rocks | Firefly glade |
|---|---|---|---|
| Single items | Fishbowl, firewood | + spore jar | + lamp |
| Recipe | Fish Stump (fishbowl + log) | Mushroom Log (spore jar + log) | Glowing Tank (lamp + fishbowl) |
| Three-part order | - | Mushroom Pond (fishbowl + log + spore jar) | Moonlit Pond (fishbowl + log + lamp) |

| Day | Favourite | The day's recipe |
|---|---|---|
| Monday | Fishbowl | Fish Stump (only the gold customer wants it) |
| Tuesday | The place's item | The place's |
| Wednesday, Thursday | Firewood and fishbowl, in an order picked by the seed | The three-part order if it was picked the evening before, else the Fish Stump |
| Friday | The place's item | The three-part order if the run has it, else the place's |

- `DayDemand.FAVOURITE_SHARE = 0.6` (rounded up) of the single orders are the favourite. The rest are split between the other open items, the one with fewer getting at least one. (Round 2's quiet item came to none on small days.)
- One recipe a day, for the gold customer too. How many customers want it, the waves and "gold first" stay as in round 2.
- **Pay** (`DeliveryItem.pay_bonus`): firewood and lamps $4 more than a fishbowl or a spore jar, a two-part recipe $8 more as now, and a three-part order $20 more.
- **Only what's open shows:** the recipe board lists the week's recipes, and the bin of an item the week doesn't have is shut with a lid and takes nothing.

### Surprise me!
- From the day after it's picked, `DayDemand.SURPRISES = 2` of each day's orders for the favourite become "Surprise me!", never in the first wave. The other items keep all of theirs.
- Their bubble and ticket show a big "?". They take any sealed package, by hand or by throw.
- They pay for what's in it as usual, plus `Deliveries.surprise_bonus = 4` ($) for each thing inside.
- A package lying or thrown near two customers goes to the one who ordered exactly that first. The tick over a box ignores surprise orders, or it would always show.

### Fragile boxes
From the day after it's picked, to the end of the week:
- Every sealed package has red tape on it. A thrown one breaks where it first hits anything but a customer it's for: the ground, a tree, the raider (who still goes down) or a customer it isn't for.
- **Broken:** the box bursts and each thing inside lands loose on the ground. The box's wood is lost. Within 2 m of its customer still counts as broken.
- **Caught:** a waiting customer it's for catches it if it passes within `Package.catch_reach = 1.0` (m, flat) of them, no higher than 2 m. They only catch what's for them.
- Set down within 2 m of its customer, it still counts as today.
- Every delivery pays `Deliveries.fragile_bonus = 4` ($) more, however it's made.
- Items, open boxes and empty boxes are thrown as usual.

### Friday's trouble

| Card | Friday | Paid on Thursday evening |
|---|---|---|
| More enemies | Two more beetles. In the glade, two small moths, which are beetles with another model | $50 |
| Rush hour | Three more customers in the last wave, with the same minimum | $40 |
| Short day | The clock is 60 s shorter | $60 |

# The day

### The bell
- A bell on a crooked post stands at the post office. An empty-handed elf holds Use at it for `DayBell.ring_time = 2.0` (s), with the bell swinging harder and harder, and the day ends. Letting go loses the progress.
- **It only works once every customer of the day has been served, the gold one too.** Until then a press of Use at it, with nothing better in reach, shakes it and pops how many are left: "3 to go!".
- The day never ends by itself: it's the bell or the clock. With nobody left, the count reads "Ring the bell when you're done!". Ringing early pays nothing extra.

### Side jobs and stars
- A day has one or two side jobs, and each is worth one star. Serving more no longer earns any, and neither does the minimum. A week has 9.

| Day | Jobs |
|---|---|
| Monday | One of the big fish, the old tree and the raider |
| Tuesday to Friday | The guard, and the next of those three |

- The three come in an order shuffled by the run's seed, then start again, so no day repeats the day before's.
- **You can see that something's odd, but nothing says what to do.** The old tree, the big fish and the raider's gold sack are only there on their own day.
- A star pops up where it was won, and one on the HUD lights up. It pays `Run.star_bonus = 20` ($) as the day ends, if the day is passed.

| Job | How | Also |
|---|---|---|
| Guard | Beat the guard or the big moth | The corner's small enemies leave, and none come back that day |
| Big fish | See below | Three fishbowls land on the bank |
| Old tree | `OldTree.hits = 40` whacks, by any elves | Six logs. It's a stump for the rest of the day |
| Raider | Knock him over, by a throw or a whack, while he has a package | The package drops, as now |

- **The big fish:** its shadow circles the pond, once round in 12 s. If it passes within 0.8 m of a bobber that's out and waiting, it bites. Then the elf presses Use on each of `big_presses = 4` "!", each open for 0.7 s, half a second apart. Miss one, or press early, and it gets away and comes back 10 s later.
- **The old tree** is one of the five, bigger and with a grumpy face. It gives no logs until it falls.

### Seeing it
- **HUD:** the star row has as many stars as the day has jobs. The count reads "3 / 5" up to the minimum, then "4 left".
- **Results:** a picture for each of the day's jobs, in colour if you won its star and as a dark outline if not. "Star bonus $20" when there is one.
- **Friday:** "Stars 6 / 9".

# Getting stronger

### Scrap and fine parts
- Passing Monday to Thursday earns that day's part as scrap, if the gold customer wasn't served. Serving them wins the fine one, as now. So scrap only comes on a day the clock ended.
- It comes on the results screen ("Wheels!", with the picture) and works from the next morning.
- A scrap part's boost is `CopterPart.scrap_amount`, and its look `scrap_model`.
- Friday's gold customer offers the first part that's still scrap. With all four fine there's none, as now.
- So a won week always has a whole copter, worth 4 to 8 points:

| Points | Verdict |
|---|---|
| 8 | "It flies like a dream!" |
| 6 or 7 | "It flies. Mostly." |
| 5 | "It hops." |
| 4 | "It's a lovely bench." |

### The shop
- The evening's third screen, Monday to Thursday. There's none on Friday or after a lost day. Money is the run's money, shared.
- It offers two upgrades you don't own, by the run's seed and the day, at `Upgrade.price = 60` ($). Only ones that do something in this week's place. With one left it shows one, and with none it reads "Sold out!".
- Each can be bought once a run and starts the next morning:

| Upgrade | Changes |
|---|---|
| Extra heart | `ElfHearts.max_hearts` 3 to 4 |
| Sharp axe | `ChoppableTree.hits_per_log` 3 to 2, and the old tree's hits by the same share |
| Good bait | `FishingSpot.bite_min` and `bite_max` halved |
| Tape gun | `PackingTable.craft_time` and both `ItemSlots.seal_time` halved. Not sealing on the ground |
| Scarecrow | The raider's first delay and interval doubled |
| Rich soil (beetle rocks only) | The spore rocks' `ItemBin.regrow_time` halved, 10 s to 5 s |
| Soft slippers (glade only) | `Firefly.dart_time` halved, 1.5 s to 0.75 s |

- A card shows a big picture, a name, a few words and a price. One you can't afford is greyed, and picking it shakes it. A bought one shows a tick.
- Below them is "Tomorrow: lots of spore jars!", which depends on the card just picked, and the Start button ("Start Tuesday"). Only that button starts the day, so nobody skips the shop. The cursor starts on the first card you can afford, or on Start if there's none.

### The evening's screens
1. **Results,** as now, with the button "Next" and without the "Tomorrow" line, as the card decides that. After Friday or a lost day it's the only one.
2. **Pick a card:** two big cards side by side, each with a picture, a name and one short line. A press takes the one the cursor is on: it pops, the other drops away, and the shop follows 0.8 s later.
3. **The shop.**

- Any player moves the one shared cursor. Grab, Enter or A picks, and a tap does on a phone. Each screen ignores presses for its first 0.8 s, so nobody skips one by accident.

## Look

Per [visual style](../../design/visual-style.md). Judge each from the game's camera, on Forward+ and Compatibility.
- **Overgrown corner:** big dark green bramble mounds with fat thorns and a few pale flowers, low enough to see they fill the corner. Rough planks nailed across both bridges.
- **Firefly glade:** a deep blue-green ground patch, tall round ferns and glowing mushroom stumps round the edge, open in the middle. **Fireflies** are fat glowing balls with a face and two tiny wings, as big as an elf's hand, and lamp yellow.
- **Moths:** the big one as large as the guard: furry body, wide patterned wings held flat, feathery antennae, big staring eyes. It has to rear up and glow red before a lunge as clearly as the beetle does. The small one is the same at beetle size.
- **New orders:** firewood is a bundle of logs tied with rope. The Fish Stump is a fishbowl on a stump. The Mushroom Pond and Moonlit Pond are the same with mushrooms, or a little lamp, beside it. "Surprise me!" is a fat "?".
- **Fragile tape:** a red band round the box with a white cracked-glass mark.
- **Side jobs:** the old tree is 1.3 times the size with a big drawn face. The big fish is a dark shadow longer than an elf. The raider's sack turns gold.
- **Cards:** paper cards like the order tickets, each with one big sticker. Places show their guard, and troubles are edged in red.
- **Bell:** brass-coloured, as big as an elf's head, on a crooked post with a rope.
- **Scrap parts** are household things, funny and different in shape from the fine ones: barrel-lid wheels, a kettle engine, an umbrella propeller, a cowbell horn.
- **Upgrades:** a small toy model each, shown as a sticker.
- **Placeholders until step 20:** the bell is a rough ToyPart one, scrap parts are the fine ones tinted brown, and cards and upgrades show existing stickers.
- **No new sounds.** `/pick-sounds` after the playtest.

## Where it fits

- **`systems/run/week_card.gd`** (`class_name WeekCard extends Resource`): `id`, `kind` (PLACE, ORDER, FRAGILE, TROUBLE), `title`, `text`, `picture`, `cash`, `item` and `recipe` (a place's), `corner` (a place's scene). **`data/cards/*.tres`**, eight of them.
- **`systems/run/card_deck.gd`** (`class_name CardDeck`, static): `offers(evening)`, `card(id)`, `pick(id)`, `auto_pick()`. Seeded by `hash([run_seed, "cards", evening])`, so no other roll moves. `auto_pick()` keeps a pick already made that evening, and else takes the first card. **Monday's first card is always beetle rocks,** or `CardDeck.debug_place` if it's set.
- **`systems/run/run_state.gd`:** `cards: Array[StringName]`, `upgrades: Array[StringName]`, `place()`, `has_card(id)`, `todays_jobs()`. Cleared in `start_new_run()` **and** `reset()`. `is_open(item)` says whether the week has an item, and is always true with no run going.
- **For tests, `RunState.forced_place`:** `place()` returns it from Monday on, whatever the cards say, so the corner, the bins, the recipe board and the orders all agree. `GameTest` sets it to `beetle_rocks`, so today's board tests keep the danger zone. Tests that need lamps as well call a new `GameTest.open_every_bin()`.
- **`systems/run/run_debug_skip.gd`:** `debug_place`, also `?place=firefly_glade` in the page's address beside `?day=3`, so either place can be reached before there's a card screen.
- **`systems/run/day_demand.gd`:** favourite, recipe, open items and the bag now come from the day and the cards. `RunState.favourite()` goes.
- **`systems/board_layout/board_corner.gd`** (`class_name BoardCorner extends Node3D`): a corner scene's root, with `pest_counts`, `pest_scene`, `guard_scene`, and its own `PestRoutes`, `GuardRoute` and ground patch. **`levels/greybox_board/layouts/corners/`**: `overgrown.tscn`, `beetle_rocks.tscn`, `firefly_glade.tscn`.
- **`LayoutLoader`** puts the corner under the layout before it applies it. It runs before `Run` starts a run, but after `RunDebugSkip._enter_tree`. `BoardLayout.pest_drop` goes. Beetle rocks' `pest_counts` stays `[2, 2, 3, 3, 4]`: Monday's 2 is only for tests, which run on day 0.
- **`entities/firefly/`:** `firefly.gd` (`class_name Firefly`, group `fireflies`) and `firefly_glade.gd` (`class_name FireflyGlade`). `ElfReach.use_target()` and `Elf._handle_use()` learn about them.
- **`entities/hazards/moth/`:** `big_moth.tscn` (inherits `guard.tscn`), `small_moth.tscn` (inherits `pest.tscn`), `moth_model.gd`.
- **`entities/items/delivery_item.gd`:** `takes_any` (for `data/items/surprise.tres`) and `plural_name`, since "firewoods" is wrong. `DeliveryRules.goes_to()` reads `takes_any`.
- **Fragile:** `CustomerSpawner.catches_throws` is already there, off. `Package.fragile`, `break_open()` and `catch_reach` are new. Today a catching customer takes anything sealed, which this has to fix (a known gap in [playtests](../playtests.md)).
- **`entities/post_office/day_bell.gd`, `day_bell.tscn`** (`class_name DayBell`, group `day_bells`, signal `rung`): worked like `PackingTable.work()`, through `ElfPack` and `ElfReach.use_target()`. It must never refer to `Elf`.
- **`systems/side_jobs/side_jobs.gd`** (`class_name SideJobs`, a node on the board, group `side_jobs`): today's jobs, `win(id, position)`, `star_won(id, position)`, `won()`. `Day` loses `stars_at()`, `next_star_at()`, `star_count()` and `MAX_STARS`.
- **`systems/run/upgrade.gd`** (`class_name Upgrade extends Resource`: id, name, text, price, picture, and `place` for one that needs it), **`data/upgrades/`**, and **`systems/run/shop.gd`** (`class_name Shop`: the offers and buying, no UI). `RunBoosts` applies them, as it does the copter's parts. `ElfHearts` fills its hearts in `_ready`, so the extra one has to be filled in after.
- **`ui/evening/`:** `evening.gd` (`class_name Evening`: which screen is up, and starting the next day, taken over from `DayResults`), `card_pick.gd` (`CardPick`), `evening_shop.gd` (`EveningShop`).
- **`common/utils/menu_push.gd`:** `PauseMenu`'s stick reading, now with three users.

## Steps

Every step leaves the whole suite passing and the game playable from Monday to Friday, and updates tests that expected the old rules. A step that needs a node on the board makes it in its own test, and that test uses the board's node once there is one. The main session makes every edit to a scene under `levels/` or to `post_office.tscn`. New `class_name`s need an `--import` first.

# Part one: the week grows

### 1. Cards (implementer) [after: -]
- Files: `systems/run/week_card.gd`, `card_deck.gd`, `run_state.gd`, `run.gd`, `run_debug_skip.gd`, `data/cards/*.tres`, `tests/test_base.gd`.
- Done when: each evening offers what the table says. Until step 10 the first card is picked by itself as the day ends, so the results already know tomorrow. The debug skip and `?day=N` do the same for each evening they pass.
- Tests: `tests/run/card_deck_test.gd`, over 50 seeds: each evening's kinds; Monday's first card is beetle rocks; Wednesday offers exactly the two not picked on Tuesday, whichever that was; the same seed and picks give the same cards, and seeds differ; `?day=5` has four cards, and `?place=` the glade among them; a pick already made is kept; a loss, a new run and `reset()` forget them; a trouble's cash is paid once.

### 2. What's ordered each day (implementer) [after: 1]
- Files: `day_demand.gd`, `run_state.gd`, `run.gd`, `delivery_item.gd`, `data/items/firewood.tres`, `fish_stump.tres`, `lamp.tres` (pay), `recipe_book.tres` (existing models for now), `item_bin.gd` (shut), `recipe_board.gd` (the week's recipes only), `tests/test_base.gd`.
- Done when: every row of the two order tables holds, but for the three-part orders, on the map as it is today. Until step 3 the danger zone is still there on Monday, with nothing in it anyone wants.
- Tests: `day_demand_test`, over 50 seeds and both places: favourites and recipes by day; no favourite two days running; nothing ordered that the week doesn't have; every open item ordered at least once a day; two logs seal into firewood, and one still makes nothing; a shut bin takes nothing; with no run going every bin is open.

### 3. The corner as a scene of its own (main session) [after: 2]
- Files: `board_corner.gd`, `corners/beetle_rocks.tscn`, `corners/overgrown.tscn` (rough brambles), `wild.tscn`, `board_layout.gd`, `layout_loader.gd`, `pest_spawner.gd`.
- `BoardGround` reads its patches from under the layout, so check it finds the corner's.
- Done when: Monday's corner is shut, and from Tuesday it's today's danger zone, with nothing moved.
- Tests: `tests/layouts/corner_test.gd`: Monday has no pests, guard or spore rocks; an elf walking at each bridge and through the creek stays out, and a thrown item comes back; beetle rocks have their counts by day; a beaten beetle drops nothing. The drop tests go.

### 4. Toy models for the new orders (main session) [after: 2]
- Files: `entities/items/models/` (`firewood`, `fish_stump`, `mushroom_pond`, `moonlit_pond`, `surprise`), `recipe_board.gd` (three ingredients, up to four rows no taller than today's two and a half), the bin's lid.
- Done when: each sticker reads in a bubble, on a ticket and on the board, on both renderers.

### 5. Fireflies (implementer, the corner scene by the main session) [after: 3]
- Files: `entities/firefly/*`, `elf_reach.gd`, `elf.gd`, `corners/firefly_glade.tscn` (rough: the patch, the spawner, the guard's beat).
- Done when: two elves can fill the lamp bin from the glade, reached with `debug_place`.
- Tests: `tests/elf/firefly_test.gd`: caught inside the range and cone and not outside; none while carrying; a hazard in reach is whacked instead; it darts, then rests; it never leaves the glade; one lamp each; it comes back after `return_time`; the board's other rolls don't move.

### 6. The glade, the moths and the brambles (main session) [after: 5]
- Files: `corners/firefly_glade.tscn` (with the small moths' routes), `overgrown.tscn`, `entities/hazards/moth/*`, `firefly.tscn`.
- Done when: all three corners match [Look](#look), and the big moth's lunge is as easy to see coming as the guard's.
- Tests: `enemy_looks_test` and `guard_fight_test` run on the big moth too.

### 7. Three-part orders and Surprise me! (implementer) [after: 2, 4]
- Files: `data/items/mushroom_pond.tres`, `moonlit_pond.tres`, `surprise.tres`, `delivery_rules.gd`, `deliveries.gd`, `day_demand.gd`, `customer_spawner.gd`, `box_bubbles.gd`.
- Done when: each card changes the days after it, and not before.
- Tests: `tests/delivery/new_orders_test.gd`: three things in any order make it and two of them don't; a surprise customer takes a single, a recipe and a three-part order, and pays for each thing inside; none in the first wave, and every open item is still ordered; an exact order beats a surprise beside it; no tick for a surprise alone.

### 8. Fragile boxes (implementer) [after: 7]
- Files: `package.gd`, `package_look.gd`, `deliveries.gd`, `customer_spawner.gd`, `run.gd`.
- Done when: every line of [Fragile boxes](#fragile-boxes) holds, and a week without the card plays as before.
- Tests: `tests/delivery/fragile_test.gd`: breaks on the ground 1.5 m from its customer, on a tree and on the wrong customer; caught at 0.9 m and not at 1.2 m; the raider goes down and the box breaks; set down, knocked loose and dropped by the raider it's whole; a three-part order spills three things; the bonus on all three kinds of delivery; without the card, a throw landing 1.5 m away is still a delivery.

### 9. Friday's trouble (implementer) [after: 6, 8]
- Files: `run.gd`, `pest_spawner.gd`.
- Done when: each card changes Friday as its row says, and no other day.
- Tests: `tests/run/trouble_test.gd`: Thursday is the same with and without each card; the glade gets two small moths and beetle rocks go from 4 to 6; rush hour's extra three all come out and the minimum stays; the short day still adds the horn's seconds.

### 10. The card screen (main session) [after: 4, 9]
- Files: `ui/evening/evening.gd`, `card_pick.gd`, `common/utils/menu_push.gd`, `day_results.gd`, `run.gd`, `run_debug_skip.gd`, `pause_menu.gd`, `greybox_board.tscn`.
- `Evening` starts the next day in place of `DayResults`, and has to call `save_boxes` first, as that did. The skip on an evening screen goes to the next one, taking the card under the cursor. The automatic pick stays for a day that's skipped.
- Until step 19, "Tomorrow: lots of ...!" shows for 2 s after the pick, before the next day.
- Done when: results, then cards, then the next day, with a controller, the keyboard or a tap, and the two cards read in a second.
- Tests: `tests/ui/card_pick_test.gd`: the cursor by stick and key; a press in the first 0.8 s does nothing; the picked card is the run's, once; tomorrow's favourite is the one that then comes; none after Friday or a loss; it fits a phone held sideways. `pause_test`, `run_debug_skip_test` and `box_keeper_test` pass on the new way in.

# Part two: the day

### 11. The bell (implementer, the scene line by the main session) [after: 3]
- Files: `day_bell.gd`, `day_bell.tscn` (rough), `post_office.tscn` (try the shelf's right end), `elf_pack.gd`, `elf_reach.gd`, `elf.gd`, `day.gd`, `hud.gd`.
- Done when: the day ends at the bell or the clock and never by itself.
- Tests: `tests/day/day_bell_test.gd`: with one customer left it only shakes and says "1 to go!", the gold one too; with none, `ring_time` ends the day as passed; letting go loses it; not with full hands; an elf at the table or shelf never works the bell. Rewrites tests that wait for the early end.

### 12. Side jobs: the rules, the guard and the raider (implementer, the scene line by the main session) [after: 11]
- Files: `side_jobs.gd`, `run_state.gd`, `day.gd`, `run.gd`, `pest_spawner.gd`, `thief.gd` (says whether he had a package), `greybox_board.tscn`, and the plain change in `hud.gd`, `star_row.gd` and `day_results.gd` from the old stars to the jobs' (as many as the day has, with the new count).
- Until steps 13 and 14 add theirs, the raider is every day's second job.
- Done when: stars come only from jobs, nothing uses `MAX_STARS` any more, and beating the guard empties the corner for the day.
- Tests: `tests/run/side_jobs_test.gd`: the guard's star once, and no beetle for 60 s after; the raider's star by whack and by throw with a package, and not without one; serving everyone earns none; $20 each, and nothing on a lost day. `day_hud_test`: one star on Monday and two after; the count below and above the minimum and at none left. `day_test`, `run_test`, `run_results_test` and `run_debug_skip_test` lose the old stars.

### 13. The big fish (implementer) [after: 12]
- Files: `world/props/fishing_spot/fishing_spot.gd`, `big_fish.gd`, `side_jobs.gd`.
- Done when: it can be seen and caught on its day, and the pond is as before on the others.
- Tests: `tests/props/big_fish_test.gd`: no shadow on other days; it only bites a waiting bobber it passes; four presses land it, with three fishbowls and the star; a late or early press loses it and it comes back; ordinary fishing works before and after.

### 14. The old tree (implementer) [after: 13]
- Files: `world/props/tree/old_tree.gd`, `choppable_tree.gd`, `side_jobs.gd`.
- Done when: all three jobs take turns.
- Tests: `tests/props/old_tree_test.gd`: one of the five, only on its day; two elves need half the time; six logs and the star; a stump until the next day. `side_jobs_test`, over 50 seeds: the jobs by day, none twice running, and no raider's star on another job's day.

### 15. Stars on screen (main session) [after: 10, 14]
- Files: `hud.gd`, `star_row.gd`, `day_results.gd`, `side_jobs.gd` (each job's picture), models for the old tree, the big fish and the gold sack.
- Done when: a picture of each job shows something's odd without words, and won and missed ones are told apart on the results.
- Tests: `run_results_test`: the bonus row, each job won and missed, and Friday's total.

# Part three: getting stronger

### 16. Scrap parts (implementer) [after: 15]
- Files: `run.gd`, `run_state.gd`, `run_debug_skip.gd`, `copter_part.gd`, `data/copter/*.tres`, `copter.gd`, `ui/day_results/copter_card.gd`, `day_results.gd` (Best, with `best_copter_stars_<layout>`).
- Done when: a won week always ends with four parts. `?day=N` gives the scrap parts of the days it passes.
- Tests: `copter_parts_test`: passed without the gold customer gives scrap and with them fine; a lost day gives none; `?day=4` has three; Friday offers the first scrap one, and winning it makes it fine; the boost is the scrap one, then the fine one, never both; each verdict; Best by points, stars, then money.

### 17. Upgrades (implementer) [after: 5, 14, 16]
- Files: `systems/run/upgrade.gd`, `data/upgrades/*.tres` (seven), `run_boosts.gd`, `run_state.gd`.
- Done when: owning each one changes what its table row says, from the next morning.
- Tests: `run_boosts_test`: each upgrade's value from the scene's own, never piled up over a reload; the raider's doubled delay survives `Run` setting the day's; an elf starts the day with all four hearts.

### 18. What the shop sells (implementer) [after: 17]
- Files: `systems/run/shop.gd`, `run_state.gd`.
- Done when: every evening's offers and prices follow [The shop](#the-shop), with no screen yet.
- Tests: `tests/run/shop_test.gd`: two a day, Monday to Thursday; never one you own or one for the other place; one left, then none; the same seed gives the same offers; you can't spend more than you have, and the money comes off once.

### 19. The shop screen (main session) [after: 10, 18]
- Files: `ui/evening/evening_shop.gd`, `evening.gd`, `card_pick.gd` (its "Tomorrow" line moves here), `run_debug_skip.gd`.
- Done when: an evening goes results, card, shop, next day, and Thursday's cash can be spent straight away.
- Tests: `tests/ui/evening_shop_test.gd`: buying doesn't start the day; one too dear shakes and stays; a tick on a bought one; "Sold out!" with none left; tomorrow's favourite is the one that then comes; it fits a phone held sideways.

### 20. Pictures (main session) [after: 6, 11, 16, 19]
- Files: `entities/copter/parts/*_scrap.tscn`, `data/upgrades/models/*.tscn`, `day_bell.tscn`, `data/cards/*.tres`.
- Done when: no placeholder from [Look](#look) is left, on both renderers.

### 21. Two whole weeks (main session) [after: all]
- Play one week of each place with a script, on the board: every card, job and evening screen, with pictures. Fix what's off.
- Tests: `tests/board/growing_week_test.gd`: Monday to Friday in each place with the debug skip and `debug_place`, checking the corner, the orders and the cards each morning.

**Stop here for the playtest.** Set Status: built and run the docs-keeper.

## Out of scope / open questions

**Out of scope:** the cottage across the creek, opening a place by delivering wood to its bridge, new neighbourhoods and the flight, a second fishing spot, saving when the game closes, new sounds.

**For the playtest:**
- Is each pick a real choice, or is one card always better?
- Does Monday with two items feel gentle, or empty?
- Is a firefly week as much fun as a beetle week?
- With fragile boxes, is throwing still worth it? Is reaching 1 m enough?
- Do you find the side jobs without being told? Are they worth leaving the deliveries for?
- Is the guard fair for one player alone? Is there any reason to fight the small beetles?
- With scrap parts for passing, do you still go for the gold customer?
- Are three screens an evening too many? Does anyone buy everything before Thursday?
- Is there anything to do between the last delivery and the bell?
- Are fireflies too easy to catch? A lone elf takes 0.7 s on average, so soft slippers may do little.
- Is a first "!" the moment the fish bites fair?
- Is the old tree seen in the back row, partly behind the HUD's money?
- Is the raider's gold sack noticed?

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 122k / 12 | the star bonus row no longer counts a trouble's cash |
| 2 | implementer | 261k / 38 | with a tree in reach, Use chops it rather than sealing a box of logs beside it |
| 3 | main session | - | a layout says whether it has a corner (`BoardLayout.has_corner`); a beaten beetle always bursts, unless a test turns `Pest.gets_up` on |
| 4 | main session | not counted | the tickets' tabs and the gold ticket take a third ingredient too |
| 5 | implementer | 201k / 36 | the throw at the overgrown corner in `corner_test` now really throws; the firewood model stands on the ground. An elf alone catches one in 0.7 s on average, 1.4 s at most: for the playtest |
| 6 | main session | not counted | the ground is greener than first drawn: in blue it looked like a lake |
| 10 | main session | not counted | built before 8 and 9, which touch other code |
| 7 | implementer | 216k / 36 | `RunState.is_open()` keeps the three-part orders shut until the card; the "?" is drawn as the board loads |
| 18 | main session | not counted | built before 17, as it touches no shared files; a buy is checked against the money, not the offers, so the second one can still be bought |
| 19 | main session | not counted | both screens share `PaperCard`; the title shows the money ("Shop · $95"). The debug skip leaves the shop without buying |
| 17 | main session | not counted | the sharp axe on the old tree waits for step 14 |
| 11 | implementer | 243k / 49 | none; the bell model already matches Look, so step 20 leaves it. No progress ring, only the swing. Ringing with someone lost and the minimum not met loses the day, as the clock does |
| 8 | implementer | 321k / 62 with step 9 | none. A box flies past a surprise customer to an exact one further along; what spills lands on the side it was thrown from |
| 9 | implementer | with step 8 | none. A short Friday's last wave still comes at 210 s of 240, and rush hour's last six share four homes: for the playtest |
| 12 | implementer | 285k / 51 | none. The ids live in `SideJob`, apart from `SideJobs`, so a pond or a tree can name a job without loading the board. Raiders have the gold sack until the star is won |
| 15 | main session | not counted | the models came first, before 12 to 14. A missed job is a flat pale shape: in the dark one the spec had, it was lost on the dark panel |
| 13 | implementer | 176k / 34 | the test of a lost day wins whichever job the day has. The star comes on the 4th press, not as the fish lands |
| 14 | implementer | 160k / 34 | `SideJob.BUILT` and the raider standing in are gone, as all four jobs exist |
| 16 | implementer | 209k / 46 | the umbrella's panels no longer cut into each other |
| 20 | main session | not counted | done early, beside other steps. The bell needed nothing more |
| 21 | main session | not counted | two whole weeks through the real screens, one place and one renderer each. The umbrella got stripes back |
