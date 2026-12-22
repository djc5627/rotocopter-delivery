# Roadmap

The versions of the couch co-op game. The solo cart game that came before it is described in the [archive](../archive/cart-gameplay.md), and its code has since been removed.

## Version 1: First playable — "One good day"

**Only goal:** find out whether delivering together on one screen is fun, played on the TV with a casual player.

- [x] The greybox board: one screen, a fixed, close three-quarter camera (its edges are cropped a little), homes and a post office, trees around the edge (the fenced yards are gone on Wild, where the cottages stand open)
- [x] Two elves on one keyboard or controllers (press a button to join), a stick and one action button
- [x] A post office packing loop: customers order a lamp, a spore jar or a fishbowl; elves fetch the item from its bin (the bins came back in step 2 of the plan ahead), pack it at a table, and the box waits at the counter for any customer who ordered that item
- [x] Delivery tiers: hand it over (a hold with a greeting), the mailbox (a walk-up hold), the lawn (a throw); "Not mine!" for the wrong item; one shared team money ($12 a hand-over, $10 for the doorstep, mailbox or lawn)
- [x] Customers come out at random homes and wait until served (no patience; see Day flow and money)
- [x] The board thief (now the raider): steals from the post office counter only, and comes in through the town (since the new map, from the board's left and front edges); whack it or throw at it
- [x] Slow, deliberate movement: carrying slows you (to 0.75 of walk speed, half with a big box)
- [x] A day: a 3-2-1 countdown as the morning prep (an untimed prep waits for a reason to prep, see [ideas](ideas.md)), customers in four waves at set times on a 5-minute clock, a bell (early once everyone is served), and a results screen with "play again"
- [x] Time: a day is a 5-minute clock with customers in waves, and the day ends early when all are served (strikes went with the patience, see Day flow and money)
- [ ] Simple art only: the toy look on the ground, trees and homes (done, see the [look test](specs/look_test.md)), the post office, items, boxes, spore rocks, water, elves and customers (done, see the [toy board spec](specs/toy_board.md)), and placeholder or existing art for the rest: bridges, the jetty, the fishing spot, beetles and the raider

Already built for the solo cart game and reused: the characters, ragdolls and balloons, packages and their arcs, the delivery popups, the homes, and the thief's look.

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

**Juice to add:** a bonk thunk with a little freeze and a camera nudge, flying hats, happy hops and angry stomps, a cheerful bell, sounds for everything.

**Questions version 1 should answer**
- Does the work divide between players, or does everyone do the same thing?
- How long should a day be, and how many customers?
- Is losing a customer to the thief too harsh for a casual player?

## Gather and fight (built)

The direction agreed on 2026-12-19, built and playtested before the plan ahead below: elves go out and gather, fighting the beetles is a choice that drops something useful, and the post office is a place to pack and deliver. The first test is the [gather prototype spec](specs/gather_prototype.md). Its steps come in order, with a playtest after each part. Both parts are built and were playtested on 2026-12-19 (see [playtests](playtests.md)).

- [x] Gather part 1, the Wild layout: spores come from a spore patch across the creek (three at a time, one back every 10 s).
- [x] Gather part 2, the whack: an empty-handed press whacks a beetle or the raider in front, and a beetle knocked over drops a lamp and flees the board.
- [x] Bag and stored bins (the bag went in step 2 of the plan ahead, and the stored bins came back in its round 2): elves gather into a 3-slot bag of their own, not their hands, and walking into the post office empties it into the bins. The post office's bins are stored on Wild: they hold only what was deposited, and start each day at 0, so packing uses stock that was gathered. Spores come from holding at the spore patch, and fishbowls from a fishing spot on the creek bank (on the new map, the pond's bank). Split and Open are deleted.
- [x] Open cottages (replaces "roaming customers", which was dropped on 2026-12-19): Wild's four cottages lose their fences, gates and mailboxes and stand open. Customers wait a step (1 m) out from the door, and a throw that hits them or lands on the open ground in front of the cottage pays $10 (a hand-over $12). Beetles could reach the two cottages across the creek (on the new map the town is a safe zone, so they can't). Liked in play (see [spec](specs/open_cottages.md)).
- [x] Day flow and money: patience, strikes and the aim assist are gone. A day is 5 minutes with customers in four waves, and every customer must be served before the clock runs out (or the run is lost). Money ($12 a hand-over, $10 a doorstep, mailbox or lawn delivery) replaces the score, carries within a run, and the best is the furthest day. There's no money target per day, and no spending yet (see [spec](specs/day_flow_and_money.md)).

## The plan ahead

Agreed on 2026-12-21 (see [decisions](decisions.md)). It replaces the old Version 2 and 3 sketches, whose items are folded in below or listed at the end.

The game is one loop, **gather → pack → deliver → build**, and delivery stays at its centre: it's the only thing that earns money, and the box goes through every part of the loop. Inspirations: *PlateUp!* (carry one thing, put it down, everything on a counter), the *Stardew Valley* mines (risky combat that guards the good resources), and *Terraria*, *Don't Starve* and *Core Keeper* (gather to build things that make your job easier), all kept to two buttons and one TV screen.

The steps come in order, each planned with `/spec` and ending in a playtest. Steps 1 to 3 are the firmest; their playtests may reorder steps 4 to 6.

### 1. The new map

