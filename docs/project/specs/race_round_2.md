# Spec: the race, round 2
Status: built, closed at step 6 (2026-12-24). The user has played steps 1 to 6 and likes them so far. Steps 7 to 12 weren't built: round 3 replaces them, planned from [the brainstorm](../ideas.md#a-growing-map-and-bonus-stars-brainstorm). Branch: `feature/race` (carries on from the first half of [race.md](race.md)).

## Goal

Every day has a bar to clear, a favourite item to focus on, and an evening to spend what you earned. Serve the day's minimum or the run is over and you start again from Monday. Serve more for stars, which pay a bonus. Pass Friday and the week is won, and how many parts you have decides how well the copter flies.

This comes from the first playtest (2026-12-24, [playtests](../playtests.md)). It replaces race.md's "Customers go back inside", "A day can't be lost" and steps 11 to 16. Race.md's sections **The bell**, **Stock kept overnight** and **The shop** still hold, except where this spec says otherwise.

**What the next playtest answers:** does each day feel different, and does the minimum make a bad run end and a good run feel good?

### Asked for by the user (2026-12-24)
- A minimum of customers served each day. Miss it and a new run starts from Monday.
- Customers, the gold one too, wait until they're served.
- One favourite item all day, a different one from day to day. The evening tells you tomorrow's.
- A gentler first day. The gold order comes before anyone else orders the same thing.
- Stars for doing better than the minimum, and they pay a bonus.
- The shop, the bell and overnight stock all come now.
- The horn makes days longer.
- Passing Friday wins. The copter is the grade.
- It should be clear to a first-time player that the goal is the copter, and how the run is going.

### Defaults approved with this spec
Claude's picks, not discussed one by one:
- The bell won't ring until the minimum is met.
- Each day has one recipe, made with the favourite. Everyone who wants a recipe that day, the gold customer included, wants that one.
- "Start over" in the pause menu, so a bad run can be dropped at any time.
- Monday drops from 10 usual customers to 8, and every other day has one fewer than now.
- All numbers below are starting values.

## Rules

### Customers wait
- Nobody goes back inside. The draining bubble, the shuffle to the door and the 80 s and 120 s limits are removed, not switched off. Git keeps them.
- A customer still outside when the day ends is simply not served. The part goes with the gold one.

### The minimum
- `DayPlan.min_served` (customers). Everyone served counts, the gold customer too, however the package reached them (`Day.served`).
- When the clock runs out: served at least the minimum, the day is passed. Fewer, and the run is lost.
- On a loss: the `day_lost` sound, the banner "Not enough!", then results titled "So close!" (one short) or "Day lost", with "Served 4 / 5". The button reads "New run". It starts on Monday with $0, an empty copter, no stock and a new seed.
- A lost run never saves a Best.
- The debug skip always counts as a pass, whatever was served.

| Day | Usual customers (waves) | Recipes among them (waves) | Minimum |
|---|---|---|---|
| Monday | 8 (2, 2, 2, 2) | 0 | 5 |
| Tuesday | 10 (2, 3, 3, 2) | 1 (0, 0, 1, 0) | 6 |
| Wednesday | 11 (3, 3, 3, 2) | 2 (0, 1, 0, 1) | 7 |
| Thursday | 12 (3, 3, 3, 3) | 2 (0, 1, 1, 0) | 8 |
| Friday | 13 (3, 4, 3, 3) | 3 (0, 1, 1, 1) | 9 |

The gold customer comes on top. Waves stay at 5, 90, 150 and 210 s.

### Stars
- Total = the day's customers with the gold one. One star: the minimum. Two: `min + ceil((total - min) / 2)`. Three: `total - 1`, and never less than two stars' number.
- On Monday that's 5, 7 and 8 of 9.
- Each star past the first pays `Run.star_bonus = 20` ($), added to the run's money as the day ends and shown as its own results row. It's there to spend that evening.
- The run remembers each day's stars. Friday shows the week's: "Stars 11 / 15".

### The favourite
- Each day has a favourite single item (lamp, spore jar or fishbowl), picked from the run's seed. The first three days use all three in a shuffled order. The last two are two different ones, and no day repeats the day before.
- The day's recipe is the one with the favourite in it: lamp or fishbowl gives the Glowing Tank, spore jar the Mushroom Log.
- The day's **second** item is the recipe's other ingredient if customers order that on its own (lamp and fishbowl go together). Otherwise it's one of the other two, by seed. The third is the **quiet** one.
- The usual customers who don't want a recipe are dealt from a bag, so a small day can't come out even by luck: `favourite_share = 0.6` (rounded up), `quiet_share = 0.1` (rounded down), the rest the second item. The bag is shuffled by the day's seed, with at least one favourite in the first wave.
- On a lamp day that means mostly lamps, some fishbowls, hardly any spore jars.

