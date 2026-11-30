# Rotocopter Delivery

> Working title. Leading candidate: *The Hollow Post*.

A 3D roguelike delivery game inspired by *Paperboy 64*. You play an elf who was assigned to be a courier against his wishes. He rides a rickety wheel cart through a goofy, slightly eerie forest, delivering packages for **The Hollow Post**. Every run he saves toward his real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D, Forward+, Jolt Physics)
- **Run length:** about 20 minutes: about 4 routes of ~5 minutes, ending with a Sunday finale and boss
- **Tone:** goofy with an eerie edge
- **Art:** bright, flat-shaded low-poly, with drawn 2D faces on 3D bodies
- **Scope:** solo hobby project

## Core gameplay

- **Hybrid corridor riding:** the cart always moves forward. You can speed up, brake and steer freely within the path, and choose a branch at each fork.
- **Ride, dodge, bonk:** deliver packages by bonking customers with them, dodge obstacles, and stop troublemakers. Bystanders are fair game for a little mischief. Every hit gets a cheeky ragdoll tumble.
- **Forgiving throws** to either side. The challenge is choosing who to hit and what to save packages for, not precise aim.
- **Three pressures:** time (the morning bell), a limited package supply, and customers. Too many missed deliveries and you're fired.
- **Forgiving crashes:** there's no health bar, just short comic tumbles. One crash costs a little; only repeated sloppiness ends a run.
- **Procedural routes** stitched together from hand-made chunks. Each run is generated from a seed, and the neighborhood changes a little each day.
- **Progression:** tips buy perks during a run. A separate long-term currency, rescued Drifters and copter parts carry over between runs, and building the copter leads to the true ending.

## Design pillars

1. **Speed with control:** riding is fast and a little wild, but every mistake is the player's fault.
2. **Every throw is a choice, every hit is a punchline:** aiming is forgiving; the challenge is who to bonk and when.
3. **Forgiving moments, punishing patterns.**
4. **Dream, progression and mystery are the same thing:** building the copter moves the player, the story and the gameplay forward at once.

## Status

In development. The first milestone (**Version 1: "One good route"**) is a single playable route to find out whether riding, dodging and bonking characters is fun. Cart movement and throwing are in. See the [roadmap](docs/planning/roadmap.md).

## Design docs

All planning lives in [docs/planning/](docs/planning/README.md):

| Doc | Covers |
|---|---|
| [vision.md](docs/planning/vision.md) | Tone, inspirations, art direction |
| [gameplay.md](docs/planning/gameplay.md) | Run loop, movement, throwing, camera, pressures |
| [progression.md](docs/planning/progression.md) | Perks, unlocks, copter parts, endings |
| [world-and-story.md](docs/planning/world-and-story.md) | Characters, the Hollow Post, the Old Clock |
| [cast.md](docs/planning/cast.md) | Customers, troublemakers, obstacles, ragdolls |
| [routes.md](docs/planning/routes.md) | Chunk-based procedural routes |
| [newspaper.md](docs/planning/newspaper.md) | The between-days newspaper |
| [hub.md](docs/planning/hub.md) | Hub plans by version |
| [roadmap.md](docs/planning/roadmap.md) | Versions and milestones |
| [decisions.md](docs/planning/decisions.md) | Decision log and open questions |

## Running the project

Open `project.godot` in Godot 4.7 or later.
