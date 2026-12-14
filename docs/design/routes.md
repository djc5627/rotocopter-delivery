# Procedural Routes

> **Written before the couch co-op pivot.** This describes the earlier solo cart game. For the current direction, see the [couch co-op redesign](../project/couch-coop-redesign.md); for how the game works today, see [mechanics](../built/mechanics.md). The road and its chunks are gone from the new design, so this is kept for reference only.

Routes are built at runtime by stitching together hand-made **chunks** (forest path sections).

## Chunks

- Each chunk is its own Godot scene: a section of forest path with trees and natural barriers on the edges.
- Examples: straight path, intersection / fork, hill, ramp clearing, mushroom village, bridge.
- **Each chunk contains:**
  - An `Entry` and an `Exit` `Marker3D` (sockets).
  - A `Path3D` down the center of the path (for movement).
  - **Home slots:** markers where homes get placed. Customers live in them and come out to the road.
  - **Character slots:** markers and small areas where bystanders, troublemakers and obstacles spawn and go about their routines.
- **Exported tags on the chunk's root:** type (straight, intersection, ramp…), difficulty (1–5), area (forest, mushroom marsh, corrupted…), ground/air zones (for copter later).

## Stitching

```mermaid
flowchart LR
    A["Start chunk<br/>Exit ●"] -->|align next Entry to Exit| B["● Entry<br/>Middle chunk<br/>Exit ●"]
    B --> C["● Entry<br/>Middle chunk<br/>Exit ●"]
    C --> D["● Entry<br/>End chunk"]
```

1. Place the start chunk.
2. Pick the next chunk according to the day's recipe.
3. Line up its `Entry` with the previous chunk's `Exit`.
4. Repeat until the end chunk.
5. Fill home slots with home scenes; choose which homes have customers.
6. Fill character slots according to difficulty.

## Recipes

Each route has a recipe: a start chunk, enough middle chunks for **about 5 minutes of riding**, with difficulty rising through the run, and an end chunk. Sunday gets a longer recipe and the boss.

The number of chunks depends on chunk length and cart speed. The 100 m test chunk takes about 17 seconds at cruise speed, so a 5-minute route would need around 15–18 chunks that size, or fewer, longer ones. Settle this once the cart speed is tuned.

## Seeds

- Use `RandomNumberGenerator` with a seed for every run.
- Makes bugs reproducible, and allows daily challenge seeds later.

## The neighborhood changes through the run

- **Generate the neighborhood once per run**, then change it a little each day: new hazards, detours, an extra chunk.
- **Customers stay the same all run**, so losing a customer early is felt for the rest of the run.
- Because the whole run is generated up front from the seed, the newspaper can **forecast** tomorrow's changes accurately.

## Chunk-making rules (to define early)

- A template chunk scene to copy from.
- Fixed path width and socket positions/orientation so every chunk snaps together correctly.
- Fog at the end of the visible path hides chunks loading in.

## Debug tools (build early)

- Enter a seed, skip to any route, grant any perk, toggle characters.
