# Spec: urgency
Status: built (approved 2026-12-28). Built, all 17 steps, waiting for one playtest of both halves: the user chose to build the second before playing the first. Branch: `feature/urgency`.

## Goal

The game got peaceful. A fishbowl from scratch is about 20 s of perfect play, and about 15 s of that is walking and waiting to gather it. Being slow costs nothing, since customers wait forever. This spec swaps that one long chain for **several short timers that overlap**: a net and a saw you start and leave, and customers who lose patience. The second half gives delivery more to decide, by letting an elf carry a stack.

It's built in two halves on one branch, with a playtest after each. It follows [the race](race_round_4.md) and [vision](../../design/vision.md).

**What the first playtest answers:** do you feel hurried, in a good way, without anything feeling unfair?

### Asked for by the user (2026-12-28)
- Several short timers that overlap, not one big chain.
- Gathering is something you start, leave and come back to. Working beside it makes it faster. Nothing is crafted.
- Customers have a timer again, now that gathering is quick.
- Boxes cost no wood.
- Delivery gets more depth: carrying a stack, with no new buttons.
- The firefly glade and the small beetles stay.
- Chopping by hand is slower and trees hold more, so the saw is worth starting.
- The big fish swims into the net, and needs four presses as now.
- A day that can't be passed any more ends at once.
- An open box is filled from the net, or from the ground, in one press of Grab.
- A customer's order bubble drains, their ticket too, and they get cross.
- One who runs out stomps home and slams the door.
- A hit scatters the whole stack.
- One spec in two halves, with a playtest between them.

### Claude's own picks, to check
- **Open boxes aren't kept overnight any more.** They were kept because they cost wood. Free ones would only pile up, so each morning starts tidy, with one box on the table.
- **A box filled in one press is mostly for hauling.** Three fishbowls or three logs make nothing you can seal, so you tip them out at the post office (Use) and pack from the bins, as now. Grab takes all it can: for firewood, which is two logs, you'd take a third with it.
- **The wood bin starts each day at 0,** not 3, like the other bins.
- **A package that's nearly there holds the customer** for up to 5 s, so nobody turns round as you arrive.
- **The big fish only bites with an empty-handed elf at the pond.** Otherwise it would be lost while nobody's there.
- **The heads that show how many customers you can still lose** sit just under the strip at the top. There isn't room for them on it.
- **A hit doesn't knock a single package out of your arms,** as now. Only a stack of two or three scatters.
- **Fallen packages never break,** in a fragile week too. Only a throw breaks one, as now.
- **All numbers are starting values.**

## Rules

*The box and net rules below were replaced in part by [piles and stacks](piles_and_stacks.md) on 2026-12-28. Each section says what changed.*

# First half: the timers

### Free boxes

*Replaced by [piles and stacks](piles_and_stacks.md): there are no open boxes now, so nothing pops up on the packing table, and the table holds a pile or a package.*
- When nothing is on the packing table, a new open box pops up on it after `refill_time = 0.4` (s), in the countdown too. It costs nothing.
- A loose item left on the table gets the next box round it, as now.
- "Needs wood!" and Use at a bare table are gone. Sealing is unchanged.
- The wood bin stays, for firewood and recipes, and starts each day at 0.
- No boxes are kept overnight, wherever they were.

### Filling a box in one press

*Replaced by [piles and stacks](piles_and_stacks.md): Grab takes loose items into the arms, up to three, and a pile on a slot is boxed up by one hold of Use. No open box is filled.*
- An elf holding an open box with room presses Grab with loose items in front, on the ground, within `pickup_range` (1.4 m): every one that fits goes in, nearest first, until the box is full. The box stays in the arms.
- It competes with what Grab does already (an item on a slot, a free slot), and the nearest in front wins. The nearest item is outlined.
- With nothing in front that fits, Grab sets the box down, as now.
- An item a beetle is eating isn't taken.

### Customers lose patience
- A customer's time starts when they land outside, and is the day's `DayPlan.patience`. A recipe adds `CustomerSpawner.recipe_patience = 20.0` (s), and the gold customer `part_patience = 40.0` (s) instead.

