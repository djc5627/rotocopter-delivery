# Gameplay

The core is **ride, dodge, bonk.** You ride down a forest road, dodge obstacles and troublemakers, and deliver packages by bonking customers with them. The challenge is choosing who to hit, when, and what to save packages for, not lining up a precise throw.

## Run loop

One run is about **20 minutes**: roughly **4 routes of ~5 minutes**, with the newspaper and the in-run shop between them. The last route is the Sunday finale with the boss (the Postmaster, in the first ending).

The run keeps the "work week" framing, but which days the routes fall on is still open (see [decisions.md](decisions.md)). The diagram assumes the last stretch of the week.

```mermaid
flowchart LR
    Hub[Hub] --> Start[Start run at the Hollow Post]
    Start --> Route[Route: ~5 min]
    Route --> Paper[Evening newspaper]
    Paper --> Shop[In-run shop]
    Shop --> Check{Sunday next?}
    Check -- No --> Route
    Check -- Yes --> Sunday[Sunday route + Postmaster]
    Sunday --> Results[Final edition + results]
    Route -- Fired --> Results
    Results --> Hub
```

## Movement: the hybrid corridor

Not fully on rails, not free roam.

- **Constant forward momentum.** The player can speed up or brake but cannot stop.
- **Free steering within the path's width.** The edges are natural barriers (trees, fences, hedges), never invisible walls.
- **Branches at intersections** are real choices (shortcut vs. more customers).
- **Turning around** is possible but slow and costly. Faster U-turns are an upgrade.
- **Time pressure is what keeps it from being trivial**, not limited controls.

**Implementation note:** each chunk has a `Path3D` down its center. The cart tracks its progress along the path (forward speed) and its sideways offset from it (steering), limited to the path's width. Loosening or tightening those limits tunes the feel without rebuilding anything.

### Vehicle progression

- **Start:** the elf's wheel cart (grounded, corridor movement).
- **Later:** copter parts add hover, then real flight and a vertical layer (treehouses, cliffs, rooftops). See [progression.md](progression.md).

## Throwing

**Aiming is forgiving.** It should be precise enough to allow choices, but never where the challenge comes from. Characters have generous hitboxes, and a near miss on a customer still counts (see the tiers below).

### Current aiming (being tested against moving targets)

- **Hold the left or right button** to charge a throw on that side. Charge sets distance.
- **Being tested: the drift is the aim.** The throw fires straight out of the cart body's side, so it swings forward as the drift winds up (aim gain and a fixed mount angle tune it). The earlier mode, where the stick sets the aim directly, is kept behind a toggle for comparison.
- **Holding a throw drifts the cart:** it slows down and winds up a slide away from the throw side only. The stick sets how fast the drift builds: centred builds slowly, pushed away builds fast, pushed toward the throw fights it back slowly, a little past straight. Releasing the throw ends it. At the road edge it keeps its angle and scrapes along. Pressing the other throw button mid-charge switches sides (keeping the charge): the drift quickly unwinds to straight, then builds the other way, so a throw never has to be committed to. After release the cart eases back to straight. A throw doubles as a drift. Brake is kept for now; it may go once drifting is tested.
- An **aim arrow** shows the throw's direction and a **ring** shows where it lands.
- The package keeps the cart's forward speed.

### Fallback: target locking

If hitting moving characters with the current aiming feels fiddly, try target locking instead:

- The game finds characters in range on each side and **highlights one per side** (an outline on the character, no ground ring).
- Pressing left or right **throws at that side's highlighted target**; the throw works out its own distance and lead.
- Steering while holding the button **switches between nearby targets**.
- With no target, it throws a sensible default distance.

### Hit tiers

| Tier | What happened | Result |
|---|---|---|
| **Bonk** | Direct hit on the right customer: they catch it and float off on its balloon | Big tip, combo continues |
| **Close enough** | Landed within about 2 m; they pick it up grumbling, then float off | Small tip, combo broken |
| **Mailbox** | Into the mailbox of a customer who isn't outside (fallback) | Small tip, combo continues |
| **Miss** | Nowhere near | Package lands loose; the customer keeps waiting |

- **Combo:** a streak of Bonks raises tips, with a rising sound on each step.
- **Mischief:** bonking a bystander scores mischief points (and a laugh), but costs a package. Knocking them over with the cart scores half as much and costs speed instead. Hitting someone who's already down scores nothing.
- **Bystanders look different from customers:** customers wear the red spotted mushroom cap; bystanders wear other hats (gnome, beret, top hat, acorn) in other colours, on normal, tall or round bodies.
- **Troublemakers:** bonking them stops them, also at the cost of a package. See [cast.md](cast.md).

**Implementation note:** throws use simple projectile math (starting velocity from charge plus cart speed). The package flies along the same math the aim display uses, so the display is always accurate.

## Camera

- Based on the *Paperboy 64* angle and the endless runner's behind-the-character view: **raised and tilted down** so both sides of the road are visible.
- **Wide field of view.**
- **Looks ahead** of the cart so upcoming characters and obstacles are visible early.
- **Dynamic framing:** pulls back at speed and at intersections, and shifts slightly toward the side you're charging a throw on.
- **Trees must not hide targets:** keep trees back from where characters stand, and keep the camera high enough to see over them.

## The three pressures

Every route is shaped by three pressures. Perks ease one; curses trade one for another.

| Pressure | Basic rule (first version) |
|---|---|
| **Time** | The route loops until a bell ends the shift; customers still waiting then are missed |
| **Packages** | Limited supply (more than the number of customers, so there's room for some mischief) plus a few bundles on the route |
| **Customers** | Delivering fewer than a minimum by the bell gets you fired (run over) |

**Time, as built:** a shift lasts 60 seconds, counted down on a clock at the top of the screen that turns red and pulses in the last 10. There's no finish line: the road loops, fading to dark just before its end and back in on the start with a "Lap 2" banner, so a customer you rode past gets another chance next lap. Served customers stay served. When the bell rings ("DING!") the cart rolls to a stop and throwing stops.

**Packages, as built:** the cart starts with 8 (shown at the top of the screen). Each throw uses one. With none left you can still hold a throw to drift, but letting go throws nothing. A package that lands loose can be picked back up by riding over it before it vanishes; one a customer or mailbox took can't. Bundles of 3 sit on the road, placed so getting them means a detour or a dodge. They come back each lap.

**Customers, as built:** at the bell, every customer still waiting (people and mailboxes with the flag up) counts as missed; the people stop waving and complain. Deliveries to people (caught or close enough) and into mailboxes count towards the shift's minimum, 4 on the test route. Fall short and the results say "Fired!"; otherwise "Shift over!".

**Results screen, as built:** delivered (and how many direct), mailboxes, mischief, best combo, packages left, missed, the minimum needed and laps ridden, with a big "Ride again" button (or either throw button).

Later additions, only if playtesting calls for them: warnings before a customer gives up, win-backs from Bonk streaks, Sunday second chances, a minimum customer count that rises through the run.

## Crashes and forgiveness

- **No health bar.** A crash is a goofy 1–2 second tumble, then you're riding again.
- A crash costs time and may spill a package or two you can grab back.
- **Missing one customer is a small loss**, thanks to a starting cushion of customers.
- **Early routes are generous;** pressure builds through the run.
- **Comic crashes** make failure funny instead of frustrating.

## Controls

- Designed gamepad-first; keyboard must also work.
- Core inputs: steer, accelerate, brake, throw left (hold/release), throw right (hold/release). Movement perks may add hop, drift, etc.
- Playtesting suggests the cart may not need an accelerate input at all (see the playtest notes in [roadmap.md](roadmap.md)).
