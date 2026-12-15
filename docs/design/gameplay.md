# Gameplay

A small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood, all on one shared screen. You grab packages at the post office, get them to the customers waiting at their homes, and fight off the troublemakers who make that harder. The challenge is choosing where to go, who to serve first and how much risk to take, not lining up a precise throw.

How the game works today, with its numbers, is in [mechanics.md](../built/mechanics.md). This file is what it's meant to become. Where they differ and the design hasn't been built yet, this file says so.

## Who it's for

The game is for playing on a TV with a partner or friends, *PlateUp!*-style: a Steam Deck docked to the TV, or a PC, with controllers on the couch.

**The test:** a casual player can pick up a controller, understand what's happening, and enjoy it, without fine aiming skills or squinting at small text.

- Everyone plays on **one shared screen**, never split.
- It **starts slow and ramps up**, within a day and across a run.
- In-run and between-run progression both feel good.
- Nothing is technical, and nothing on screen is too small to read.
- **Solo works too:** one player does every job, and the day scales down to match.

## Run loop

A run is a week of **many short days** in one neighbourhood, like *PlateUp!*'s days. Each day ends with a bell, then the newspaper and the between-day choices. The last day is the Sunday finale with the boss (the Postmaster, in the first ending). How long a day and a run are comes from playtesting.

```mermaid
flowchart LR
    Hub[Hub] --> Start[Start a run at the Hollow Post]
    Start --> Prep[Morning prep, untimed]
    Prep --> Day[The day: customers come and go]
    Day --> Paper[Evening newspaper]
    Paper --> Choices[Between-day choices]
    Choices --> Check{Sunday next?}
    Check -- No --> Prep
    Check -- Yes --> Sunday[Sunday + the Postmaster]
    Sunday --> Results[Final edition + results]
    Day -- Third strike --> Results
    Results --> Hub
```

## Players and verbs

**Everyone has the same verbs.** Every player can walk, pick up, carry, throw, bonk and use any vehicle. There are no classes and no fixed roles.

What a player does depends on where they are, what they're carrying and what needs doing right now. Roles come out of play, and players switch freely. A casual player can drift towards whatever job feels comfortable.

## Jobs

Several jobs run at once, spread around the board and linked to each other, so splitting up pays off but no one is stuck.

| Job | What it is |
|---|---|
| **Loading** | Grab the right packages at the post office (later, load them into the handcart). A calm, low-skill home-base job. |
| **Delivering** | Get a package to the customer it's addressed to. The core fun. |
| **Passing** | Throw a package to a teammate, so someone at the post office can feed someone out on the street. The most co-op verb. Not built yet. |
| **Defending** | Stop troublemakers: the thief going for the shelf or a package on the ground, later birds harassing a carrier. |
| **Tidying** | Pick up dropped or stolen packages, clear a blocked path, help a knocked-over customer. |
| **Mischief** | Bonk bystanders for laughs. |

The chain **post office → (handcart) → (pass) → customer**, with troublemakers attacking it, is this game's version of *PlateUp!*'s order → cook → serve → clean.

The jobs don't divide themselves. Addressed packages give guidance, but everyone still ends up doing the same thing unless something pulls a player elsewhere. The board thief was built to be that pull, and playtesting liked it: one player has a reason to stay near the post office while another delivers.

## Controls

*PlateUp!*-small, so anyone can play:

- **Stick:** move.
- **One action button** that does what fits where you are: take a package from the shelf, hand it over or post it (a short hold), shove a thief, or throw.

A second button only comes in if a job really needs one (the handcart may).

## Moving around

- **On foot by default.** Elves walk at an easy pace, and **carrying a package slows them right down**. Getting packages out is the work, and a chase is a choice: the carrier has to drop what they're holding to run after a thief.
- **Slow on purpose.** It makes the small board feel bigger, leaves room for upgrades (carrying faster, carrying more) and gives vehicles a reason to exist.
- **Bumping:** elves are blocked by buildings, the board's edge and each other, and slide along walls. They don't push the locals around.

## Delivering

### Delivery tiers

Each home asks "how much time can I spend here, and how much risk will I take?" The tiers are about **time and score management, not technical skill**.

