# Playtest Notes

What playing the game has shown, and what to do about it. Add notes as they come up; move them to "Acted on" once they're dealt with (say how).

## Next playtest: the copter flight

The user played it once at their PC on 2026-12-30 and said only that it looks good. Still open, from the [spec](specs/copter_flight.md):
- Is it worth watching every week, after three or four won weeks?
- Does the music sit well with the effects on the TV, and does the map's tune repeat smoothly?
- How does it look and sound on the web, a real phone and a controller?

## Next playtest: homes and wood

Released in v0.26.0 with the beetle fixes. After the changes from its first play, the user said it all looks good (2026-12-29). Still worth watching, from the [spec](specs/homes_and_wood.md):
- Do you wait to bring a whole home's orders in one go, or drop them off one by one? Is 15 s back right?
- Is it clear that a home has one timer, now a bar across its bubbles? And that two bubbles are two orders?
- Do you miss the waiting customers' tickets?
- Is losing a whole home fair?
- Is Friday's short day still winnable with three homes?
- Is the dial big enough on the TV, and is 0.25 s fair for a casual player?
- Second look, after the first play's changes (2026-12-29): is the bell's early call worth the risk with people still waiting? Does the gold customer make Friday, above all its short day, too tight? Do the rings feel fair at the end?
- With four trees, is wood scarce in a good way, and is the pond's tree ever worth the walk?
- Is the busy saw still worth buying, with two trees close together?
- Worth another look after this playtest: the dirty plate (an empty crate that blocks a home), which the user left out for now.

**First play** (2026-12-29, by the user): the axe is good, and so are the trees being spread out. Asked for, and built the same day: calling customers early with some still waiting, a later gold customer, rings that slow down at the end, dirt under the lone trees and a fourth tree. Two people wanting a lamp each looked like one order made of two lamps, so now everyone has their own bubble, hanging from the home's one timer bar (picked from mocks), with a + between a recipe's ingredients.

## Last playtest: urgency, with piles and stacks