### Gold first
- The gold customer comes out between `part_from = 60` and `part_to = 85` (s), before the second wave, and still gets the first cottage that frees, ahead of anyone held over.
- No first wave has a recipe in it. So nobody who wants the gold recipe can ever come out before the gold customer.
- The gold customer wants the day's recipe. On Friday with all four parts won there's no gold customer.

### The horn
- `CopterPart.Boost.STAY` becomes `TIME`: `Day.day_length` is 30 s longer (fine) or 15 s (scrap), from the moment it's won to the end of the week.
- Popup: "Horn! Longer days."

### Seeing the goal
- **Monday's countdown** is 6 s instead of 3 (`DayPlan.countdown_time`). It opens with "Build the copter by Friday!" and the copter's four parts, then shows the favourite.
- **Every countdown** shows the favourite's sticker big, with "Lots of lamps today!".
- **The copter strip:** four small part pictures on screen all day, faded until won. A part pops as it lands on the copter.
- **The count** under the clock bar becomes three stars and "3 / 5": served, and what the next star takes. With the minimum met it goes on to "6 / 7", then "7 / 8". At three stars it shows only the stars.
- With nobody left to serve it reads "Ring the bell when you're done!". Until the bell is in (step 7), the day still ends by itself there and it reads "All done!".
- **Evening results:** money, served, stars and their bonus, the copter's parts, and "Tomorrow: lots of fishbowls!" with the sticker.
- **Friday:** "Week won!", the week's stars, the copter's picture and verdict as today. Best stays the best copter, then the most money.

### Start over
- A row in the pause menu. The first press changes it to "Sure? Press again", the second starts a new run. Moving to another row or closing the menu cancels it.

### The bell
As in race.md, except:
- It rings only once the minimum is met. Before that, holding Use shakes it and pops "5 first!" (the minimum).
- The day no longer ends by itself when everyone's served, so there's time to stock up for tomorrow.

### Stock kept overnight
The table in race.md. A lost run or "Start over" keeps nothing.

### The shop
As in race.md, with the horn's scrap version giving 15 s. A lost day has no shop. On Friday it comes before the copter's picture. Prices stay at $90 for a scrap part and $60 for an upgrade.

## Look

Per [visual style](../../design/visual-style.md). The bell, scrap parts, upgrades and shop are as in race.md.
- **Stars:** chunky, `CopterBook.GOLD` with a dark outline when won, a dark hollow shape when not.
- **Copter strip:** four stickers about 30 px at 1152x648. Try it at the top right under the order tickets first. It must cover no ticket, bubble, bin sign or phone button. Judge the place from a picture.
- **Placeholders:** the shop shows existing stickers until step 12. No other new sounds; `/pick-sounds` later.

## Where it fits

- `systems/run/day_plan.gd`: `min_served`, `countdown_time`. `stay_time` and `part_stay_time` go.
- `systems/run/run_state.gd`: static `favourite(index, items)`, seeded by `hash([run_seed, "favourites"])` so no other roll moves; `stars: Array[int]`; `upgrades`, `bins`, `things` for the evenings. All cleared in `start_new_run()` **and** `reset()`.
- `systems/run/day_demand.gd` (`class_name DayDemand`, static functions only): the day's recipe, second and quiet items, and the dealt bag.
- `systems/delivery/customer_spawner.gd`: `set_orders(bag, recipe)` replaces rolling single items from `items`. Without it (tests, no waves) orders roll as before.
- `systems/day/day.gd`: `min_served`, `passed()`, `star_count()`, `next_star_at()`, and `day_ended(passed: bool)`.
- `systems/run/run.gd`: `run_lost`, and `RunState.running = false` on a loss, so the next load starts a new run.
- `ui/star_row/star_row.gd` (`class_name StarRow`): drawn by the HUD and the results.
- `ui/copter_strip/copter_strip.gd` (`class_name CopterStrip extends CanvasLayer`): reads `RunState.parts`, pops when the `Copter` shows a new part.
- Evenings: the files named in race.md's "Where it fits".

## Steps

Every step leaves the whole suite passing and updates tests that expected the old rules to the new ones. A step that needs a node on the board makes it in its own test; the test then uses the board's node if there is one.

# Part one: the day

