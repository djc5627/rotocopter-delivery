# Procedural Routes

Routes are built at runtime by stitching together hand-made **chunks** (forest path sections).

## Chunks

- Each chunk is its own Godot scene: a section of forest path with trees and natural barriers on the edges.
- Examples: straight path, intersection / fork, hill, ramp clearing, mushroom village, bridge.
- **Each chunk contains:**
  - An `Entry` and an `Exit` `Marker3D` (sockets).
  - A `Path3D` down the center of the path (for movement).
  - **Home slots:** markers where homes get placed.
  - **Hazard slots:** markers where hazards can spawn.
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
5. Fill home slots with home scenes; choose which homes are customers.
6. Fill hazard slots according to difficulty.

## Recipes

Each day has a recipe: a start chunk, **4–6 middle chunks** with difficulty rising through the week, and an end chunk. Sunday gets a longer recipe and the boss.

## Seeds

- Use `RandomNumberGenerator` with a seed for every run.
- Makes bugs reproducible, and allows daily challenge seeds later.

## The neighborhood changes through the week

- **Generate the neighborhood once per run**, then change it a little each day: new hazards, detours, an extra chunk.
- **Customers stay the same all week**, so losing a customer on Tuesday is felt for the rest of the run.
- Because the whole week is generated up front from the seed, the newspaper can **forecast** tomorrow's changes accurately.

## Chunk-making rules (to define early)

- A template chunk scene to copy from.
- Fixed path width and socket positions/orientation so every chunk snaps together correctly.
- Fog at the end of the visible path hides chunks loading in.

## Debug tools (build early)

- Enter a seed, skip to any day, grant any perk, toggle hazards.
