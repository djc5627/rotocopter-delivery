# Roadmap

## Version 1: First playable — "One good route"

**Only goal:** find out whether riding, dodging and bonking characters with packages on a single route is fun.

- [x] Elf on his wheel cart with hybrid corridor steering (forward speed, accelerate/brake, free steering within the path)
- [x] Charge-and-release throws to both sides, with aim arrow and landing ring (target locking is the fallback if moving targets feel fiddly)
- [x] Raised, tilted, look-ahead camera
- [x] A bonkable character with a cheap ragdoll and a cheeky reaction
- [x] Customers who wave for their package near their homes; hitting one delivers it and a balloon carries them off (Bonk / Close enough / Miss tiers) with a simple combo counter; mailboxes stay as a low-value fallback
- [x] Bystanders and mischief points; every bonk costs a package (with pickups of missed packages, bundles on the road, and bystanders that look different from customers)
- [ ] Starter troublemakers and obstacles with at least one chain reaction: thief, mushroom birds, lumberjack with logs as ramps (+ optional enforcer elf)
- [ ] Enough forest chunks for a ~5-minute route, stitched at random with the socket system, with home slots and character slots
- [x] The three pressures, basic: a shift timer with the route looping until the bell, limited packages, customers missed if still waiting at the bell, and fired below a minimum
- [x] Simple results screen with a "ride again" button
- [ ] Placeholder / existing art only

**Build order:** the bonkable character comes first, in the existing test chunk. It's the riskiest part and the most likely to make or break the fun. Route stitching is plumbing and can wait until bonking works.

Already built before the redesign and reused: the delivery tracker, combo counter and hit popups (built for mailboxes), and the home scenes (now backdrop and where customers come from).

### Playtest notes to act on

- Movement feels too fast; maybe the cart shouldn't accelerate at all (keep brake, drop accelerate, lower the cruise speed).
- Trees hide things ahead. Keep trees back from where characters stand, and check the camera height.
- Aiming at houses wasn't interesting; nailing characters and dodging obstacles is the fun part. This drove the redesign.

### What "fun" should feel like

**Feel goals**
1. **Speed with control:** fast and slightly wild; every crash is the player's fault.
2. **Satisfying bonks:** every hit gets a funny reaction; a Bonk on a moving customer feels like a little victory.
3. **Choices every few seconds:** who to hit, who to skip, what to save packages for.
4. **Rhythm:** routes flow like music, with clusters of action and breathers.

**Signs it's working**
- You laugh at a ragdoll, or say "oh!" out loud.
- You bonk bystanders just because, then regret it when you run low on packages.
- After a bad route you immediately want to retry, and know what you'd do differently.
- You start choosing a line through the route and which characters to deal with.
- A 5-minute route feels short.

**Signs it isn't, and what to adjust**
| Symptom | Try |
|---|---|
| Hitting moving characters feels fiddly | Bigger hitboxes, then target locking |
| Hits don't feel good | More ragdoll force, sounds, hat flying off, a short freeze-frame |
| Steering feels floaty or stiff | Tune acceleration and turning speed first |
| Characters rush by too fast | Slower cart, camera looks further ahead, or space characters out |
| Boring | More troublemakers and chain reactions; tighten the timer or package supply |
| Frustrating | More warning time on threats |

**Juice to add:** ragdoll tumbles with a yelp and flying hats; a Bonk thunk + particles + camera nudge; rising pitch on combos; wind lines and wider view at speed; comic crashes with packages flying; a wobbly, creaky cart.

**The test:** can you ride 10 routes in a row and still want another? If not, tune movement, throwing, characters and camera until you can. Then hand the controller to someone else without explaining anything and watch.

**Questions version 1 should answer**
- Does the current aiming hold up against moving characters, or does it need target locking?
- Is the cheap ragdoll funny enough, or do characters need hand-made reactions too?
- Is 5 minutes the right route length?

## Version 2: "One full run" (sketch)

- [ ] A full run: ~4 routes of ~5 minutes with rising difficulty; Postmaster placeholder in the Sunday finale
- [ ] In-run shop: pick 1 of 3 perks, spend tips on extras (~10 perks, some movement, some package types)
- [ ] Basic newspaper: headline, forecast, one notice
- [ ] Game over and quick restart
- [ ] Bare-basics hub: start run, Hollow Post counter, placeholder shop stall

**Questions version 1 should answer first**
- Which characters and chain reactions turned out to be fun?
- How punishing should the timer and package supply be?
- How much should mischief be worth compared to deliveries?
- Which perks would actually change how you play?

## Version 3: "Why keep playing"

- [ ] Long-term currency
- [ ] Underground shop in the hub
- [ ] First copter part
- [ ] 1–2 Drifters to test rescues
- [ ] More chunks, characters and perks

## Later list (good ideas, not now)

- Full copter flight and the vertical layer
- The Old Clock and the true ending
- Corruption zones and corrupted chunks
- Odd packages (story packages with twists)
- Full Drifter roster (8–10) and all copter parts (4–5)
- The doorless house mystery
- More carts / vehicles as sidegrades
- Full newspaper sections, final edition wall
- Expanded hub town
- Daily challenge seeds
- Scaling difficulty mode for replay ("Overtime" modifiers)
- Customer win-backs and damage warnings
- Story packages, trick throws, bank shots
- Proper character skeletons with physical-bone ragdolls
