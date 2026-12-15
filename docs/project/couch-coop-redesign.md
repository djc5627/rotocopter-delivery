# Redesign: Couch Co-op Neighbourhood

**Status:** the current direction, being built and playtested on the greybox board. A living document: some of it is still untested, and [decisions.md](decisions.md) and [mechanics.md](../built/mechanics.md) win where they differ. The docs in `docs/design/` describe the earlier solo cart game and get rewritten once this settles.

## Why

Playing the current build showed:

- The forced lane and constant forward movement feel restrictive.
- Moving forward all the time leaves little chance to interact with characters or choose where to go.
- The pace feels too fast.
- Aiming is hard from the camera's angle and at the game's speed.
- The camera feels far from the characters. The game should feel more **intimate**: close to the goofy characters.

The bigger reason came from playing *PlateUp!* on a Steam Deck docked to the TV with a partner who mostly plays casual games (*Stardew Valley*). It worked because:

- Everyone plays on one shared screen, not split.
- It starts slow and ramps up.
- In-run and between-run progression both feel good.
- It isn't technical, and nothing on screen is too small to read.

**The goal:** play this game with a partner or friends on the TV in the same way.

**The test:** a casual player on the couch can pick up a controller, understand what's happening, and enjoy it, without fine aiming skills or squinting at small text.

## Concept in one line

*PlateUp!* meets *Paperboy*: a small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood, bonking customers with packages, all on one screen.

## What stays and what changes

| Stays | Changes |
|---|---|
| Bonking characters with packages, and their funny reactions | The forced-forward road becomes a small neighbourhood you move around freely |
| Customers, bystanders, mischief | Laps on a looping road become a day that ends with a bell |
| Limited packages, time pressure, a customer minimum | One player on a cart becomes 1–4 players, on foot by default |
| Troublemakers (thief, birds, ...) | Behind-the-cart camera becomes a fixed high three-quarter view |
| Roguelike run with in-run and meta progression | Drift-aim becomes something simpler for casual players (to decide) |
| The copter as the elf's dream and the long-term goal | Speed is earned through vehicle upgrades, not the starting state |
| Goofy with an eerie edge; drawn faces on 3D bodies | Chunk-stitched routes become one neighbourhood per run that grows each day |

## Players and verbs

**Core rule: everyone has the same verbs.** Every player can walk, pick up, carry, throw, bonk, and use any vehicle. There are no classes and no fixed roles.

What a player does depends on where they are, what they're carrying, and what needs doing right now. Roles emerge and players switch freely. A casual player can drift toward whatever job feels comfortable.

Solo play works by doing every job yourself. The day scales by player count (fewer customers with fewer players), as *PlateUp!* does.

## Jobs

Several jobs run at once, spread around the map and linked to each other, so splitting up pays off but no one is stuck.

| Job | What it is |
|---|---|
| **Loading** | Grab packages at the post office and load them into a handcart or vehicle. A calm, low-skill "home base" job. |
| **Delivering** | Get to waiting customers and bonk them. The core fun. |
| **Passing** | Throw packages to a teammate. A loader can feed a deliverer without walking out. The most co-op verb. |
| **Defending** | Deal with thieves going for the post office or a parked cart, birds harassing a carrier, other troublemakers. |
| **Tidying** | Recover dropped or stolen packages, clear logs off a path, help a knocked-over customer. |
| **Mischief** | Bonk bystanders for points, at the cost of packages. |

The chain **post office → cart → (pass) → customer**, with troublemakers attacking it, is this game's version of *PlateUp!*'s order → cook → serve → clean.

## Controls

*PlateUp!*-small, so anyone can play:

- **Stick:** move.
- **Grab button:** pick up, drop or use (packages, the handcart, vehicles).
- **Throw button:** throw (see below).

## Throwing

Aiming is about **who** you choose, not whether you can hit them.

> **Playtested:** the soft lock took away control, so it's off by default with no plan to bring it back. Throws go straight ahead, and the odds below only apply with it on.