| Day | Patience | Customers, gold one included | Minimum | You can lose |
|---|---|---|---|---|
| Monday | 90 s | 9 | 5 | 4 |
| Tuesday | 75 s | 13 | 8 | 5 |
| Wednesday | 70 s | 15 | 9 | 6 |
| Thursday | 65 s | 17 | 11 | 6 |
| Friday | 60 s | 18 | 12 | 6 |

- **At zero they go home.** They count as missed, pay nothing, and their cottage is free for the next customer once they're in.
- **A package on its way holds them** for up to `door_hold_max = 5.0` (s): one they'd take that's in the air, or in the arms of an elf within `door_hold_range = 3.0` (m).
- One who's knocked down, or still hopping out, goes once they're on their feet.
- **The gold customer:** if they leave, the fine part is lost for the day. The minimum still earns the scrap one.
- **After the day ends** nobody's time runs and nobody leaves.
- `patience = 0` means they wait forever. It's the default, so a spawner on its own behaves as today.
- The minimums, waves and NEXT tickets don't change. Rush hour's three extra customers also mean three more you can lose.

### Getting cross
- The nag's urgency is the share of the patience that's gone, not 90 s of waiting. The day's last minute no longer makes everyone frantic, or you couldn't tell who's about to leave. With patience 0 both work as now.
- In the last quarter the bubble shakes, and the customer nags every `interval_cross = 3.0` (s).

### Going home
- The customer turns to the door and stomps back in three heavy hops over `go_home_time = 0.9` (s), the door open for them. It slams behind them, and the cottage squashes a little.
- Nothing hits, serves or blocks them from the first stomp.

### How many you can still lose
- `Day.can_lose()` is the day's customers less the minimum. `Day.can_still_lose()` is that less those missed.
- When more are missed than you can lose, the day ends at once and is lost, with the banner "Too many went home!". Running out of clock still says "Not enough!".
- A row of small customer heads under the strip shows them, one for each. Each time somebody leaves, one turns grey with a red cross and pops. The row goes once the minimum is met.

### The net

*Partly replaced by [piles and stacks](piles_and_stacks.md): by hand the net fills only while someone holds Use at it, its fish go into the arms, and it fills by itself only once the patient net is bought.*
It replaces the rod, on the same jetty. One net, for the whole team.
- **Start:** an empty-handed press of **Use** within `reach` (1.4 m) throws it in. Then you can leave.
- **Fish** swim in one at a time, one every `fish_time = 6.0` (s), up to `net_size = 3`.
- **Hauling:** each elf holding Use there adds the same rate again, so one elf makes it twice as fast.
- **Full:** it keeps for `full_time = 14.0` (s). For the last `thrash_time = 6.0` (s) it thrashes. Then the fish are gone ("Got away!") and the empty net is back on the jetty.
- **Pull it in:** **Grab** with at least one fish in it.
  - With an open box that has room, they go straight into the box. Any that don't fit stay in the net, which stays out, and its full time starts again.
  - Empty-handed, they all land on the bank.
  - Once it's empty it's back on the jetty, and needs throwing in again.
- **Big fish,** on its day: it bites when its shadow passes the net while an empty-handed elf is in reach. It takes four presses on four "!", as now, by any elf there. A press between two, a miss, or nobody left in reach loses it for 10 s. No fish swim in during the fight, and those already caught stay.
- Good bait halves `fish_time`. Its text is "The net fills faster."
- The net can be thrown in during the countdown. Each day starts with it on the jetty.

### The saw

