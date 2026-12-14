# Rotocopter Delivery — Docs

> **The game has pivoted to couch co-op.** The pitch, pillars and design docs below describe the earlier solo cart game. For the current direction, see the [couch co-op redesign](project/couch-coop-redesign.md); for how the game works today, see [mechanics](built/mechanics.md).

> **Working title.** Leading name candidate: *The Hollow Post*. See [decisions.md](project/decisions.md) for other options.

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

### Design: what the game is meant to be

Changes when the design changes.

| File | What's in it |
|---|---|
| [vision.md](design/vision.md) | Tone, inspirations, art direction, pillars in detail |
| [gameplay.md](design/gameplay.md) | Run loop, movement, throwing and hit tiers, camera, the three pressures, crashes |
| [progression.md](design/progression.md) | In-run perks, long-term unlocks, copter parts, Drifters, endings |
| [world-and-story.md](design/world-and-story.md) | The elf, elf culture, the Hollow Post, the Old Clock, Drifters, customers |
| [cast.md](design/cast.md) | Customers, bystanders, troublemakers, obstacles, chain reactions, ragdolls, starter set |
| [routes.md](design/routes.md) | Chunk-based procedural routes, sockets, tags, seeds, weekly changes |
| [newspaper.md](design/newspaper.md) | The between-days newspaper and final edition |
| [hub.md](design/hub.md) | Hub plans across versions |

### Project: living documents that track the work

Updated as the game is made.

| File | What's in it |
|---|---|
| [couch-coop-redesign.md](project/couch-coop-redesign.md) | The current direction: couch co-op on one screen |
| [roadmap.md](project/roadmap.md) | The three versions and what "fun" should feel like |
| [decisions.md](project/decisions.md) | Decision log and open questions |
| [playtests.md](project/playtests.md) | What playtesting showed, to act on or already acted on |
| [ideas.md](project/ideas.md) | Ideas for later: game ideas, parked follow-ups, dev tooling |
| [specs/](project/specs/) | One spec per feature, written with `/spec` before building it |
| [ai-tooling.md](project/ai-tooling.md) | The Claude Code agents, skills and settings: what each is for, how to use it, notes |

### Built: how the game works today

| File | What's in it |
|---|---|
| [mechanics.md](built/mechanics.md) | The mechanics in the game now, with their current numbers |

Diagrams use [Mermaid](https://mermaid.js.org/) and display in VS Code (with a Mermaid preview extension), GitHub and Obsidian.
