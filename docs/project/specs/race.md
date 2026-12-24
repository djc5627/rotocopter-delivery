# Spec: the race (prototype)
Status: first half built (steps 1-10) and played on 2026-12-24. Steps 11 to 16 weren't built: [round 2](race_round_2.md) changed the day, and [round 3](race_round_3.md) has its own bell and shop rules, which replace those below. Branch: `feature/race`, cut from `main`.

## Goal

**Deliver packages to build a copter and reach the Old Clock before it strikes.** This is the first test of that idea ([the race](../../design/vision.md#the-race)), on the week and the map there are now.

Today every customer must be served or the run is lost, and money buys nothing. After this, no delivery is forced. Customers go back inside after a while, and one a day offers a part for your copter. Parts make the team better straight away, and on Friday you see what you built.

It's built in two halves, each played before going on:

1. **The chase** (steps 1 to 10): customers leave, one a day offers a part, parts boost the team, the copter fills in on the map, and Friday shows it.
2. **The evenings** (steps 11 to 16): a shop between days, a bell to end the day, and stock kept overnight.

**The question the first half answers:** do you still hurry when nothing forces you to? If not, stop there and rethink before building the second half.

Design refs: [vision](../../design/vision.md#the-race), [visual style](../../design/visual-style.md), [mechanics](../../built/mechanics.md#the-run-on-the-board), [decisions](../decisions.md).

### Asked for by the user (2026-12-23)
- A deadline for the week, not a number of deliveries, and no attacks on the post office.
- Customers go back inside after a while. Their bubble drains, then they look back at the door and shuffle towards it.
- One customer a day offers a copter part. The order is a recipe. Handing it over or throwing it both count.
- The part and its order show from the start of the day.
- Each part helps deliveries as soon as you win it: wheels, engine, propeller, horn.
- In the evening, money buys a scrap version of a part you missed, or one of two random upgrades, on the results screen.
- The day runs to the end of the clock unless someone rings a bell at the post office. Stock is kept.
- Friday ends with a picture of the copter, not a flight yet.
- Missing one part must never make players want to restart.

### Defaults approved with this spec
Claude's picks where nothing had been discussed, or where they change something that was:
- **Friday offers a part you missed.** There are four parts for Monday to Thursday, so Friday is a second chance. With all four won, Friday has no part customer.
- **The part customer is an extra one,** on top of the day's usual customers.
- **Customers stay 80 s,** and the part customer 120 s. One won't go in while a package for them is on its way.
- **Friday evening sells scrap parts too,** before the copter picture, or Friday's money would be worthless.
- **"Trees that give two logs" is replaced.** They already do. The upgrade is a sharper axe instead.
- **The Best record changes** from days finished to the best copter, since every run now reaches Friday.

## Rules

All numbers are starting values.

# First half: the chase

### Customers go back inside
- `DayPlan.stay_time = 80.0` (s) is how long a customer waits, from when they land outside. `Run` copies it to `CustomerSpawner.stay_time`, whose own default is 0, meaning they never leave.
- The bubble over them drains from the top as the time runs down.
- For the last `CustomerSpawner.leaving_time = 10.0` (s) they glance back at their door and shuffle up to 0.6 m towards it. Only the picture moves. The body stays, so they can still be served until the moment they go.
- Then the door opens, they hop back in and it shuts. They say nothing, and nobody loses any money. Their ticket goes, and the cottage is free again.
- **A package on its way holds the door:** at the end of their time they wait up to `door_hold_max = 5.0` (s) more while a package for them is in the air, or in the arms of an elf within `door_hold_range = 3.0` (m).
- Nagging, waves and held-over customers work as today.

### A day can't be lost
- The day ends when the clock runs out, or early once everyone has been served or gone inside. Neither one loses the run.
- "Out of time!", its sound and its red title are gone. Every run plays Monday to Friday.
- The HUD still counts "4 customers left". At 0 it reads "All done!", since some may have gone inside.

### The part customer
- Four parts: wheels, engine, propeller, horn. Their order is shuffled once per run from the run's seed, so no two weeks open alike.

| Day | Offers |
|---|---|
| Monday to Thursday | The next part in that order, whether or not the earlier ones were won |
| Friday | The first part in that order you don't have in its fine version. None left: no part customer |

- The order is a recipe (`RecipeBook`), picked by a seeded generator of its own, so today's homes and orders don't change.
- They come out at a time picked by the same generator, between `DayPlan.part_from = 80.0` and `part_to = 140.0` (s after "Go!"), and stay `DayPlan.part_stay_time = 120.0` (s).
- They're one more than the day's waves, and count in "customers left" and "Served".
- **They never get stuck:** if every cottage is taken when they're due, they get the first one that frees, ahead of anyone held over.
- They pay like any recipe ($20 or $18) and give the part. Missing them loses only that day's chance.
- **From the countdown,** a gold ticket on the left, under the money, shows the order, an arrow and the part. It stays until the part is won (it gets a tick) or they go inside (it fades).
- Their speech bubble has a gold edge, with a smaller gold bubble beside it showing the part. Their normal ticket in the row has a gold edge too.
- The bubble over a box ticks for the part order from the countdown on, as it does for any order.

### What parts do

| Part | Changes | Fine | Scrap (second half) |
|---|---|---|---|
| Wheels | `Elf.walk_speed` (3.0) | 1.2 times | 1.1 times |
| Engine | `Elf.carry_speed_scale` (0.75) | 1.0, so boxes don't slow you | 0.88 |
| Propeller | `Elf.free_throw_distance` (3.5) | 2.0 m further | 1.0 m further |
| Horn | How long customers stay | 25 s longer | 12 s longer |

- Every elf gets it, from the moment the part is won to the end of the week. The horn counts for customers already waiting too.
- Boosts are worked out from the values in the scene, never on top of an earlier boost, so they can't pile up when the board reloads.

### Winning a part
- When the part customer is served, the part hops out as their balloon lifts off, flies in an arc to the copter and fits itself with a squash.
- Its name and what it does pop up once over the copter: "Wheels! You walk faster."

### The copter on the map
- A half-built copter stands on the open ground in front of the post office. Each missing part shows as a plain wooden cut-out of its shape, so you can see what's still to come.
- Elves walk round it. It never blocks a path, a bridge, a bin or the raider's way to the shelf.

### Friday
- After the bell, the results show a picture of your copter, with each part fine, scrap or missing, and how it would fly:

| Points (fine 2, scrap 1) | Verdict |
|---|---|
| 8 | "It flies like a dream!" |
| 5 to 7 | "It flies. Mostly." |
| 2 to 4 | "It hops." |
| 0 or 1 | "It's a lovely bench." |

- Best is the most points, with the run's money breaking a tie. It's saved under new keys (`best_copter_<layout>`, `best_copter_money_<layout>`), so an old record can't be mixed up with it.
- Between days, the results show the same four parts small, so you always know where you stand.

# Second half: the evenings

### The bell
- A bell on a post stands at the post office. An empty-handed elf holds Use at it for `DayBell.ring_time = 1.5` (s) to end the day. Letting go loses the progress, so nobody rings it by accident.
- It can be rung any time after "Go!", even with customers still out.
- The day no longer ends by itself when everyone's gone. It ends at the bell or when the clock runs out. At 0 customers left the HUD reads "Ring the bell when you're done!"

### Stock kept overnight

| What | Next morning |
|---|---|
| The post office's four bins | Keep their counts. Wood is never less than its usual 3 |
| Anything on the table or shelf: items, boxes with what's in them, packages | Same slot, as it was |
| Boxes and packages on the ground in the post office, or held by an elf there | Where they were, as they were |
| Loose items on the ground in the post office | In their bins |
| Open boxes anywhere else | Come back empty where they were, as today |
| Any other loose item or package, and a package the raider is running off with | Gone |

### The shop
- It's part of the results screen, every evening. Money is the run's money, shared.
- **Monday to Thursday:** a scrap version of the oldest part you've missed (if any), and two upgrades you don't own, picked from the run's seed and the day.
- **Friday:** a scrap version of every part you're missing, and no upgrades. The copter picture comes after it.
- `CopterPart.scrap_price = 90`, `Upgrade.price = 60`. For scale, serving everyone on Monday earns about $155.
- A scrap part can still be replaced by the fine one if Friday offers it. The boost and the points become the fine ones.
- Each upgrade can be bought once per run and starts the next morning:

| Upgrade | Changes |
|---|---|
| Extra heart | `ElfHearts.max_hearts` 3 to 4 |
| Sharp axe | `ChoppableTree.hits_per_log` 3 to 2 |
| Good bait | `FishingSpot.bite_min` and `bite_max` halved |
| Rich soil | The spore rocks' `ItemBin.regrow_time` halved (10 s to 5 s) |
| Tape gun | `PackingTable.craft_time` and both `ItemSlots.seal_time` halved. Not sealing on the ground |
| Scarecrow | The raider's first delay and interval doubled |

- **Controls:** any player's stick, D-pad or keys move one shared cursor along the cards and the Start button. Grab or Enter picks. On a phone, tap. Use does nothing here.
- Until now any button started the next day. Now only the Start button does, so nobody skips the shop. The cursor starts on the first card you can afford, or on Start if there's none.
- A card shows a big picture, a name, a few words and a price. One you can't afford is greyed, and picking it shakes it. A bought one shows a tick.
- Friday's Best is worked out after the shop closes, so scrap parts bought that evening count.
- Buying takes the price off `RunState.run_total`, which already has the day's money in it by then.

## Look

- **Gold means copter:** the ticket's edge, the offer bubble and the popup share one gold. Check it against the yellow cottage's roof in a picture. If they're too alike, change the gold.
- **The copter:** about 2.4 m long and 1.6 m tall, a rough wooden frame and seat on two trestles, in cream and dark wood. Parts are chunky and read from the board camera: two fat wheels, a barrel engine with a pipe, a big two-blade propeller, a curly horn.
- **Scrap parts** are household things: barrel-lid wheels, a kettle engine, an umbrella propeller, a cowbell horn. Funny, and different shapes from the fine ones.
- **Missing parts:** flat, pale, unpainted cut-outs.
- **The bell:** brass-coloured, as big as an elf's head, on a crooked post with a rope.
- **Upgrade pictures:** six small toy models, shown as stickers.
- **Show the user mocks** of the copter with its fine parts before step 8 goes in, and of the scrap parts, bell and upgrades before step 15.
- **Placeholders:** until step 8 a part is a ToyPart ball in its colour, and until step 15 upgrades and scrap parts show existing stickers.
- **No new sounds yet.** Winning a part and ringing the bell are key events, so pick theirs by ear (`/pick-sounds`) once the idea has proved itself. The lost-day sound isn't played any more.

## Where it fits

- **`systems/copter/copter_part.gd`** (`class_name CopterPart extends Resource`): `id`, `display_name`, `effect_text`, `color`, `model`, `boost` (enum WALK, CARRY, THROW, STAY), `fine_amount`, `scrap_amount`, and in the second half `scrap_model` and `scrap_price`.
- **`systems/copter/copter_book.gd`** (`class_name CopterBook`) and **`data/copter/`**: the four parts and `copter_book.tres`, loaded when first asked, as `RecipeBook` does.
- **`systems/run/run_state.gd`:** `parts: Dictionary[StringName, int]` (0 none, 1 scrap, 2 fine), `part_order`, `todays_offer(plan)`, `win_part(id)`, `copter_points()`. Cleared in `start_new_run()` **and** `reset()`. The second half adds `upgrades`, `bins` and `things`.
- **`systems/delivery/customer_spawner.gd`:** `stay_time`, `stay_bonus`, `stay_left(customer)`, the part customer (`set_part(part, order, time, stay)`, `part_order()` while it's still to come or waiting), and the signals `customer_served` and `customer_left`. `_check_customers()` already sees both a hand-over and a claimed throw through `has_package`.
- **`entities/characters/character.gd`:** `offer: CopterPart`, `stay_share` (1 down to 0, for the bubble), `show_leaving(share, door)` and `go_in(door)`. `go_in` is `come_out` backwards, sets `gave_up` and is silent. Don't use `give_up()`, which shouts. `lose_customer()` keeps its own path.
- **`systems/copter/part_offers.gd`** (`class_name PartOffers`, a node on the board): hears `customer_served`, calls `RunState.win_part()` and emits `part_won(part, from)`.
- **`systems/run/run_boosts.gd`** (`class_name RunBoosts`, a node on the board): remembers the scene's own values once, then sets them from `RunState` when the board loads and on `part_won`. It must run after `Run` has set the raider's delays, and `ElfHearts` fills its hearts in `_ready`, so the extra heart has to be in before that or filled in after.
- **`entities/copter/copter.tscn`** (`class_name Copter`): `show_parts(parts)`, and a `Marker3D` where each part goes. The results picture uses the same scene in a `SubViewport`.
- **`ui/part_ticket/part_ticket.gd`** (`class_name PartTicket`): the gold ticket.
- **`systems/day/day.gd`, `systems/run/run.gd`, `ui/day_banner/`, `ui/day_results/`, `ui/hud/`:** `out_of_time` goes, and `day_ended` loses its argument. Git keeps the old way if the race doesn't work out.
- **Second half:** `entities/post_office/day_bell.gd` and `.tscn` (`class_name DayBell`, group `day_bells`, signal `rung`), worked like `PackingTable.work()` through `ElfPack` and `ElfReach.use_target()`. It must never refer to `Elf`. `systems/run/upgrade.gd` (`class_name Upgrade`), `data/upgrades/`, `systems/run/shop.gd` (`class_name Shop`, the offers and buying, no UI) and `ui/evening_shop/`.
- **`systems/run/box_keeper.gd`** becomes `StockKeeper` (`stock_keeper.gd`, with its `.uid`), since it keeps more than boxes.
- **Menu input:** `PauseMenu` already reads any controller's stick as single pushes. The shop is its second user, so that part moves to `common/utils/menu_push.gd`.

## Steps

Every step leaves the whole suite passing. A step marked implementer that needs a node on the board makes it in its own test, and step 9 adds the real ones to `greybox_board.tscn`. That test must then use the board's node if there is one.

`greybox_board.tscn` has an uncommitted editor re-save (two `uid`s dropped). Ask the user what to do with it before step 9.

# First half

### 1. Customers go back inside: the rules (implementer) [after: -]
- Files: `systems/delivery/customer_spawner.gd`, `entities/characters/character.gd` (`go_in` with no movement yet, `stay_share`), `systems/run/day_plan.gd`, `run.gd`, `data/run/greybox_week.tres`, `data/run/layouts/wild_week.tres`.
- Done when: a customer nobody serves is gone after `stay_time`, and their cottage is used again.
- Tests: `tests/delivery/stay_test.gd`: gone after `stay_time` and not before; served in the last second still counts; a package in the air, or held within 3 m, holds the door, but not past `door_hold_max`; the wrong package doesn't; with `stay_time` 0 nobody leaves; `all_done` fires when the last one goes inside; no words pop up. `waves_no_patience_test` keeps its 0 and still passes.

### 2. A day can't be lost (implementer) [after: 1]
- Files: `systems/day/day.gd`, `systems/run/run.gd`, `ui/day_banner/day_banner.gd`, `ui/day_results/day_results.gd` (only the title and the Days and Best rows), `ui/hud/hud.gd`.
- Done when: the clock running out with customers waiting goes on to the next day, and Friday always ends in "Week done!".
- Until step 10, Friday shows no Best row.
- Tests: rewrites `day_test`, `run_test`, `day_board_test`, `day_sounds_test`, `day_hud_test`, `day_results_test`, `run_results_test` and `run_debug_skip_test` to the new rule, where they use it. Each must check that a day with someone unserved ends as a pass, not only drop the old check.

### 3. Leaving, as players see it (implementer) [after: 1]
- Files: `entities/characters/character.gd`, `ui/customer_icons/customer_icons.gd`, `systems/delivery/customer_spawner.gd` (opens the door).
- Done when: the bubble drains, the customer shuffles for the last 10 s and hops in through the open door.
- Tests: `tests/characters/go_in_test.gd`: the picture moves towards the door and the body doesn't; being served or knocked down puts the picture back; it ends at the door. `customer_icons_test`: the filled share follows `stay_share`, and is full when nobody leaves.
- Review: pictures at full, half and nearly empty. The sticker must stay readable.

### 4. Parts, and what a run remembers (implementer) [after: -]
- Files: `systems/copter/copter_part.gd`, `copter_book.gd`, `data/copter/*.tres` (placeholder models), `systems/run/run_state.gd`.
- Done when: `RunState` gives each day's offer by the table above.
- Tests: `tests/run/copter_parts_test.gd`: the same seed gives the same order and other seeds give others; Monday to Thursday offer all four once; Friday gives the first one missed, and none with all four; a new run and `reset()` both forget everything; the points.

### 5. The part customer (implementer) [after: 1, 4]
- Files: `systems/delivery/customer_spawner.gd`, `systems/run/day_plan.gd`, `run.gd`, `entities/characters/character.gd` (`offer`), `systems/copter/part_offers.gd`.
- Done when: one extra customer a day wants a recipe, and serving them wins the part.
- Tests: `tests/delivery/part_customer_test.gd`: they come out inside the window; with every cottage taken they get the first that frees, before anyone held over; a hand-over and a throw both win the part, once; going inside wins nothing; the usual customers' homes and orders are the ones the seed gives without a part customer, while cottages are free; they count in `customers_left()`, and `all_done` waits for them.

### 6. Boosts (implementer) [after: 4, 5]
- Files: `systems/run/run_boosts.gd`.
- Done when: each part changes its value for every elf, at once and after a reload.
- Tests: `tests/run/run_boosts_test.gd`: each part's value from the scene's own; applying twice changes nothing; a reload doesn't stack; the horn lengthens the wait of someone already waiting.

### 7. The gold ticket and bubbles (implementer) [after: 3, 5]
- Files: `ui/part_ticket/part_ticket.gd`, `ui/customer_icons/customer_icons.gd`, `ui/order_tickets/order_tickets.gd`, `ui/box_bubbles/box_bubbles.gd`.
- Done when: the part and its order can be read from the countdown to the end.
- Tests: `tests/ui/part_ticket_test.gd`: shown in the countdown, a tick when won, faded when they've gone, none on a day with no offer; it overlaps nothing on the HUD at 1152x648. `box_bubbles_test`: a tick for the part order before they come out, and none after they've gone.

### 8. The copter and its parts (main session) [after: 4]
- Files: `entities/copter/copter.gd`, `copter.tscn`, `entities/copter/parts/*.tscn`, `data/copter/*.tres`.
- Show the user a mock first.
- Done when: it matches [Look](#look) from the game's camera with 0, 2 and 4 parts, on Forward+ and Compatibility.
- Tests: `tests/run/copter_test.gd`: `show_parts` shows the part or its cut-out in each place.

### 9. The chase on the board (main session) [after: 2, 3, 5, 6, 7, 8]
- Files: `levels/greybox_board/greybox_board.tscn` (`PartOffers`, `RunBoosts`, `PartTicket`), `levels/greybox_board/layouts/wild.tscn` (the copter), `entities/copter/copter.gd` (a part flying in, and its popup).
- Try the copter at about (2.4, 3.8), below the path to the front bridge. Settle it in a picture.
- Done when: a part won on the board flies to the copter and its boost works.
- Tests: `tests/board/race_loop_test.gd`: from the countdown to a part won, with the copter and the elves' speed changed, and still changed on Tuesday. A straight walk along each path and both raider routes doesn't touch the copter.

### 10. Friday's copter (main session) [after: 2, 8]
- Files: `ui/day_results/day_results.gd`, `ui/day_results/copter_card.gd`.
- Done when: the parts show small between days, and big with the verdict on Friday.
- Tests: `run_results_test`: each verdict at its edges; Best by points, then money, under the new keys; an old `best_days_wild` is ignored. `layout_loader_test` checks the new keys. The panel still fits a phone held sideways.

**Stop here for the first playtest.** Run the docs-keeper and commit, but don't start step 11 until the user says the chase works.

# Second half

### 11. The bell (implementer, the scene line by the main session) [after: 9]
- Files: `entities/post_office/day_bell.gd`, `day_bell.tscn` (rough model), `post_office.tscn`, `entities/elf/elf_pack.gd`, `elf_reach.gd`, `elf.gd`, `systems/day/day.gd`, `ui/hud/hud.gd`.
- Done when: holding Use at the bell ends the day, and nothing else but the clock does.
- Tests: `tests/day/day_bell_test.gd`: rings after `ring_time`; letting go loses it; not before "Go!" and not after the end; not with full hands; everyone served no longer ends the day. An elf at the table or the shelf never targets the bell. Rewrites `day_test` and `day_board_test` where they expect the early end.

### 12. Stock overnight (implementer) [after: 9]
- Files: `systems/run/stock_keeper.gd` (from `box_keeper.gd`), `run_state.gd`, `run_debug_skip.gd`, `ui/day_results/day_results.gd` (the group's name), `entities/post_office/item_bin.gd` (set a stock), `levels/greybox_board/greybox_board.tscn`.
- Done when: every row of the overnight table holds.
- Tests: `stock_keeper_test` (from `box_keeper_test`): a check per row, a mixed box's contents included; wood left at 1 comes back as 3 and wood at 7 as 7; a new run starts with nothing kept.

### 13. Upgrades and scrap parts (implementer) [after: 6]
- Files: `systems/run/upgrade.gd`, `data/upgrades/*.tres`, `systems/copter/copter_part.gd`, `data/copter/*.tres`, `systems/run/run_boosts.gd`, `run_state.gd`.
- Done when: owning each upgrade or scrap part changes what its table says.
- Tests: `run_boosts_test`: each upgrade's value; scrap gives less than fine; a fine part replaces scrap; the raider's doubled delay survives `Run` setting the day's.

### 14. What the shop sells (implementer) [after: 13]
- Files: `systems/run/shop.gd`, `run_state.gd`.
- Done when: each evening's offers follow [The shop](#the-shop) and buying works, with no UI.
- Tests: `tests/run/shop_test.gd`: no scrap card with nothing missed; the oldest missed part first; two different upgrades, never one you own; the same seed gives the same offers; Friday has every missing part and no upgrades; you can't spend more than you have; the money comes off once.

### 15. Pictures for the shop and the bell (main session) [after: 8, 11]
- Files: `entities/copter/parts/*_scrap.tscn`, `data/upgrades/models/*.tscn`, `entities/post_office/day_bell.tscn`.
- Show the user a mock first.
- Done when: all match [Look](#look), on Forward+ and Compatibility.

### 16. The shop on the results screen (main session) [after: 10, 14, 15]
- Files: `ui/evening_shop/evening_shop.gd`, `ui/day_results/day_results.gd`, `common/utils/menu_push.gd`, `ui/pause/pause_menu.gd`.
- Done when: two players can buy and start the next day with a controller, the keyboard or a tap, and Friday goes shop, then copter.
- Tests: `tests/ui/evening_shop_test.gd`: the cursor by stick and by key; Grab on a card buys and doesn't start the day; Use does nothing; a card too dear stays unbought; the next day has the upgrade. `day_results_test`, `run_results_test` and `run_debug_skip_test` press Start, not any button. `pause_test` still passes. It fits a phone held sideways.

**Stop here for the second playtest.** Set Status: built and run the docs-keeper.

## Out of scope / open questions

**Out of scope:** the flight, runs longer than a week, saving when the game closes, the evening paper, chance events, building with materials, and passing.

**For the first playtest:**
- Do you still hurry when nothing forces you to?
- Do you think "that one has the part, get them first"?
- After missing a part, do you want to carry on or start again?
- Do you skip ordinary customers? Some of that is expected, as money buys nothing until the second half.
- Is 80 s too short to gather for, or so long that nobody ever leaves?
- Does the longer throw make close throws harder? If so, the propeller needs another boost.
- With all four parts by Thursday, does Friday feel empty?

**For the second playtest:**
- Is it a real choice between a scrap part and an upgrade?
- Do you use the time after the last customer, or ring the bell at once?
- Does kept stock make the end of the week too easy?

**Idea for later:** the customer hands you the part in a box and you carry it to the copter yourself, so it's a delivery too, and the raider can go for it.

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 149k / 19 | none |
| 4 | implementer | 60k / 8 | none |
| 8 | main session | - | propeller blades made chunkier; the user sees it at the playtest, not as a mock |
| 2 | implementer | 137k / 19 | two stale comments |
| 10 | main session | - | - |
| 3 | implementer | 155k / 30 | stay_test: the cottage frees after the hop |
| 5 | implementer | 143k / 22 | none |
| 6 | implementer | 102k / 18 | none |
| 7 | implementer | 219k / 50 | none; ticket at the left under the wood, not right under the money |
| 9 | main session | - | - |

Known issue (2026-12-24): Godot sometimes crashes while it quits (exit 139) after a test has loaded the copter's part models: about 1 run in 25 of `copter_test` (see [tests/CLAUDE.md](../../../tests/CLAUDE.md)). The first case was `tests/ui/part_ticket_test.gd`, about 1 run in 128, made rarer by loading its items at run time (commit bb84957), and `GameTest` now lets go of the toy models' shared meshes and materials before it quits. It isn't fully gone: the test runner passes a test that crashes while quitting after all its checks have passed, and says so.
