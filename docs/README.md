# Rotocopter Delivery — Docs

> **Working title.** Leading name candidate: *The Hollow Post*. See [decisions.md](project/decisions.md) for other options.

## The pitch

**Deliver packages to build a copter and reach the Old Clock before it strikes.**

A couch co-op delivery game for 1–4 players on one shared screen, inspired by *PlateUp!* and *Paperboy*. A small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood for **The Hollow Post**, bonking customers, bystanders and troublemakers with packages along the way. Every run saves toward the hero's real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D)
- **Scope:** solo hobby project
- **Players:** 1–4 on one screen, on a TV or a Steam Deck
- **Runs:** many short days in one neighbourhood, ending with a Sunday finale
- **Tone:** goofy with an eerie edge
- **Art:** a bright, handmade toy diorama with drawn 2D faces on 3D bodies

## Design pillars

1. **Anyone on the couch can play.** One screen, simple controls, nothing that needs fine aiming or sharp eyes.
2. **Every throw is a choice, every hit is a punchline.** The challenge is where to go and what to risk. Every hit gets a funny ragdoll reaction.
3. **Together, without fixed roles.** Everyone has the same verbs; jobs pull players apart.
4. **Forgiving moments, gentle losing.** Customers wait until they're served or go home when their patience runs out; only a day that can't reach its minimum ends a run.
5. **Dream, progression and mystery are the same thing.** Building the copter advances the players, the story and the gameplay at once.

## Documents

### Design: what the game is meant to be

Changes when the design changes.

| File | What's in it |
|---|---|
| [vision.md](design/vision.md) | Tone, inspirations, art direction, pillars in detail |
| [visual-style.md](design/visual-style.md) | How everything should look and how much detail it needs, with pictures to match |
| [gameplay.md](design/gameplay.md) | Who it's for, run loop, players and jobs, controls, delivery tiers, throwing, a day, pressures and losing, the neighbourhood, vehicles, camera, readability |
| [progression.md](design/progression.md) | In-run perks, long-term unlocks, copter parts, Drifters, endings |
| [world-and-story.md](design/world-and-story.md) | The elf, elf culture, the Hollow Post, the Old Clock, Drifters, customers |
| [cast.md](design/cast.md) | Customers, bystanders, troublemakers (the board thief), chain reactions, ragdolls, starter set |
| [newspaper.md](design/newspaper.md) | The between-days newspaper and final edition |
| [hub.md](design/hub.md) | Hub plans across versions |

### Project: living documents that track the work

Updated as the game is made.

| File | What's in it |
|---|---|
| [roadmap.md](project/roadmap.md) | The three versions of the co-op game and what "fun" should feel like |
| [decisions.md](project/decisions.md) | Decision log and open questions |
| [playtests.md](project/playtests.md) | What playtesting showed, to act on or already acted on |
| [ideas.md](project/ideas.md) | Ideas for later: game ideas, parked follow-ups, dev tooling |
| [specs/](project/specs/) | One spec per feature, written with `/spec` before building it |
| [ai-tooling.md](project/ai-tooling.md) | The Claude Code agents, skills and settings: what each is for, how to use it, notes |

### Built: how the game works today

| File | What's in it |
|---|---|
| [mechanics.md](built/mechanics.md) | The mechanics in the game now, with their current numbers |

### Archive: replaced plans

| File | What's in it |
|---|---|
| [archive/](archive/README.md) | The solo cart game's gameplay and procedural routes, and the couch co-op redesign plan, kept as history |

Diagrams use [Mermaid](https://mermaid.js.org/) and display in VS Code (with a Mermaid preview extension), GitHub and Obsidian.
