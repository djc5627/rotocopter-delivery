# Spec: the race, round 4: clearer and harder
Status: built and played (2026-12-28; see [the playtest notes](../playtests.md)). Branch: `feature/race` (carries on from [round 3](race_round_3.md)).

## Goal

Round 3's playtest found the week fun but too easy, with too much on the screen. This round clears the screen, cuts two bits of busywork (tapping at trees, making each box), and makes Tuesday to Friday busier, with a shop you can't empty.

**What the next playtest answers:** is it still too easy, and do you have to choose in the shop?

### Asked for by the user (2026-12-28)
- Remove the recipe board.
- Move the gold ticket and the copter's parts off the screen and into the pause menu.
- A smaller top of the screen: mockup C, the round clock ([picture](race_round_4/hud_round_clock.png)). No day number. The count of customers served stays, with a small icon so it doesn't read as a day number.
- Hold to chop, as with the spore rocks.
- The packing table always has a box ready. Each new box still costs 1 wood.
- More customers from Tuesday to Friday. Monday stays gentle.
- The shop needs balancing: from the second day you could buy everything.
- Fireflies are too easy to catch.
- Any knockdown of the raider wins his star.
- Elves stand still behind the results, the cards and the shop.

### Claude's own picks, to check
- **Shop prices climb through the week,** the same for both upgrades on offer: $100, $150, $220, $280. You were told about $100 to $200 each; climbing prices keep up with what a day earns, so you can afford about one an evening.
- **A fifth wave,** not just bigger ones: there are only four cottages, so more than four customers can't be out at once.
- **The clock turns red for the last 30 s,** since the exact time no longer shows.
- **"Ring the bell!"** replaces "Ring the bell when you're done!", so it fits beside the clock.
- **The grey camera help** (top left) shows only while paused.

## Rules

### The top of the screen
- One dark strip, centred at the top, with a round clock in its middle. Left: the money. Right: the day's stars, then the count.
- **Clock:** a yellow disc that empties clockwise from the top as the day goes. It's full during the countdown and empty at the end. The day shows on it as three letters ("Wed"). For the last `low_time = 30.0` (s) the disc is red.
- **Money** still pops when it goes up and dips when it goes down.
- **Count:** as now ("2 / 5", then "4 left"), with a small customer's head before it. With nobody left it reads "Ring the bell!" in gold with no head, and "All done!" once the day is over.
- A board with no `Day` shows only the money, as now.

### Pause menu
- The gold ticket and the copter's parts show only while the pause menu is up, to the left of its rows. They read the same things as now, and don't pop.
- The part customer's bubble and ticket, and the part flying to the copter, are unchanged.
- The camera's help label shows only then too, and never on a phone.

### Chopping
- Holding Use at a tree keeps chopping it, one whack every `whack_cooldown` (0.4 s), for as long as the tree is in reach and can be chopped. Whacks per log are unchanged.
- The hold ends when Use is let go, the tree becomes a stump or falls, the elf picks something up or is knocked out, or a beetle, moth or the raider comes into whack reach. Going on then takes a new press.
- Fighting is still one press for each whack: a held Use never whacks an enemy.
- The old tree works the same: 40 whacks is about 16 s of holding for one elf.

### The packing table
- When nothing is on the table and the wood bin has wood, a new open box pops up on it after `refill_time = 0.4` (s), taking 1 wood. It works in the countdown too, so Monday starts with a box on the table and 2 wood in the bin.
- With no wood the table stays empty and pops "Needs wood!" once, and again if an elf presses Use at it. The first log to reach the bin becomes a box.
- Boxes kept overnight are put back first. If one was on the table, no new one is made and no wood is taken.
- Making a box by holding Use is gone, and so is `craft_time`. Sealing on the table is unchanged (1.0 s).
- Grab with an item at the table puts it in the box, as with any open box today.
- **Tape gun** only makes sealing faster: "Boxes seal faster."

### Busier days
Tuesday to Friday get five waves, at 5, 70, 120, 170 and 220 s. The part customer comes out between 45 and 65 s (`part_from`, `part_to`), so still before the second wave. All starting values. The part customer comes on top.

| Day | Customers now | Waves | Total | Recipes in each wave | Minimum (now) |
|---|---|---|---|---|---|
| Monday | 8 | unchanged: 2, 2, 2, 2 at 5, 90, 150, 210 s | 8 | none | 5 (5) |
| Tuesday | 10 | 2, 3, 3, 2, 2 | 12 | 0, 0, 1, 0, 0 | 8 (6) |
| Wednesday | 11 | 3, 3, 3, 3, 2 | 14 | 0, 1, 0, 1, 0 | 9 (7) |
| Thursday | 12 | 3, 3, 3, 4, 3 | 16 | 0, 1, 1, 0, 1 | 11 (8) |
| Friday | 13 | 3, 4, 3, 4, 3 | 17 | 0, 1, 1, 1, 0 | 12 (9) |

