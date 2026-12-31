# Gameplay

A small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood, all on one shared screen. You gather what customers order, pack it at the post office, get it to the customers waiting at their homes, and deal with the troublemakers who make that harder. Delivering is the centre of it, and the only thing that earns money. The challenge is choosing where to go, who to serve first and how much risk to take, not lining up a precise throw.

How the game works today, with its numbers, is in [mechanics.md](../built/mechanics.md). This file is what it's meant to become. Where they differ and the design hasn't been built yet, this file says so.

## Who it's for

The game is for playing on a TV with a partner or friends, *PlateUp!*-style: a Steam Deck docked to the TV, or a PC, with controllers on the couch.

**The test:** a casual player can pick up a controller, understand what's happening, and enjoy it, without fine aiming skills or squinting at small text.

- Everyone plays on **one shared screen**, never split. The goal is that 2–4 players can follow the game on a TV.
- It **starts slow and ramps up**, within a day and across a run.
- In-run and between-run progression both feel good.
- Nothing is technical, and nothing on screen is too small to read.
- **Solo works too:** one player does every job, and the day scales down to match.

## Run loop

A run is a week of **many short days** in one neighbourhood, like *PlateUp!*'s days. Each day ends with a bell, then the newspaper and the between-day choices. For now a run is five days, Monday to Friday, and a day is 5 minutes. The plan is still a Sunday finale with the boss (the Postmaster, in the first ending); whether every run ends on one is open.

```mermaid
flowchart LR
    Hub[Hub] --> Start[Start a run at the Hollow Post]
    Start --> Prep[Morning prep, untimed]
    Prep --> Day[The day: gather, pack, deliver]
    Day --> Paper[Evening newspaper]
    Paper --> Choices[Between-day choices]
    Choices --> Check{Sunday next?}
    Check -- No --> Prep
    Check -- Yes --> Sunday[Sunday + the Postmaster]
    Sunday --> Results[Final edition + results]
    Day -- Out of time --> Results
    Results --> Hub
```

## Players and verbs

**Everyone has the same verbs.** Every player can walk, gather, pack, carry, throw, whack and use any vehicle. There are no classes and no fixed roles.

What a player does depends on where they are, what they're carrying and what needs doing right now. Roles come out of play, and players switch freely. A casual player can drift towards whatever job feels comfortable.

## Jobs

Several jobs run at once, spread around the board and linked to each other, so splitting up pays off but no one is stuck.

| Job | What it is |
|---|---|
| **Gathering** | Bring back what orders need: fish at the pond, harvest spores in the danger zone, and chop trees in the woods for logs (for firewood and recipes; boxes cost no wood). |
| **Packing** | Make a box at the table, put what the order needs in it and seal it, at the table or out where the items are. A calm, low-skill home-base job. |
| **Delivering** | Get a packed box to a customer who ordered what's in it. The core fun. |
| **Passing** | Throw a package to a teammate, so someone at the post office can feed someone out on the street. The most co-op verb. Not built yet. |
| **Fighting** | Whack beetles in the danger zone to get at the spores and what they drop. They fight back, and elves have three hearts for the whole day. A risk you choose, not one that follows you home. |
| **Defending** | Stop the raider (the thief) stealing boxes from the post office counter. |
| **Tidying** | Pick up dropped or stolen packages, clear a blocked path. |
| **Mischief** | Bonk bystanders for laughs. Off for now: there are none on the map. |

The chain **gather → pack → deliver → build** is this game's version of *PlateUp!*'s order → cook → serve → clean. Building isn't in yet (see [the plan ahead](../project/roadmap.md#the-plan-ahead)).

The jobs don't divide themselves: everyone ends up doing the same thing unless something pulls a player elsewhere. The map does that by giving each job its own place, and the raider gives one player a reason to stay near the post office while another gathers or delivers.

## Controls

*PlateUp!*-small, so anyone can play:

- **Stick:** move.
- **Two buttons** (the most there will be): **Grab** is for hands (pick up, put down, put in, give) and **Use** is for work and getting rid of things (whack, chop, gather, pack, throw). See the [crates spec](../project/specs/crates.md).

## Moving around

- **On foot by default.** Elves walk at an easy pace, and **carrying a package slows them right down**. Getting packages out is the work, and a chase is a choice: the carrier has to let go of what they're holding to whack a thief, or throw it at them.
- **Slow on purpose.** It makes the small board feel bigger, leaves room for upgrades (carrying faster, carrying more) and gives vehicles a reason to exist.
- **Bumping:** elves are blocked by buildings, the board's edge and each other, and slide along walls. They don't push the locals around.

## Delivering

