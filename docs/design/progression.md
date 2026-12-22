# Progression

Two layers with **separate currencies**, so in-run power and long-term power never blur together.

```mermaid
flowchart TB
    subgraph Run["During a run (lost when the run ends)"]
        Money[Money] --> Build[Blueprints, tools, stations]
    end
    subgraph Meta["Across runs (kept forever)"]
        Rep[Long-term currency] --> Unlocks[Copter parts, vehicles, neighbourhoods, perk unlocks, shop stock]
        Drifters[Rescued Drifters] --> Unlocks
    end
    Run -- "end of every run, even failed ones" --> Rep
```

## In-run progression

- **Currency:** money, earned only from deliveries (more for a hand-over). It carries through the week. There's nothing to spend it on yet.
- **Spent at:** the evening, between days (planned, see [building and the shop](../project/roadmap.md#6-building-and-the-shop)). What matters is a good sense of progression and interesting choices.
- **Lost** when the run ends.

### Between-day choices

The plan is **building and a shop**, rather than perks and equipment as a system of their own:

- **Buy blueprints with money, build them with materials.** Building is a delivery: a box of materials taken to the site (three wood for a bridge).
- **Things that make jobs easier:** more counter space, a second table, a bigger crate, better tools.
- **Light automation:** machines you load and leave, like a sawmill that turns logs into boxes over time.
- **Ideas:** a shortcut or a smoother path, traps to keep thieves off the counter, a bell that warns when one comes, a package chute at a far corner.

### Perk ideas

Ideas the shop could draw on:

- **Carrying:** walk faster while carrying, carry two packages, drop and grab quicker.
- **Delivering:** a quicker hand-over, a tip for every hand-over in a row.
- **Packages:** heavy (knock characters flat and plough through a line), bouncy (hit a second character), crates (splash a group).
- **Defence:** a longer whack, a whack that recharges faster (never faster than a beetle gets over a hit), thieves that wait longer before coming, a thrown package that knocks a thief out cold.
- **Curses / trade-offs:** more customers for double pay; a vehicle that's fast but spills packages.

**Design rule:** every upgrade opens a new option *and* adds tension (a bigger counter holds more, but gives thieves more to steal).

## Long-term progression

- **Currency:** earned at the end of every run, scaled by how far you got.
- **Spent at:** the underground shop in the hub (from version 3).
- **Mostly unlocks and sidegrades**, not big stat boosts, so runs don't become trivial. Small boosts are fine (a slightly bigger starting handcart).

### What carries over

- **Copter parts** (the backbone): wheel cart → rotor (short hover) → engine (real flight) → seat/controls, etc. Aim for **4–5 parts**. Each is a major milestone, visible in the hub as the copter takes shape, and the copter is the top of the vehicle ladder.
- **Vehicles** (see [gameplay.md](gameplay.md#on-foot-and-vehicles)): handcart → small bike or cart → ... → the copter. Meta unlocks a vehicle as an option; a run decides whether to buy it. Some are sidegrades (carries a lot but slow, quick but spills).
- **New neighbourhoods:** better vehicles open new neighbourhoods across runs (a creek, a hill, a marsh), not a bigger map.
- **Starting unlocks:** once unlocked permanently, choose to start runs with a perk or a piece of equipment.
- **New perks and packages added to the pool.**

### Drifters

Elves who broke from their assigned jobs. See [world-and-story.md](world-and-story.md).

- Found **hiding around the neighbourhood.** Helping them (a delivery to their hideout, or getting them past a troublemaker) sends them to the underground.
- Each rescued Drifter **adds items to the underground shop**.
- Each Drifter has **its own condition** for appearing (a certain neighbourhood, a perfect day, a certain vehicle). Newspaper hints point toward ones you haven't found.
- If you skip one, the newspaper may later report they were "reassigned."
- Aim for **8–10 Drifters**.

## Endings

```mermaid
flowchart LR
    Basic[Basic copter] --> Postmaster[Sunday boss: the Postmaster]
    Postmaster --> First[First ending: cure delivered, credits]
    First --> Twist["Next run's headline: 'Reassignments Resume'"]
    All[All Drifters + all copter parts] --> Heart[Fly into the Old Clock's heart]
    Heart --> True[True ending: final delivery cures the Old Clock]
```

- **First ending:** beat the Postmaster and deliver the cure to the Old Clock with a basic copter. It seems to work, until the next run's newspaper reveals the cure only treated the surface.
- **True ending:** with every Drifter rescued and every copter part built, fly deeper into the Old Clock's heart for the real final delivery.

## Progress visibility

- A wall in the hub shows **silhouettes** of every Drifter and copter part, so players always see what's left.
- The newspaper office keeps the **final editions** of past runs.