*Partly replaced by [piles and stacks](piles_and_stacks.md): the saw is off, and not on the board, until the busy saw is bought in Monday's shop.*
One saw, for the whole team. When the board loads it's leaning on a block in the woods. One put on a tree in the countdown is still there, cutting, after "Go!", when the trees are filled up again.
- **Start:** a press of **Use** at a tree, with the saw free, puts the saw on it from wherever it was. The press still whacks, as now.
- **It cuts by itself:** `TreeSaw.rate = 1.2` whacks' worth a second, so a log every 5 s and a whole tree in 20 s. It stops when the tree is a stump, and is free again. It stays by the stump, and doesn't start by itself when the tree grows back: that takes a press.
- **Chopping with it** adds up: whacks and sawing count towards the same log.
- **While it's cutting,** Use at another tree only chops by hand.
- **Trees:** `hits_per_log` 6 (was 3), so 2.4 s by hand. `logs_per_tree` 4 (was 2). `regrow_time` 40 s (was 20).
- **Logs** land beside the tree, as now, on the side facing the post office.
- **The old tree** can't be sawn. It's still 40 whacks.
- The sharp axe takes a third off `hits_per_log`, so it helps both.

### Seeing it from across the board
- Over the net while it's out, and over the saw's tree, hangs a white bubble with the item's sticker, a pip for each one it can hold (filled as they come) and a ring for the next one.
- When the net is full the ring drains instead. While it thrashes the bubble is red and shakes.
- When the saw has finished a tree its bubble is grey, until it's put on another.

# Second half: stacks

### Carrying a stack

*Extended by [piles and stacks](piles_and_stacks.md): items stack too, up to three, never with packages. Open boxes don't stack, since there are none.*
- An elf carries up to `stack_size = 3` sealed packages, one on another. Items and open boxes don't stack.
- Walking speed is the same as with one. The customers' timers are the cost of waiting for a third.

**Grab, holding packages,** does the first of these that's in front:
1. A customer who ordered one of them gets it, wherever it is in the stack.
2. A customer who wants none of them shakes their head.
3. The nearest of: another package, on the ground or a slot, which goes on top (with room for it); or a free slot, which takes the top one.
4. The top one is set down.

**Use, holding packages:** if a customer who ordered one of them is in front, within `free_throw_distance` + 2 m, that one is thrown. Otherwise the top one is. It still flies straight ahead.

- **A package this elf just put down or stood on a slot doesn't count for its Grab** until it's been out of reach or out of the facing cone once. Otherwise the next press would only pick it up again. So three presses standing still put down three.
- The outline shows which package or slot Grab is for.
- **A hit** that leaves the elf standing scatters a stack of two or three: each lands loose about 1.5 m off, fanned out. A knock-out drops everything, as now.
- The bubble over a stack has each package's sticker, bottom one first, and is green if somebody wants any of them.