### Delivery tiers

Each home asks "how much time can I spend here, and how much risk will I take?" The tiers are about **time and money, not technical skill**.

| Delivery | How | Time | Reward |
|---|---|---|---|
| **Hand it over** | Walk up to the customer and press the button | Slower: you walk all the way | The most |
| **Leave it** | Throw it at the customer, or throw it or set it down near them | Faster | A little less |
| **Wrong item** | A box they didn't order | | Nothing: they shake their head, and it lies there to be picked up again |

- **Handing over is one press.** It was a hold with a greeting until the 2026-12-23 playtest, where the wait added nothing. The walk is its only cost now.
- **The throw is the hasty choice.** It always counts if it lands by the right customer, but it pays less.
- **The mailbox (parked):** a quick walk-up hold worth the same as a throw. The code is still there, but the homes on the map have no mailboxes.
- **Catching (parked):** customers don't catch throws for now, so a throw that hits them drops at their feet and counts as one that lands near them.
- A served customer rises away on a **Hollow Post balloon** (see [World and Story](world-and-story.md#delivery-balloons)), so a delivery reads at a glance.

### Orders

Customers order an **item**, not a particular package: a box of the right item goes to anyone who ordered it. What each customer wants shows in their own speech bubble at their home. NEXT tickets in the corner of the screen show only the coming orders, so players can gather and pack ahead.

Some orders are recipes: two ingredients packed into one box, for more pay. Planned: recipes with three, and a fancy box that pays more but breaks if it's dropped (see [the roadmap](../project/roadmap.md#4-recipes-and-box-types)).

### Throwing

Aiming is about **who and where**, not whether you can hit them.

- **A throw goes straight ahead**, a short way, and is graded where it lands. You aim by facing.
- **No aim help** on that throw. An aim assist was tried and removed: it took away control, and throwing straight felt better. Hold to lob, a copter part, is the exception: you hold the button and steer a marker, which sticks to customers and crates.
- **Bonking:** a throw that hits anyone else bonks them, with a funny ragdoll reaction. Bystanders are for mischief (none on the map for now); troublemakers get hurt or knocked over. A thrown item, package or empty box is always a way to hit an enemy; a box with something in it is tipped out instead.
- **Passing** to a teammate (they catch it) is planned, not built.

## A day

Partly built: the board plays a run of five days, with a 3-2-1 countdown standing in for the morning prep until there is something to prepare (see [mechanics.md](../built/mechanics.md#the-day-on-the-board)).

1. **Morning prep (untimed).** Look over the orders, get set. The day starts when everyone's ready. A calm moment, good for casual players.
2. **The day.** A 5-minute clock, with customers coming out in waves. Between waves there's time to gather and pack for the next one. The bell rings early once every customer is served. If the clock runs out first, the run is over.
3. **Evening.** The [newspaper](newspaper.md) (headline, tomorrow's forecast), then the between-day choices (see [progression.md](progression.md)).

### A customer's life

- **Before they come out:** their order shows as a NEXT ticket.
- **Waiting:** they come out and stand a step from their door, with what they want in a **speech bubble**. They wait until they're served, or until their patience runs out and they go home.
- **Served:** by one of the delivery tiers, and away on a balloon.

An idea to try later is in [ideas.md](../project/ideas.md): customers waiting indoors and coming out to collect, so how you deliver decides how long a package sits exposed to the thief.

### Ramping up

- **Within a day:** the waves, with a breather between them.
- **Across days:** more customers, later harder orders and more danger, a new home or path.
- **New troublemakers arrive one at a time, announced in the newspaper** ("Thief spotted on Mossy Lane!"). Players learn one threat before facing the next.
- **Player count:** more players means more customers; solo means fewer.

## Pressures and losing

> **Changing:** this section is how it works now. The new direction is a deadline for the whole run, not a loss for each unserved customer (see [the race](vision.md#the-race)). It's still to be tested.

| Pressure | How it shows |
|---|---|
| **Time** | The day's clock: the day's minimum has to be served before it runs out |
| **Stock** | Only what the team has gathered can be packed, and it starts fresh each day |
| **Packages** | Slow to carry, and the raider is after them |
| **Hearts** | Beetles take them, and they only come back the next day. At none, an elf drops its load and is out for a few seconds, then comes back at the post office with one |

**Losing is gentle: a day that can't reach its minimum is the only way to lose.** There are no strikes, and no single mistake ends a run. A stolen or eaten box costs the work of making it again, and its customer keeps waiting. Each day has a minimum number of customers to serve. If fewer were served when the clock runs out, the run ends and the next one starts on Monday. Serving more earns stars, which pay a bonus.

## The neighbourhood

The neighbourhood is small and **fits on one screen**. If it ever outgrows the fixed view, a shared camera that moves and keeps every player in the picture is allowed; split screen isn't.

It's split into **zones, each with its own job**, so players spread out and every trip is a choice:

| Zone | What it's for |
|---|---|
| **Town** | The homes and their customers. Safe from beetles |
| **Woods** | Chopping trees for logs. Safe |
| **Danger zone** | Spores, guarded by beetles, behind a creek with two bridges |
| **Pond** | Fishing. Safe |
| **Post office** | Packing, at the back against the forest between the woods and the danger zone, so every trip is short and everything passes through it |

- **A diorama, not to scale**, like *Animal Crossing*, *Untitled Goose Game* or *Overcooked*'s outdoor levels. Shrink buildings and distances, not characters: homes are one to two times a character's height. The forest helps: mushroom houses, hollow stumps, burrows under roots, a teapot cottage.
- **The post office** is an open stand with no walls, the landmark everyone orbits: bins that fill from what you set down, throw or tip out there, a packing table and a counter where packed boxes wait. It stays small.
- **Homes are open cottages** round a square: no fences, gates or mailboxes. Only the fronts matter. Backs and roofs can be squat.
- **Trees around the edge** frame the board and hide where the world stops. The raider and new beetles come out of them.
- **No empty space:** every bit of ground is a path, a place to stand or decoration at the edge.
- **Three homes** for now, each with a household of one to three people, with room for more to be added through a run.

### It changes through the run

- **Busier, not bigger.** Each day may add a home, a shortcut, a gate to a side lane or a new troublemaker, so the map stays readable on one TV.
- **Customers come from the same homes all run.**
- **The whole run comes from its seed**, so the newspaper can forecast tomorrow's changes honestly, and bugs can be reproduced. Every random roll uses a seeded generator.
- **Better vehicles unlock new neighbourhoods across runs**, not a bigger map (see [progression.md](progression.md)).

## On foot and vehicles

Vehicles are **shared objects in the world**, like *PlateUp!*'s appliances, not something a player owns. None are in the game: an early handcart was built and removed, and vehicles come back with progression across runs.

- **Shared:** if a teammate has the bike, you walk or grab the handcart. Walking is always a fallback.
- **The handcart is a mobile depot, not a ride.** Push it to a busy corner, park it, take packages from it. While pushing, your hands are full. "Park here or push on?" is a simple decision. It's the first answer to carrying being slow.
- **Physical comedy:** the handcart wobbles, tips on bumps and spills packages; a teammate pushes it into a hedge.
- **What vehicles are for:** carrying more, tricky terrain (mud, a creek, a narrow bridge that's slow or impossible on foot) and their own perks, more than raw speed.
- **The vehicle ladder:** handcart → small bike or cart → ... → the copter. Each step carries more, handles more terrain or brings a perk. This keeps the copter as the dream and the long-term goal.
- **Unlocking:** meta progression unlocks a vehicle as an option; during a run you choose whether to buy it.

## Camera

A **fixed high three-quarter view that shows the whole board**, like *PlateUp!*. Always readable, and no one loses a teammate. A zoom-to-fit camera that followed the elves was tried on the TV and felt odd, so the whole-board view won. It only eases out a little when an elf nears the edge of the picture. It stays as long as the board fits; past that, see [the neighbourhood](#the-neighbourhood).

## Readability and intimacy

**Characters read big, even if they aren't:**

- Big heads and caps; faces and hats are what read from a couch.
- Clear player markers: a coloured ring under each elf and a hat colour per player.
- Big UI floating over characters: speech bubbles showing what waiting customers want, and the money a delivery paid. No popup words: they were clutter.
- **Tilt-shift blur** (a toggle) sells the miniature look.
- **Faces must show from above.** The mushroom folk's big caps hide their faces from the three-quarter camera. Ideas to try: hats pushed back or floating above the head like a halo, faces tilted up towards the camera, big eyes and brows, emotes above heads (anger puffs, hearts, "!"), and bigger body acting (hopping when happy, stomping when angry, a spin when bonked).

**Intimacy through moments, not camera distance:**

- Handing a package over is face to face: the customer turns to you and takes it.
- A bonk gets a big reaction and a flying hat; later a brief freeze and a small camera push.
- Characters look at you as you pass and wave when you come near.

## Open questions

- How long a day and a run are.
- What there is to build and buy between days.
- Whether the zones and the raider really divide the work as the game gets busier, or need help from passing.
- Which other things around the neighbourhood are bonkable, and what bonking them does.
- Faces from above: which head and hat shapes read on the TV.