- Monday keeps its waves and its part customer's times (60 to 85 s).
- **Short day** (240 s) squeezes the wave times by the same share as the clock (x 0.8), so its last wave comes at 176 s, not 220. The part customer's times too.
- **Rush hour's** three extra customers come in the fourth wave, not the last, so there's time to serve them.

### The shop
- `Shop.PRICES = [100, 150, 220, 280]` for Monday to Thursday evening. Both upgrades on offer cost that evening's price. `Upgrade.price` goes.
- The aim: a team that serves everyone buys one upgrade on most evenings and can't own all six. If step 9's measurements miss that, change the prices, not the rule.

### Fireflies
| | Now | New |
|---|---|---|
| `shy_range` | 1.6 m | 2.4 m |
| `dart_speed` | 2.6 m/s | 3.4 m/s (an elf walks at 3) |
| `dart_time` | 1.5 s | 1.2 s |
| `rest_time` | 1.0 s | 0.8 s |
| `catch_range` | 1.4 m | 1.0 m |

- The aim: a lone elf takes 2 to 3 s on average to catch one it walks up to (0.7 s now), and soft slippers make that clearly quicker.

### The raider
- While his job is today's and not won, knocking him over by a whack or a throw wins the star, whatever he's holding. His gold sack turns ordinary again as the star pops out of it.
- A package he's holding still drops, as now.

### The evening
- From when the results appear until the next day loads, elves ignore walking, Grab and Use. Their presses still work the screens. What an elf holds stays in its hands.
- The 2 s between the end of the day and the results are unchanged.

## Look
- **The clock and strip:** as the picture. The strip is dark (`Color(0.15, 0.12, 0.18, 0.78)`), 32 px high with round ends. The clock is 62 px across with a dark edge, and yellow `Color(1.0, 0.8, 0.35)`. Text is 18 to 20 px at the 1152x648 base size. It must stay clear of the bins' signs, and of five order tickets.
- **The customer's head:** drawn in code, 20 px: a pale round face under a small mushroom cap, so it reads as a customer and not an elf.
- **A new box on the table:** pops up from 0 to full size in 0.2 s.

## Where it fits
- `ui/hud/hud.gd`: rebuilt round a new `DayDial` (`ui/hud/day_dial.gd`, a Control that draws the disc). `time_text()`, `bar_fill()`, `bar_rect()`, `time_rect()` and `day_label_rect()` go, with `dial_left()` (1 to 0), `dial_rect()` and `is_low()` in their place. `score_label_rect()` and `customers_rect()` stay.
- `ui/pause/pause_menu.gd` gets a signal, `paused_changed(paused: bool)`. `PartTicket`, `CopterStrip` and `CameraRig`'s label listen to the menu in group `pause_menus`.
- `entities/elf/elf.gd` holds the tree being chopped, and gets `controls_off`. `entities/post_office/packing_table.gd` loses `work()`, `job()`, `progress()` and `can_make()`; `ElfPack` and `ElfReach` lose their table work, except for asking for wood.
- `systems/run/`: `shop.gd`, `upgrade.gd`, `run_boosts.gd` (`tape_gun`), `run.gd` (the troubles). `data/run/layouts/wild_week.tres`. `data/run/greybox_week.tres` stays as it is: the board plays Wild's.
- `systems/side_jobs/side_jobs.gd` and `entities/hazards/thief/thief.gd`: `had_package()` goes.

## Steps

### 1. The round clock (main session) [after: -]
- Files: `ui/hud/hud.gd`, `ui/hud/day_dial.gd`, `tests/ui/day_hud_test.gd`, and the tests that use the old rects (`day_bell_test`, `part_ticket_test`).
- Done when: the board matches the picture on Forward+ and Compatibility, and on a phone-shaped window.
- Tests: the dial is full in the countdown and half at half time; it's red at 30 s left and not at 31; the day reads "Wed" with no number; the count reads "Ring the bell!" with nobody left; the strip overlaps neither five tickets nor a bin's sign, even at $9999.

### 2. Parts and gold ticket in the pause menu (main session) [after: 1]
- Files: `ui/pause/pause_menu.gd`, `ui/part_ticket/part_ticket.gd`, `ui/copter_strip/copter_strip.gd`, `camera/camera_rig.gd`, their tests.
- Done when: neither shows in play, and both show left of the pause rows without touching them, with a three-part order too.
- Tests: hidden in play, shown when paused, hidden after resuming; a part won since the last pause is lit; they don't overlap the rows.

### 3. No recipe board (main session) [after: -]
- Files: delete `entities/post_office/recipe_board.{gd,tscn}` and their `.uid`; `post_office.tscn`, `greybox_board.tscn` if it names it, `tests/board/post_office_test.gd`, `tests/board/week_open_test.gd`, `tests/ui/copter_strip_test.gd`.
- Done when: nothing in the project names it, and the board loads with no errors.
- Tests: `post_office_test` no longer expects it.