Built on `feature/urgency`. One playtest covers all of it: the customers' timers, the stacks, and what the user's first play (2026-12-28, see [Acted on](#acted-on)) and second play (2026-12-28, see [Last playtest: urgency, second](#last-playtest-urgency-second)) changed since, [piles and stacks](specs/piles_and_stacks.md). The second play's changes were played again on 2026-12-29, when the user liked them so far (see [the third playtest](#last-playtest-urgency-third)). The questions below are still open.

**The bell, the bigger boxes and the split stump** (built and played 2026-12-29, when the user said only that it works great, so these are still open; see [the fourth playtest](#last-playtest-urgency-fourth)), from the [spec](specs/bell_and_stump.md):
- Is moving each finished box off the stump good work, or a chore? If a chore, a box could hop to a free shelf slot.
- Does one stump hold up three or four players?
- Are four shelf slots enough?
- Is $5 a customer worth the walk, without calling being the only right move?
- Does a stack of three hide the elf too much when it faces the camera?

**Second play's changes**
- **Grab puts everything down at once,** and takes every loose item in reach (any kind), or every loose package. Does one press do what you meant, both with a box in hand and with empty hands? Does a full shelf spread things out sensibly?
- **Two small beetles a day,** beside the guard, and Friday's More enemies adds two. Is that the right amount, and is there still a reason to fight the small ones?
- **Beetles stop at spore rocks.** Does a rock keep you safe in practice? Is a 0.9 s daze after a lunge into one the right length?
- **Elves come back with all their hearts** after 8 s. Does that make the fights too easy?
- **Holding Use through the big fish** goes on hauling afterwards. Does that read as intended?
- **An upgrade you pass over** shouldn't come back the next evening. Does anything you want stop showing up?

**Fetching and packing**
- Does it feel light now: items in a stack, banked by walking in, then piled on a slot and boxed up in one hold?
- **Grab does a lot at the post office.** It takes one more from a bin with items in your arms, puts everything in your arms on the shelf at once, or puts a pile you lifted back. Does it ever do the one you didn't mean?
- **Undoing a pile:** lift it, then one press at any bin puts all of it back. Dropping it on the floor in front of the shelf works too. Is either one found?
- Does anybody seal a log by mistake, on its way to being half a Fish Stump? A log on its own is firewood now.
- **Use with items in your arms throws the top one.** So with one left in your arms, holding Use at a shelf throws it, and only the packing table boxes a pile up. Does that happen?

**By hand first, then by itself**
- Is Monday busy enough with nothing running by itself?
- Does hauling the net for 9 s feel like work, or like waiting?
- **A net left out with nobody hauling** keeps its bubble, with the ring standing still. Does it look stuck?
- **Monday's shop, the net or the saw:** is one always the one to take? Is $80 right?
- **With the saw, the nearest two trees nearly fill the wood bin by themselves.** It drops its logs on the post office's side, and loose items inside go in their bins. Is that a nice find, or does it take the job away?
- The saw has no sound of its own, only a quiet whack for each log. It goes on cutting after the day has ended.

**Timers**
- Do customers leaving feel fair, and do you see it coming? The rest is in [the urgency spec](specs/urgency.md#out-of-scope--open-questions).
- **A package in the air holds every customer who'd take it,** not only the one it's thrown at.
- The bubble of somebody in their last quarter goes on shaking after the day has ended.

**Stacks of packages**
- **A package beside the elf goes on top before it's put down.** Grab goes for the nearest of a package and a free slot, so putting a second package down beside the first lifts the first instead. To pile them up you have to walk a step further. Is that annoying? Matching packages behind you count too, since Grab takes all round, and you can't see them.
- **A press within 0.25 s of taking something puts nothing down,** so a second tap meant for more doesn't drop what the first one took. Does a tap ever feel dead, or does Grab take back what you've just put down, when you didn't mean it?
- **Use throws the package for the nearest customer anywhere in front** (a 120° cone), who may not be the one you're pointing at, and nothing on screen says which one it will be.

**Measured by script** (2026-12-28), before the second playtest.

From scratch, with the real buttons and walking speeds, from the packing table until the customer has it, no beetles. "Before" is with open boxes and the net and saw working by themselves:

| What | By hand | With its upgrade | Before |
|---|---|---|---|
| A fishbowl, nearest customer | 23 s | 20 s (net full) | 20 s, 17 s with the net full |
| A fishbowl, farthest customer | 25 s | 22 s (net full) | 22 s, 19 s with the net full |
| Firewood, nearest customer, from a tree two rows out | 20 s | 18 s (chopping while the saw cuts) | 17 s with the saw, for two logs |
| A Fish Stump, its log and fishbowl already in the bins | 11 s | | not measured |
| Three fishbowls in one trip, out as a stack | served at 35, 37 and 40 s | 26, 28 and 31 s (net full) | 48, 50 and 52 s, or 37, 39 and 42 s with the net full |

- **Fetching one thing is about 3 s slower than before,** as it goes in its bin on the way in and has to be taken out again. **Fetching three is 11 to 13 s quicker,** so it now pays to stock up.
- **Patience stays as it was.** The spec's rule was to cut it only if one fishbowl by hand got quicker than the old 20 s, and it didn't.
- **Three from scratch now fit well inside Friday's 60 s,** with 20 s to spare, where the last one had 8 s before.

One pair of hands, with no stacks, three beetle weeks at each speed: one order at a time, half as long again for a recipe, always the customer who'd leave first of those there's still time for. No cards, beetles or raiders, so it's a best case. "Waiting" is how many were still there when the clock ran out.

| An order takes | Monday | Tuesday | Wednesday | Thursday | Friday |
|---|---|---|---|---|---|
| 14 s: go home | 0 of 4 | 0 of 5 | 0 of 6 | 0 of 6 | 0 of 6 |
| time left | 62 s | 52 to 82 s | 52 to 82 s | 17 to 47 s | 2 and 4 s, once 1 waiting |
| 18 s: go home | 0 of 4 | 0 of 5 | 0 of 6 | 0 or 1 of 6 | 1 or 2 of 6 |
| time left | 54 s | 23 to 58 s | 28 s, twice 1 waiting | 8 s, twice 3 waiting | 2 or 3 waiting |
| 22 s: go home | 0 of 4 | 2 of 5 | 1 or 2 of 6 | 3 of 6 | 3 or 4 of 6 |
| time left | 46 s | 4 to 34 s | 17 s, twice 2 waiting | 2 or 3 waiting | 3 or 4 waiting, **lost** |

- "0 of 4" is how many went home, of those the day can lose. Every day not marked lost was passed.
- Run again after piles and stacks, with other seeds: the same picture. 14 s an order wins the week, and 22 s passes up to Thursday and loses two Fridays of three. The day's plan hasn't changed, and the script only takes the seconds an order as given.
- By hand, one order at a time from scratch is about the 22 s row. So somebody alone who never stocks up is where Friday goes from just passed to lost, as before.

## Last playtest: urgency, fourth

Played 2026-12-29 by the user on `feature/urgency`, with the bell, the split stump and the bigger boxes (built the same day, see the third playtest). The user said it works great. They didn't answer the questions under [Next playtest](#next-playtest-urgency-with-piles-and-stacks), so those stay open. Four notes came with it:

- **Woodcutting could be more interesting,** for example by timing an axe hit. Trees are too close to base, so they give too much wood. Not built; see [To act on](#to-act-on).
- **Beetles get stuck behind the spore rocks too easily,** and the small beetles should stay around after the big one is killed, or it's too calm. Built on `bugfix/beetles-round-rocks`, not yet played: a beetle or the guard walks round a rock to reach an elf, and only rears up once the lunge is clear. Beating the guard leaves the small beetles out, and beaten ones are still replaced after 40 s. Played the same day: the guard, once hit, lunged and then walked away from an elf in plain sight. That was its leash (3.6 m from its beat), there before this branch; now it keeps after whoever it's fighting until they're 6 m away. Not yet played again.
- **The customer homes are boring** for the space they take up. Could they be more dynamic, like the tables in *PlateUp!*, with something like taking back the plate to clear the table? Not built; see [To act on](#to-act-on).
- **A pre-day phase** to move things around, as in *PlateUp!*: the shelves, the packing stump, the homes. Not built; see [To act on](#to-act-on).

## Last playtest: urgency, third

Played 2026-12-29 by the user on `feature/urgency`, the build with the second play's changes. The user liked the changes so far. What was asked for, and what was built after it the same day (none of it has been played yet; see the [bell and stump spec](specs/bell_and_stump.md)):

- **Calling customers early:** a way to call the next customers early for money, like *PlateUp!*'s booking table, when nobody is waiting. Built: ringing the bell with nobody waiting calls the next wave, $5 a customer, with full hands too, and a ring fills over the bell.
- **Packages:** bigger, easier to see, with more contrast against the shelf. Built: 1.4 times the old size, cream with a band in the item's colour, on dark shelves.
- **Packing only on the stump:** a pile on a shelf shouldn't be boxed up. Built: only the packing stump packs. Shelves only hold things, and a finished box stays on the stump until somebody takes it.
- **Layout:** the stump centred in front of the bins, with the shelf split. Built: the stump in the middle, with two shelf slots on each side.

**Played 2026-12-29** (see [the fourth playtest](#last-playtest-urgency-fourth)): the bell, the bigger boxes and the new layout. The user said it works great. The questions for them are still open, under [Next playtest](#next-playtest-urgency-with-piles-and-stacks).

## Last playtest: urgency, second

Played 2026-12-28 by the user on `feature/urgency`, the build with piles and stacks. Every change below was built the same day. The user played this build again on 2026-12-29 and liked the changes so far (see [the third playtest](#last-playtest-urgency-third)).

- **Grab with things in the arms:** a press put down one thing at a time, while a press at a shelf lifted a whole pile. Built: Grab puts everything down at once. Different items make one pile on the aimed slot, identical ones and boxes spread over the nearest free slots, and what doesn't fit stays in the arms.
- **A box in hand blocked the next pickup:** the pickup range and cone were smaller while holding something, so Grab put the box down instead of taking the next one. Built: the same range all round, empty or full hands. Only putting things on a slot or back in a bin needs facing.
- **Pressing more than once:** a press took three spores, and the second press dropped one again, so it was hard to know what a press would do. Built: for 0.25 s after Grab takes something, a press puts nothing down. The "just put down" memory is gone.
- **Big fish:** holding Use through the fight didn't carry on hauling the net once the fish had gone (caught or got away). Built: Use still held afterwards goes on hauling. Holding is never a press at the fish, so each "!" still needs one.
- **Too many small beetles:** built: two every day beside the guard (was 2, 2, 3, 3 and 4), Friday's More enemies still adds two. A beaten one comes back after 40 s (was 15), the glade's moths too.
- **An upgrade not bought kept coming back:** one passed over came up again every evening, while another never did. Built: what an evening offered and the run didn't buy is left out of the next evening's offer, unless nothing else is left.
- **One heart on respawn was too hard:** built: a knocked-out elf comes back with all its hearts, still 8 s after the hit.
- **Beetles charged through the spore rocks:** built: spore rocks are cover. Beetles and the guard walk round them, a lunge into one stops there with a thud, and the beetle is dazed for 0.9 s. An elf with a rock between it and the lunge isn't hit.

## Last playtest: race round 4

Played 2026-12-28 by one player, on `feature/race`. All the changes look good. What was said:

- **Difficulty:** still a bit easy alone. Left for now (see [To act on](#to-act-on)).
- **Shop:** there was a choice to make, and the money is balanced better.
- **Dead time before the bell:** less of it, and fine now.
- **The gold customer** was noticed in time without the gold ticket on screen.
- **The round clock:** the exact time wasn't missed. The circle is quicker to read.
- **Fireflies** are better.

Not tried yet: two new players together.

**Measured by script** (2026-12-28, six whole weeks, three in each place, everyone served as they came, both stars won every day, and an upgrade bought whenever there was money. No gathering, so it's a best case):

| Day | Money from deliveries | Stars | An upgrade costs | Bought |
|---|---|---|---|---|
| Monday | $128 | $20 | $100 | 1 |
| Tuesday | $180 to $208 | $40 | $150 | 1 |
| Wednesday | $236 to $304 | $40 | $220 | 1 or 2 |
| Thursday | $320 to $348, and $40 to $60 for the trouble | $40 | $280 | 1 or 2 |
| Friday | $316 to $400 | | no shop | |

- **Every one of those weeks ended with five of the six upgrades,** and $394 to $622 unspent after Friday, which has no shop.
- **One pair of hands** was tried too, in a beetle week (two weeks at each speed): one order at a time, half as long again for a recipe. At 14 s an order, everyone was served up to Thursday, with 13 to 92 s left, and two were missed on Friday. At 18 s, the first ones were missed on Wednesday or Thursday, and Friday was only just passed in one week. At 22 s, one of the two weeks was lost on Friday.

## To act on

- **Pre-day moving** (urgency, fourth playtest, 2026-12-29; not built): a phase before the day to move things about, as in *PlateUp!*. *Claude's suggestion, not agreed:* it starts with the post office furniture only (shelves and the packing stump), together with buyable stumps and shelves (see [ideas](ideas.md#game-ideas)).
- *Claude's suggested order, not agreed:* homes and wood planned together, then movable furniture with the shop, then the copter flight.

- **Race round 4, still a bit easy alone** (2026-12-28, one player): the user's call is to leave it for now.
- **Race round 3 playtest, still open** (2026-12-28, one player; the rest is in [Acted on](#acted-on)):
  - **A firefly week is less fun than a beetle week:** one enemy, the big moth. Fine as a placeholder.
  - **Later:** make the map better.
- **Packing playtest** (December 2026, the packing build): three things are built on `feature/packing` and still to test in play, and the fourth is still open.
  - The post office room was cramped. Built: a wider room, about 9 × 5.3 m, since replaced by the open stand (see [mechanics](../built/mechanics.md#the-post-office)).
  - Picking up from the bin behind while trying to pack. Built: a press takes what's in front first, with a marker over what it would take (see [mechanics](../built/mechanics.md#deliveries-on-the-board)).
  - Rarely able to pack ahead. Built: the next orders show as grey NEXT tickets in the order tickets at the top right of the screen (the whole next wave before each wave, from 2026-12-20) (see [mechanics](../built/mechanics.md#the-post-office)).
  - The walk from the post office to the customer is the least interesting part. A big box was the worst: too slow, and too heavy to throw ahead. Stopgap built: carrying is faster (0.75 of walk speed, half with a big box). Acted on 2026-12-22 for the fishbowl: it packs into a normal box, so no item is big now (see [decisions](decisions.md)). The real fix is to be specced separately: customer waves with carried stacks next, then customers who move about (see [ideas](ideas.md)).

- **"Not mine!" isn't really tested yet** (addressed-packages playtest): the board isn't hectic enough to bring a package to the wrong house by accident, and homes are close enough that a customer never gave up mid-carry. Check whether either feels unfair once the game is busier.

- **Trees hide things ahead.** Keep trees back from where characters stand, and check the camera height.
- **Toy board** (`feature/look-test`, 2026-12-22, built; tried on a phone, but these questions not answered yet): Is 6 spores too many (two spore rocks of three)? Is the first spore rock, 1.1 m from a beetle's beat (now 1.3 m, on the roomier map), too close? Can people tell packages apart from across the room? Are the customers eerie without being off-putting? The user's first look on a phone (web build, 2026-12-22) said it "looks really good on mobile"; the questions above are still open.
- **Web hitch** (2026-12-22, `feature/look-test`): once on the dev PC, before the graphics presets, a frame took about 84 ms. The cause isn't known. Watch for it, using the Graphics menu's FPS counter.

## Acted on

- **Woodcutting and customer homes** (urgency, fourth playtest, 2026-12-29), built on `feature/homes-and-wood` and waiting for its playtest (see [the homes and wood playtest](#next-playtest-homes-and-wood)). Holding Use stays the slow, easy chop, and a press on the beat chops faster, about three times as fast, so the timing is a bonus rather than a must. The trees are three, far apart, with three logs each and 90 s to grow back. A home is a table for one to three people, sharing one timer and one bubble, and one press serves them all. Left out for now by the user: an empty crate that blocks a home (see the [spec](specs/homes_and_wood.md#out-of-scope--open-questions)).
- **Urgency, first playtest** (`feature/urgency`, the user's play on 2026-12-28), acted on in [piles and stacks](specs/piles_and_stacks.md) and built on the same branch, then played again the same day (see [the second playtest](#last-playtest-urgency-second)). Stacks of packages stay as they were. Items are carried in stacks and bank by walking in, go on a shelf slot or the table as piles that one hold of Use boxes up, and there are no open boxes. Firewood is one log, and the net and the saw are upgrades in Monday's shop.
- **Race round 3 playtest** (2026-12-28, one player), acted on in [race round 4](specs/race_round_4.md), built the same day (see [mechanics](../built/mechanics.md#the-copter-race)). Too easy: the shop's prices climb to $280 so about one upgrade is affordable an evening, Tuesday to Friday have five waves with more customers, and any knockdown of the raider wins his star. Too much on screen: the recipe board is gone, the gold ticket and the copter's parts show only in the pause menu, and the top of the screen is a round clock with no day number. Busywork: holding Use keeps chopping a tree, and a box is always ready on the packing table. Fireflies are harder to catch. The cards, Monday, the evening screens, the side jobs, the big fish and the old tree were left as they were.

- **Addressed packages, known gap** (a customer who catches throws would catch one that isn't theirs): acted on in race round 3, step 8. A catching customer now catches only a package for them (see [mechanics](../built/mechanics.md#fragile-boxes-and-surprise-orders)).
- **Race round 2, steps 1 to 6** (`feature/race`, the user's play on 2026-12-24): "I like it so far", with no notes on single points, so the spec's questions about the minimums and whether days feel alike are still open. The rest of round 2 (steps 7 to 12) isn't built: a brainstorm the same day changed what the evenings and the stars are for (see [ideas](ideas.md#a-growing-map-and-bonus-stars-brainstorm)), and round 3 takes over.

- **The race, first playtest** (`feature/race`, first half, the user's play on 2026-12-24). Acted on in [race round 2](specs/race_round_2.md), steps 1 to 6, played the same day (see the entry above):
  - The copter upgrades are liked so far, walking speed most.
  - Too hard early: recipes already come on Monday (one ordinary order in each of the last two waves, and the part customer's). Built in round 2 (step 2): no recipe on Monday.
  - Too many resources needed at once, and an even number of each. Wanted: a run, a day or even part of a day that leans on one thing, then changes. Every single item is equally likely to be ordered, and the two recipes share no ingredient, so between them they need all four. Built in round 2 (step 2): a favourite a day.
  - An ordinary customer wanted the same recipe as the gold ticket, before the part customer came. It was handed over expecting the part, and only paid money. Built in round 2 (step 2): the gold customer comes out before the second wave.
  - Hard to tell how well a run is going, more so for a first-time player who doesn't know the copter is the goal. Built in round 2 (steps 4 and 5): stars, the count and the copter strip.
  - The required customer count is missed. A bad run should end so you can restart, not play on to a mediocre Friday. Wanted: a minimum to pass each day, with how far you beat it up to you. This goes against the "no quota" decision of 2026-12-23 (see [decisions](decisions.md)). Built in round 2 (step 3): a daily minimum.

- **Recipes build, live playtest** (`feature/packing-recipes`, the user's play on 2026-12-23; four notes, all built the same day, not yet re-checked in play): the beetles' sight circle is hidden, with `Pest.show_sight_circle` (off by default) left as a debug switch. Handing over is one press of Grab from 2.0 m (`Elf.hand_over_range`), with no hold, ring or greeting; the mailbox hold stays at 1 s. A thrown or set-down box counts within one 2.0 m circle round every waiting customer (`Deliveries.drop_range`), whichever way the cottage faces, and goes to the customer it's for; the lawn and porch zones are gone. Popup words are gone: a delivery pops only its money, and a $0 result pops nothing. Customers say nothing when served or when they pick a package up, a wrong package makes the customer shake its head, and the raider says nothing (see [mechanics](../built/mechanics.md#deliveries-on-the-board)). The 2.0 m ranges are guesses to check in play.
- **Roomier map, play check** (`feature/roomier-map`, the user's play on 2026-12-23, said "looks good"; five changes, all built the same day): a paid delivery now plays the day-won woohoo along with the coins. Customers nagged too often, so the nag is every 20 s, down to every 8 s, with the first after 8 s (the numbers are Claude's, to check in play). Customers' bubbles are sized in the world, so they shrink when the camera zooms out. The space behind the bins was wasted, so the post office moved back against the forest, with the packing table and the counter side by side in front of the bins (design C from the mocks), the side bridge at z -4.9 and the left thief gate at (-8, 1.4) (see [mechanics](../built/mechanics.md#the-post-office)). The nag's sound is a cartoon voice or a finger whistle at random (see [mechanics](../built/mechanics.md#sound)). Not judged by the user, so still open: whether the beetle by the back bridge is unfair, whether the two thief entrances feel too alike, and whether four beetles plus the guard on Friday is too many.
- **Map, customers and camera** (fourth combat playtest, `feature/combat`, 2026-12-22; built on `feature/roomier-map`, 2026-12-22 to 23, and played on 2026-12-23, see the entry above): the map is 28 x 16.5 m, with the homes spread down the left and front, the bins 1.5 times bigger and 2.5 m apart (on the 2026-12-23 move), and one more beetle a day (see [mechanics](../built/mechanics.md#the-greybox-board-main-scene)). The camera is a 60 degree long lens that eases out when an elf nears the edge. Customers hop out of their own door and nag (jump and call out), faster the longer they wait and all the time in the last minute; nobody leaves, and there's no patience timer. The nag's sound was picked on 2026-12-23 (see the entry above). Still open in play: whether four beetles and the guard are too many on Friday, and whether the longer walks need faster elves. Also open: whether the faster customers and the bigger bins read from the couch, and whether the camera's edge zoom-out is noticed or distracting.
- **Fourth combat playtest** (`feature/combat`, 2026-12-22): the combat changes look good. No more combat asks. The word that popped when a beetle was whacked to death was removed: the smoke is enough. The rest of the feedback was about the map, customers and camera (see above).
- **Third combat playtest** (`feature/combat`, 2026-12-22): much better. Two asks: about 0.25 s more between the small beetle's lunges, and beaten beetles should die in a puff of smoke, not scurry back into the forest. Both built the same day (its rest is 0.65 s now; the guard's is unchanged). Played as the fourth playtest, above.
- **Second combat playtest** (`feature/combat`, 2026-12-22, round 2): the changes feel good, but beetles should be a little more challenging. The lunge itself was slow once it started, and they took too long to recover after it, then had to spot you all over again with the "!". Acted on: the lunge is half as fast again, the rest is halved, and a beetle that still sees you after a lunge comes straight back at you. The guard got the same. Played as the third playtest, above.
- **First combat playtest** (`feature/combat`, 2026-12-22, round 1 of the beetles): beetles were too easy. You could sneak up behind one, since they only saw a cone, and mashing Use beat them. The whack reach should be longer than Grab's and not need a highlight, enemies shouldn't be highlighted, and hits and attacks needed clearer feedback. Acted on in combat round 2 (see [spec](specs/combat_round_2.md)): beetles see all round in a circle, a whack reaches 2 m with no outline, a ring at the elf's feet has to refill before it hurts an enemy again, beetles rear up red with a red strip where they'll lunge, and a hit flashes white and throws up dust. Played as round 2, above.

- **Web build lag and phone controls** (web build on a phone, 2026-12-22, `feature/look-test`): a little laggy at first. Acted on with Graphics presets (High, Medium, Low) and one-pass sun shadows, after which the user said "the frame rate is very good". Use was too far in to reach: the joystick and both buttons now rest by the screen's sides, the Graphics button is top-left on a phone held sideways, and a pause button sits beside skip. The user's reply: "looks good to me" (see [mechanics](../built/mechanics.md#phone-controls-on-the-board)).

- **Faces are hidden under the big hats** (`feature/look-test`, 2026-12-22, moved from "To act on"): acted on in part. Customers now wear small headgear, one of three looks (sprouts, lank hair, a bowler too small), with faces drawn on toy heads, and bystanders are off the map. Whether the faces read from the couch still needs a playtest (see [mechanics](../built/mechanics.md#customers-and-waves)).
- **Second playtest of the boxes and bins** (2026-12-22, `feature/crates`): liked a lot better. It's simpler in a good way and less cumbersome. Asked for: throwing an item off the ground into a nearby box, more room between the parts of the post office, and an outline about half as thick. All three built the same day.
- **First playtest of the boxes and bins** (web build `dfc3ac4`, 2026-12-22, `feature/crates`): the markers were far too small to see, and the user couldn't see them before the change. The boxes were liked overall, but they did two jobs that both wanted the same tap: a quick tap to pick up a whole box out gathering, and a tap to take one item out at home. So it was never clear which button did what, and the user would rather have dedicated bins at home, where everything in a box is dumped in. Making boxes to go gathering was kind of fun. Acted on, in round 2 of the crates spec: boxes are only for gathering (a tap lifts one whole, and Use throws it whole, with no dump); four bins come back behind the packing table, and walking into the post office with a box empties it into them by itself; sealing and making a box each take one wood from the wood bin; and the markers are outlines only, with no labels, after the user saw mocks of each (see [mechanics](../built/mechanics.md#hands-grab-and-use) and [decisions](decisions.md)). Built as round 2 of the crates spec; the second playtest above is its test.

- **New map, order board** (`feature/new-map`, 2026-12-21): the order board stood in the middle of the map and covered what was behind it. Acted on: the orders are tickets in the top-right corner of the screen, with the phone's debug buttons moved under them (see [decisions](decisions.md) and [mechanics](../built/mechanics.md#the-post-office)). The same playtest said the trees were too small and hard to see on the dark ground, and the zones' colours didn't fit the palette: acted on with 2.5 m trees, a dirt-brown woods and a pale mauve danger zone, and the pond moved to the front-right corner (see [decisions](decisions.md)). The user has looked at the new map build and said "The feature looks good" (2026-12-21). That's the only check so far.

- **Packing playtest, item icons** (the packing build, moved from "To act on"): the ordered-item icons over customers and the order board tickets were unreadable from the couch. Acted on for the icon over customers, 2026-12-21: it's now a flat 2D speech bubble over the head, in place of the 3D icon (see [mechanics](../built/mechanics.md#the-post-office)). The order board tickets were unchanged then, at 2.4 times the item. The board has since gone, and the orders are flat-picture tickets in the top-right corner (see the new map entry above).

- **Day flow build, follow-up** (`feature/day-flow-and-money`, 2026-12-21): the first wave moved from 30 s to 5 s, and the day's beetles are out at "Go!" (see [decisions](decisions.md) and [mechanics](../built/mechanics.md#the-day-on-the-board)).

- **First playtest of the day flow and money build** (December 2026, `feature/day-flow-and-money`, 2026-12-20): customers waiting from the start felt odd before any resources were gathered; the item icon over each customer's head was unneeded, since the order board is the main source of who wants what; the customers' caps all looked like the red-roofed house's; the HUD felt cramped, with the top elements over the order board; throwing without the aim assist felt better. Acted on: the first wave comes 30 s in, with waves at 30, 90, 150 and 210 s; the item icon over customers is removed; caps take the home's roof colour; the "Bell" label is removed and the camera is pulled back (`zoom` 1.08) so the HUD sits over the tree line; straight throws stay (see [mechanics](../built/mechanics.md#the-day-on-the-board) and [decisions](decisions.md)). Not yet re-checked in play.

- **Addressed packages, aim assist gap** (addressed-packages playtest): the aim assist could target a house the package wasn't for. Acted on: the aim assist is removed entirely, so throws go straight ahead (`feature/day-flow-and-money`; see [mechanics](../built/mechanics.md#deliveries-on-the-board)).

- **Pests and packages, thinking out loud** (December 2026, the pests build): the beetles are a good extra layer, and a box as a weapon against them is liked. Four thoughts for later. (1) Walking a box up to the customer gives little over throwing it onto the lawn, so the hand-over could go. (2) The houses take a lot of the small screen for what they are, so fences and yards could be smaller or other shapes. (3) Packages are unlimited, so they're not interesting to keep: limited stock, or gathering. (4) Stock should never run out, since running out would be a dumb way to lose. Acted on: (3) the post office's bins on Wild hold only what elves gather (spore patch, beetle drops, fishing) and start each day empty (`feature/bag-and-stored-bins`, v0.16.0; see [mechanics](../built/mechanics.md#the-post-office)). (2) Wild's cottages are open, with no fences, gates or mailboxes, and the user liked it in play (`feature/open-cottages`, v0.17.0; see [mechanics](../built/mechanics.md#cottages)). (1) The hand-over stays, worth more than a throw (+100 against +60), by the user's choice in the open cottages spec. (4) Every source refills (the patch regrows, beetles keep coming, fishing never runs dry), so stock can run low but not out for good; how a day is won or lost is the day flow and money spec's to settle (see [roadmap](roadmap.md)).

- **Gather prototype, first playtest** (December 2026, the Wild layout on `feature/gather-prototype`, 2026-12-19): the user liked beetles dropping things and elves gathering spores, which "makes it more interesting". Two things were awkward. Acted on: the post office's bins only hold what was deposited, and start each day at 0 (stored bins), and gathered items go into a 3-slot bag per elf that walking into the post office empties (`feature/bag-and-stored-bins`; see [mechanics](../built/mechanics.md#the-post-office)).

- **Bag and stored bins, readability** (December 2026, playtest of the `feature/bag-and-stored-bins` web build, 2026-12-19): the user really liked the gathering changes. Two things were hard to read. The count numbers on the bins were a good size but covered the item on the bin, and the item on the bin and the dropped items were far too small, when they should be nearly package-sized to read. Acted on: items on the bins and unpacked or dropped items show at 1.5 times their size (`ItemBin.model_scale`, `Package.unpacked_scale`), and the count sits on the front of the bin's crate instead of over the item. Not yet re-checked in play (see [mechanics](../built/mechanics.md#the-post-office)).

- **Cart playtest notes** (the solo cart game, earlier playtests): the cart felt too fast, and ramming a bird or a character barely hurt. Acted on: the street prototype (the cart, its birds and their rams) is deleted, so neither note applies to the game now (see [decisions](decisions.md)).
- **Pests playtest** (December 2026, `feature/pests`): a thrown box had no effect on a beetle, a box that landed inside one didn't bonk it, lobs sailed over its head, and a face-on lunge still knocked the pest over. Acted on: the bonk zone is a 20 m column that sits on the pest (a cached shape had left it floating, see the scene fix), so throws hit it, and an elf can't knock anything over for 1 s after its box is knocked loose (see [mechanics](../built/mechanics.md#pests)). The 1 s grace went with the walk-into knock-over on 2026-12-19 (see the whack in [mechanics](../built/mechanics.md#whacking)). Fine after a reload in the user's test, still to confirm on the TV.

- **More walking isn't more fun** (board layouts playtest): Far side and Winding mainly added walking, and the game needed more to do than carry a package to its home. Acted on: the packing loop (order, bin, table, counter, delivery) is built on Split and Open, and Far side and Winding are retired (see [mechanics](../built/mechanics.md#the-post-office) and [decisions](decisions.md)).

- **The package shelf is fine for now** (addressed-packages playtest): one long shelf holding every package shouldn't be the long-term answer. Acted on: the shelf is replaced on the board by a four-slot counter that packed boxes go onto, and boxes carry no address, so the counter doesn't hold a package for each customer (see [mechanics](../built/mechanics.md#the-post-office)).

- **Handcart playtest** (December 2026): the handcart was bulky and clunky, got stuck on things, had a bigger hitbox, and no longer fit through fence gaps. With the shelf this close and customers arriving constantly, there was no reason to stock up. What was liked was preparing and planning a route, which is still wanted (see [ideas](ideas.md)). The HUD had a second problem: the strikes covered the shelf packages. Acted on: the handcart is shelved (off the board, code kept, see [decisions](decisions.md)), and the score moved to the left under the day with the strikes smaller and centred under the bar, so the middle of the screen stays clear (see [mechanics](../built/mechanics.md#money)).

- **Run playtest** (December 2026, the web build on a phone, on `feature/run-days`): liked the progression between days, it feels a natural part of the game. Three things, all still to test in play.
  - Follow-up, after trying the three changes below: the skip button works well, the pacing feels good, and packages rarely get behind the shelf now (other stuck spots wait for the map revamp). The sunrise should be over as soon as the 3, 2, 1 ends, with sunset as it is. The sun now goes to plain daylight when the countdown ends, easing over a few seconds (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - Skipping days to playtest was hard on a phone. A phone now has a hold button in the top-right corner that skips the day, as the keyboard skip does (see [mechanics](../built/mechanics.md#phone-controls-on-the-board)).
  - The move from sunrise to midday was jarring. The sun follows customers served, so on Monday one delivery (an eleventh of the day) carried the whole 10% sunrise to midday in under a second. Sunrise and sunset are now 16% of the day each, and the sun eases over 3 s instead of 0.8 s (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - A package thrown behind the shelf was lost at once: the post office, the shelf and Home3's fence wall off that corner, so no elf can reach it. An invisible wall now fills the corner, so a package stops above it instead of out of reach (see [mechanics](../built/mechanics.md#the-greybox-board-main-scene)).

- **Second web playtest** (December 2026, the web build on a phone in landscape, on `feature/day-loop`): liked the results fit on a phone, the thief lurking at the shelf, and the tint. Three things were off, and the changes are still to test in play.
  - Sunrise and sunset were too dark and lasted too long. The time-of-day tint is now a light overlay blended over the picture, not a multiply, so the ends of the day lift rather than darken. Sunrise and sunset now take only the first and last 10% of the day, and the rest is bright daylight with the sun high (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - There were no touch controls on the board. A phone now gets a floating joystick on the left half and the whole right half as a hold-to-act button for player 1 (see [mechanics](../built/mechanics.md#phone-controls-on-the-board)).

- **Web and phone playtest** (December 2026, the web build on a phone in landscape, on `feature/day-loop`): four things, all still to test in play.
  - The results screen was still cut off on the phone in landscape. It's now centred on the screen by hand, not in a container that could push it off, and it still scales to fit (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - The sun didn't show on the web build, which has no shadows. The time of day is now also a warm colour grade over the whole picture, from sunrise to sunset.
  - The thief gave up too easily when its package was taken. With nothing to steal it now lurks by the post office shelf for up to 15 s, and goes for anything that becomes stealable, before it leaves ("Drat!").
  - Bonking a thief should be worth more. A thrown package that knocks a thief over is now "Nice shot!", +60, against +20 for a shove.

- **The day loop** (first playtest, December 2026, one player): liked. The day bar reads well and gives a sense of progress, the customers' pace feels natural, and the peak is a good challenge for one player. Not yet tried with two players. Three follow-ups were built on `feature/day-loop` (see [specs/day_follow_ups.md](specs/day_follow_ups.md)):
  - The results screen was cut off at the bottom in a short window. It now scales down to fit.
  - A thief sometimes came out of the trees right next to an elf and was knocked down at once. It now comes in by a way with no elf nearby, after a short "!" warning where it will come out.
  - The day had no sense of time passing apart from the bar. The sun now moves from sunrise to sunset over the day.
  All three are still to test in play.

- **Only one role on the board** (v0.6.0 playtest; addressed packages didn't change it): everyone did the same job. Built a board thief on `feature/board-thief` that sneaks in to steal a package, so one player has a reason to stay near the post office and fight it off while the other delivers. Still to test in play, and whether the work is divided now is open.

- **Packages addressed to specific customers** (same playtest): built on `feature/addressed-packages`. Each package is for one customer, tinted that home's roof colour, and waits on a shelf at the post office. Handing it to the wrong house gets "Not mine!" and costs time, not points. Playtested and liked: it gives guidance and makes you think on your feet.
- **Packages were hard to read and keep track of** (addressed-packages playtest): they're now 1.5 times bigger, which made it clearer which house one is for and whether you're holding one.
- **Patience meter** (same playtest): it stays. Without it there isn't enough pressure to deliver.

- **Handing over should score more** (soft-lock playtest): hand-over now scores 100, tied with the doorstep as the top delivery, and the hand-over is a 2.5 s hold.
- **The soft lock takes away control** (same playtest): aim assist is off by default (L / L3 turns it on), so throws go straight ahead.
- **The mailbox is too close to the door, and the tiers need a time cost:** handing over is now a 2.5 s hold, and mailbox posting a 1 s walk-up hold at the gate. Still to test in play.
- **Mailbox, lawn and hand-over too close together** (aim-assist-off playtest): board yards are 4 m deep, and the scores separate the three (mailbox 60, lawn 30, hand-over 100). Still to test in play.
- **The mailbox throw was too easy, so nobody threw on the lawn** (deeper-yards playtest): posting is a 1 s hold at the gate, and throws into the mailbox count as lawn. A perk to throw into the mailbox is in [ideas](ideas.md). Still to test in play.
- **Cleanups from the same playtest:** fixed earlier. Caps stay on, a throw at a customer drops at their feet as lawn, and walking over a loose package picks it up.
- **Text was too big** (same playtest): the settings label is small and faint in the top-left, popups and shouts are smaller, and the points sit under the word, bigger and gold (red when lost).
- **The package icon over customers covered the patience ring** (same playtest): board customers show no icon.
- **Aiming at houses wasn't interesting;** nailing characters and dodging obstacles is the fun part. This drove the redesign to ride, dodge, bonk (see [decisions.md](decisions.md)).
- **On foot already covers the board quickly** (Steam Deck playtest, December 2026): elves walk 25% slower (3 m/s, half that while carrying). The Steam Deck playtest said the move speed "feels way better". Vehicles are about carrying more, tricky terrain and perks rather than raw speed (see [gameplay.md](../design/gameplay.md#on-foot-and-vehicles)), which is still to test in play.
- **Board thief** (Steam Deck playtest, December 2026): positive, kept as is.
- **Greybox board camera (December 2026 TV playtest):** the fixed whole-board view is now the default, with zoom-to-fit kept only as an unused toggle (see [decisions.md](decisions.md)). The rest of that playtest's notes were positive and needed no change.
