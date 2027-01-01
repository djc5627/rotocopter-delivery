# Roadmap

The versions of the couch co-op game. The solo cart game that came before it is described in the [archive](../archive/cart-gameplay.md), and its code has since been removed.

## Version 1: First playable — "One good day"

**Only goal:** find out whether delivering together on one screen is fun, played on the TV with a casual player.

- [x] The greybox board: one screen, a fixed three-quarter camera with a long lens (its edges are cropped a little, and it eases out when an elf nears the edge), homes and a post office, trees around the edge (the fenced yards are gone on Wild, where the cottages stand open)
- [x] Two elves on one keyboard or controllers (press a button to join), a stick and one action button
- [x] A post office packing loop: customers order a lamp, a spore jar or a fishbowl; elves fetch the item from its bin (the bins came back in step 2 of the plan ahead), pack it at a table, and the box waits at the counter for any customer who ordered that item
- [x] Delivery tiers: hand it over (one press of Grab, within 2 m), the mailbox (a walk-up hold), the lawn (a throw, or a set-down, within 2 m of the customer it's for); the customer shakes its head at the wrong item; one shared team money ($12 a hand-over, $10 for the doorstep, mailbox or lawn)
- [x] Customers come out at random homes and wait until served, or until their patience runs out and they go home (patience came back with [urgency](../built/mechanics.md#patience-and-going-home), after round 2 of the race had taken it out)
- [x] The board thief (now the raider): steals from the post office counter only, and comes in through the town (since the new map, from the board's left and front edges); whack it or throw at it
- [x] Slow, deliberate movement: carrying slows you (to 0.75 of walk speed)
- [x] A day: a 3-2-1 countdown as the morning prep (an untimed prep waits for a reason to prep, see [ideas](ideas.md)), customers in four waves at set times on a 5-minute clock, a bell (rung early once everyone is served, since race round 3; with nobody waiting it calls the next wave early, from 2026-12-29), and a results screen with "play again"
- [x] Time: a day is a 5-minute clock with customers in waves, and the day ends early when all are served (strikes went with the patience, see Day flow and money)
- [x] Simple art only: the toy look on the ground, trees and homes (done, see the [look test](specs/look_test.md)), and the post office, items, boxes, spore rocks, water, elves, customers, beetles, the raider, bridges, the jetty and the fishing spot (done, see the [toy board spec](specs/toy_board.md))

Already built for the solo cart game and reused: the characters, ragdolls and balloons, packages and their arcs, the delivery popups, and the homes.

Playtest notes to act on are in [playtests.md](playtests.md); ideas for later are in [ideas.md](ideas.md).

### What "fun" should feel like

**Feel goals**
1. **Easy to join in:** a casual player knows what to do within a minute, without being taught.
2. **Satisfying deliveries and bonks:** a hand-over feels warm, a bonk gets a laugh.
3. **Choices every few seconds:** who to serve next, hand it over or throw it on the lawn, deliver or chase the thief.
4. **Together:** players split up naturally and call out to each other ("thief!", "I've got the red one").

**Signs it's working**
- You laugh at a ragdoll, or shout at the thief.
- Players fall into jobs without agreeing on them, and swap when it gets busy.
- After a bad day you immediately want another, and know what you'd do differently.
- A casual player asks to play again.

**Signs it isn't, and what to adjust**
| Symptom | Try |
|---|---|
| A casual player is lost or overwhelmed | Slower start, fewer customers, clearer popups and rings |
| Everyone does the same job | More pull towards other jobs: the thief, passing |
| Hard to tell what's happening | Bigger characters, bolder colours, louder reactions |
| Too easy, nothing to do | More customers, waves closer together, thieves more often |
| Frustrating | More warning on threats, gentler costs |

**Juice to add:** a bonk thunk with a little freeze and a camera nudge, flying hats, happy hops and angry stomps, sounds for the key events (the feedback sounds are built, 20 of them in play, see [mechanics](../built/mechanics.md#sound), and three tracks of background music are being tried out from the pause menu).

**Questions version 1 should answer**
- Does the work divide between players, or does everyone do the same thing?
- How long should a day be, and how many customers?
- Is losing a customer to the thief too harsh for a casual player?

## Gather and fight (built)

The direction agreed on 2026-12-19, built and playtested before the plan ahead below: elves go out and gather, fighting the beetles is a choice that drops something useful, and the post office is a place to pack and deliver. The first test is the [gather prototype spec](specs/gather_prototype.md). Its steps come in order, with a playtest after each part. Both parts are built and were playtested on 2026-12-19 (see [playtests](playtests.md)).

- [x] Gather part 1, the Wild layout: spores come from a spore patch across the creek (three at a time, one back every 10 s).
- [x] Gather part 2, the whack: an empty-handed press whacks a beetle or the raider in front, and a beetle knocked over drops a lamp and, since 2026-12-22, bursts into smoke rather than fleeing.
- [x] Bag and stored bins (the bag went in step 2 of the plan ahead, and the stored bins came back in its round 2): elves gather into a 3-slot bag of their own, not their hands, and walking into the post office empties it into the bins. The post office's bins are stored on Wild: they hold only what was deposited, and start each day at 0, so packing uses stock that was gathered. Spores come from holding at the spore patch, and fishbowls from a fishing spot on the creek bank (on the new map, the pond's bank). Split and Open are deleted.
- [x] Open cottages (replaces "roaming customers", which was dropped on 2026-12-19): Wild's four cottages lose their fences, gates and mailboxes and stand open. Customers wait a step (1 m) out from the door, and a throw that hits them or lands on the open ground in front of the cottage pays $10 (a hand-over $12). Beetles could reach the two cottages across the creek (on the new map the town is a safe zone, so they can't). Liked in play (see [spec](specs/open_cottages.md)).
- [x] Day flow and money: patience, strikes and the aim assist are gone. A day is 5 minutes with customers in four waves, and every customer must be served before the clock runs out (or the run is lost; the race changed this, see below). Money ($12 a hand-over, $10 a doorstep, mailbox or lawn delivery) replaces the score, carries within a run, and the best is the furthest day. There's no money target per day, and no spending yet (see [spec](specs/day_flow_and_money.md)).

## Roomier map (built and played)

Built on `feature/roomier-map` from the 2026-12-22 playtest (see [playtests](playtests.md#acted-on)). Its [spec](specs/roomier_map.md) is built. The user played it on 2026-12-23 and said "looks good".

- [x] **A roomier map, livelier customers and a new camera angle:** a 28 x 16.5 m board with the homes spread out and the bins bigger and further apart, a longer-lens camera that eases out at the edges, and customers who hop out of their own door and nag until they're served.

## Urgency (built on `feature/urgency`, played 2026-12-28 and 2026-12-29)

Its [spec](specs/urgency.md) turns the peaceful game into several short timers that overlap, and gives delivery more to decide. It's built in two halves, but the user chose to build the second before playtesting the first, so one playtest covers both. It was first played on 2026-12-28. Its changes are in [piles and stacks](specs/piles_and_stacks.md), which was played again the same day; the changes from that second play were played again on 2026-12-29, when the user liked them so far (see [playtests](playtests.md#last-playtest-urgency-third)). The bell, stump and bigger-box changes below were built and played on 2026-12-29, when the user said it works great, with no answers to the questions for them. Those questions are in [the spec](specs/urgency.md#out-of-scope--open-questions) and [playtests](playtests.md#next-playtest-urgency-with-piles-and-stacks).

- [x] Free boxes, then replaced: a new open box popped up on the packing table for no wood; piles and stacks removed open boxes (no box waits on the table now, and the wood bin still starts each day at 0)
- [x] One press of Grab fills an open box from the loose items in front of it (replaced by piles and stacks: one press takes the loose items in front into the arms, and a pile on a slot is boxed up by one hold of Use)
- [x] Customers have patience again (90 s on Monday down to 60 s on Friday, longer for a recipe or the copter part customer), and go home when it runs out. Their bubble and ticket drain *(The copter part customer is gone; see copter part upgrades.)*
- [x] A day that can't be passed ends at once, with "Too many went home!"
- [x] The net replaces the rod: thrown in once, it fills with fish while someone holds Use at it (by itself once the patient net is bought), and the big fish can bite it
- [x] The saw cuts a tree by itself once the busy saw is bought in Monday's shop. Trees take more whacks and hold more logs
- [x] Station bubbles show how full the net is and whether the saw has stopped
- [x] Carrying a stack of up to three packages (or items, from piles and stacks), given and thrown from the stack, and scattered by a hit (see step 5 above)
- [x] Second playtest's changes, built 2026-12-28 and played again on 2026-12-29, when the user liked them so far: Grab puts everything in the arms down at once and takes every loose item in reach, or every loose package, whichever way the elf faces; a 0.25 s double tap puts nothing down; Use held through the big fish goes on hauling; two small beetles a day, back after 40 s; the shop leaves out what was passed over; elves come back with all their hearts; spore rocks are cover ([playtests](playtests.md#last-playtest-urgency-second))
- [x] Piles and stacks ([spec](specs/piles_and_stacks.md)): items are carried in stacks of up to three and banked by walking into the post office; a shelf slot or the table takes a pile of up to three items, boxed up by one hold of Use; no open boxes; firewood is one log; the patient net and the busy saw are the upgrades in Monday's shop. Played 2026-12-28; the second play's changes are in the list below.
- [x] Calling customers early (built and played 2026-12-29): ringing the bell with nobody waiting at a door calls the next wave, $5 a customer, with full hands too, and a ring fills over the bell ([spec](specs/bell_and_stump.md), steps 1 and 2)
- [x] Only the packing stump packs: a pile on a shelf shakes instead of being boxed up, and a finished box stays on the stump until somebody takes it. The stump stands in the middle with two shelf slots either side (built and played 2026-12-29; [spec](specs/bell_and_stump.md), steps 3 and 4)
- [x] Bigger cream boxes with a band in the item's colour, on dark shelves, 1.4 times the old size (built and played 2026-12-29; [spec](specs/bell_and_stump.md), step 5)
- [x] Beetles, built 2026-12-29 on `bugfix/beetles-round-rocks` and not yet played: beetles walk round a spore rock to reach an elf and only rear up once the lunge is clear, so they no longer bash the rock over and over while an elf harvests safely behind it (an elf that ducks behind one after the wind-up is still safe); beating the guard no longer sends the corner's small beetles off, and beaten ones are still replaced after 40 s ([playtests](playtests.md#last-playtest-urgency-fourth))
- [ ] Proper sounds: leaving uses `customer_nag`, the net uses `fish_cast` and `fish_bite`, and the saw uses a quieter `whack` (`saw_log`), and a strong axe hit on a tree uses `whack_strong` (the whack, pitched lower). They're placeholders, to be chosen with `/pick-sounds` after the playtest

## Homes and wood (built and played)

Its [spec](specs/homes_and_wood.md) came from the fourth urgency playtest. Played on 2026-12-29, and released in v0.26.0 together with the beetle fixes.

- [x] Three homes instead of four, each with one to three people who share a timer and a bubble, and one press that serves them all
- [x] The tickets show only what's next
- [x] Four trees, two in the woods and two far apart, that give three logs and grow back in 90 s, and a dial to time the axe by
- [x] After its first play (2026-12-29): the bell calls the next customers whenever there's room for them, the gold customer came near the middle of the day (replaced, see copter part upgrades), timers slow down towards the end, and there's dirt under every tree
- [x] Everyone has their own bubble, hanging from one timer bar for the home, with a + between a recipe's ingredients, so two orders don't look like one recipe

## The plan ahead

Agreed on 2026-12-21 (see [decisions](decisions.md)). It replaces the old Version 2 and 3 sketches, whose items are folded in below or listed at the end.

The game is one loop, **gather → pack → deliver → build**, and delivery stays at its centre: it's the only thing that earns money, and the box goes through every part of the loop. Inspirations: *PlateUp!* (carry one thing, put it down, everything on a counter), the *Stardew Valley* mines (risky combat that guards the good resources), and *Terraria*, *Don't Starve* and *Core Keeper* (gather to build things that make your job easier), all kept to two buttons and one TV screen.

The steps come in order, each planned with `/spec` and ending in a playtest. Steps 1 to 3 are the firmest; their playtests may reorder steps 4 to 6.

### 1. The new map

- [x] A board in zones: the **town** (the cottages and their customers) in one corner, the **woods** (a safe resource: trees to chop for logs) in another, the **danger zone** (the spore rock, guarded by beetles, behind the creek with two bridges) in another, and the pond (fishing) or a space kept for later in the fourth
- [x] The post office as compact as it can be, against the forest at the back (moved from the middle on `feature/roomier-map`), so every trip is short and everything passes through it
- [x] Beetles stay in the danger zone, so the delivery routes are calm. The raider stays as the post office's only threat
- [x] The whack chops trees

**Why first:** every later step needs the zones, and moving the beetles off the streets fixes what felt annoying about them.
**The playtest asks:** does a zoned board read well on the TV, is there room enough, and does the fixed camera still hold?

### 2. Crates and two buttons

- [x] **Hands hold one thing:** an item, a crate or a package. The bag goes
- [x] **Two buttons:** Grab (pick up, put down, put into) and Use (empty-handed: whack, chop, harvest, make and seal at the table; holding something: throw)
- [x] **A box holds up to 3 items, in any mix** (one kind only until 2026-12-22; replaced by piles and stacks, where a pile of up to three items stands on a slot). What's inside reads from the items poking out of it and the bubble over it, with a stamp on its side when they're all the same
- [x] **Bins behind the packing table** (lamp, spore jar, fishbowl, wood): what elves carry into the post office goes in by itself, and a tap of Grab takes one item out. Boxes are for gathering only (until step 4: now only loose items lying in the post office go in, and the wood bin hands out logs)
- [x] **Whole, not one at a time:** a tap of Grab lifts a box whole, and Use throws it whole. Dumping is gone (until step 4: Use tips out a box with something in it, and throws only an empty one)
- [x] **A carried box fills by itself** from loose items lying near it (replaced by piles and stacks: nothing fills a box in the field any more; until step 4: nothing goes in a box unless a player puts it in)
- [x] Boxes are made at the packing table from one wood (a log from the wood bin). There are none to start with (until step 4: the table makes a box round an item on it too, and sealing happens anywhere)
- [x] A speech bubble shows a box's contents over the box an elf is carrying or its Grab is for
- [x] Thrown boxes knock enemies over (hurting them comes in step 3)

**Why here:** combat needs it (empty hands to swing, dropping what you hold when knocked out), and so do recipes (ingredients go into a box).
**The playtest asks:** is it simple enough for a casual player, and can you tell what's in each crate without squinting?
**Planned in:** [the crates spec](specs/crates.md). Round 2 (2026-12-22, after the first playtest) is built, and was liked on its first playtest the same day.

### 3. Combat

Built on `feature/combat` (see the [combat spec](specs/combat.md)). Round 1 was played by the user on 2026-12-22; round 2 was played the same day and felt good, but beetles were still a little easy: they now lunge faster, rest less and keep you in their sights. That was much better; since then the small beetle rests 0.25 s longer, and a beaten beetle bursts into smoke instead of running off. The user has played that too: the combat changes look good.

- [x] **Elves have hearts.** At zero they're knocked out, drop whatever they hold, and respawn at the post office after a while
- [x] **Enemies have health:** the beetle, plus a tougher guard at the spore rock
- [x] Enemies only hurt with attacks you can see coming, and guard their territory
- [x] A hit interrupts harvesting, so you fight, keep out of their sight, or bring a teammate
- [x] The danger holds steady over the week: two small beetles a day, Tuesday to Friday, beside the guard from Tuesday, and Friday's More enemies card adds two (the ramp by beetle numbers, 2, 2, 3, 3 and 4, went on 2026-12-28)
- [x] Round 2, after the first playtest (see the [round 2 spec](specs/combat_round_2.md)): beetles see all round, in a circle; whacks reach 2 m with no highlight, and enemies aren't outlined; a recharge ring stops mashing; beetles rear up red and a red strip shows where they'll lunge; hits flash white and puff dust

**Placeholder:** the elf's fall is a plain tip-over, not a ragdoll.

**Why here:** spores are already ordered, so fighting has a reason from the first day.
**The playtest asks:** is fighting fun and fair? Does a casual player avoid it or enjoy it, and is either fine?
**To check in the playtest** (questions and things to look for, not findings):
- the combat spec's "For the playtest": a knocked-out elf now comes back with all its hearts (2026-12-28), so is a solo player who still needs lamps then too safe? Is 8 s out too long to sit and watch?
- the round 2 spec's "For the playtest": do lamps run short now that beetles take three hits? Is 1.2 s a rhythm or a wait? Can someone with a big box still dodge a lunge? Is the near rock worth going to alone late in the week, and is fighting alone then too hard (a scripted solo player that never backs off was knocked out 26 times on day 5 with the faster lunges, up from 5 in round 1, mostly with several beetles on it or stuck against a rock)? Can the guard still be hit for free with throws from outside its leash?
- an elf's heart row and box bubble can cover the face of a beetle just above it on screen, hiding the red-eye warning
- the guard's heart row floats high above it
- a carrier with a big box may be too slow to sidestep a lunge

**Built as:** 3 hearts, refilled at the start of the next day and when a knocked-out elf comes back; a lunge takes 1 heart (the guard's takes 2); a hit pushes the elf 1.2 m and blocks further hits for 1 s; knocked out, it's back at the post office with all its hearts after 8 s (changed 2026-12-28 from 1 heart); a beetle takes 3 hits (a whack or a throw each), and the guard 6; a whack that counts starts that elf's 1.2 s recharge (round 2); no friendly fire; a beaten beetle drops a lamp, bursts into smoke and is replaced 40 s later (was 15, 2026-12-28), while the guard isn't back until the next day. Spore rocks are cover from beetles and the guard (2026-12-28). Least sure: the 1 s, 8 s and 1.2 s, and the guard's numbers. Drops stay lamps.

### 4. Recipes and box types

Built on `feature/packing-recipes` (spec: [packing and recipes](specs/packing_and_recipes.md)), on 2026-12-23. Played once by the user the same day: four notes, built that day (see [playtests](playtests.md)), and the playtest asks below are still open.

- [x] Orders with two ingredients: the Glowing Tank (fishbowl + lamp) and the Mushroom Log (spore jar + log), with recipe orders ramping up over the week (the day counts changed in race round 2, see [mechanics](../built/mechanics.md#recipes))
- [ ] Orders with three ingredients, and the best ones, which need combat drops (later)
- [x] Packing PlateUp!-style: ingredients go into an open box one at a time, on the table, a shelf slot or the ground, and the box's bubble gets a tick when it matches an order (the order ticket doesn't tick). Replaced by piles and stacks: items stand on a slot as a pile, boxed up by one hold of Use
- [ ] **Box choice is the player's:** a fancy box pays more but breaks if it's dropped, so it has to be packed again

**The playtest asks:** is packing a real job now, and do players take the fancy box?

### Next: the race (prototype)

Agreed on 2026-12-23 (see [the race](../design/vision.md#the-race)). It comes before steps 5 to 8, since its playtest decides what they should be. It uses the five days there are now. Planned in [the race spec](specs/race.md), in two halves with a playtest after each.

**Built: the first half (steps 1 to 10), played on 2026-12-24.** The copter's flight came after it (see [the copter flight](#the-copter-flight) below). **[Round 2](specs/race_round_2.md) is built up to step 6 and played the same day** (the list below): the user likes it so far. **[Round 3](specs/race_round_3.md) is built (2026-12-24) and was played on 2026-12-28,** in place of the rest of round 2: a growing week, stars for side jobs, scrap parts, a bell and a shop. **[Round 4](specs/race_round_4.md) is built and was played the same day (2026-12-28), and the user likes the changes:** clearer and harder, with busier days and climbing shop prices.

**First half, the chase**
- [x] A customer left unserved no longer ends the run on its own (round 2: a day short of its minimum does)
- [x] Customers go back inside after a while, and what they offered goes with them (round 2 changed this: they wait until served)
- [x] One customer a day offers a copter part, for a recipe *(Replaced: two crates a day, see copter part upgrades.)*
- [x] Each part helps the whole team as soon as it's won, and fits onto a half-built copter on the map *(Now as a version, see copter part upgrades.)*
- [x] Friday shows the copter you built, and a won week flies it (see [the copter flight](#the-copter-flight) below)

**Round 2: the day** (built on `feature/race` and played, 2026-12-24)
- [x] A daily minimum: a day short of it loses the run, and a new one starts from Monday
- [x] Stars for serving more (up to three a day), and each star past the first pays $20
- [x] Customers, the part customer too, wait until they're served; the horn makes the day longer instead *(Replaced: the horn's extra time and the part customer are gone, see copter part upgrades.)*
- [x] The gold customer comes out before the second wave, and nobody else wants its recipe before then *(Replaced: the gold customer is gone, see copter part upgrades.)*
- [x] One favourite item a day, with the day's recipe made from it; tomorrow's shows on the results
- [x] Monday's countdown opens with the goal, and the copter strip shows the four parts all day
- [x] Start over, from the pause menu

**Round 3: the growing week** ([spec](specs/race_round_3.md), built 2026-12-24, played 2026-12-28)
- [x] The map opens up over the week, with a pick between two cards in the evening
- [x] Stars for side jobs, such as beating the guard, instead of for serving more
- [x] Meeting the minimum earns the day's part as scrap, and the gold customer makes it the fine one *(Replaced: passing a day earns no part, see copter part upgrades.)*
- [x] A shop between days that sells upgrades
- [x] A bell at the post office ends the day once everyone's been served

**Round 4: clearer and harder** ([spec](specs/race_round_4.md), built and played 2026-12-28)
- [x] One strip at the top with a round clock, the money, the stars and the count; no day number
- [x] The gold ticket and the copter's parts show in the pause menu only *(Replaced: the gold ticket is gone; the parts still show in the pause menu.)*
- [x] No recipe board
- [x] Hold Use at a tree to keep chopping it
- [x] The packing table always has a box ready, for one wood each (replaced: the table makes no box now, see piles and stacks)
- [x] More customers from Tuesday to Friday, in five waves; Monday stays gentle
- [x] Shop prices climb through the week ($80 to $280; Monday's pair is $80), so about one upgrade an evening
- [x] Fireflies are harder to catch
- [x] Any knockdown of the raider wins his star
- [x] Elves stand still behind the results, the cards and the shop

**The playtest asks:** do you still hurry when nothing forces you to? Do you think "that one has the part, get them first"? After missing a part, do you want to carry on or start again?

**If it works, a suggested order for the rest** (not agreed yet): the flight (built, see below), then passing and stacks (step 5), building (step 6, with the shop already there), the deeper wild (step 7, as new addresses with better parts), then longer runs with saving, which replaces most of step 8. Three-ingredient recipes and the fancy box from step 4 become harder orders for better parts. If it doesn't work, the order below stands.

### The copter flight

[Spec](specs/copter_flight.md), built on `feature/copter-flight`. The user played it on 2026-12-30 and said it looks good. A won week's copter flies as a watched flight, not a played one.

- [x] A won Friday takes off from the board, flies over the woods, lands, and shows the clock-face map, with the miles saved over won weeks (the marsh is 80 miles away)
- [x] Each fine or scrap part has its own moment, the landing is soft, bouncy or a crash, and the flight and the map each have a tune
- [ ] Not tried yet: the web build (the flight, words, map, sounds and music), a real phone or controller, and a "turn your phone" prompt for the flight (it has none)

**The playtest asks:** is it worth watching every week, after three or four won weeks?

### Copter part upgrades

[Spec](specs/copter_part_upgrades.md), built on `feature/copter-part-upgrades` in two halves with a playtest between. The copter becomes the customer: it replaces the gold customer, the gold ticket and earning scrap parts.

- [x] First half, built 2026-12-31 and waiting for the user's playtest: a week starts with a junk copter, and passing a day earns no part. Two crates land beside the copter once the first wave is over, offering both versions of one part (only the engine and the propeller have versions yet). Filling one wins its version for the team, and the other leaves
- [x] The engine's versions, Carry six and Travel light, and the propeller's, Hold to lob and Wind up
- [x] The crates' signs, the moment a part goes on, the copter's new shape, and the banner, results and pause screens
- [x] Second half, built 2027-01-01 and waiting for the user's playtest: the wheels' versions, Pack anywhere and Finds roll home, and the horn's, Freeze the town and Everything's ready, with the honk. The shop's prices are kept ($80, $150, $220 and $280), worked out on paper against the copter's boxes earning nothing, not played
- [ ] The honk sounds, `horn_freeze` and `horn_ready`, picked by the user: Claude's first guesses for now, with ten options each ready to pick from
- [x] Sounds for a box going in, the burst, the slam and being wound up, picked by the user in three rounds (2027-01-01). A crate landing, boxes spilling and the junk part knocked off share sounds the game already had. Refusing a box, a crate floating off and aiming a lob are silent.

**The playtest asks:** do players leave the copter until everyone is served, and is that a problem? Is a day too hard without the old boosts and with two or three more boxes to make? Does a throw as the button comes up feel late? Is one version of a pair always the right pick?

**The second half's playtest asks:** does a horn freeze feel worth walking to the copter for? Are still fireflies clear enough? Does a honk that fells the full trees but grows a stump back confuse? Do rolling finds make gathering too easy? Does packing on release feel late? Is a day too hard with crates every day through Thursday? Still silent, not yet played: a horn that has recharged, and rolling items.

### 5. Carrying a stack and passing

- [x] Carry a stack of up to 3 packages (and, from piles and stacks, up to 3 items), so a trip can serve several customers (built on `feature/urgency`, played 2026-12-28)
- [ ] Throw a package or a crate to a teammate (across the creek, from the gatherer to the packer)

**The playtest asks:** is delivering more than walking now, and do players pass without being told?

### 6. Building and the shop

- [ ] Money from deliveries buys blueprints between days; materials build them
- [ ] **Building is a delivery:** a blueprint is an order from the Hollow Post itself, built by delivering a box of materials to its site (a box of 3 wood for a bridge)
- [ ] Things that make jobs easier: more counter space, a second table, a bigger crate, tool tiers
- [ ] Light automation: machines you load and leave, Stardew-style (its sawmill that turns logs into boxes is overtaken: there are no open boxes now, see piles and stacks), each with one slot so the post office stays small

**The playtest asks:** does building make a job easier in a way you can feel, and does the week feel like progress?

### 7. A deeper wild

- [ ] New materials and enemy types
- [ ] Tougher areas opened by better tools or a built bridge (the fourth corner)
- [ ] Customers outside the town, so some deliveries go into danger

### 8. The hub and progression across runs

- [ ] Long-term currency and what carries over between runs
- [ ] Bare-basics hub: start a run, the Hollow Post counter
- [ ] The first copter part

### Still planned, not yet placed

- Up to 4 players, with fewer customers for fewer players
- Faces that read from the high camera (test a few head and hat shapes on the TV)
- Basic newspaper: headline, forecast, one notice
- The Sunday finale and the Postmaster
- A second neighbourhood, and 1–2 Drifters to test rescues
- **Camera:** the board still fits one fixed view, which eases out a little when an elf nears the edge (built on `feature/roomier-map`; see [mechanics](../built/mechanics.md#the-greybox-board-main-scene)). If it outgrows one view, try a shared camera that frames every elf (zooming out to a limit, never splitting the screen). The goal is that 2–4 players can follow it on a TV

### Dropped from the old sketches

- Mushroom birds harassing carriers: enemies stay off the delivery routes. A bird could come back as a danger-zone enemy
- The handcart (deleted; vehicles come back with progression)
- Perks and equipment between days as their own system: the shop and building in step 6 cover them