### 4. Hold to chop (implementer) [after: -]
- Files: `entities/elf/elf.gd`, `tests/elf/hold_chop_test.gd`, `tests/props/tree_test.gd`, `tests/props/old_tree_test.gd`.
- Done when: one hold takes logs until the tree is a stump.
- Tests: holding for 1.3 s gives one log with no second press; letting go stops it; a beetle coming into reach stops it and isn't hit; a hold that started on nothing doesn't start chopping when the elf walks up to a tree.

### 5. A box always on the table (main session) [after: 4]
- Files: `entities/post_office/packing_table.{gd,tscn}`, `entities/elf/elf_pack.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf.gd`, `systems/run/run_boosts.gd`, `data/upgrades/tape_gun.tres`, `tests/packing/table_test.gd`, `tests/packing/wood_table_test.gd`, and tests that made a box by holding Use.
- Done when: fishbowl on the table, hold, lift the package, and a new box is there.
- Tests: a new box appears 0.4 s after the last leaves, and takes exactly 1 wood; with no wood none does, and the next log makes one; a box kept overnight on the table costs nothing; two quick Grabs don't take wood twice for one box.

### 6. The raider's star (implementer) [after: -]
- Files: `systems/side_jobs/side_jobs.gd`, `entities/hazards/thief/thief.gd`, `tests/run/side_jobs_test.gd`, `tests/hazards/raider_test.gd`.
- Done when: a whack or a throw wins it with empty hands or a package.
- Tests: each of those four wins it once; the sack isn't gold afterwards; with no raider job, no star.

### 7. Elves stand still in the evening (implementer) [after: 5]
- Files: `entities/elf/elf.gd`, `ui/day_results/day_results.gd`, `tests/ui/evening_press_test.gd`.
- Done when: pressing Grab on a card picks it and the elf does nothing.
- Tests: with the results up an elf doesn't walk, lift a box beside it or seal one; its Grab still goes on and still picks a card; an elf that joins during the evening stands still too; the next morning it can move.

### 8. Harder fireflies (implementer) [after: -]
- Files: `entities/firefly/firefly.gd`, `firefly.tscn` if it sets them, `tests/elf/firefly_test.gd`.
- Done when: over 30 scripted catches with a fixed seed, a lone elf averages 2 to 3 s, and at least 0.5 s less with soft slippers. Report both numbers; tune the table's values if they miss.
- Tests: a firefly outruns an elf straight behind it, and can be caught while it rests.

### 9. Busier days and shop prices (main session) [after: 5, 6]
- Files: `data/run/layouts/wild_week.tres`, `systems/run/run.gd`, `systems/run/shop.gd`, `systems/run/upgrade.gd`, `ui/evening/evening_shop.gd`, `tests/run/shop_test.gd`, `tests/run/trouble_test.gd`, and tests that name a day's numbers.
- Done when: scripted weeks in both places, serving everyone and winning the stars, show what each day earns, how much time is left, and what can be bought.
- Tests: each evening's price; every wave comes out before the day ends, on a short day too; rush hour's three come in the fourth wave.

When all steps are done: Status: built, run the docs-keeper, and stop for the playtest.

## Out of scope / open questions

**Out of scope:** scaling with the number of players, a second enemy in the firefly glade, making the map better (its own round), new sounds.

**For the playtest:**
- Is it still too easy alone? Is it too much for two new players?
- Do you ever have to choose in the shop, or wait for something?
- Is there still dead time before the bell?
- Without the gold ticket on screen, do you still notice the gold customer in time?
- Do you miss the exact time?
- Are fireflies fun to catch now, or annoying?

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 Round clock | main session | - | - |
| 2 Pause menu | main session | - | The ticket no longer fades or pops, as it's only seen while paused. The parts are drawn bigger (42 px), as there's room |
| 3 No recipe board | main session | - | - |
| 4 Hold to chop | implementer | 117k / 19 | Comments only. Its choices: only the press's whack hops forward, and an enemy ends the hold only from inside the whack cone |
| 5 A box on the table | main session | - | Added: a loose item left on a table with no wood gets the next box round it, so it can't block the table |
| 6 The raider's star | implementer | 69k / 13 | None |
| 7 Still in the evening | implementer | 140k / 22 | A stale comment |
| 8 Harder fireflies | implementer | 92k / 18 | A bell test that stood a fly 1.25 m off. Measured: 2.46 s alone (1.97 to 3.43), 1.49 s with slippers |
| 9 Busier days, prices | main session | - | None tuned. Scripted weeks: serving everyone buys 5 of the 6 upgrades (table in [the playtest notes](../playtests.md)) |
