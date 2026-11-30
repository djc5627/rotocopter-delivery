# Rotocopter Delivery — Planning Docs

> **Working title.** Leading name candidate: *The Hollow Post*. See [decisions.md](decisions.md) for other options.

## The pitch

A 3D roguelike delivery game inspired by *Paperboy 64*. You play an elf, assigned to be a courier against his wishes, who rides a rickety wheel cart through a goofy, slightly eerie forest delivering packages for **The Hollow Post**. Every run he saves toward his real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D)
- **Scope:** solo hobby project
- **Run length:** ~20 minutes (about 4 routes of ~5 min + quick shop stops)
- **Tone:** goofy with an eerie edge
- **Art:** bright, flat-shaded low-poly with drawn 2D faces on 3D bodies

## Design pillars

1. **Speed with control.** Riding feels fast and a little wild, but every mistake is the player's fault.
2. **Every throw is a choice, every hit is a punchline.** Aiming is forgiving; the challenge is who to bonk, when, and what to save packages for. Every hit gets a funny ragdoll reaction.
3. **Forgiving moments, punishing patterns.** One crash costs a little; only repeated sloppiness ends a run.
4. **Dream, progression and mystery are the same thing.** Building the copter advances the player, the story and the gameplay at once.

## Documents

| File | What's in it |
|---|---|
| [vision.md](vision.md) | Tone, inspirations, art direction, pillars in detail |
| [gameplay.md](gameplay.md) | Run loop, movement, throwing and hit tiers, camera, the three pressures, crashes |
| [progression.md](progression.md) | In-run perks, long-term unlocks, copter parts, Drifters, endings |
| [world-and-story.md](world-and-story.md) | The elf, elf culture, the Hollow Post, the Old Clock, Drifters, customers |
| [cast.md](cast.md) | Customers, bystanders, troublemakers, obstacles, chain reactions, ragdolls, starter set |
| [routes.md](routes.md) | Chunk-based procedural routes, sockets, tags, seeds, weekly changes |
| [newspaper.md](newspaper.md) | The between-days newspaper and final edition |
| [hub.md](hub.md) | Hub plans across versions |
| [roadmap.md](roadmap.md) | The three versions, fun criteria, "later" list |
| [decisions.md](decisions.md) | Decision log and open questions |
| [tooling-ideas.md](tooling-ideas.md) | Shelved dev tools: live tuning, tuning panel, MIDI knob controller |

Diagrams use [Mermaid](https://mermaid.js.org/) and display in VS Code (with a Mermaid preview extension), GitHub and Obsidian.