- [x] A board in zones: the **town** (the cottages and their customers) in one corner, the **woods** (a safe resource: trees to chop for logs) in another, the **danger zone** (the spore rock, guarded by beetles, behind the creek with two bridges) in another, and the pond (fishing) or a space kept for later in the fourth
- [x] The post office as compact as it can be, in the middle, so every trip is short and everything passes through it
- [x] Beetles stay in the danger zone, so the delivery routes are calm. The raider stays as the post office's only threat
- [x] The whack chops trees

**Why first:** every later step needs the zones, and moving the beetles off the streets fixes what felt annoying about them.
**The playtest asks:** does a zoned board read well on the TV, is there room enough, and does the fixed camera still hold?

### 2. Crates and two buttons

- [x] **Hands hold one thing:** an item, a crate or a package. The bag goes
- [x] **Two buttons:** Grab (pick up, put down, put into) and Use (empty-handed: whack, chop, harvest, make and seal at the table; holding something: throw)
- [x] **A box holds up to 3 items, in any mix** (one kind only until 2026-12-22). What's inside reads from the items poking out of it and the bubble over it, with a stamp on its side when they're all the same
- [x] **Bins behind the packing table** (lamp, spore jar, fishbowl, wood): what elves carry into the post office goes in by itself, and a tap of Grab takes one item out. Boxes are for gathering only
- [x] **Whole, not one at a time:** a tap of Grab lifts a box whole, and Use throws it whole. Dumping is gone
- [x] Boxes are made at the empty packing table from one wood (a log from the wood bin)
- [x] A speech bubble shows a box's contents over the box an elf is carrying or its Grab is for
- [x] Thrown boxes knock enemies over (hurting them comes in step 3)

**Why here:** combat needs it (empty hands to swing, dropping what you hold when knocked out), and so do recipes (ingredients go into a box).
**The playtest asks:** is it simple enough for a casual player, and can you tell what's in each crate without squinting?
**Planned in:** [the crates spec](specs/crates.md). Round 2 (2026-12-22, after the first playtest) is built on `feature/crates`, and was liked on its first playtest the same day.

### 3. Combat

- [ ] **Elves have hearts.** At zero they're knocked out, drop whatever they hold, and respawn at the post office after a while
- [ ] **Enemies have health:** the beetle, plus a tougher guard at the spore rock
- [ ] Enemies only hurt with attacks you can see coming, and guard their territory
- [ ] A hit interrupts harvesting, so you fight, sneak round their sight cones, or bring a teammate
- [ ] The danger ramps up over the week

**Why here:** spores are already ordered, so fighting has a reason from the first day.
**The playtest asks:** is fighting fun and fair? Does a casual player avoid it or enjoy it, and is either fine?
**Leanings to confirm in its spec:** 3 hearts refilled at the post office; knockback, a flash and a moment of invulnerability per hit; about 5 s before respawning; a whack and a throw each do 1 damage; no friendly fire; beetles come back during the day; drops are materials for later steps. Least sure: healing at the post office, and what enemies drop (whether lamps stay a beetle drop).

### 4. Recipes and box types

- [ ] Orders with two ingredients (three later), ramping from single items on Monday to combinations by Friday. The best ones need combat drops
- [ ] Packing PlateUp!-style: drop ingredients one at a time into a box on the table, and the order ticket ticks each one off
- [ ] **Box choice is the player's:** a fancy box pays more but breaks if it's dropped, so it has to be packed again

**The playtest asks:** is packing a real job now, and do players take the fancy box?

### 5. Carrying a stack and passing

- [ ] Carry a stack of up to 3 packages, so a trip can serve several customers
- [ ] Throw a package or a crate to a teammate (across the creek, from the gatherer to the packer)

**The playtest asks:** is delivering more than walking now, and do players pass without being told?

### 6. Building and the shop

- [ ] Money from deliveries buys blueprints between days; materials build them
- [ ] **Building is a delivery:** a blueprint is an order from the Hollow Post itself, built by delivering a box of materials to its site (a box of 3 wood for a bridge)
- [ ] Things that make jobs easier: more counter space, a second table, a bigger crate, tool tiers
- [ ] Light automation: machines you load and leave, Stardew-style (a sawmill turns logs into boxes over time), each with one slot so the post office stays small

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
- **The toy look on the rest of the board:** done for the post office and its bins, items and boxes, the spore rocks, trees, water, elves and customers (see the [toy board spec](specs/toy_board.md)). Still to do: bridges, the jetty and the fishing spot, beetles and the raider. Models are ToyParts scenes made in the editor (see [mechanics](../built/mechanics.md#making-a-model)), with Blender for one-off props
- Faces that read from the high camera (test a few head and hat shapes on the TV)
- Basic newspaper: headline, forecast, one notice
- The Sunday finale and the Postmaster
- A second neighbourhood, and 1–2 Drifters to test rescues
- **Camera:** stay on the fixed whole-board view as long as the board fits. If it outgrows one view, try a shared camera that frames every elf (zooming out to a limit, never splitting the screen); the zoom-to-fit mode is a rough version already. The goal is that 2–4 players can follow it on a TV

### Dropped from the old sketches

- Mushroom birds harassing carriers: enemies stay off the delivery routes. A bird could come back as a danger-zone enemy
- The handcart (deleted; vehicles come back with progression)
- Perks and equipment between days as their own system: the shop and building in step 6 cover them
