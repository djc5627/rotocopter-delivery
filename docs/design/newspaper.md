# The Newspaper

> **Written before the couch co-op pivot.** This describes the earlier solo cart game. For the current direction, see the [couch co-op redesign](../project/couch-coop-redesign.md); for how the game works today, see [mechanics](../built/mechanics.md). The ideas mostly still fit, but the details assume routes and a solo player; to be adapted once the redesign settles.

The between-days screen. Your deliveries *are* the news. In-world it can be the town crier's scroll, a gossip sheet, or a Hollow Post bulletin (style to be decided).

## Evening edition (after each route)

| Section | Purpose | Example |
|---|---|---|
| **Headline** | Grades your route, in character, with a photo of your best or worst moment | "Courier Delivers to Every Door (and Face)!" / "14 Mushroom Folk Bonked; Courier Calls It 'Service'" |
| **Weather forecast** | Tomorrow's conditions | "Heavy winds Thursday" (packages drift) |
| **Notices** | Tomorrow's route changes | Detours, a parade, "creature escapes from the stump house" |
| **Classifieds** | Teases shop items and secrets | "Lost: rare golden package, last seen near the old mill" |
| **Gossip column** | Lore, world-building, Drifter hints | "Strange lights in the mushroom marsh" |
| **Tips / comics** | Gameplay hints | "Did you know bonking the lumberjack sends his logs rolling?" |

## Final edition (end of run)

- Summarizes the run: customers kept, bystanders bonked, best combo, how you got fired or what you achieved.
- Pinned to a wall in the hub, so run history becomes part of the world.

## Story role

- Local gossip early on; odd packages, the doorless house and "reassigned" Drifters later.
- After the first ending, the next headline ("Reassignments Resume") reveals the cure didn't work.

## Rules

- **Skimmable in ~10 seconds.** Forecast and notices in bold boxes up front; flavor text around them.
- **Forecast and notices are always honest.** A tabloid / gossip section can occasionally lie.

## Implementation notes

- The forecast just reads tomorrow's pre-generated changes (see [routes.md](routes.md)).
- Headlines come from templates filled with run stats, e.g. `{AREA} Rocked by {COUNT} Broken Windows`. A few dozen templates per section go a long way.

## Version 2 scope

Headline, forecast, and one notice. Everything else later.
