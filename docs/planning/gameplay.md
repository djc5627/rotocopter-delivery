# Gameplay

## Run loop

One run is one **week** of deliveries, about 20 minutes total.

- **Monday–Saturday:** one route per day (~2.5 minutes, roughly 8–12 homes).
- **Sunday:** a longer finale route and the boss (the Postmaster, in the first ending).
- **Between days:** the newspaper (~10 seconds) and the in-run shop.

```mermaid
flowchart LR
    Hub[Hub] --> Start[Start run at the Hollow Post]
    Start --> Route[Route: Mon–Sat]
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

- **Constant forward momentum.** The player can speed up or brake but cannot stop to aim.
- **Free steering within the path's width.** The edges are natural barriers (trees, fences, hedges), never invisible walls.
- **Branches at intersections** are real choices (shortcut vs. more customers).
- **Turning around** is possible but slow and costly. Faster U-turns are an upgrade.
- **Time pressure is what keeps it from being trivial**, not limited controls.

**Implementation note:** each chunk has a `Path3D` down its center. The bike tracks its progress along the path (forward speed) and its sideways offset from it (steering), limited to the path's width. Loosening or tightening those limits tunes the feel without rebuilding anything.

### Vehicle progression

- **Start:** the elf's wheel cart (grounded, corridor movement).
- **Later:** copter parts add hover, then real flight and a vertical layer (treehouses, cliffs, rooftops). See [progression.md](progression.md).

## Throwing: charge and release

- **Hold the left or right button** to charge a throw on that side. A landing marker slides outward as you charge.
- **Release when the marker is on the target.** Homes sit at different distances, so every home needs a different charge.
- **Lead the target:** the cart's forward speed carries the package, so release slightly early.
- Throws come from the contraption's launchers / satchels (exact visuals to be decided).

### Delivery quality tiers

| Tier | Where it landed | Result |
|---|---|---|
| **Perfect** | Mailbox / tube / target | Big tip, combo continues |
| **Good** | Porch / doorstep | Normal tip |
| **Sloppy** | Lawn | No tip, combo broken |
| **Miss** | Nowhere useful | Customer lost; may break something |

- **Combo meter:** chains of Perfects raise tips, with a rising sound on each step.
- **Packages can also be thrown at enemies** (knock down thieves, shake off enforcers). Every one thrown that way is one less for deliveries.

**Implementation note:** when charging, compute the arc with simple projectile math (starting velocity from charge plus cart speed), raycast down from the end of the arc to place the marker, and launch the package along the same math so the marker is always accurate.

## Camera

- Based on the *Paperboy 64* angle and the endless runner's behind-the-character view: **raised and tilted down** so homes on both sides are visible.
- **Wide field of view.**
- **Looks ahead** of the cart so upcoming homes and hazards are visible early.
- **Dynamic framing:** pulls back at speed and at intersections, and shifts slightly toward the side you're charging a throw on.

## The three pressures

Every route is shaped by three pressures. Perks ease one; curses trade one for another.

| Pressure | Basic rule (first version) |
|---|---|
| **Time** | A morning bell ends the route; homes not reached count as missed |
| **Packages** | Limited supply (~1.3× the number of homes) plus a few bundles on the route |
| **Customers** | A missed delivery loses that customer; dropping below a minimum gets you fired (run over) |

Later additions, only if playtesting calls for them: damage warnings before a customer cancels, win-backs from Perfect streaks, Sunday second chances, a minimum customer count that rises through the week.

## Crashes and forgiveness

- **No health bar.** A crash is a goofy 1–2 second tumble, then you're riding again.
- A crash costs time and may spill a package or two you can grab back.
- **Missing one home is a small loss**, thanks to a starting cushion of customers.
- **Early days are generous;** pressure builds through the week.
- **Comic crashes** make failure funny instead of frustrating.

## Controls

- Designed gamepad-first; keyboard must also work.
- Core inputs: steer, accelerate, brake, throw left (hold/release), throw right (hold/release). Movement perks may add hop, drift, etc.
