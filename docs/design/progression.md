# Progression

> **Written before the couch co-op pivot.** This describes the earlier solo cart game. For the current direction, see the [couch co-op redesign](../project/couch-coop-redesign.md); for how the game works today, see [mechanics](../built/mechanics.md). The ideas mostly still fit, but the details assume routes and a solo player; to be adapted once the redesign settles.

Two layers with **separate currencies**, so in-run power and long-term power never blur together.

```mermaid
flowchart TB
    subgraph Run["During a run (lost when the run ends)"]
        Tips[Tips] --> Perks[Perks, packages, movement upgrades]
    end
    subgraph Meta["Across runs (kept forever)"]
        Rep[Long-term currency] --> Unlocks[Copter parts, carts, perk unlocks, shop stock]
        Drifters[Rescued Drifters] --> Unlocks
    end
    Run -- "end of every run, even failed ones" --> Rep
```

## In-run progression

- **Currency:** tips, earned from deliveries (more for Bonks and combos), plus a little for mischief.
- **Spent at:** the in-run shop between days. Pick 1 of 3 offered perks, and optionally buy extras with tips.
- **Lost** when the run ends.

### Perk categories

- **Movement:** Quick U-Turn, Bunny Hop (curbs, lawns, small hazards), Drift Brakes (throw while skidding), Slipstream (speed boost behind other riders), Ramp Rat (tricks refund time), Grind Rails (ride fences for tips), Wide Turns.
- **Packages:** heavy (knock characters flat and plough through a line, take 2 slots), bouncy (hit a second character), crates (splash a group), curving, slightly homing.
- **Aim:** target locking, bigger hitboxes, longer range.
- **Supply / economy:** "a streak of 5 Bonks refunds a package," "bonking a troublemaker refunds a package," "mischief pays double."
- **Curses / trade-offs:** no landing marker but double tips; a risky shortcut that pays more.

**Design rule:** every movement perk opens a new option *and* adds tension (Bunny Hop lets you cut across lawns, but lawns have sprinklers and grumpy bystanders).

## Long-term progression

- **Currency:** earned at the end of every run, scaled by how far you got.
- **Spent at:** the underground shop in the hub (from version 3).
- **Mostly unlocks and sidegrades**, not big stat boosts, so runs don't become trivial. Small boosts are fine (+1 starting package).

### What carries over

- **Copter parts** (the backbone): wheel cart → rotor (short hover) → engine (real flight) → seat/controls, etc. Aim for **4–5 parts**. Each is a major milestone, visible in the hub as the copter takes shape.
- **Carts / vehicles as sidegrades** (e.g., nimble, fast but stiff, good off-path).
- **Starting move unlocks:** once unlocked permanently, choose to start runs with a movement perk.
- **Shortcut access:** some paths only open once you have certain moves or parts.
- **New perks and packages added to the pool.**

### Drifters

Elves who broke from their assigned jobs. See [world-and-story.md](world-and-story.md).

- Found **hiding along routes.** Helping them (a detour or a delivery to their hideout) sends them to the underground.
- Each rescued Drifter **adds items to the underground shop**.
- Each Drifter has **its own condition** for appearing (a certain route, a perfect day, carrying an item). Newspaper hints point toward ones you haven't found.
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
