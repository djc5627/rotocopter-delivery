# The Cast: Characters and Troublemakers

The neighbourhood is full of characters, and bonking them with packages is the heart of the game. Customers wait for their packages at their homes. Everyone else is fair game for a little mischief, and troublemakers are threats the team has to deal with.

## Principles

- **The reaction is the reward.** Every hit gets a funny ragdoll tumble: a yelp, a spin, a hat flying off. It pays nothing: only deliveries earn money.
- **Characters do something.** Watering a lawn, walking a dog, sneaking towards the counter. A target with a routine is funnier to interrupt than a box.
- **Cheeky, not cruel.** Everyone gets up, shakes a fist and carries on. It's Paperboy mischief, not violence.
- **Danger is somewhere you choose to go.** Enemies live in the danger zone, guarding a good resource, and stay off the delivery routes. The raider is the one threat that comes to the post office. Enemies in the danger zone fight the elves, who have hearts; the raider only wants packages and hurts nobody.
- **Easy to hit.** Characters are big targets and the Use button works up close, so dealing with a troublemaker never needs fine aim.
- **Always telegraph.** Every threat is visible and announced early enough to react: a "!" shows where the raider will come in, with a warning sound. If something feels unfair, it needs more warning, not the players more skill.
- **One new threat at a time.** Each new troublemaker arrives on its own, announced in the newspaper.

## Delivery balloons

A served customer leaves on a balloon, so a delivery reads at a glance and can't be mistaken for a bonk:

1. The customer takes the package, squashes and shouts about their new job ("I've been reassigned!", "Promoted!").
2. A big Hollow Post balloon pops straight out of the box on a rope, and they strain on tiptoe for a moment.
3. It shoots them up into the sky, legs dangling.
4. Every balloon drifts the same way: towards the Old Clock.

See [World and Story](world-and-story.md#delivery-balloons) for what it means.

## Kinds of characters

| Kind | What they do | Bonking them |
|---|---|---|
| **Customers** | Come out at their homes and wait until they're served or their patience runs out and they go home, with what they ordered in a speech bubble | They don't catch throws for now: a package that hits them drops at their feet. Served by hand-over or a throw (see [gameplay.md](gameplay.md#delivery-tiers)), then away on a balloon |
| **Bystanders** (not on the map, removed 2026-12-22) | Go about their routine around the square | **Mischief:** a funny reaction, nothing else |
| **Troublemakers** | Go after the packages or the elves, or guard something worth having | **Stops them.** A whack up close or a thrown package; enemies in the danger zone take more than one |
| **Obstacles** | Logs, mud, things in the way | Slow you down or block a path; some can be cleared |

What troublemakers cost:

| Troublemakers that cost... | Examples |
|---|---|
| Packages | The raider taking boxes from the counter |
| Hearts | A beetle lunging at an elf, which only gets them back the next day |
| Time | The lumberjack's logs blocking a path, a gnome slowing you with a ticket |

## The raider (built)

A twisted customer, with a floppy hood, a stubby beak, a big evil grin and a swag bag, pops out of the trees at the edge of the town. It's goofy rather than serious. It walks to the post office counter, takes a packed box and runs back the way it came with it held over its head.

- **Stopping it:** an empty-handed elf whacks it, or anyone hits it with a thrown package. It drops what it stole and runs off empty-handed.
- **If it gets away:** the box is gone and has to be made again. Its customer keeps waiting.
- **It only steals from the counter**, never a box lying on the ground.
- **Guarding doesn't scare it.** Someone has to actually stop it, which pulls one player towards the post office while others gather and deliver.

Numbers and details are in [mechanics.md](../built/mechanics.md#board-thief).

## Beetles (built)

Dark stag beetles, with big pale jaws and a toothy grin, patrol the danger zone round the spores. They see all round them, so you keep your distance or fight.

- **What they do:** go for any elf they see, carrying or not. One rears up glowing red, with a red strip on the ground where it's going, then it lunges, and a hit costs a heart. Only the lunge hurts, so stepping out of the strip works. They leave everything on the ground alone and never leave the danger zone.
- **Fighting one:** it takes three hits, whacks or throws. Each turns it white and knocks it back, but once it has reared up its attack comes anyway. After a whack lands, a ring at your feet has to fill before you can hurt anything again: hit, step aside, hit. Beaten, it drops something useful (a lamp, for now) and bursts into a puff of smoke, and another comes later.
- **The guard:** a big, slow beetle with a spiked shell and a thick horn, one a day, watching the far spore rock. It takes six hits, hits twice as hard and is never knocked back. It only notices you near its post, so you can sneak in while it's at the other end of its beat, but once you've started a fight it keeps after you until you get well away. Once beaten it's gone until the next day.

Dark colours are kept for enemies, so a threat reads at a glance. Details are in [mechanics.md](../built/mechanics.md#pests).

## Chain reactions

The best moments come from one hit causing another:

- Bonk the **lumberjack** and his logs roll across the path, into a thief or into a hedge.
- Bonk the **beekeeper** and the swarm chases *him*, not you.
- Bonk a **gnome off his unicycle** and the unicycle keeps rolling into the next gnome.
- **Mushroom folk** fall like bowling pins and knock each other over.

## Character ideas for the forest

- **Mushroom folk:** the everyday customers and bystanders. Slow and wobbly; fall over like bowling pins. Customers look cheerful at first and eerie underneath: pale blue, with staring eyes, too many teeth, long arms and bird feet. Each has one of three looks: sprouting mushrooms, lank hair, or a bowler that's too small.
- **The raider:** sneaks in through the town for the boxes on the counter (built). Later: a magpie, or a squirrel gang that scatters when one is hit.
- **Beetles:** patrol the danger zone, with a tougher guard at the far spores (built).
- **Mushroom birds:** harassing carriers on the delivery routes is dropped, but one could come back as a danger-zone enemy. They stare.
- **Lumberjack:** drops logs that block a path until someone clears them.
- **Gnome postal inspector:** marches towards an elf writing tickets (costs time). Bonk him first.
- **Old owl** in a rocking chair: a big reaction to a well-placed throw.
- **Frog granny:** shuffles across the square. You'd feel bad hitting her.
- **Assigned elves:** work crews crossing the square in lines.
- **Hollow Post enforcers (later):** chase an elf and try to take their package.
- **Nature:** wind gusts that push thrown packages, fog days, mud after rain.
- **Corruption (later):** ticking roots bursting from the ground, grey patches where time speeds up, clockwork creatures.

## Ragdolls

- Characters switch from their animation or routine to physics when hit, then get back up after a moment.
- **Now:** a cheap ragdoll made of a few jointed physics bodies on placeholder shapes. It just needs to flop and spin convincingly.
- **Later:** real skeletons with physical bones once characters have proper models.

## Starter set

1. **Customers** (mushroom folk) at their homes (built)
2. **Bystanders** for mischief (built, then taken off the map 2026-12-22)
3. **The raider** (built)
4. **Beetles** and their guard in the danger zone (built)
5. **Lumberjack with logs** (the first chain reaction)

## Related perks

- "Bonking a troublemaker pays a tip." (An exception to the rule that only deliveries earn.)
- Heavy packages knock characters flat and plough through a line.
- Bouncy packages hit a second character.
- Traps and defences at the post office: a bell that warns of thieves.