### 1. Customers wait (implementer) [after: -]
- Files: `customer_spawner.gd`, `character.gd`, `customer_icons.gd`, `day_plan.gd`, `run.gd`, `run_boosts.gd` and `copter_part.gd` (the horn's `TIME`), `data/copter/horn.tres`, both weeks' `.tres`; delete `tests/delivery/stay_test.gd` and `tests/characters/go_in_test.gd`.
- Done when: nobody goes back inside, no code for it is left, and winning the horn adds 30 s to the clock at once and on later days.
- Tests: a customer still waits after 200 s; `run_boosts_test`: the horn's seconds, fine and scrap, never piled up over a reload.

### 2. The favourite (implementer) [after: 1]
- Files: `day_demand.gd`, `run_state.gd`, `customer_spawner.gd`, `run.gd`, both weeks' `.tres` (waves, recipes, gold window).
- Done when: a day's orders lean as the rules say and the gold order always comes first.
- Tests: `tests/run/day_demand_test.gd`, over 50 seeds: the shares are exact; no favourite two days running; the first three days differ; one recipe a day, with the favourite in it. On the spawner, with every cottage full: nobody wants the gold recipe before the gold customer is out.

### 3. The minimum and stars: the rules (implementer) [after: 1]
- Files: `day.gd`, `run.gd`, `run_state.gd`, `day_plan.gd`, both weeks' `.tres`, `run_debug_skip.gd`, `ui/day_banner/day_banner.gd`, `ui/day_results/day_results.gd` (titles, button, Best only on a win).
- Done when: a day one short loses the run, and Play again starts a fresh Monday.
- Tests: `day_test`: one short loses, exactly the minimum passes; star numbers for all five days, with and without a gold customer; `run_test`: the bonus is paid once; a loss clears parts, money, boxes and stars, and saves no Best; the skip passes.

### 4. Stars, count and results on screen (main session) [after: 2, 3]
- Files: `ui/star_row/`, `ui/hud/hud.gd`, `ui/day_results/day_results.gd`, `ui/day_banner/day_banner.gd`.
- Done when: a picture of the countdown, mid-day, a passed evening, a lost day and Friday each read at a glance, on Forward+ and Compatibility.
- Tests: `hud_test`: the count's text below the minimum, between stars and at three; results rows, the bonus and tomorrow's favourite (the one that then comes).

### 5. The copter strip and Monday's opening (main session) [after: 4]
- Files: `ui/copter_strip/`, `day_banner.gd`, `greybox_board.tscn`.
- Done when: the strip shows the run's parts and covers nothing.
- Tests: `tests/ui/copter_strip_test.gd`: parts before and after a win; real rects against the HUD, tickets and phone buttons; the opening line on Monday only.

### 6. Start over (implementer) [after: 3]
- Files: `ui/pause/pause_menu.gd`, `run.gd`.
- Tests: `pause_test`: one press does nothing, two start a fresh Monday unpaused, moving away cancels.

**Playable here.** Run the docs-keeper, commit and tell the user they can playtest the day before the evenings go in. Carry on unless they say to wait.

# Part two: the evenings

**Not built.** Round 3 takes these over: the bell comes back with a new rule, the shop sells upgrades only, and stock isn't kept overnight.

### 7. The bell (implementer, the scene line by the main session) [after: 3]
- Files: as race.md step 11.
- Tests: as race.md step 11, plus: before the minimum it doesn't ring; everyone served doesn't end the day.

### 8. Stock overnight (implementer) [after: 3]
- Files and tests: as race.md step 12, plus: nothing is kept after a loss.

### 9. Upgrades and scrap parts (implementer) [after: 1]
- Files and tests: as race.md step 13.

### 10. What the shop sells (implementer) [after: 9]
- Files and tests: as race.md step 14.

### 11. The shop on the results screen (main session) [after: 4, 8, 10]
- Files and tests: as race.md step 16, plus: no shop after a lost day.

### 12. Pictures for the shop and the bell (main session) [after: 7, 11]
- Files: as race.md step 15. Show the user a mock first.

**Stop here for the playtest.** Set Status: built and run the docs-keeper.

## Out of scope / open questions

**Out of scope:** more recipes, the flight, weeks longer than five days, saving when the game closes, new sounds.

**For the playtest:**
- Does each day feel like it's about one thing? Is 60% too little, or too much?
- Are the minimums fair? They're guesses: nobody has yet counted how many you serve in a normal day.
- With the favourite known the evening before, does stocking up make the next day too easy?
- Do two or three stars feel worth staying for, or do you ring the bell at the minimum?
- Does anyone need telling that the goal is the copter?
- With only two recipes, spore jar days are the only ones that use logs in an order. Do lamp and fishbowl days feel too alike?

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 278k / 36 | none |
| 2 | implementer | 142k / 21 | none |
| 3 | implementer | 209k / 30 | none; the Day now ticks last, so a hand-over in the last frame counts |
| 4 | main session | - | the day's name now sits above the count, where it was meant to; "Thieves stopped" is gone from a run's results |
| 5 | main session | - | the strip is on the left above the gold ticket: a phone's buttons are under the order tickets |
| 6 | implementer | 93k / 17 | Enter, Space and A press the row too, on any controller |