## Look
- **Draining bubble:** a ring 5 px thick (at the bubble's 46 px) round the outside, emptying clockwise from the top. Green `Color(0.42, 0.78, 0.38)`, yellow `Color(1.0, 0.8, 0.3)` under a half, red `Color(0.92, 0.3, 0.26)` under a quarter. It goes outside the gold customer's gold edge.
- **Draining ticket:** a bar in the same colours across the card, in the 13 px above the paper. NEXT tickets have none.
- **Heads:** 16 px, drawn as the one before the count.
- **The net, on the jetty:** a crooked frame of two posts and a beam, in place of the rod, with the net bundled over it.
- **The net, in the water:** a ring of eight chunky floats, red and cream in turn, about 1.4 m across, with a rope to the jetty. The fish are fat and orange, as in the fishbowl, going round inside with their backs out. Thrashing, they leap and the ring bounces.
- **The saw:** a chunky bow saw, about 0.9 m long: a bent wooden frame, two handles, and a pale blade with big teeth. On a tree it slides to and fro across the trunk on the side facing the camera, with puffs of sawdust. Between trees it hops over.
- **The stack:** boxes a little crooked on each other, swaying as the elf walks. It mustn't hide the elf's hat from the game's camera.
- **Sounds:** none new. Leaving uses `customer_nag`, the net `fish_cast` and `fish_bite`, the saw `whack` quietly, a log at a time. Proper ones are chosen with `/pick-sounds` after the playtests, and are listed in the roadmap until then.

## Where it fits
- `entities/post_office/packing_table.gd` loses `wood_bin`, `wood()`, `has_wood()`, `ask_for_wood()` and the text. `ElfReach.bare_table_in_reach()` and `ElfPack`'s part for tables go.
- `systems/run/box_keeper.gd` goes, with `RunState.boxes` and the calls to group `box_keepers`.
- `CustomerSpawner`: `patience`, `recipe_patience`, `part_patience`, `patience_share(customer)`. A customer whose time is up goes through `missed` and `customer_gave_up`, as `lose_customer()` does, but calls `Character.go_home(door)`. Commit `7422d93` had most of this (`_update_stays`, `_is_package_coming`, `Character.can_go_in`, `tests/delivery/stay_test.gd`): start from `git show 7422d93`.
- `Character.patience_share` (1 to 0) is what the bubble, the ticket and the nag read.
- `FishingSpot` is rewritten: states IDLE, OUT, FULL, BIG_BITE, and no `fisher()`. `ElfGather` keeps harvesting, and hauls instead of casting. `ElfReach.grab_target()` and `put_spot()` can return the spot.
- `ChoppableTree`: `work(amount: float, from: Vector3, elf: Elf = null)`, which `chop()` calls with 1.
- `TreeSaw` (`world/props/saw/tree_saw.gd`, group `tree_saws`), placed in the layout's Woods.
- `StationBubbles` (`ui/station_bubbles/station_bubbles.gd`, a CanvasLayer like `CustomerIcons`) draws one bubble for each node in group `stations`, which has `station_item()`, `station_count()`, `station_size()`, `station_progress()`, `station_mood()` (HIDDEN, WORKING, FULL, ALARM, STOPPED) and `station_at()`.
- `Elf`: `_carried` stays the top package, with a list of those under it. `carried_packages()` is all of them, `bring_up(package)` puts one on top. Code that skips what's in elves' arms (`pest.gd`, `lost_packages.gd`, `creek.gd`, `pond.gd`, `elf_reach.gd`) checks `Package.in_arms` instead.

## Steps

**First half**

### 1. Free boxes (main session) [after: -]
- Files: `entities/post_office/packing_table.{gd,tscn}`, `entities/post_office/post_office.tscn`, `entities/elf/elf_pack.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf.gd` (comments), `tests/packing/table_test.gd`, `tests/packing/wood_table_test.gd` (renamed `free_box_test.gd`), and tests that count wood.
- Done when: boxes keep coming with an empty wood bin.
- Tests: a new box 0.4 s after the last leaves, with no wood; the wood bin's count doesn't change; it starts the day at 0; an item left on the table gets a box round it.

### 2. No boxes overnight (main session) [after: 1]
- Files: delete `systems/run/box_keeper.gd`, `tests/run/box_keeper_test.gd` and their `.uid`; `levels/greybox_board/greybox_board.tscn`, `systems/run/run_state.gd`, `systems/run/run_debug_skip.gd`, `ui/evening/evening.gd`, `tests/run/run_test.gd`, `tests/ui/pause_test.gd`, `tests/ui/run_results_test.gd`.
- Done when: nothing names it, and Tuesday starts with one box, on the table.
- Tests: boxes left on the ground, the shelf and in the arms are gone the next morning.

### 3. Filling a box in one press (implementer) [after: 1]
- Files: `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `tests/elf/scoop_test.gd`, `tests/elf/grab_box_test.gd`, `tests/elf/grab_slots_test.gd`.
- Done when: one press puts three logs from the ground into the box in the arms.
- Tests: four items and room for two takes the nearest two; items behind the elf stay; a full box is set down instead; a nearer free slot wins; an item being eaten stays.

### 4. Customers lose patience (implementer) [after: -]
- Files: `systems/delivery/customer_spawner.gd`, `entities/characters/character.gd`, `systems/run/day_plan.gd`, `systems/run/run.gd`, `data/run/layouts/wild_week.tres`, `tests/delivery/patience_test.gd`, and tests that expect a customer to wait for longer than this.
- Done when: a customer left alone goes, their home frees and the next wave can use it. They vanish at once for now.
- Tests: gone at their time and not 1 s before; a recipe and the gold customer wait longer by their numbers; a package in the air, or an elf with it 2 m away, holds them, for no more than 5 s, and one 6 m away doesn't; the wrong package doesn't; nobody leaves after the day ends, or with patience 0; the gold one leaving loses the fine part and the scrap one still comes.

### 5. Going home (implementer) [after: 4]
- Files: `entities/characters/character.gd`, `world/neighbourhood/home.gd`, `tests/characters/go_home_test.gd`.
- Done when: a picture part-way shows a cross customer stomping in, and the door slams.
- Tests: they can't be served, hit or bumped into from the first stomp; they're freed after `go_home_time`, and the home is free then and not before; the door is shut at the end; one knocked down goes only once up.

### 6. The draining bubble and ticket (implementer) [after: 4]
- Files: `ui/customer_icons/customer_icons.gd`, `ui/order_tickets/order_tickets.gd`, `entities/characters/customer_nag.gd`, `entities/characters/character.gd`, `tests/ui/customer_icons_test.gd`, `tests/ui/order_tickets_test.gd`, `tests/characters/customer_nag_test.gd`.
- Done when: from the game's camera you can tell which of four customers is closest to leaving.
- Tests: ring and bar match the share left at full, half and a tenth; the colour changes at a half and a quarter; it shakes only under a quarter; none with patience 0 or on a NEXT ticket; the day's last minute doesn't make a fresh customer frantic.

### 7. How many you can still lose (implementer) [after: 4]
- Files: `systems/day/day.gd`, `ui/hud/hud.gd`, `ui/day_banner/day_banner.gd`, `tests/day/can_lose_test.gd`, `tests/ui/day_hud_test.gd`.
- Done when: on Monday the fifth customer to leave ends the day.
- Tests: the fourth doesn't end it and the fifth does, at once, as lost; "Too many went home!" then, "Not enough!" at the clock; a head is crossed out for each; the row is gone once the minimum is met; nine heads (rush hour) fit clear of the tickets; no early end on a day with no minimum.

### 8. The net (main session) [after: 3]
- Files: `world/props/fishing_spot/fishing_spot.{gd,tscn}`, `entities/elf/elf_gather.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf_grab.gd`, `entities/elf/elf.gd`, `systems/run/run_boosts.gd`, `data/upgrades/good_bait.tres`, `tests/props/fishing_test.gd`, `tests/elf/gather_box_test.gd`, `tests/run/upgrades_test.gd`, and tests that fish.
- Done when: throw it in, seal a box, come back with a box, and one Grab fills it with three. The old bobber stands in for the net. The big fish only swims round until step 9, so `big_fish_test.gd` fails between the two: build and commit them back to back.
- Tests: three fish in 18 s with nobody there, and in half that with one elf hauling; Grab with one fish gives one; a box with room for two leaves one in the net; full for 14 s empties it, and Grab at 13 s doesn't lose any; carrying a package, Grab and Use leave the net alone.

### 9. The big fish and the net (main session) [after: 8]
- Files: `world/props/fishing_spot/fishing_spot.gd`, `world/props/fishing_spot/big_fish.gd`, `tests/props/big_fish_test.gd`, `tests/run/side_jobs_test.gd`.
- Done when: standing by the net on its day, four presses land it and win the star.
- Tests: it doesn't bite with nobody there, or with only a carrying elf there; it lands on four presses; it's lost on a miss, a press between two, or if the elf walks off; the fish already in the net stay.

### 10. The net's look (main session) [after: 9]
- Files: `world/props/fishing_spot/fishing_spot.tscn`, `world/props/fishing_spot/net.tscn`, `world/props/fishing_spot/net_model.gd`, `world/props/fishing_spot/jetty_model.gd`, delete `bobber.tscn`, `tests/props/jetty_look_test.gd`.
- Done when: pictures on Forward+ and Compatibility show on the jetty, one fish, three fish, and thrashing, each told apart at a glance.
- Tests: the fish shown match the count; the net is on the jetty or in the water, never both.

### 11. The saw (implementer) [after: 8]
- Files: `world/props/saw/tree_saw.{gd,tscn}`, `world/props/tree/choppable_tree.gd`, `entities/elf/elf.gd`, `tests/props/saw_test.gd`, `tests/props/tree_test.gd`, `tests/elf/hold_chop_test.gd`, `tests/run/upgrades_test.gd`. The saw is a plain stand-in until step 12.
- Done when: a press at a tree and walking off gives four logs.
- Tests: four logs in 20 s, and sooner with an elf chopping too; a second tree's press leaves the saw where it is while it cuts, and moves it once it's done; never on the old tree; put on in the countdown, it's still on that tree and cutting after "Go!"; it stays stopped when its stump grows back; with no saw on the board, chopping works as before.

### 12. The saw on the board, and its look (main session) [after: 11]
- Files: `world/props/saw/tree_saw.tscn`, `world/props/saw/saw_model.gd`, `levels/greybox_board/layouts/wild.tscn`, `tests/layouts/wild_test.gd`.
- Done when: pictures on both renderers show it resting and sawing, and it reads as a saw.
- Tests: Wild has one saw, not in the way of a tree.

### 13. Bubbles over the net and saw (main session) [after: 10, 12]
- Files: `ui/station_bubbles/station_bubbles.gd`, `world/props/fishing_spot/fishing_spot.gd`, `world/props/saw/tree_saw.gd`, `levels/greybox_board/greybox_board.tscn`, `tests/ui/station_bubbles_test.gd`.
- Done when: from the game's camera, with an elf in the town, you can tell how full the net is and whether the saw has stopped.
- Tests: hidden on the jetty; pips match the count; red only while thrashing; grey once the tree is a stump, and white again on the next.

### 14. Measure and tune (main session) [after: 1 to 13]
- Files: `data/run/layouts/wild_week.tres`, this spec, `docs/project/playtests.md`.
- **From scratch first:** a scripted elf at its real speeds, from the table back to a customer in the town, for one fishbowl (net already full, and net not yet thrown), one firewood, and a whole trip for three fishbowls. The jetty and the woods haven't moved, so what gets quicker is what runs while you're away, not the walk. Each has to fit well inside Friday's 60 s, or the timers aren't fair yet.
- Done when: those times are written down, and scripted weeks with one pair of hands at 14, 18 and 22 s an order, as in round 4, show for each day how many leave, how many you could still lose, and the time left. At 14 s the week should be won, and at 22 s Monday and Tuesday should be. If not, change the patience, not the minimums.

**Stop for the first playtest.** Its notes are acted on before the second half, which may change.

**Second half**

### 15. Carrying a stack (main session) [after: 14]
- Files: `entities/elf/elf.gd`, `entities/elf/elf_grab.gd`, `entities/elf/elf_reach.gd`, `entities/elf/elf_hearts.gd`, `entities/hazards/pest/pest.gd`, `systems/delivery/lost_packages.gd`, `world/neighbourhood/creek.gd`, `world/neighbourhood/pond.gd`, `tests/elf/stack_test.gd`, `tests/elf/carry_test.gd`.
- Done when: three packages are lifted off the shelf with three presses, and put back with three.
- Tests: a fourth stays; items and open boxes don't stack; standing still, three presses put down three, both on open ground and at the shelf, and after turning away and back a press takes one up again; beside a free slot and a package, the nearer one wins and is what's outlined; a hit scatters all of two or three, none lost, and leaves a single one in the arms; a knock-out drops all; packages under the top one aren't eaten, drained or drifting.

### 16. Giving and throwing from a stack (implementer) [after: 15]
- Files: `entities/elf/elf_hand_over.gd`, `entities/elf/elf_throw.gd`, `tests/elf/stack_give_test.gd`.
- Done when: three customers are served from one stack, in any order.
- Tests: the bottom one is given and the other two stay, in order; nobody who wants none of them takes one; the throw picks the ordered one with its customer in front, and the top one with them behind or out of range; each pays once.

### 17. The stack's look and bubble (main session) [after: 15]
- Files: `entities/elf/elf.gd`, `ui/box_bubbles/box_bubbles.gd`, `ui/hearts/heart_rows.gd`, `tests/ui/box_bubbles_test.gd`.
- Done when: pictures facing all four ways, on both renderers, show how many there are and what they are, with the hat in view.
- Tests: a sticker each, bottom first; green when only the bottom one is wanted; one package looks as it does now.

When all steps are done: Status: built, run the docs-keeper, and stop for the second playtest.

## Out of scope / open questions

**Out of scope:** the spore pot and the firefly lantern (next, if the net and saw are fun), throwing to a teammate, upgrades that run the net or saw by themselves, planting trees and choosing where things stand (the map redo), scaling with the number of players, new sounds.

**A stack is nearly safe on today's map.** Beetles stay behind the creek, no customer lives there, and the raider only takes from the shelf. So "a hit scatters the stack" will rarely happen. If stacks feel free of risk in the second playtest, the first thing to try is letting the raider snatch the top one from an elf carrying two or more.

**For the first playtest:**
- Do you feel hurried? Does it ever feel unfair?
- Do you leave the net and saw running, or stand beside them?
- Can you tell at a glance who's about to leave, and what's ready?
- Is there enough wood and fish, or too much?
- Does a day that ends early feel right?

**For the second:** do you wait for a third package, or go with two? Does Grab at the shelf ever do the wrong thing?

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Free boxes | main session | - | `elf.gd` had one line of code to drop too, not only comments; the table scene needed no change |
| 2. No boxes overnight | main session | - | The old test is replaced by `tests/run/new_morning_test.gd` |
| 3. Filling a box in one press | godot-implementer | 116k / 15 | None. After tipping a box out in the field, the next Grab scoops it all up again (for the playtest) |
| 4. Customers lose patience | godot-implementer | 167k / 28 | None. Firewood gets no `recipe_patience`: it is ordered like a single item |
| 8. The net | main session | - | Built with step 9 in one commit, so no commit has failing tests. The marker `Bobber` is now `Net` |
| 9. The big fish and the net | main session | - | It can also bite a full net, whose time stands still meanwhile |
| 10. The net's look | main session | - | Splashes round the ring while thrashing: the leaps don't show from above. `BigFish.bite_range` is 1.1 (was 0.8), as the net floats 0.6 m further out than the bobber did |
| 5. Going home | godot-implementer | 189k / 29 | None. The three hops take 0.68 s of the 0.9; the drawn face has no cross version, so the fists and the lean show it |
| 7. How many you can still lose | godot-implementer | 176k / 34 | The heads are under the count, not centred, where they covered the bins' signs. "Too many went home!" is 92 px: at 120 it was wider than the screen. The bell can no longer end a day as lost, as such a day has already ended |
| 11. The saw | godot-implementer | 122k / 23 | A new `saw_log` sound: the whack, quieter. A tree that was already a stump in the countdown is cut again after "Go!". A press too soon after the last whack still sends the saw |
| 12. The saw on the board, and its look | main session | - | The resting block has no collision, like the saw |
| 13. Bubbles over the net and saw | main session | - | No bubble while the big fish is on, as its "!" is there |
| 6. The draining bubble and ticket | godot-implementer | 145k / 23 | The colours and their thresholds are in `common/utils/patience_colors.gd`. Turning cross brings the next nag to within 3 s |
| 14. Measure and tune | main session | - | None tuned. From scratch an order takes 17 to 22 s, but a cold trip for three fishbowls 58 s, close to Friday's 60; one pair of hands wins the week at 14 s an order and loses only Friday at 22 s (tables in [the playtest notes](../playtests.md)) |
| 15. Carrying a stack | main session | - | The elf also remembers the slots it just took packages off: a freed slot is the nearest thing, so the second press would have put the package straight back. It passes them over while there's another package in front to stack. Big boxes don't stack. A press on the package it just put down does nothing until the elf has turned or stepped away, with empty hands too |
| 16. Giving and throwing from a stack | godot-implementer | 119k / 20 | None. The thrown package is for the nearest customer anywhere in the 120° in front, who may not be the one the elf points at most directly, and nothing on screen says which it will be (both for the playtest) |
| 17. The stack's look and bubble | main session | - | A stack is held 8 cm lower for each package on top, so less of the face is hidden. `heart_rows.gd` needed no change. A trip for three from scratch takes 52 s with a stack, 58 s without |