- **Throw: soft lock.** Face roughly toward someone and the best target in a cone in front of you is highlighted. Press throw and the package goes to them; distance and lead are worked out for you. Whether it lands depends on the [odds](#odds-instead-of-aim). With nothing highlighted, it lobs a short way ahead.
- **You choose by facing.** Turning toward a bystander for mischief, a customer or a mailbox is a deliberate choice.
- **Passing is the same verb.** Face a teammate and throw; they catch it automatically.
- **Later, maybe: free aim.** Holding throw to aim by hand with a landing ring. Less needed now that soft-locked throws have odds, so it's parked as something to try later, not part of the first build.

## Delivery tiers

Keep different tiers of delivery. They're about **time and score management, not technical skill**: each home asks "how much time can I spend here, and how much risk will I take?"

| Delivery | How | Time | Risk | Reward |
|---|---|---|---|---|
| **Hand it over** | Walk up to the door and give it to the customer | Slowest | None | Doorstep reward |
| **Doorstep throw** | Throw at the customer on the doorstep (a bonk) | Fast | A miss breaks a window | Doorstep reward |
| **Mailbox** | Throw into the mailbox, which stands away from the house, by the path | Fast | A miss lands on the lawn | Less |
| **Lawn** | A hasty throw onto the lawn; the customer walks out to grab it, annoyed | Fastest | None | Least |
| **Broken window** | A missed doorstep throw | | | Lose points, the customer is angry |

- **Handing it over and a doorstep throw give the same result.** The throw only saves time, at the risk of a window. "Do I have time to walk up, or do I chance the throw?"
- The **lawn** is the sure, hasty fallback: always lands, but annoys the customer. Still better than a broken window.
- A doorstep throw is still a **bonk**: the customer gets hit, catches it, and gets the funny reaction.

### Odds instead of aim

A soft-locked throw doesn't need aiming. Instead it has a **chance to land**, and the player decides whether the odds are good enough.

- **Each target has its own difficulty:** the lawn always lands, the mailbox is easy, the doorstep is harder.
- **The chance drops with distance.** Getting closer costs time but improves the odds. That's the time-versus-risk choice.
- **Throwing while moving lowers it.** Stopping to throw is safer; throwing on the move is quicker but riskier. The faster you're going, the bigger the drop.
- **Later: obstacles lower it too** (a fence, a bird, a teammate in the way). Start with distance only to keep it simple.
- **The odds must be visible before throwing**, or a miss feels unfair. For example, the soft-lock highlight changes colour (green, yellow, red) or fills up as you get closer. Players read it at a glance: "it's yellow, I'll step closer" or "it's red, mailbox it is". The decision is the skill.
- **A miss always has a known result:** a doorstep miss breaks the window; a mailbox miss lands on the lawn. Players know what they're risking.
- Rolls use the run's seed, like everything random.
- **It opens room for perks** that are decisions, not skills: better odds at range, "window insurance" (a broken window costs nothing), a lucky first throw each day, a vehicle that's fast but throws worse.

### Who's where

- **Customers stay on their doorsteps.** They only walk out to pick up a package that landed on their lawn.
- **Everyone else can be bonked:** bystanders for mischief, troublemakers to stop them, and other entities around the neighbourhood.

### What makes handing over slow

On a one-screen board, distance alone never makes walking up slow: on the greybox, walking to the door was so quick that throwing and the mailbox saved nothing. Handing over has to cost time some other way. Ideas to try, not decided:

1. **Handing over takes a moment.** Knock, wait for the customer to come to the door, then a short hold of the button (about 1–2 s) and a happy reaction. A throw or the mailbox is instant. This is the main lever, it works at any board size, and it gives a warm little moment with the characters.
2. **Small front yards.** A low fence or hedge around each lawn, the mailbox at the gate by the path and the door a few steps back. Walking up means a detour through the gate; a throw goes over the fence.
3. **Vehicles make throwing natural.** If getting off the handcart or bike takes a moment, throwing from it saves that every time.
4. **Time pressure decides it.** With patience rings and several customers waiting at once, "mailbox it and move on" becomes the obvious call. Judge the balance once a timed day exists, not on the calm greybox.

Try 1 and 2 in the soft-lock greybox.

## Packages

- **One shared supply** for the team, kept at the post office. It fits "same verbs for everyone": anyone can load, carry, pass or deliver any package.
- **On foot you carry 1. The starting handcart holds about 3.** Both can be upgraded.
- **Addressed packages (built, staying).** Packages are colour-coded to homes, so loading means grabbing the right ones. Playtested and liked: they give guidance and make you think on your feet. They don't divide up the work on their own.

## On foot and vehicles

Players are **on foot by default**. Vehicles are **shared objects in the world**, like *PlateUp!*'s appliances, not something a player owns.

- **Shared vehicles.** If a teammate has the bike, you walk or grab the handcart. Two players and one vehicle is a friendly tension, and walking is always a fallback.
- **The handcart is a mobile depot, not a ride.** A rickety handcart you push or drag. Push it to a busy corner, park it, grab packages from it and throw by hand. While pushing, your hands are full and you can't throw. "Park here or push on?" is a simple decision.
- **Physical comedy.** The handcart wobbles, tips on bumps and spills packages; a teammate pushes it into a hedge.
- **Vehicles are about what they let you do, not raw speed.** Walking already crosses a board quickly, and the board can't grow without shrinking everything on the TV. So a vehicle may be a little faster, but its real value is elsewhere:
  - **Carrying more:** serve a whole street in one trip instead of one package per run.
  - **Tricky terrain:** mud, a creek, a hill or a narrow bridge that's slow or impossible on foot, so a vehicle takes the shortcut.
  - **Perks:** each vehicle can have its own bonus or effect.
- **The vehicle ladder:** handcart → small bike or cart → ... → the copter. Each step carries more, handles more terrain or brings a new perk, and better vehicles unlock new neighbourhoods across runs, not a bigger map. This keeps the copter as the dream and the long-term goal (pillar 4).
- **How they're unlocked: both.** Meta progression unlocks a vehicle as an *option*; during a run you choose whether to buy it.

## The neighbourhood and scale

The neighbourhood is small and **fits on one screen**.

The challenge: *PlateUp!* can be to scale because a kitchen is small. A neighbourhood isn't. The answer is to **stop being to scale and make it a diorama**, like *Animal Crossing*, *Untitled Goose Game* or *Overcooked*'s outdoor levels.

- **Miniature-village scale.** Shrink buildings and distances, not characters. Homes are only one to two times a character's height, and paths are a few strides across. The forest setting helps: mushroom houses, hollow stumps, burrows under roots, a teapot cottage.
- **The post office** is the one bigger building, the landmark in the middle that everyone orbits.
- **Trees around the edge** frame the board and hide where the world stops.
- **Only build what matters.** A home's front is what counts: door, porch, mailbox, garden gate. Homes face inward toward a square or cul-de-sac. Backs and roofs can be squat and fade when a player walks behind them. No empty lawns or long driveways: every bit of ground is a path, a place to stand, or decoration at the edge.
- **A board, not a map.** A ring or cul-de-sac of about 5–7 homes around a square. Each day may add a home, a shortcut or a gate to a side lane. Over a run the board gets **busier, not bigger**, so the camera never zooms out far.
- **Some distance still matters**, so vehicles are worth it. As a rough target, walking a loop takes 15–20 s, a bike about 5 s.

## Camera

A **fixed high three-quarter view that shows the whole board**, like *PlateUp!*. Always readable, and no one loses a teammate.

The greybox board tried a zoom-to-fit version too. On the TV it felt odd, and up close it hid the rest of the board, so the whole-board view won, especially with more than 2 players.

## Readability and intimacy

**Characters read big, even if they aren't:**

- Big heads and caps. Faces and hats are what read from a couch.
- Clear player markers: a coloured ring under each player, a hat colour per player, a name tag when far apart.
- Big UI floating over characters: a package icon and a patience ring over waiting customers, chunky speech bubbles.
- To try: **tilt-shift blur** at the screen edges, which sells the miniature look and pulls the eye to the middle.
- **Faces must show from above.** On the greybox, the mushroom folk's big caps hid their faces from the three-quarter camera. Expression is where the charm comes from. Ideas to try:
  - Small hats pushed back on the head, or caps that sit above the face like a halo: the hat is a colour accent, not a lid.
  - Faces tilted slightly up toward the camera, which only ever looks from one direction.
  - Big eyes and brows that read from the couch: surprise, anger, dizziness at a glance.
  - Emotes above heads (anger puffs, hearts, a sweat drop, "!"), readable from any angle and distance.
  - Bigger body acting: squash and stretch, hopping when happy, stomping when angry, a full spin when bonked.
  - Test a few head and hat shapes in a greybox on the TV.

**Intimacy through moments, not camera distance:**

- Handing a package over at the door is a face-to-face moment: a small reaction, a thank-you, a grumble if they waited long.
- A bonk gets a brief freeze, a small camera push toward the hit, a big reaction and a flying hat.
- Characters look at you as you pass and wave when you come near.

## A day

Closer to *PlateUp!*: **many short days** per run instead of a few long routes. Exact lengths come from playtesting.

1. **Morning prep (untimed).** Load packages into the handcart, push it where you want it, get set up. The day starts when everyone's ready. A calm moment, good for casual players.
2. **Rounds.** Customers appear over a few minutes in a rhythm: a trickle, a busy peak, then the last few. The bell rings once the last customer is served or gone.
3. **Evening.** The newspaper (headline, tomorrow's forecast), then the between-day choices.

### A customer's life

- **Warning:** their mailbox flag pops up with a little sound, a few seconds before they come out.
- **Waiting:** they step out onto the doorstep and wave, with a package icon and a **patience ring** going green → yellow → red.
- **Served:** by one of the [delivery tiers](#delivery-tiers).
- **Gave up:** they stomp back inside, and the team gets a **strike**.

### Ramping up

- **Within a day:** the trickle → peak → last-few rhythm.
- **Across days:** more customers, slightly shorter patience, a new home or path.
- **New troublemakers arrive one at a time, announced in the newspaper** ("Thief spotted on Mossy Lane!"). Players learn one threat before facing the next.
- **Player count:** more players means more customers.

## Pressures and losing

The three pressures stay:

| Pressure | In the redesign |
|---|---|
| **Time** | The day ends with a bell; customers have patience timers |
| **Packages** | One shared supply at the post office, limited carrying |
| **Customers** | A minimum to deliver, and patience running out |

**Losing is gentle: 3 strikes per day.** A customer giving up is a strike. The strikes reset each morning, and the third strike in a day ends the run. Whether anything else counts as a strike (an angry customer after a broken window?) is open.

## Troublemakers

They become threats to the delivery operation:

- **Thieves** go for the post office or a parked handcart.
- **Mushroom birds** harass whoever is carrying packages.
- **Lumberjack** drops logs that block a path.

## Progression

- **Within a day:** jobs, passing, handling threats.
- **Between days (in-run):** choices that change how the team plays. What matters is a good sense of progression and interesting choices; try these side by side:
  - **Buy perks or equipment:** new or better vehicles, bigger carrying capacity, better odds.
  - **Sell old equipment** to pay for something better.
  - **Rearrange structures:** move the handcart's parking spot, a depot, a mailbox stand.
  - **Build or upgrade paths:** a shortcut, a smoother path that's faster to ride.
  - **Buy defences:** turrets or traps to keep thieves away, a scarecrow against birds.
  - **Build new things:** a package chute at a far corner, a second depot.
- **Across runs (meta):** vehicle tiers and copter parts unlocked, new neighbourhoods, the story.

## First test: the greybox board

Before any mechanics, answer the scale question with something visible:

- One greybox board: a square, about 5 homes as simple squat shapes, the post office, trees around the edge.
- The existing characters dropped in at their current size.
- A placeholder character walking around.
- The camera at a fixed three-quarter angle, with a toggle to zoom to fit.
- To try: tilt-shift blur.

Look at it on the TV and check: do the characters read? Do the houses read as houses? Does the space feel like a place?

## What happens to the existing code

Build the new game **alongside** the current one, in its own level on a branch, so the current game keeps working until the new one proves itself. Retire old parts only once they're replaced, with their tests.

| Part | Plan | Why |
|---|---|---|
| Characters (`character.gd`, ragdoll, look), balloon | **Keep** | Bonking, reactions and ragdolls are the heart of both versions. Some road-based wandering needs adapting. |
| Package, `throw_arc.gd` | **Keep** | Packages still fly on an arc; the soft lock picks the target and the arc math gets it there. |
| Delivery tracker, hit and delivery feedback, HUD pieces | **Keep, adapt** | Scoring, combos and popups still apply; the tiers and strikes change. |
| Homes, delivery zones, mailboxes | **Adapt** | Homes stay, now with doorsteps, windows and lawns as delivery targets. |
| Thief, mushroom bird | **Adapt** | Keep the look, states and reactions; replace the road-based logic (ambush along the road, staring at an approaching cart) with targets in open space: players, the post office, parked carts. |
| Thrower | **Rework** | Charge and drift-aim become a one-button soft lock with odds. |
| Camera rig | **Replace** | A fixed three-quarter camera that may zoom to fit, instead of following behind the cart. |
| Cart controller, drift dust, landing marker | **Retire** | A cart that follows the road and drift-aims doesn't fit. The handcart and vehicles are new. |
| Chunks, `route_run.gd`, route banner (laps) | **Retire** | One hand-made neighbourhood per run replaces stitched chunks and laps. |
| Results screen | **Adapt** | Becomes the end of a day or a run. |
| Touch controls | **Park** | The target is now a TV with controllers; revisit for the web build later. |
| Test setup (`GameTest`, runner, CI) | **Keep** | Unchanged. |

Roughly half the current code carries over as it is or with light changes. The riskiest new parts are the camera and scale, player movement, and the soft lock, which is why the greybox board comes first.

## Open questions

- **Delivery tiers:** the exact points, and how the odds are shown. Also what makes handing over slow on a small board: on the greybox, walking to the door was so quick that throwing and the mailbox saved nothing.
- **Character look from above:** the big caps hide faces from the three-quarter camera. Faces and expressions must stay visible.
- Whether anything besides a customer giving up counts as a strike.
- How long a day and a run are.
- What between-day choices look like: building, vehicles, perks, or a mix.
- What divides the work between players: addressed packages guide, but everyone still does the same job. The board thief is built to test this (see `docs/project/specs/board_thief.md`).
- Which other entities around the neighbourhood are bonkable, and what bonking them does.

## Decisions so far

| Decision | Why |
|---|---|
| Go with a compact one-screen neighbourhood with free movement, not a road | Fixes the restrictive lane and pace, and shared-screen co-op needs one compact area |
| Everyone has the same verbs; no fixed roles | Players choose what to work on and switch freely |
| One shared package supply | Fits the same verbs for everyone and makes loading and passing matter |
| Players are on foot by default; vehicles are shared world objects | Upgrades have more impact, and walking is a fallback when teammates have the vehicles |
| Vehicles: meta unlocks the option, the run decides whether to buy it | Both layers of progression get a say |
| Losing: 3 strikes per day, reset each morning; the third in a day ends the run | Gentler for casual players than one failure ending the run |
| Controls: stick, a grab button, a throw button | Simple, few buttons, *PlateUp!*-like |
| Throwing: one button throws at a soft-locked target; free aim is parked to try later | Casual players choose who, not how; the odds already give throws their risk |
| Keep delivery tiers, about time and score management: hand it over (slow, sure), doorstep throw (fast, risks a window), mailbox (less, a miss lands on the lawn), lawn (hasty, annoys) | Each home is a decision, not a skill test |
| Soft-locked throws have a visible chance to land, by target difficulty, distance and the thrower's speed (obstacles later) | Decision skill instead of technical skill, and room for accuracy perks |
| Carry 1 package on foot, about 3 in the starting handcart; both upgradable | Makes loading and vehicles matter from the start |
| Customers stay on their doorsteps and only walk out for lawn deliveries; everyone else is bonkable | Keeps deliveries at the home, and bonking for mischief and troublemakers |
| Build the new game alongside the current one, reusing characters, packages and scoring, and retiring the road, chunks and cart once replaced | The current game keeps working until the new one proves itself |
| An untimed morning prep phase before each day | A calm moment to set up, good for casual players |
| Many short days per run, like *PlateUp!* | Easy to start and stop on the couch; tune from there |
| A fixed camera that shows the whole board; no zoom-to-fit | Playtested on the TV: the whole board reads well; zoom-to-fit felt odd and hid the rest of the board |
| One screen per level, always: no panning, scrolling or split screen | Keeps the game simple and constrained, and players are free to split up |
| Vehicles are about carrying more, tricky terrain and perks, with only a little extra speed; better vehicles unlock new neighbourhoods, not a bigger map | Walking already crosses a board quickly, and a bigger board wouldn't read on the TV |
