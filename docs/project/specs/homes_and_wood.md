# Spec: homes and wood
Status: built. Branch: `feature/homes-and-wood`, cut from `bugfix/beetles-round-rocks`, which isn't merged or released yet: the two go out together.

Changed after its first play (2026-12-29), so the text below is out of date on these: everyone has their own bubble under one timer bar ([picture](homes_and_wood/separate_orders.jpg)), the bell calls a wave whenever it fits, the gold customer comes near the middle of the day, and there are four trees. See [decisions](../decisions.md).

## Goal
From the user's fourth play of `feature/urgency` (2026-12-29): the homes are boring for the room they take, and the trees are so close that wood is no work.

- **A home is a table, not a letterbox.** One to three people come out of each home with an order each, and share one timer. Bring a stack for all of them, or drop one off to buy time.
- **Fewer homes,** three instead of four, so there's open ground.
- **Wood is a trip.** Three trees, far apart, that give three logs each and grow back slowly.
- **Chopping has a beat.** Holding Use still chops, slowly. Pressing in time chops more than three times as fast.

The user picked the looks and the axe's numbers from mocks:

![The board: shared bubbles, what's next at the top right, three homes, and three trees far apart](homes_and_wood/board.jpg)

![The dial: before its slice, in it, and spoiled by an early press](homes_and_wood/dial.jpg)

Numbers marked *start* are starting values for the playtest. The rest are the user's.

## Rules

### Households
- **Who:** a home's household is the one to three people who come out of it together. Each has their own order, look and pay, and counts as one customer everywhere: the day's count, the minimum, those lost, the bell's $5.
- **Where they stand:** side by side, `Home.customer_spacing = 1.1` m apart (*start*), centred on today's spot, all facing out. When one leaves, the others stay where they are.
- **One timer.** It starts when the last of them has landed. It lasts the day's `patience`, plus `recipe_patience` (20 s) once if any of them ordered a recipe. It's set as they come out, so serving the recipe doesn't shorten it.
- **Time back:** serving one while others still wait gives the home `CustomerSpawner.served_time_back = 15.0` s, never past full.
- **Served** ones float off at once, as now.
- **At zero** everyone not yet served stomps in together. Each of them counts as missed, and only them: with one of three served, two are lost. The door slams once.
  - A package on its way to any of them holds them all, by the rules there are now (`door_hold_max`, `door_hold_range`).
  - One who's knocked down goes in once they're up, as now. If their package reaches them first, they're served.
  - If this ends the day, the whole household is still counted.
- **The home is free** when all of them are gone: floated off, or in through the door.
- `lose_customer(home)` still loses one person, the first still waiting. Nothing on the board calls it now.
- **Nagging:** only one of a household nags, the first still waiting. When they leave, the next takes over.
- **The gold customer** is always a household of one, with `part_patience` as now, at a free home, ahead of anyone held over.
- **No waves** (a spawner on its own, in tests): households of one, as now.

### How a wave splits
- `wave_sizes` still counts people, and none of the week's numbers change. `DayPlan.household_max` is the biggest household that day: 2 on Monday and Tuesday, 3 from Wednesday.
- **The split** of a wave of N is picked evenly from every way to share N among homes with at most `household_max` each and at most two homes. If two can't hold them, it's the fewest homes that can. The bigger households come out first.

| Wave | Max 2 | Max 3 |
|---|---|---|
| 2 | 2, or 1+1 | 2, or 1+1 |
| 3 | 2+1 | 3, or 2+1 |
| 4 | 2+2 | 3+1, or 2+2 |
| 7 (rush hour) | - | 3+3+1, or 3+2+2 |

- **Its rolls are its own:** a generator seeded from `[spawn_seed, "households"]`, so which orders come, and in what order, stays what the seed gives today. Households take the next orders in turn.
- **Held over:** a household with no free home waits whole, and comes out as soon as one frees. This replaces waiting for the next wave's time: with three homes, that would pile up. *Claude's choice: the user wasn't asked before the draft.*
- **The bell** can't call a wave while anyone is held over, since they're about to come out.
- **Checked by script** (3000 rolls of each day, homes busy a set time each, plus 4 s to clear): at 60 s a home, everyone is out with 40 s or more of the day left, on every day, rush hour and short day too. At 75 s that's still true of the ordinary days. Rush hour gets at least 19 of its 21 out by then, and short day at least 12 of 18, which is only just its minimum.

### Giving
- **One press of Grab** at any of a household gives everyone there what the elf has for them. It works if any of them still waiting is in `hand_over_range` and in front, and something in the arms is for anyone in the household. The one faced needn't be the one it's for, and the others needn't be in reach.
  - Anyone knocked down or getting up is passed over, as now, and keeps waiting.
  - Each gets the topmost package that's for them. Those who ordered exactly that come before a "Surprise me!".
  - The rest of the stack stays in the arms, in order. Each hand-over pays and pops its money over its own person.
  - Nobody shakes their head unless nothing in the arms is for anyone in reach, as now.
- **Set down or thrown** near them, a package goes to the nearest person in `drop_range` it's for, as now: one package, one person.
- **A throw that hits the wrong one of a household** goes to the one there it's for, if there is one, and counts as reaching them. That's true of a fragile one too: it doesn't break. Otherwise the one it hit shakes their head, as now.

### What shows
- **One bubble for each home,** over the middle of those still waiting. Each order has its own part of it, in its item's colour with its sticker, and a dark line between. The timer runs round the edge and empties clockwise from the top. Orders stand in the same order as the people.
- **For one person** it's a round bubble as today, a little smaller (see [Look](#look)).
- **When someone's served,** their part goes, and the bubble closes up and slides to its new middle over 0.2 s.
- **Head shakes and the last quarter** swing and shake the whole bubble, as now.
- **A recipe's ingredients** show on a small paper tag on top of its part, when it has two or more. Firewood has none.
- **The gold customer:** the gold ring round their bubble goes. It's nearly the same colour as the yellow timer, so it looked like two timers. The small gold bubble with their part stays, and is what marks them.
- **The tickets show only what's next.** The top-right corner has the next wave's orders, one grey card for each household, with NEXT to the left. A recipe has its ingredients on a tab under the card, when it has two or more. Households held over come first. If they're too wide together, the whole row shrinks to fit. With nothing to come, it's empty.
  - Waiting customers have no ticket now, so the ticket's roof colour, patience bar and gold edge go too. The gold ticket in the pause menu stays.

### Trees
- **Three:** at (-13, -8.6) in the back-left corner, (-1.6, 4.9) at the front by the copter, and (8.2, 0.2) by the pond. They're 11, 9 and 12 m from the packing stump.
- `ChoppableTree.logs_per_tree = 3` (was 4), `hits_per_log = 4` (was 6), `regrow_time = 90.0` s (was 40).
- A tree gives one full armful. All three give 9 logs, and the heaviest wood day needs about 12.

### The beat
- **The first press** at a tree is a normal hit straight away, with the hop, as now. It starts a dial over the tree.
- **The dial** goes round once. Its slice is the last `ElfChop.beat_window = 0.25` s, and the slice's middle is `beat_time = 1.10` s after the hit. So the slice opens at 0.975 s and the dial ends at 1.225 s.
- **A new press in the slice** is a strong hit, at once. It counts as `strong_hits = 3` hits and starts the dial again.
- **A new press before the slice** spoils the dial: it goes grey, and further presses do nothing. A normal hit lands when it ends, and the dial starts again. So mashing is exactly as fast as holding.
- **Holding Use** lands a normal hit each time the dial ends, and the dial starts again.
- **Neither:** the dial ends, and so does the chopping. The next press is a first press.
- **It ends early** when the tree is a stump or out of `chop_range`, the elf has something in its arms, is hit or knocked out, or a beetle, moth or the raider is in whack reach. While a dial is up, every press of Use is for it, except with an enemy in reach.
- **How fast:** a log every 4.9 s holding, and every 1.5 s on the beat. Today it's 2.4 s. A whole tree is 13.5 s holding, or 4.4 s on the beat.
- **Hits carry over** to the next log, as sawing does now. No hit gives more than one log.
- **Two elves at one tree** each have their own dial, side by side, and their hits add up.
- **Whacking enemies,** its swing, reach and cooldown don't change.

### What else cuts wood
- **Sharp axe:** still 0.667, which makes `hits_per_log` 3. So every strong hit is a log.
- **Saw:** `TreeSaw.rate = 0.8` (*start*, was 1.2), so a log is still every 5 s, and a tree takes 15 s. An elf's first press at a tree sends it there, as now. It rests in the woods, at least 1.5 m from the tree.
- **Old tree:** `OldTree.hits = 24` (*start*, was 40), or 16 with the sharp axe. A strong hit counts as 3. That's about 29 s holding, or 9 s on the beat. Once it has fallen it's a stump for the tree's `regrow_time`, then grows back as an ordinary tree. Its star and six logs are as now.

### Homes on the map
- The purple home (Home4) goes.
- The red home (Home1) moves to about (-10.4, 3.6) and faces the camera. Sideways, three people hid behind each other. The picture has it at z 3.0, where it stands on the path.
- The woods' ground patch shrinks to about 2.8 by 3 m round its tree.

## Look
- **The shared bubble:** as in the picture. `CustomerIcons.world_size = 1.15` m (was 1.3), and each order past the first makes it 1.1 m wider, so each part is over its person. With its ring, a bubble for three is about 3.9 m wide, and the yellow and green homes are 4.2 m apart: two threes side by side mustn't touch, at the pulse's biggest too.
- **The dial** (`ChopDials`): a cream clock face with a thick dark edge, a dark hand with a round middle, and the slice in the elf's own colour. In the slice, it lights up pale yellow. Spoiled, the slice and the hand are grey. `world_size = 1.0` m (*start*). It has to read at the 1152 x 648 base size: if it doesn't, make it bigger.
- **Where it stands:** over the tree, tip at the crown's top, always in front of the elf and the leaves. When the saw's bubble is over the same tree, the dial stands beside it.
- **A strong hit** has to feel strong: the tree shakes 15 degrees for 0.32 s (6 and 0.2 now), about a dozen wood chips fly, and a pale ring bursts from the dial. No words.
- **Its sound** is a placeholder: the `whack` sound pitched lower. Listed in the roadmap, for `/pick-sounds`.

## Where it fits
- **`Household`** (new, `systems/delivery/household.gd`, `RefCounted`): the home, its customers, seconds waited and patience in all, with `share()`, `waiting()` (those still wanting a package), `is_landed()` and `give_time(seconds)`. `CustomerSpawner` makes one each time a home's people come out, and holds one per home in place of its `_waiting` and `_waited` entries.
- **`Character.household`:** set by the spawner. Null for anyone else, who then counts as alone.
- **`Home.customers: Array[Character]`** is the slot now. `Home.customer` stays as a shortcut: reading it gives the first who still wants a package (or, with none, the first there), and setting it replaces them all. Most code and tests that use it then work as they are. `Home.of_customer()` looks through `customers`. `customer_spot(index := 0, count := 1)`.
- **`CustomerSpawner.upcoming_households() -> Array[Array]`:** the same orders as `upcoming_orders()`, which stays for `BoxBubbles`, grouped.
- **`DeliveryRules.recipient(package, character) -> Character`:** the one of `character`'s household that `package` is for: themselves first, then an exact order, then a surprise. Null for nobody. Used by `Deliveries._on_landed` and `Package._is_for`.
- **`ElfChop`** (new, `entities/elf/elf_chop.gd`, a child of the Elf like `ElfPack`): takes over `_chopping`, `_update_chop` and `_can_go_on_chopping` from `elf.gd`. It has `start(tree)`, `press()`, `stop()`, `update(delta)`, `tree()`, `dial_share()`, `slice_from()`, `is_in_slice()`, `is_spoiled()`, and the signal `strong_hit(tree)`.
- **`ChoppableTree.chop(from, elf := null, strength := 1.0)`** and **`OldTree.whack(away, strength := 1)`.**
- **`ChopDials`** (new, `ui/chop_dials/chop_dials.gd`): an overlay like `StationBubbles`, drawing a dial for each elf in group "players" that's chopping.
- No new input, no new physics layers.

## Steps

### 1. People at a home (implementer) [after: -]
- Files: `systems/delivery/household.gd`, `systems/delivery/customer_spawner.gd`, `world/neighbourhood/home.gd`, `entities/characters/character.gd`, `tests/delivery/household_test.gd`, and tests that reach into what moved.
- `Household`, `Home.customers` and the places they stand. The spawner can put a household out at a home; for the tests, a function does it with given orders. Waves still make households of one, so the game plays as before.
- Done when: the whole suite passes with no test's intent changed.
- Tests: three people stand 1.1 m apart, facing out, and the others keep their places when one goes; the home isn't free until the last is gone; `Home.customer` is the first still waiting, and `of_customer()` finds the home of each; each one served counts once.

### 2. One timer (implementer) [after: 1]
- Files: `systems/delivery/household.gd`, `systems/delivery/customer_spawner.gd`, `entities/characters/customer_nag.gd`, `tests/delivery/household_timer_test.gd`.
- The shared timer, time back, going home together, and one of them nagging.
- Done when: a household of three behaves as in the rules, and one of one as before.
- Tests: everyone has the same share of patience; it starts when the last has landed; serving one gives 15 s back, not past full, and serving the last gives none; at zero with one of three served, `missed` goes up by two and both walk in; a recipe adds 20 s once, and still counts after it's served; a package in the air for one holds them all; one knocked down at zero goes once up, or is served first; only one nags, and the next takes over; when the first loss ends the day, all of them are counted.

### 3. Waves into homes (implementer) [after: 2]
- Files: `systems/delivery/customer_spawner.gd`, `systems/run/day_plan.gd`, `systems/run/run.gd`, `data/run/layouts/wild_week.tres`, `data/run/greybox_week.tres`, `tests/delivery/household_waves_test.gd`, `tests/delivery/waves_test.gd`, `call_wave_test.gd`, `part_customer_test.gd`, `recipe_orders_test.gd` as needed.
- `household_max` on the spawner is 1 by default, so a spawner on its own is unchanged. `Run` copies the day's.
- Done when: waves come out as households by the table above.
- Tests: on a bare spawner with three plain homes and each day's own waves, homes served 60 s after they come out, everyone is out with 40 s or more of the day left, rush hour and short day too; over many seeds, every split in the table comes up and no other; the orders are the same list with `household_max` 1 and 3; a household with no free home comes out whole as one frees, not at the next wave; a called wave counts people, not homes, and none can be called while anyone is held over; the gold customer is alone and goes ahead of those held over; rush hour's seven take three homes; `upcoming_households()` flattened is `upcoming_orders()`.

### 4. Giving to a household (implementer) [after: 1]
- Files: `entities/elf/elf_hand_over.gd`, `systems/delivery/delivery_rules.gd`, `systems/delivery/deliveries.gd`, `entities/package/package.gd`, `tests/elf/stack_give_test.gd`, `tests/delivery/household_giving_test.gd`.
- Done when: one press empties a matching stack at a home.
- Tests: three packages for three people go in one press, and pay three times; with two that match, the third stays in the arms; the one furthest away, past `hand_over_range`, still gets theirs; someone at the next home gets nothing; an exact order comes before a surprise; a throw that hits the wrong one reaches the right one, fragile or not, and with nobody there it's for, the one hit shakes their head and a fragile one breaks.

### 5. The shared bubble (implementer, picture by the main session) [after: 2]
- Files: `ui/customer_icons/customer_icons.gd`, `tests/ui/customer_icons_test.gd`.
- Done when: pictures match the mock, for one, two and three people, a recipe of two and of three parts, a "Surprise me!", the gold customer in each timer colour, the last quarter, and threes side by side at the yellow and green homes.
- Tests: one bubble for each household; its parts are the orders still wanted; its width follows how many; its tip is over the middle of them and gets to the new middle when one's served; the ring's share is the household's; no gold ring on the gold customer, and their part's bubble is there; firewood has no tag and a recipe of three has three pictures.

### 6. Only what's next (implementer, picture by the main session) [after: 3, 5]
- Files: `ui/order_tickets/order_tickets.gd`, `tests/ui/order_tickets_test.gd`, `tests/ui/order_tickets_place_test.gd`, and `tests/ui/day_hud_test.gd`, `tests/day/day_bell_test.gd`, `tests/delivery/new_orders_test.gd` where they measure tickets.
- After step 5, so that a waiting recipe's ingredients always show somewhere.
- Done when: pictures match the mock, and with rush hour's seven the row still fits beside the clock.
- Tests: waiting customers have no ticket; one card for each household to come, held over first; the row is never wider than its room and clear of the clock and a phone's notch; it's empty after the last wave.

### 7. What a tree gives (implementer) [after: -]
- Files: `world/props/tree/choppable_tree.gd`, `world/props/tree/old_tree.gd`, `world/props/saw/tree_saw.gd`, `tests/props/tree_test.gd`, `old_tree_test.gd`, `saw_test.gd`, `tests/run/upgrades_test.gd`, and others that count whacks.
- All the trees', saw's and old tree's numbers, the `strength` of a hit, and the old tree growing back.
- Done when: they behave as in the rules, chopped as now.
- Tests: a hit of 3 counts as three, and what's over counts for the next log; no hit gives two logs; with the sharp axe a hit of 3 always gives one; a tree is a stump after three logs and back after `regrow_time`; the saw still gives a log every 5 s; the old tree falls after 24, wins its star, and is an ordinary tree again after `regrow_time`.

### 8. The beat (implementer) [after: 7]
- Files: `entities/elf/elf_chop.gd`, `entities/elf/elf.gd`, `entities/elf/elf.tscn`, `tests/elf/chop_beat_test.gd`, `tests/elf/hold_chop_test.gd`.
- Done when: a tree is chopped by holding, on the beat and by mashing at the speeds above, with nothing new on screen yet.
- Tests: a press just inside each end of the slice is strong, and just outside isn't; mashing and holding take the same time for a tree; an early press and then one in the slice is still a normal hit; a tree on the beat takes one normal and four strong hits; each way it ends early, ends it; an enemy in reach is whacked during a dial; two elves' dials are their own; the saw goes to a tree on the first press.

### 9. The dial and the strong hit (main session) [after: 8]
- Files: `ui/chop_dials/chop_dials.gd`, `levels/greybox_board/greybox_board.tscn`, `world/props/tree/choppable_tree.gd`, a small chips effect beside it, the sound's entry, `tests/ui/chop_dials_test.gd`.
- Done when: pictures from the game's camera match the mock on Forward+ and Compatibility: before, in and after the slice, spoiled, both elves at one tree, and with the saw's bubble there. Take them with the camera eased out (`zoom_out`), as it will be at trees this near the edge: that's the smallest the dial gets.
- Tests: a dial for each elf that's chopping and none otherwise; its hand and slice agree with `ElfChop`; two at one tree don't overlap, and nor does the saw's bubble; it's gone the frame the chopping ends.

### 10. The map (main session) [after: 3, 4, 5, 6, 7]
- Files: `levels/greybox_board/layouts/wild.tscn`, `tests/layouts/wild_test.gd`, `tests/layouts/layouts_test.gd`, `tests/board/board_test.gd`, and tests that use the old places.
- Three homes, the red one turned, three trees, the smaller patch, the saw's resting place. Reload the scene in the editor afterwards.
- Check the raider's way in: it runs along z 1.4, just behind the red home's new place.
- Done when: the board looks like the mock, and a whole day can be played on it.
- Tests: three homes; every place in a household of three is on the board, reachable, in the camera's sight and in the safe zone, and people of different homes stand 1.8 m or more apart; all three trees are safe, reachable, and 8 m or more from the packing stump; the raider reaches the shelf from each way in, clear of the red home. Logs chopped from eight sides of each tree, and the old tree's six, land on dry ground on the tree's own side of the water, where an elf can reach them.

### 11. Docs (docs-keeper) [after: 9, 10]
- `docs/built/mechanics.md`, `roadmap.md`, `decisions.md`, `playtests.md` and this spec's status.

Steps 1 to 6 (homes) and 7 to 9 (wood) share no files, so the two halves can be built side by side.

## Out of scope / open questions
- **Left out by the user:** the dirty plate (an empty crate that blocks the home). Worth another look after this playtest.
- **Later:** the pre-day phase that moves the furniture, buying more of it, then the copter flight.
- **For the playtest:**
  - Do you wait to bring a whole home's orders in one go, or drop them off one by one? Is 15 s back right?
  - Is it clear that the home has one timer?
  - Do you miss the waiting customers' tickets?
  - Is losing a whole home fair?
  - Is Friday's short day still winnable with three homes?
  - Is the dial big enough on the TV, and is 0.25 s fair for a casual player?
  - Is wood scarce in a good way, and is the pond's tree ever worth the walk?
  - Is the busy saw still worth buying, with one tree far from the next?
- `docs/design/gameplay.md` isn't edited here: design docs need the user's go-ahead.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. People at a home | implementer | 136k / 21 | None |
| 2. One timer | implementer (same one) | 65k / 12 | None |
| 3. Waves into homes | implementer | 176k / 28 | `trouble_test`: rush hour's seven now fit in three homes |
| 4. Giving | implementer | 158k / 29 | None. It also outlines everyone who'd get something (`elf_reach.gd`) |
| 5. Shared bubble | implementer | 153k / 35 | Three-part tags side by side shrank too small to read: every other one now stands higher, on a stem |
| 6. Only what's next | implementer (same one as 5) | 167k / 28 | None. A third ingredient goes under the first two; firewood has no tab |
| 7. What a tree gives | implementer | 100k / 13 | A misplaced comment |
| 8. The beat | implementer (same one) | 81k / 14 | None. A tap shorter than a physics frame counts now, for every use of Use |
| 9. Dial and strong hit | main session | - | The dial also swells 15% in the slice; the chips had to fly further to be seen |
| 10. The map | main session | - | None |
| 11. Docs | docs-keeper | 232k / 54 | Two wordings. Seen on the finished board and fixed: three money pops at once printed over each other |
