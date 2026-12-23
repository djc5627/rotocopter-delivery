# Spec: combat
Status: built. Branch: `feature/combat`, cut from `main`.

> **Round 2 supersedes parts of this spec.** [Combat round 2](combat_round_2.md) (built on the same branch, 2026-12-22, after the first playtest) changes the sight (a circle, not a cone), the whack's reach and outlines, the guard's shell and "Clunk!", the beetle and guard health, what a hit does during a wind-up, and the guard's facing. A beaten beetle no longer flees: since the third playtest it bursts into smoke and leaves its lamp. Where they differ, round 2 wins, and later changes win over both. The sections below are kept as first written; the current numbers are in [mechanics](../../built/mechanics.md#combat).

## Goal

Step 3 of [the plan ahead](../roadmap.md#3-combat). Going into the danger zone becomes a risk you choose. Elves have three hearts for the whole day, beetles go for any elf they see, and beating one takes more than a single whack. A big guard beetle watches the far spore rock. Beetles still drop the lamps customers order, so the team needs someone willing to fight.

What a player does: sneak behind a beetle, or whack it before it lunges, or step aside when it shakes and its eyes flash red. With full hands, throw what you hold or run for the creek.

Design refs: [roadmap](../roadmap.md#3-combat), [cast](../../design/cast.md#beetles-built), [visual style](../../design/visual-style.md), [mechanics](../../built/mechanics.md#pests), [decisions](../decisions.md) (2026-12-21 rows).

### Decided with the user (2026-12-22)
- Beetles keep dropping lamps.
- A hit costs hearts and the elf keeps its load. It only drops it when knocked out.
- **Hearts only come back the next day.** Nothing heals during a day.
- A knocked-out elf comes back at the post office with 1 heart.
- Beetles attack any elf they see, carrying or not.
- A whack knocks a normal beetle back and interrupts it. The guard isn't interrupted.
- A throw does the same as a whack.
- The guard is a big slow beetle: about 4 whacks, a 2-heart hit, one lamp, and gone for the rest of the day once beaten.
- The guard is there from Monday, with 1, 1, 2, 2 and 3 normal beetles, Monday to Friday.
- A beaten normal beetle is replaced after about 15 s.
- Hearts show over the elf when they matter, not in the HUD.

### Defaults to check (not the user's call yet)
- 1 s without being hurt again after a hit, and 8 s out when knocked out.
- Elves can't hurt each other.
- The guard's thick shell: after a hit, nothing hurts it for 0.9 s. Without this, mashing Use beats it before it can attack once.
- A beetle fixes its aim just before it lunges, so stepping aside works.
- Enemies show their health as small violet hearts, only once hurt.
- A knocked-out elf falls over with stars round its head, then a ring fills where it will come back.

## Rules

All numbers are starting values.

### Elf hearts
On a new `ElfHearts` node, a child of the elf:
- `@export max_hearts = 3`. Full when the board loads. The board reloads between days, so that's what brings them back: nothing goes in `RunState`.
- A hit takes the attack's damage off, down to 0. Nothing else takes hearts: touching a beetle is harmless, and so are teammates' whacks and throws, and the raider.
- After a hit that leaves any hearts:
  - the elf is pushed `@export knockback_distance = 1.2` (m) along the attack over `@export knockback_time = 0.15` (s), through its normal movement, so walls stop it;
  - it can't be hurt for `@export invulnerable_time = 1.0` (s), and its Visual blinks at `@export blink_rate = 10.0` (per s) meanwhile;
  - harvesting stops, and needs a new press. Table work stops the same way;
  - it keeps what it carries, and can walk, whack and throw at once.

### Knocked out
- At 0 hearts the elf drops its load along the attack, `@export drop_distance = 1.5` (m) away (`Elf.knock_carried_loose`). A box keeps what's in it.
- It tips over and lies there for `@export lie_time = 1.5` (s), then vanishes. `@export respawn_time = 8.0` (s) after the hit it stands at its own spawn on the post office stand with `@export respawn_hearts = 1`. If a teammate is on that spot, it comes back 0.8 m to one side.
- From when it vanishes until it's back, a `ProgressRing` in its colour fills over the spawn spot.
- While knocked out it can't move, act, be hit or be targeted. It has no collision, and any hand-over, gathering or table work is cancelled. Its button state still updates, so that player can press through the results screen.
- Being knocked out again brings it back with 1 heart again. Nobody is ever out for the day, and the only way to lose is still the clock.

### What beetles do
Changes to `Pest`. Patrolling, the sight cone, the alert, and giving up at a safe zone (so at the creek) stay as they are.
- **Targets:** any elf in sight that isn't knocked out.
- **Only the lunge hurts.** The touch that knocked loads loose (`_touch_carriers`) goes, and so does `knock_loose_distance`.
- **Aim:** it stops turning for the last `@export aim_lock_time = 0.2` (s) of its wind-up, and lunges the way it then faces.
- **Hit:** the lunge hits the first elf it comes within `hit_range` of, its target or not, for `@export lunge_damage = 1`. It then rests as today. It passes an elf that can't be hurt right now. It never hits one inside a safe zone.
- `eats_boxes` stays off and unchanged.

### Hurting beetles
- `@export max_health = 2`. Setting it refills the health. A whack or a thrown item, box or package takes 1.
- **A hit that doesn't finish it** (`@export staggers = true`): whatever it was doing stops, wind-up and lunge included. It's shoved `@export stagger_distance = 0.8` (m) along the hit, never into a safe zone, and stands dazed for `@export stagger_time = 0.6` (s) in all. It can be hit again meanwhile.
- **Then:** whacked, it's alerted to the elf that whacked it, in its cone or not, if that elf is still a target within `lose_range`. Hit by a throw, it turns to face where the throw came from and looks from there.
- **The hit that finishes it** is today's knock-over: it drops its lamp and flees. With no `drop_item` it lies there and gets up after `down_time`, with full health.
- Its health doesn't refill when it loses track of an elf.
- **Hit feedback:** a quick squash of its Visual. No popup, since "Shoo!" and "Bonk!" are for beating one.
- The raider is unchanged: one hit stops it, and it hurts nobody.

### The guard
A scene that inherits `pest.tscn`, with these exports set:

| Export | Normal | Guard |
|---|---|---|
| `max_health` | 2 | 4 |
| `lunge_damage` | 1 | 2 |
| `staggers` | true | false |
| `hurt_immunity` (s, new) | 0 | 0.9 |
| `leash_range` (m, new; 0 is none) | 0 | 3.2 |
| `patrol_speed` / `chase_speed` (m/s) | 1.8 / 2.4 | 1.0 / 1.6 |
| `spot_range` (m) / `sight_cone_degrees` | 5 / 100 | 3.2 / 160 |
| `lose_range` (m) | 8 | 4 |
| `windup_time` / `aim_lock_time` (s) | 0.6 / 0.2 | 1.0 / 0.35 |
| `lunge_distance` (m) / `lunge_speed` (m/s) | 2.53 / 5.95 | 2.6 / 5.5 |
| `hit_range` (m) | 0.8 | 0.9 |
| `lunge_recover_time` (s) | 0.8 | 1.5 |
| `flee_speed` (m/s) | 3.5 | 2.5 |

- **Not interrupted:** a hit takes health but it carries on. If it was patrolling, it reacts as a normal beetle does after its daze.
- **Thick shell:** for `hurt_immunity` after a hit, further hits do nothing and pop a small grey "Clunk!". It's one timer for everybody, so a teammate helps by drawing its attention, not by doubling the damage.
- **Leash:** its post is the middle of its beat. An elf more than `leash_range` from the post is never its target.
- **Sneaking:** it pauses for 2.5 s at each end of its beat facing away from the rock, long enough to harvest about three spores.
- **Beaten:** it drops one lamp, flees, and doesn't come back until the next day.

### Numbers and places
- `PestSpawner.max_by_day` becomes `[1, 1, 2, 2, 3]`, and `spawn_interval` becomes 15 (s). The guard isn't counted in either.
- `start_day()` also puts out one guard, already on its beat. It's never replaced. `clear()` sends it off with the rest.
- On Wild (board space, tune by eye):
  - The guard's beat runs down the right of the far rock (10, -5.5): (11.4, -7.2) to (11.4, -4.2).
  - The normal beats shift left to make room: (5, -7.8) to (9, -7.8), and (9, -4.2) to (5, -4.2). They keep their z and stay at least 4 m long, which existing tests check.
- The near rock is then the easier one, and the far rock is the guard's.

## Look

- **Elf hearts:** flat drawn hearts, red with a thin dark edge, 18 px wide at the 1152x648 base size, in a row over the hat. Lost ones are dark and hollow. If the elf's box has a speech bubble, the row sits above the bubble. They show while the elf is outside every safe zone, and for 3 s after a hit or coming back.
- **Enemy hearts:** the same shape in pale violet, 14 px, over any beetle that's been hurt.
- **The guard:** about 1.5 times a beetle, with its own outline from above: a broad humped shell with a ridge of pale blunt spikes down the middle, one thick curved horn between short pincers, and heavy brows over the same yellow eyes. It uses the beetle's dark purples and pale horn colour. About as many parts as `BeetleModel`.
- **Knocked-out stars:** three small yellow stars from `ToyPart`s, circling over the head.
- **Placeholder:** the elf's fall is a plain tip-over, not a ragdoll. List it in the roadmap when it's built.
- **No colour flash on hits:** joined toy models share one material (`ToyJoin`), so tinting one would tint them all. Blink or squash the Visual instead.

## Where it fits

- `entities/elf/elf_hearts.gd` (`class_name ElfHearts`, node "Hearts" in `elf.tscn`), built like `ElfGather`, with `elf.hearts()` to reach it.
  - Methods: `count() -> int`, `hit(damage: int, direction: Vector3) -> bool` (false if it can't be hurt now), `can_be_hit() -> bool`, `is_knocked_out() -> bool`, `shown_for() -> float` (seconds the row still has to show).
  - Signals: `hurt(left: int)`, `knocked_out`, `came_back`.
  - It records the spawn position in `_ready`. `LayoutLoader` is the board's first child, so the elf has been moved to its marker by then.
- `entities/elf/elf.gd`: when knocked out, `_physics_process` runs `_update_buttons()` and the hearts' own update, then returns. Going down also kills `_lean_tween`, empties the outline (`show_on([])`) and clears `ElfReach`'s shown targets, which `BoxBubbles` reads. The knockback moves the elf the way the swing's hop does, so it never builds up in its velocity.
- `common/base/hazard.gd`: `take_hit(direction: Vector3, by_throw := false, by: Elf = null) -> bool`. The base just calls `knock_down()`, which keeps the raider as it is. `Pest` overrides it with the health rules and calls `knock_down()` on the last hit. `Elf.knock()` and `Package._bonk_hazard()` call `take_hit()`.
- `Pest`: signals `hurt(left: int)` and `shrugged_off`, method `health() -> int`, and a new state `STAGGERED` at the end of the enum, which counts as active. `knocked_down` still means beaten, so `Deliveries` doesn't change.
- `Pest._update_visual()` sets the Visual's basis every frame, so the squash belongs in there, and the guard's size has to come from its own model, eye positions and BonkZone shape, never from scaling the Visual or the root.
- `entities/hazards/pest/guard.tscn` and `guard_model.gd` (`class_name GuardModel`).
- `ui/hearts/heart_rows.gd` (`class_name HeartRows`, a `CanvasLayer`), built like `BoxBubbles`: found by group, drawn as Node2Ds, on layer 0, with `process_priority` 21 so it runs after the bubbles.
- `PestSpawner`: `@export guard_scene`, `guard_route: PackedVector3Array`, `guard() -> Pest`. `pests()` includes the guard, but `_route_of` doesn't, so it's never counted or replaced.
- `BoardLayout.guard_route()` reads the `Marker3D`s under a `GuardRoute` node (empty without one), and `LayoutLoader` passes it on.

## Steps

Every step ends with the whole suite green. Where a step changes what an old test expects, that test is in its Files with the new intent. If another test fails, report it rather than loosening it.

### 1. Elf hearts and being knocked out (implementer) [after: -]
- Files: `entities/elf/elf_hearts.gd`, `entities/elf/elf.gd`, `entities/elf/elf.tscn`, `entities/elf/elf_reach.gd`, `tests/elf/hearts_test.gd`.
- Done when: calling `hit()` on an elf takes a heart, pushes it and blinks it. At 0 it falls, vanishes and comes back at the post office with 1 heart. Nothing in the game calls it yet.
- Tests, `tests/elf/hearts_test.gd`:
  - a hit takes its damage and moves the elf about `knockback_distance` along it (fails with no push, or if the push stays in its velocity: check it's standing still soon after);
  - a second hit inside `invulnerable_time` does nothing, and one after it counts;
  - a carrier that's hit still holds its box; at 0 the box lies about `drop_distance` away with everything still in it;
  - a hit stops a harvest in progress with Use still held, and no spore arrives in the next `harvest_time`;
  - knocked out, the elf doesn't move with its keys held, `hit()` returns false, and `grab_pressed()` still turns true on a press;
  - on the real board it comes back at its `ElfSpawn` marker after `respawn_time`, not before, with `respawn_hearts` (fails if the spawn is recorded too early);
  - with the other elf on that spot, it comes back beside it.

### 2. Beetles go for elves (implementer) [after: 1]
- Files: `entities/hazards/pest/pest.gd`, `tests/hazards/pest_hurt_test.gd`, and:
  - `tests/hazards/pest_lunge_test.gd`: the lunge takes a heart and the load stays; touching does nothing.
  - `tests/hazards/pest_patrol_test.gd`: an empty-handed elf in the cone **is** a target.
  - `tests/hazards/pest_leaves_boxes_test.gd`: the lunge at an elf with an open box takes a heart and the box stays in its arms.
  - `tests/hazards/pest_eat_test.gd`: the touch no longer knocks a box loose.
- Done when: a beetle chases and hurts an empty-handed elf, and one that keeps walking sideways isn't hit.
- Tests, `tests/hazards/pest_hurt_test.gd` (bare world):
  - an elf standing still in front loses `lunge_damage` hearts;
  - one that walks sideways from the start of the wind-up loses none (first check that the beetle did lunge);
  - an elf behind it isn't noticed for longer than an alert, chase and wind-up take;
  - a second elf in the lunge's path is the one hit;
  - standing against a resting beetle costs nothing;
  - a knocked-out elf stops being its target.

### 3. Beetle health (implementer) [after: 2]
- Files: `common/base/hazard.gd`, `entities/hazards/pest/pest.gd`, `entities/elf/elf.gd`, `entities/package/package.gd`, `tests/hazards/pest_health_test.gd`. These existing tests are about something other than how many hits it takes, so each sets `max_health = 1` on its beetles: `tests/elf/whack_test.gd`, `two_buttons_test.gd`, `gather_box_test.gd`, `throw_load_test.gd` and `harvest_test.gd`; `tests/hazards/pest_lunge_test.gd`, `pest_drop_test.gd`, `pest_drop_pickup_test.gd` and `pest_eat_test.gd`; `tests/props/tree_test.gd`.
- Done when: two whacks, two throws or one of each beat a beetle, and the first knocks it back and stops its attack.
- Tests, `tests/hazards/pest_health_test.gd`:
  - the first whack leaves it active with 1 health, no lamp and no `knocked_down`; the second drops one lamp and it flees;
  - the same for two thrown boxes, and for a whack then a throw;
  - a whack during the wind-up means no lunge follows (fails without the interrupt);
  - the shove stops at a safe zone's edge;
  - whacked from behind, it then goes for that elf;
  - with `staggers` off and `hurt_immunity` set, a second whack inside that time takes nothing and `shrugged_off` fires, and one after it counts;
  - the raider still goes down in one whack.

### 4. Hearts on screen (implementer; the main session adds the node to the board) [after: 3]
- Files: `ui/hearts/heart_rows.gd`, `tests/ui/heart_rows_test.gd`. Main session: `levels/greybox_board/greybox_board.tscn`.
- Done when: the hearts are readable in a picture from the board's camera with two elves and a hurt beetle, and clear of a carried box's bubble, on Forward+ and Compatibility.
- Tests, `tests/ui/heart_rows_test.gd`:
  - no row inside a safe zone, and one outside it;
  - after a hit it lasts 3 s inside a safe zone, then goes;
  - the full and hollow counts follow `count()`;
  - with a bubble over the carried box, the two don't overlap;
  - a beetle has no row until it's hurt, and none once it's beaten.

### 5. The guard (implementer) [after: 3]
- Files: `entities/hazards/pest/guard.tscn`, `entities/hazards/pest/guard_model.gd`, `entities/hazards/pest/pest.gd` (the leash), `tests/hazards/guard_test.gd`.
- Done when: the guard can be fought in a test world, and a picture from the board's camera shows it's clearly not a normal beetle, on Forward+ and Compatibility.
- Tests, `tests/hazards/guard_test.gd`:
  - an elf standing in front and pressing Use every `whack_cooldown` is hit at least once before the guard falls (fails if mashing wins);
  - an elf that whacks only while it rests, and walks sideways through each wind-up, beats it with every heart left;
  - it falls after `max_health` hits that count, and drops one lamp;
  - an elf in its cone but past `leash_range` from its post isn't chased, and one it's chasing that crosses the leash is let go;
  - a whack during its wind-up doesn't stop the lunge.

### 6. Sending the guard out (implementer) [after: 5]
- Files: `systems/pests/pest_spawner.gd`, `systems/board_layout/board_layout.gd`, `systems/board_layout/layout_loader.gd`, `tests/hazards/guard_spawn_test.gd`, `tests/hazards/pest_start_day_test.gd` (it needs 2 or more beetles per route, and Friday now has 3 for two routes: set its own `max_by_day`).
- Done when: with a guard route set, the day starts with one guard as well as the day's beetles.
- Tests, `tests/hazards/guard_spawn_test.gd`:
  - `start_day()` puts out the day's beetles plus one guard on its beat;
  - a beaten guard isn't replaced within twice `spawn_interval`, while a beaten beetle is;
  - `clear()` sends the guard off, and the next `start_day()` brings one again;
  - with no guard route, none comes.

### 7. Combat on Wild (main session) [after: 4, 6]
- Files: `levels/greybox_board/layouts/wild.tscn` (the beats, `GuardRoute`), `tests/layouts/wild_test.gd`, `tests/hazards/pest_board_test.gd` and `tests/board/day_board_test.gd` (the day's beetles plus one guard).
- Done when: a whole day plays on the board with hearts, beetles and the guard, and the danger zone doesn't look crowded on Friday.
- Tests:
  - `wild_test`: the guard's beat is in the danger zone, clear of the safe zones and the rock, and within its leash of where an elf harvests the far rock; the near rock's harvest spots on its bridge side are outside the leash;
  - the updated counts on Monday and Friday.

Then the docs-keeper: mechanics, roadmap, decisions, `cast.md` and `gameplay.md` (enemies fight elves now).

## Out of scope / open questions

- Healing during a day, reviving a teammate, better weapons, and new drops: later steps.
- Sounds, a hit freeze, camera nudges and an elf ragdoll.
- More beetle health or damage later in the week. For now only the numbers grow.
- For the playtest:
  - Is fighting fun and fair? Does a casual player avoid it or enjoy it?
  - Is one heart for the rest of the day too harsh, above all for a solo player who still needs lamps?
  - Do lamps run short with only one normal beetle on Monday and Tuesday?
  - Is 8 s out too long to sit and watch?
  - Is it clear why the guard shrugs off quick whacks?

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 161k / 29 | none |
| 2 | implementer | 145k / 16 | two stale comments in `elf.gd` |
| 3 | implementer | 141k / 19 | `max_health = 1` in two more tests that aren't about health: `wood_table_test` (failed) and `fishing_test` (couldn't fail any more) |
| 4 | implementer, main session (board node) | 116k / 19 | none |
| 5 | implementer | 157k / 34 | none; added `pause_facing` to `Pest`, since a beetle at the end of its beat only faces the way it walked in |
| 6 | implementer | 110k / 16 | `pest_spawner_test` sets its own maximum and interval (it relied on Monday having 2) |
| 7 | main session | n/a | none |
