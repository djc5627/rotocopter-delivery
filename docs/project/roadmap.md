# Roadmap

The versions of the couch co-op game. The solo cart game that came before it is described in the [archive](../archive/cart-gameplay.md), and its code has since been removed.

## Version 1: First playable — "One good day"

**Only goal:** find out whether delivering together on one screen is fun, played on the TV with a casual player.

- [x] The greybox board: one screen, a fixed, close three-quarter camera (its edges are cropped a little), five homes with fenced yards and a post office, trees around the edge
- [x] Two elves on one keyboard or controllers (press a button to join), a stick and one action button
- [x] A post office packing loop: customers order a lamp, a spore jar or a fishbowl; elves fetch the item from its bin, pack it at a table, and the box waits at the counter for any customer who ordered that item
- [x] Delivery tiers: hand it over (a hold with a greeting), the mailbox (a walk-up hold), the lawn (a throw); "Not mine!" for the wrong item; one shared team score
- [x] Customers come out at random homes with a patience ring, and giving up counts as missed
- [x] The board thief (now the raider): steals from the post office counter only, and comes in on the post office's side; whack it or throw at it
- [x] Slow, deliberate movement: carrying slows you (to 0.75 of walk speed, half with a big box)
- [x] A day: a 3-2-1 countdown as the morning prep (an untimed prep waits for a reason to prep, see [ideas](ideas.md)), customers in a trickle → peak → last-few rhythm, a bell, and a results screen with "play again"
- [x] Strikes: each customer lost is a strike, and the third ends the day
- [ ] Placeholder / existing art only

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
| Too easy, nothing to do | More customers, shorter patience, thieves more often |
| Frustrating | More warning on threats, gentler costs |

**Juice to add:** a bonk thunk with a little freeze and a camera nudge, flying hats, happy hops and angry stomps, a cheerful bell, sounds for everything.

**Questions version 1 should answer**
- Does the work divide between players, or does everyone do the same thing?
- How long should a day be, and how many customers?
- Is losing a customer to the thief too harsh for a casual player?

## Next: gather and fight

The direction agreed on 2026-12-19: elves go out and gather, fighting the beetles is a choice that drops something useful, and the post office is a place to pack and deliver. The first test is the [gather prototype spec](specs/gather_prototype.md). Its steps come in order, with a playtest after each part. Both parts are built and were playtested on 2026-12-19 (see [playtests](playtests.md)).

- [x] Gather part 1, the Wild layout: spores come from a spore patch across the creek (three at a time, one back every 10 s).
- [x] Gather part 2, the whack: an empty-handed press whacks a beetle or the raider in front, and a beetle knocked over drops a lamp and flees the board.
- [x] Bag and stored bins: elves gather into a 3-slot bag of their own, not their hands, and walking into the post office empties it into the bins. The post office's bins are stored on Wild: they hold only what was deposited, and start each day at 0, so packing uses stock that was gathered. Spores come from holding at the spore patch, and fishbowls from a fishing spot on the creek bank. Split and Open are deleted.
- [x] Open cottages (replaces "roaming customers", which was dropped on 2026-12-19): Wild's four cottages lose their fences, gates and mailboxes and stand open. Customers wait a step (1 m) out from the door, and a throw that hits them or lands on the open ground in front of the cottage scores 60. Beetles can reach the two cottages across the creek. Not yet playtested (see [spec](specs/open_cottages.md)).
- [ ] Day flow and money (next): remove the patience meter. Days run about 5 minutes, each with a money target that counts the money earned that day. Money is a new currency earned per delivery (a flat rate at first) and kept between days. Resources reset each day. Once patience goes, cap the waiting customers (or have them leave at the day's end).

## Version 2: "One full run" (sketch)

- [x] Several days in a run on the same board, getting busier each day, Monday to Friday (the Sunday finale and the Postmaster come later)
- [ ] Between-day choices: a pick of perks or equipment, paid for with tips
- [ ] The handcart: push it, park it, take packages from it. Built, then shelved after the playtest, and since deleted: its code is in git history (see [spec](specs/handcart.md))
- [ ] Passing a package to a teammate
- [ ] A second troublemaker (mushroom birds harassing carriers), announced in the newspaper
- [ ] Basic newspaper: headline, forecast, one notice
- [x] Game over on the third strike, and a quick restart
- [ ] Bare-basics hub: start a run, the Hollow Post counter, a placeholder shop stall
- [ ] Faces that read from the high camera (test a few head and hat shapes on the TV)
- [ ] Up to 4 players, with fewer customers for fewer players

**Questions version 1 should answer first**
- Which jobs did players enjoy, and which did nobody take?
- How punishing should strikes and patience be?
- Which perks would actually change how you play together?

## Version 3: "Why keep playing"

- [ ] Long-term currency
- [ ] Underground shop in the hub
- [ ] A second vehicle on the ladder, and the first copter part
- [ ] A second neighbourhood
- [ ] 1–2 Drifters to test rescues
- [ ] More troublemakers, perks and homes
