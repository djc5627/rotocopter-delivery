# The Cast: Characters, Troublemakers and Obstacles

> **Written before the couch co-op pivot.** This describes the earlier solo cart game. For the current direction, see the [couch co-op redesign](../project/couch-coop-redesign.md); for how the game works today, see [mechanics](../built/mechanics.md). The ideas mostly still fit, but the details assume routes and a solo player; to be adapted once the redesign settles.

The road is full of characters, and bonking them with packages is the heart of the game. Customers get their package by being hit with it. Everyone else is fair game for a little mischief. Obstacles are what you dodge while you do it.

## Principles

- **The reaction is the reward.** Every hit gets a funny ragdoll tumble: a yelp, a spin, a hat flying off, groceries everywhere. Points come second.
- **Characters do something.** Watering a lawn, walking a dog, marching toward the cart, carrying logs. A target with a routine is funnier to interrupt than a box.
- **Cheeky, not cruel.** Everyone gets up, shakes a fist and carries on. It's Paperboy mischief, not violence.
- **Bonking shapes the road.** Hitting a character can clear the way or create a new problem (chain reactions). "Bonk him now, or save the package and steer around?" is the core question.
- **Every bonk costs a package.** Packages are limited, so mischief and defence compete with deliveries.
- **Generous hitboxes.** Characters are easy to hit; aiming is not the challenge (see [gameplay.md](gameplay.md)).
- **Always telegraph.** Every threat is visible early enough to react. If a crash feels unfair, it needs more warning, not the player more skill.
- **Fair collision for the cart.** The cart's hitbox is slightly smaller than its model; pickups slightly larger.

## Delivery balloons

A served customer leaves the road on a balloon, so a delivery reads at a glance and can't be mistaken for a bonk:

1. The customer takes the hit standing, squashes and turns to you, shouting about their new job ("I've been reassigned!", "Promoted!").
2. A big Hollow Post balloon pops straight out of the box on a rope, and they strain on tiptoe for a moment.
3. It shoots them up into the sky, legs dangling, about a second after the catch.
4. Every balloon drifts the same way: towards the Old Clock. Their cap falls off and stays on the road.

"Close enough" customers grumble as they pick the box up, and then the balloon takes them too. See [World and Story](world-and-story.md#delivery-balloons) for what it means.

## Kinds of characters

| Kind | What they do | Bonking them |
|---|---|---|
| **Customers** | Wait by the road or wander near their home, waving for their package (icon over their head) | **Delivers their package.** They're the only ones *not* knocked back: they catch it and a Hollow Post balloon pops out of the box and carries them off (see below). Tips, combo. Passing them without delivering loses the customer |
| **Bystanders** | Go about their routine near the road | **Mischief points.** Costs a package; a funny reaction |
| **Troublemakers** | React to the cart: steal, block, chase, fine you | **Stops them.** Costs a package; saves time, packages or customers |
| **Obstacles** | Logs, roots, mud, things left in the road | Dodge them; some can be bonked out of the way or used as ramps |

Troublemakers map to the three pressures:

| Troublemakers that cost... | Examples |
|---|---|
| Time | Crowds crossing the road, a toad sitting in the path, a gnome slowing you with a ticket |
| Packages | Thieves grabbing packages from the cart or mid-throw |
| Customers | Characters that block throws or scare customers away |

## Chain reactions

The best moments come from one hit causing another:

- Bonk the **lumberjack** and his logs roll across the road. Dodge them, or use them as a ramp.
- Bonk the **beekeeper** and the swarm chases *him*, not you.
- Bonk a **gnome off his unicycle** and the unicycle keeps rolling into the next gnome.
- **Mushroom folk** fall like bowling pins and knock each other over.

## Character ideas for the forest

- **Mushroom folk:** the everyday customers. Slow and wobbly; fall over like bowling pins.
- **Gnome postal inspector:** marches toward you writing tickets (costs time). Bonk him first.
- **Old owl** reading in a rocking chair: a big score, but only for a well-timed lob.
- **Squirrel gang:** fast, dart across the road, steal packages, scatter when one is hit.
- **Frog granny:** shuffles across the road. You'd feel bad hitting her (bonus mischief).
- **Mushroom birds:** wander into the path and stare, sprint alongside and block throws, or dive-bomb the cart. Bonk them out of the air.
- **Assigned elves:** work crews crossing the path in lines.
- **Package thief:** a magpie-like creature that grabs packages. Bonk it or swerve.
- **Hollow Post enforcers (later):** chase you and try to pull you off the cart. Shake them off by swerving, or bonk them.
- **Nature:** falling pinecones, wind gusts that push packages off course, fog hiding what's ahead.
- **Corruption (later):** ticking roots bursting from the ground, grey zones where time speeds up, clockwork creatures.

## Ragdolls

- Characters switch from their animation or routine to physics when hit, then get back up after a moment.
- **Version 1:** a cheap ragdoll made of a few jointed physics bodies (body, head, maybe limbs) on placeholder shapes. It just needs to flop and spin convincingly.
- **Later:** real skeletons with physical bones once characters have proper models.

## Starter set (first playable)

1. **Customers** (mushroom folk) who wave for their package
2. **One bystander type** for mischief
3. **Thief** (bonk it or dodge)
4. **Wandering mushroom birds** (moving obstacle and throw blocker)
5. **Lumberjack with logs** (a chain reaction; logs work as ramps)
6. **One enforcer elf** (optional, if time allows)

## Related perks

- "Bonking a troublemaker refunds a package."
- Heavy packages knock characters flat and plough through a line.
- Bouncy packages hit a second character.
- Movement perks (hop, drift) as alternative ways past obstacles.
