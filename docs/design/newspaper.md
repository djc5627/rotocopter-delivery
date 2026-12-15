# The Newspaper

The between-days screen. Your deliveries *are* the news. In-world it can be the town crier's scroll, a gossip sheet, or a Hollow Post bulletin (style to be decided).

## Evening edition (after each day)

| Section | Purpose | Example |
|---|---|---|
| **Headline** | Grades your day, in character, with a photo of your best or worst moment | "Courier Delivers to Every Door (and Face)!" / "14 Mushroom Folk Bonked; Courier Calls It 'Service'" |
| **Weather forecast** | Tomorrow's conditions | "Heavy winds Thursday" (packages drift) |
| **Notices** | Tomorrow's changes to the neighbourhood, and new troublemakers | A new home, a detour, "Thief spotted on Mossy Lane!" |
| **Classifieds** | Teases shop items and secrets | "Lost: rare golden package, last seen near the old mill" |
| **Gossip column** | Lore, world-building, Drifter hints | "Strange lights in the mushroom marsh" |
| **Tips / comics** | Gameplay hints | "Did you know bonking the lumberjack sends his logs rolling?" |

## Final edition (end of run)

- Summarizes the run: customers served, thieves stopped, bystanders bonked, which day the third strike came or what you achieved.
- Pinned to a wall in the hub, so run history becomes part of the world.

## Story role

- Local gossip early on; odd packages, the doorless house and "reassigned" Drifters later.
- After the first ending, the next headline ("Reassignments Resume") reveals the cure didn't work.

## Rules

- **Skimmable in ~10 seconds.** Forecast and notices in bold boxes up front; flavor text around them.
- **Forecast and notices are always honest.** A tabloid / gossip section can occasionally lie.

## Implementation notes

- The forecast just reads tomorrow's pre-generated changes (see [gameplay.md](gameplay.md#it-changes-through-the-run)).
- Headlines come from templates filled with run stats, e.g. `{AREA} Rocked by {COUNT} Broken Windows`. A few dozen templates per section go a long way.

## Version 2 scope

Headline, forecast, and one notice. Everything else later.