| Delivery | How | Time | Reward |
|---|---|---|---|
| **Hand it over** | Walk up to the customer and hold the button for a moment; they turn and greet you | Slowest | The most |
| **Mailbox** | Walk up to the mailbox at the gate and hold the button briefly | Quicker | Less |
| **Lawn** | Throw it over the fence onto their lawn; the customer walks out to get it | Fastest | Least |
| **Wrong house** | A package on the lawn of a customer it isn't for | | Nothing: "Not mine!", and it lies there to be picked up again |
| **Broken window** | A throw that hits a window (with the aim assist on) | | Lose points; the customer is angry |

- **Handing over is a moment.** On a small board, distance alone never made walking up slow, so the hand-over is a short hold with a greeting. It's also a warm face-to-face moment with the characters.
- **The mailbox is a walk-up.** A plain throw goes through it (only an aimed throw with the aim assist on can post). A perk to throw into the mailbox is an idea for later.
- **The lawn is the hasty fallback.** It always lands, but it's worth the least.
- **Doorstep throw (parked):** throwing at a customer on the doorstep, who catches it, as a fast way to get the hand-over's score. Board customers don't catch throws for now, so a throw that hits them just drops at their feet and counts as lawn.
- A served customer rises away on a **Hollow Post balloon** (see [World and Story](world-and-story.md#delivery-balloons)), so a delivery reads at a glance.

### Addressed packages

Every package belongs to one home: its box is that home's roof colour, and only that home's customer takes it. Loading means grabbing the right ones, which gives guidance and makes players think on their feet.

### Throwing

Aiming is about **who and where**, not whether you can hit them.

- **A throw goes straight ahead**, a short way, and is graded where it lands. You aim by facing.
- **Aim assist (off by default):** an option that soft-locks the best target in front of you and shows the odds of a hit on a ring. Playtesting found it took away control, so it stays only as a toggle.
- **Odds instead of aim** (with the aim assist): a locked throw has a visible chance to land, by how hard the target is, how far away it is and how fast the thrower is moving. A miss always has a known result: a doorstep miss hits a window, a mailbox miss lands on the lawn. This leaves room for perks that are decisions, not skills: better odds at range, "window insurance".
- **Bonking:** a throw that hits anyone else bonks them, with a funny ragdoll reaction. Bystanders are for mischief; troublemakers get stopped.
- **Passing** to a teammate (they catch it) is planned, not built.

## A day

Partly built: the greybox board plays one day, with a 3-2-1 countdown standing in for the morning prep until there is something to prepare (see [mechanics.md](../built/mechanics.md#the-day-on-the-board)).

1. **Morning prep (untimed).** Load up, push the handcart where you want it, get set. The day starts when everyone's ready. A calm moment, good for casual players.
2. **The day.** Customers appear over a few minutes in a rhythm: a trickle, a busy peak, then the last few. The bell rings once the last customer is served or gone.
3. **Evening.** The [newspaper](newspaper.md) (headline, tomorrow's forecast), then the between-day choices (see [progression.md](progression.md)).

### A customer's life

- **Warning (to try):** their mailbox flag pops up with a little sound, a few seconds before they come out.
- **Waiting:** they come out onto their doorstep with a **patience ring** going green → yellow → red.
- **Served:** by one of the delivery tiers, and away on a balloon.
- **Gave up:** they stomp back inside, the package addressed to them vanishes wherever it is, and the team gets a **strike**.

An idea to try later is in [ideas.md](../project/ideas.md): customers waiting indoors and coming out to collect, so how you deliver decides how long a package sits exposed to the thief.

### Ramping up

- **Within a day:** the trickle → peak → last-few rhythm.
- **Across days:** more customers, slightly shorter patience, a new home or path.
- **New troublemakers arrive one at a time, announced in the newspaper** ("Thief spotted on Mossy Lane!"). Players learn one threat before facing the next.
- **Player count:** more players means more customers; solo means fewer.

## Pressures and losing

| Pressure | How it shows |
|---|---|
| **Time** | Customers' patience runs out, and the day ends with a bell |
| **Packages** | One shared supply at the post office, slow to carry, and troublemakers after it |
| **Customers** | Every customer lost is a strike |

**Losing is gentle: 3 strikes per day.** A customer giving up (including one whose package a thief got away with) is a strike. Strikes reset each morning, and the third strike in a day ends the run. Whether anything else counts as a strike, such as a broken window, is open.

## The neighbourhood

The neighbourhood is small and **fits on one screen**, always: no panning, scrolling or split screen.

- **A diorama, not to scale**, like *Animal Crossing*, *Untitled Goose Game* or *Overcooked*'s outdoor levels. Shrink buildings and distances, not characters: homes are one to two times a character's height. The forest helps: mushroom houses, hollow stumps, burrows under roots, a teapot cottage.
- **The post office** is the one bigger building, the landmark everyone orbits, with the package shelf by its door.
- **Homes face inward** onto a square or a cul-de-sac, each with a small fenced front yard, a gate and a mailbox. Only the fronts matter: door, porch, mailbox, gate. Backs and roofs can be squat.
- **Trees around the edge** frame the board and hide where the world stops. Troublemakers come out of them.
- **No empty space:** every bit of ground is a path, a place to stand or decoration at the edge.
- **About 5–7 homes** around a square.

### It changes through the run

- **Busier, not bigger.** Each day may add a home, a shortcut, a gate to a side lane or a new troublemaker, so the camera never has to zoom out.
- **Customers come from the same homes all run.**
- **The whole run comes from its seed**, so the newspaper can forecast tomorrow's changes honestly, and bugs can be reproduced. Every random roll uses a seeded generator.
- **Better vehicles unlock new neighbourhoods across runs**, not a bigger map (see [progression.md](progression.md)).

## On foot and vehicles

Vehicles are **shared objects in the world**, like *PlateUp!*'s appliances, not something a player owns. None are built yet.

- **Shared:** if a teammate has the bike, you walk or grab the handcart. Walking is always a fallback.
- **The handcart is a mobile depot, not a ride.** Push it to a busy corner, park it, take packages from it. While pushing, your hands are full. "Park here or push on?" is a simple decision. It's the first answer to carrying being slow.
- **Physical comedy:** the handcart wobbles, tips on bumps and spills packages; a teammate pushes it into a hedge.
- **What vehicles are for:** carrying more, tricky terrain (mud, a creek, a narrow bridge that's slow or impossible on foot) and their own perks, more than raw speed.
- **The vehicle ladder:** handcart → small bike or cart → ... → the copter. Each step carries more, handles more terrain or brings a perk. This keeps the copter as the dream and the long-term goal.
- **Unlocking:** meta progression unlocks a vehicle as an option; during a run you choose whether to buy it.

## Camera

A **fixed high three-quarter view that shows the whole board**, like *PlateUp!*. Always readable, and no one loses a teammate. A zoom-to-fit camera was tried on the TV and felt odd, so the whole-board view won.

## Readability and intimacy

**Characters read big, even if they aren't:**

- Big heads and caps; faces and hats are what read from a couch.
- Clear player markers: a coloured ring under each elf and a hat colour per player.
- Big UI floating over characters: a patience ring over waiting customers, chunky speech bubbles and popups.
- **Tilt-shift blur** (a toggle) sells the miniature look.
- **Faces must show from above.** The mushroom folk's big caps hide their faces from the three-quarter camera. Ideas to try: hats pushed back or floating above the head like a halo, faces tilted up towards the camera, big eyes and brows, emotes above heads (anger puffs, hearts, "!"), and bigger body acting (hopping when happy, stomping when angry, a spin when bonked).

**Intimacy through moments, not camera distance:**

- Handing a package over is face to face: the customer turns, greets you, and takes it.
- A bonk gets a big reaction and a flying hat; later a brief freeze and a small camera push.
- Characters look at you as you pass and wave when you come near.

## Open questions

- How long a day and a run are.
- Whether anything besides a customer giving up counts as a strike.
- What between-day choices look like: building, vehicles, perks, or a mix.
- Whether the thief really divides the work as the game gets busier, or needs help from other jobs (passing, the handcart).
- Which other things around the neighbourhood are bonkable, and what bonking them does.
- Faces from above: which head and hat shapes read on the TV.
