# Spec: pests and the raider
Status: built (round 2 too). Branch: `feature/pests`.

## Goal

The walk from the post office to a customer gets dangerous. Dark beetles ("pests") patrol the streets and go after packages: a box someone carries, or one lying on the ground. They never go after elves, so there's no health and no dying. The worst a pest can do is knock a box out of your hands and eat it: it settles on the box, and a health bar over the box drains while it eats. Shove it off in time and the box is whole again, ready to pick up.

The post office and the fenced yards are safe: a pest never steps into either. So the walk out to a customer is the dangerous part.

You fend pests off by facing them. An elf walking into a pest it faces bumps it back, with a short cooldown. A pest that reaches a carrier winds up and lunges, and only that lunge can knock the box loose. An empty-handed elf can also shove a pest over, as it does the thief, and a thrown package knocks one over. Pests always get up and come back. A box dropped on purpose is bait, because pests go for loose boxes first.

The thief becomes the **raider**. It's the one troublemaker that gets into the post office: it only steals from the counter, and it only comes in on the post office's side of the board.

Combat is a layer, not the point of the game. It has a low floor: a casual player can go round, wait for a gap, use bait or stay in and pack. It has a high ceiling: a player who likes combat can escort, shove and throw.

Design refs:
- `docs/design/cast.md`: troublemakers go for the packages, not the players.
- `docs/design/gameplay.md`: defending, and the chain under attack.
- `docs/project/ideas.md`.

## Rules

### Pests

Each rule below is a starting value.

**Look**
- A dark beetle about the size of a mushroom person: an oval body about 0.9 m long and 0.7 m tall, a head, six stubby legs and two glowing eyes.
- Its colour is a dark purple-black. From now on, dark colours are for enemies.

**Movement**
- It moves the way the board thief does, by setting `global_position`, flat, with no physics body. It steers round Characters and hops low walls (hedges and fence runs), using the thief's fence ray.
- It wades across creeks, which push it along (`add_push`).
- Elves walk through it. Packages hit its BonkZone (an Area3D on layer 16, the same as the thief's).

**Patrol**
- It walks its route, a loop of points, at `@export patrol_speed = 1.8` (m/s), point to point, then back to the first.

**Spotting**
- It looks for targets within `@export spot_range = 5.0` (m, flat). A target is either:
  - an elf carrying a package; or
  - a loose package: one on the ground, not flying, not held, not unpacked, and not claimed by a customer. This uses the same filters as `BoardThief.stealable()`, minus counters, shelves and carts.
- A target inside a safe zone doesn't count.
- An empty-handed elf is never a target.
- A loose package scores `@export bait_bonus = 2.0` (m) closer than its real distance, so bait wins over a carrier at similar range.
- It picks the target with the lowest score.

**Chasing**
- It walks to the target at `@export chase_speed = 2.4` (m/s). That's a little faster than a carrier with a small box (2.25 m/s).
- It loses track when any of these happens:
  - the target goes beyond `@export lose_range = 8.0` (m);
  - the target enters a safe zone;
  - the target stops being a target, for example the box is delivered or the elf has empty hands.
- Then it walks back to the nearest point of its route at patrol speed and carries on patrolling from there.

**Safe zones**
- A pest never moves to a point inside a safe zone, grown by `@export safe_margin = 0.3` (m).
- If its next step would enter one, it stays where it is for that frame.
- If it's chasing when that happens, it loses track.

**Lunge** (only at a carrier)
*Superseded 2026-12-22 by the [combat spec](combat.md): the lunge takes hearts, not the carried load, and the touch and `knock_loose_distance` are gone.*
- **Wind-up:** within `@export lunge_range = 2.0` (m) of the carrier it's chasing, it stops and winds up for `@export windup_time = 0.6` (s). It shakes side to side and its eyes flash brighter, which is the telegraph.
- **Lunge:** then it lunges straight at where the carrier is at that moment, `@export lunge_distance = 2.2` (m) at `@export lunge_speed = 7.0` (m/s).
- **A lunge that reaches the carrier** comes within `@export hit_range = 0.8` (m, flat):
  - If the elf **faces the pest** (the pest is within the elf's `facing_cone_degrees` cone, 120°) **and the elf's bump is ready**, the elf wins. The pest is bumped back (see Auto-bump) and the elf's bump goes on cooldown.
  - Otherwise **the box is knocked loose**:
    - the elf drops it, and it's tossed `@export knock_loose_distance = 1.5` (m) away from the pest, along the lunge, landing loose;
    - the pest then targets that box.
- After a lunge, hit or miss, it rests for `@export lunge_recover_time = 0.8` (s), then picks a target again.
- A pest that's bumped or knocked over in the middle of a lunge stops lunging.

**Auto-bump** (the elf's side; on `Elf`)
- An elf, carrying or not, within `@export bump_range = 0.9` (m, flat) of a pest it faces, with its bump ready, bumps the pest back.
- The pest slides `@export bump_back_distance = 2.5` (m) away from the elf over `@export bump_back_time = 0.3` (s). It doesn't go over.
- The elf's bump goes on `@export bump_cooldown = 2.0` (s).
- A pest that isn't lunging and touches an elf that doesn't face it does nothing.
- A bump scores nothing.

**Knocked over**
- What knocks it over:
  - a shove: an empty-handed elf presses the action button with a pest within the elf's `shove_range`;
  - a thrown package hitting its BonkZone.
- When knocked over:
  - it tips over in `@export fall_time = 0.2` (s) and lies there for `@export down_time = 1.5` (s);
  - if it was eating, it stops, and the box's health resets to full (see Eating);
  - then it gets up and picks a target again, or goes back to its route. **It always comes back.**
- **Shove priority:** a shove beats the thief's shove and a pickup, the same way the thief's shove does today. With both a thief and a pest in reach, the nearer one is shoved.
- **A thrown package** bounces off, still loose, the same as off the thief.

**Eating**
- **Starting:** within `@export eat_range = 0.6` (m) of a loose target box, it stops on the spot and starts eating. The box stays where it lies; the pest faces it and bobs its head down and up (`@export chew_rate = 5.0`, bobs a second).
- **The health bar:** a bar over the box, billboarded so it reads from the camera, starts full and drains over `@export eat_time = 6.0` (s). It's green above half, yellow above a quarter, red below. It shows only while the box is being eaten.
- **One eater per box:** a box being eaten isn't a target for any other pest.
- **Can't be picked up:** a box being eaten can't be picked up, by a press or by walking over it, until its eater is off it.
- **Getting it off:** an elf's shove or a thrown package knocks the eater over; an auto-bump pushes it back. Any of these stops the eating, and **the box's health resets to full** (for now). The bar hides, and the box can be picked up at once.
- **Eaten:** when the bar empties, the box is gone (it shrinks away, as a package does at the end of its life). A box with no address costs only the work of packing it again; every counter box has none. An addressed package makes its customer give up, the same as when the thief gets away with one. The pest stays on the board and picks a target again.
- **The eater moved off its box another way** (the box is shoved by a throw, or the day ends): the eating stops and the health resets.

**When the day ends**
- Every pest stops what it's doing (any box it was eating is whole again) and walks off at patrol speed to its nearest edge, where it's freed. It can't lunge or be bumped on the way.
- No pests come out during the countdown.

### Pest numbers (`PestSpawner`)

**How many**
- Up to `@export max_by_day = PackedInt32Array([2, 2, 3, 3, 4])` pests are out at once, one entry per day from Monday to Friday. Past the end, the last value applies.
- `BoardRun` passes the day index.

**When**
- The first pest comes `@export first_delay = 5.0` (s) after the day's first customer comes out.
- Then one more every `@export spawn_interval = 6.0` (s) until the board is at the day's maximum.
- Pests don't leave during the day (they stay after eating a box), so there's nothing to replace.

**Where they come from and go**
- A new pest picks the route with the fewest pests on it, ties broken by its own seeded RNG.
- It appears at the pest edge nearest that route's first point. It pops out of the trees the way the thief does, with no warning label.
- It walks to the route's nearest point and starts patrolling.

**Randomness**
- The spawner uses its own `RandomNumberGenerator`, seeded from `@export spawn_seed` or the run's day seed, as the thief spawner does. It never calls the global `randf()`, so it doesn't shift other random rolls.

**On/off**
- `@export enabled = true`. `BoardDay` switches it on at "Go!" and off at the bell, as it does for the thief spawner.

### Score (`BoardDeliveries`)

| Result | Points | Popup | Colour |
|---|---|---|---|
| `"pest"` (shove) | +10 | "Shoo!" | green, like "Gotcha!" |
| `"pest_bonk"` (throw) | +30 | "Bonk!" | green |
| `"eaten"` (a pest finished eating a box) | 0 | "Eaten!" | red, like "Stolen!" |

Bumps score nothing. On the results screen, pests knocked over don't count as thieves stopped.

### The raider (the board thief, changed)

- **Counter only:** it steals only from a `PackageCounter`, plus a shelf or a parked handcart, which stay for old layouts and tests. It never takes a loose package. It lurks as now when there's nothing on the counter.
- **Its side of the board:** the layouts' thief edges and gates move to the post office's side.
  - **Split:** edges (-12, 0, -4.5) and (12, 0, -4.5), gates (-9, 0, -4.5) and (9, 0, -4.5).
  - **Open:** the same, unless a wall or water is in the way; then move them along the edge.
  - That's two ways in per layout, not four. `ThiefSpawner` copes with any count.
- **Picking a gate:** it always takes the gate farthest from its nearest elf, flat. A tie goes to its seeded RNG. The 4 m "safe" rule goes; `safe_distance` is removed or left unused.
- Everything else stays as it is: the warning "!", the shove, the throw, the score and getting away.

### Safe zones

- **Post office:** the room, from wall to wall and from the back wall to just in front of the counter. In its local space: x ±4.5, z -2.6 to 2.8. The counter's front face is at about 2.55.
- **Yards:** each `GreyboxHome` with `has_yard` covers x ±width/2 and z 0 to `yard_depth` in its local space, so the house and the fenced yard. A home with no yard has none.

## Where it fits

- `common/components/safe_zone.gd`: `class_name SafeZone extends Node3D`.
  - `@export size := Vector2(9.0, 5.4)` (local x by z), centred on `@export center := Vector2(0, 0.1)`.
  - Joins group `safe_zones` in `_ready` (no `@tool`).
  - `contains(point: Vector3, margin := 0.0) -> bool`, tested in local space.
- `common/utils/safe_zones.gd`: `class_name SafeZones`, static only.
  - `contains(tree, point, margin := 0.0) -> bool` is true inside any SafeZone (group `safe_zones`) or any yard (group `yards`, `GreyboxHome.yard_contains`).
- `world/neighbourhood/greybox_home.gd`:
  - adds `yard_contains(point, margin := 0.0) -> bool`;
  - joins group `yards` at runtime when `has_yard` and not in the editor (`Engine.is_editor_hint()`), following the `@tool` rule in CLAUDE.md.
- `entities/post_office/post_office.tscn`: a `SafeZone` child.
- `entities/hazards/pest/`:
  - `pest.gd`: `class_name Pest extends Node3D`, joins group `pests`.
  - `pest.tscn`: Visual (beetle), BonkZone, HeldPackage point and Shout Label3D.
  - **API:**
    - `start(route: PackedVector3Array, edges: PackedVector3Array)`
    - `state() -> State`
    - `is_active() -> bool`
    - `target() -> Node3D`
    - `eating() -> Package` (the box it's eating, or null)
    - `bump_back(from: Vector3)`
    - `knock_down(direction: Vector3, by_throw := false) -> bool`
    - `leave()`
    - `add_push(push)`
    - `static from_collider(collider) -> Pest`
  - **Signals:**
    - `knocked_down(position, by_throw)`
    - `ate(position, package)` (a box was eaten)
    - `gone`
  - **States:** ENTERING, PATROLLING, CHASING, WINDING_UP, LUNGING, RECOVERING, BUMPED, DOWN, EATING, LEAVING.
  - The thief's steering, fence hops and pop-out are copied in, not shared. Promote them to `common/` only if it stays small; otherwise leave a note.
- `entities/elf/elf.gd`:
  - **New exports:** `bump_range`, `bump_cooldown`.
  - **New methods:**
    - `bump_ready() -> bool`;
    - `faces(point: Vector3) -> bool`, which uses `facing_cone_degrees`;
    - `knock_carried_loose(direction: Vector3, distance: float) -> Package`, which drops and tosses the box and cancels any hold, like `_let_go` plus a lob along `direction`.
  - **Changed:**
    - `_physics_process` calls `_update_bumps()`, which auto-bumps pests in reach;
    - the empty-handed shove in `_handle_act` also takes the nearest `Pest` in `shove_range`, nearer than any thief.
- `entities/package/package.gd`:
  - eating state: `eat_progress() -> float` (0 whole to 1 eaten), `is_being_eaten() -> bool`, `start_eating(by)`, `eat(delta, eat_time)`, `stop_eating()` (resets to whole), and an `eaten` signal; the health bar is a child built in code (two billboarded quads), hidden unless being eaten;
  - `Elf` skips a box that `is_being_eaten()` for both pickup kinds;
  - a `Pest.from_collider(hit.collider)` branch next to `BoardThief`'s, calling `_bonk_pest()`;
  - a point-blank check like `_thief_thrown_into`.
- `systems/pests/pest_spawner.gd`:
  - `class_name PestSpawner extends Node3D`.
  - Exports as in Rules, plus `@export pest_scene`, `@export customer_spawner: CustomerSpawner` (to hear the first customer) and `routes: Array[PackedVector3Array]`, `edges: PackedVector3Array`, both set by LayoutLoader.
  - Methods: `set_day(index)`, `set_seed(seed)`, `pests() -> Array[Pest]`, `clear()` (all pests leave).
  - Signal `pest_came(pest)`.
- `systems/board_layout/board_layout.gd`:
  - `@export pest_edges: PackedVector3Array`;
  - `pest_routes() -> Array[PackedVector3Array]`, read from child `PestRoutes/<RouteN>/<Marker3D…>` in child order.
- `systems/board_layout/layout_loader.gd`: `@export pest_spawner: PestSpawner`; sets `routes` and `edges` on a layout switch, and clears the pests.
- `systems/day/board_day.gd`: `@export pest_spawner`, switched on at "Go!", and off with `clear()` at the bell or on a restart.
- `systems/run/board_run.gd`: `@export pest_spawner`; `_apply_day` calls `set_day` and `set_seed` (day seed + 2).
- `systems/delivery/board_deliveries.gd`: watches group `pests` the way it watches `board_thieves`, and adds the three results.
- `entities/hazards/board_thief/board_thief.gd`: `stealable()` drops loose packages. Keep the signature; `min_loose` becomes unused or is removed, with its callers updated.
- `systems/thief/thief_spawner.gd`: `pick_way()` picks the gate farthest from the elves.
- **Layouts** (`levels/greybox_board/layouts/split.tscn`, `open.tscn`):
  - the raider's edges and gates;
  - `pest_edges`, three or four points at the side and front edges, away from the post office;
  - `PestRoutes` with 2 to 3 loops of Marker3D points, along streets, clear of yards and the post office, with the bridge on Split.
- **Board** (`levels/greybox_board/greybox_board.tscn`): a `PestSpawner` node under `Characters`, wired to CustomerSpawner, LayoutLoader, BoardDay and BoardRun.
- `tests/test_base.gd`: `disable_pests()` sets every PestSpawner's `enabled` to false and frees any pests, for tests that aren't about pests.

## Steps

### 1. Safe zones (implementer) [after: -]
- **Files:**
  - `common/components/safe_zone.gd`
  - `common/utils/safe_zones.gd`
  - `world/neighbourhood/greybox_home.gd`
  - `entities/post_office/post_office.tscn` (add the SafeZone)
  - `tests/hazards/safe_zones_test.gd`
- **Done when:** `SafeZones.contains` is true inside the post office room and inside a yard, and false in the street and just past a yard's front fence. 
- **Tests:**
  - **Containment:** load the board. Check points in the post office, a yard and the street, and one 0.2 m outside a yard with margin 0 and with margin 0.3. These fail if the rect or rotation is wrong.
  - **Editor guard:** a GreyboxHome with `has_yard = false` isn't in `yards`.

### 2. Pest body: patrol, spot, chase, lose track (implementer) [after: 1]
- **Files:**
  - `entities/hazards/pest/pest.gd`
  - `entities/hazards/pest/pest.tscn`
  - `tests/hazards/pest_patrol_test.gd`
- **Done when:** a pest given a route patrols it. It chases a carrying elf within 5 m, ignores an empty-handed one, prefers a loose box over a carrier at the same distance, never steps into a safe zone, and goes back to its route when the carrier walks into the post office.
- **Tests:** in the board, with `disable_pests()` once step 7 exists; before then, the board has none.
  - **Patrol:** a pest with a square route visits every point in order. It fails if it stops or skips one.
  - **Empty hands:** a carrying elf 4 m away becomes `target()`, and an empty-handed one at 4 m doesn't.
  - **Bait:** with a loose box and a carrier both 4 m away, it targets the box.
  - **Lose track:** after a carrier is teleported inside the post office, `target()` is null within a few frames, and the pest walks back toward its route.
  - **Safe edge:** chasing a carrier standing just inside a yard, the pest never ends a frame inside `SafeZones.contains` over 3 s.

### 3. Lunge, knock loose and auto-bump (implementer) [after: 2]
- **Files:**
  - `entities/hazards/pest/pest.gd`
  - `entities/elf/elf.gd`
  - `tests/hazards/pest_lunge_test.gd`
- **Done when:**
  - a pest winds up, then lunges at a carrier;
  - a carrier facing away loses the box, which lands loose about 1.5 m along the lunge;
  - a carrier facing it with the bump ready bumps it back, and the bump then cools down;
  - an empty-handed elf walking into a pest it faces bumps it back.
- **Tests:**
  - **Wind-up:** a carrier 1.5 m away facing away from the pest. The state goes to WINDING_UP for about `windup_time`, then LUNGING.
  - **Knock loose:** the same setup, so the elf ends empty-handed and the box is loose within 0.5 m of the expected spot. It fails if the facing check is inverted.
  - **Facing wins:** a carrier facing the pest keeps the box, the pest ends more than 2 m away, and `bump_ready()` is false.
  - **Cooldown:** a second lunge within `bump_cooldown`, while still facing, knocks the box loose.
  - **Empty-handed bump:** an empty-handed elf facing the pest at 0.8 m bumps it back.

### 4. Eating and knocked over (implementer) [after: 3]
- **Files:**
  - `entities/hazards/pest/pest.gd`
  - `entities/package/package.gd`
  - `entities/elf/elf.gd` (the shove, and no pickup of a box being eaten)
  - `tests/hazards/pest_eat_test.gd`
- **Done when:**
  - a pest reaches a loose box and eats it: the bar drains over `eat_time`, and the box is gone (`ate` fires) while the pest stays;
  - a shove, a thrown box or a bump knocks it off, and the box's health is full again and it can be picked up;
  - a box being eaten can't be picked up, and no second pest goes for it;
  - a knocked-over pest lies down `down_time`, then comes back.
- **Tests:**
  - **Eat:** a loose box 1 m from a pest; within a second `eating()` is that box and its bar is visible; after `eat_time` plus a little the box is freed and the pest is still active.
  - **Bar drains:** halfway through, `eat_progress()` is about 0.5 (±0.1). It fails if progress doesn't move.
  - **Shove off:** shove partway through, so the state is DOWN, `eat_progress()` is 0, the bar is hidden, and walking the elf over the box picks it up.
  - **No pickup while eaten:** an empty-handed elf standing on the box while the pest eats stays empty-handed. (Its press shoves instead; test the walk-over pickup.)
  - **One eater:** two pests and one box, so only one is EATING.
  - **Throw:** throw at it point blank, so `knocked_down(by_throw = true)` fires and eating stops.
  - **Shove priority:** a pest and a counter box both in reach, so the press shoves and takes nothing.
  - **Comes back:** after `down_time` the shoved pest is active again and goes back for the box.

### 5. Pest spawner and score (implementer) [after: 4]
- **Files:**
  - `systems/pests/pest_spawner.gd`
  - `systems/delivery/board_deliveries.gd`
  - `tests/hazards/pest_spawner_test.gd`
  - `tests/delivery/pest_score_test.gd`
- **Done when:**
  - no pests come before the first customer;
  - the first comes `first_delay` after it, then they build up to `max_by_day[day]` and no more;
  - `clear()` sends them all off;
  - the shove, throw and eaten box score as in the table.
- **Tests:** set the spawner up by hand in a bare scene with a fake route and edges, as `thief_spawner_test` does.
  - **First:** none before a customer, and one about `first_delay` after.
  - **Day maximum:** for day index 4, the count reaches 4 and never 5 over 60 s.
  - **Clear:** every pest is LEAVING, then gone.
  - **Score:** a knocked-down signal adds +10 and +30, and an `ate` adds 0 with an "Eaten!" popup. It fails if the wrong key is used.

### 6. The raider (main session) [after: -]
- **Files:**
  - `entities/hazards/board_thief/board_thief.gd`
  - `systems/thief/thief_spawner.gd`
  - `levels/greybox_board/layouts/split.tscn`
  - `levels/greybox_board/layouts/open.tscn`
  - thief tests that steal loose packages, which change to the counter or are dropped
  - `tests/hazards/raider_test.gd`
- **Done when:**
  - the thief ignores a loose box next to it and goes for the counter;
  - on both layouts it only comes in by the post office's side;
  - with an elf at one gate, it uses the other.
- **Tests:**
  - **Ignores loose:** a loose box 1 m from the thief and a box on the counter, so it takes the counter box.
  - **Gates:** both layouts' gates are within 6 m in z of the post office's z.
  - **Farthest gate:** an elf at the left gate gives `pick_way()` the right one, and the reverse.

### 7. Routes and the board (main session) [after: 5, 6]
- **Files:**
  - `systems/board_layout/board_layout.gd`
  - `systems/board_layout/layout_loader.gd`
  - `systems/day/board_day.gd`
  - `systems/run/board_run.gd`
  - `levels/greybox_board/layouts/split.tscn`
  - `levels/greybox_board/layouts/open.tscn` (PestRoutes, pest_edges)
  - `levels/greybox_board/greybox_board.tscn`, committed with the HEAD-edit trick because of local churn
  - `tests/test_base.gd` (`disable_pests()`)
  - existing board tests that break from pests, which call `disable_pests()`
  - `tests/hazards/pest_board_test.gd`
- **Done when:**
  - on both layouts, pests come out after the first customer and patrol their routes;
  - no route point lies inside a safe zone;
  - switching layouts clears them;
  - the bell sends them off;
  - the full suite passes.
- **Tests:**
  - **Routes:** each layout has 2 or more routes, and every point is outside `SafeZones.contains(…, 0.5)` and inside the board (|x| < 11.5, |z| < 8.5).
  - **On the board:** load the board, start the day and spawn a customer. Within `first_delay` + 1 s there's a pest. After the bell, they're all gone within 10 s.
  - **Layout switch:** switching clears the pests.

### 8. Docs (main session, docs-keeper) [after: 7]
- **Files:**
  - `docs/built/mechanics.md`
  - `docs/project/decisions.md`
  - `docs/project/roadmap.md`
  - `docs/project/ideas.md`
  - README status
- `docs/design/` is the user's, and isn't edited.
- **Done when:** the pests, the raider, safe zones and the enemy colour rule are described, and the design decisions are logged.

## Round 2: calmer beetles, walk-into knock-overs

After the first play: the beetles felt too aggressive. Their loops were big, they never stopped, they saw all round, so stepping out of the post office brought them all at once, and their patrols weren't learnable. The auto-bump and the button shove also did different things. Round 2 replaces the rules above where they disagree.

### Rules (round 2)

**Patrol: a beat with pauses**
- A route is now a beat of two points (any count still works: it walks them in order and loops, so two points means back and forth).
- At each point it stops for `@export patrol_pause = 2.5` (s), standing still and facing the way it walked in. Then it walks on to the next point.
- Losing track still sends it to its route's nearest point; it pauses there like any other point.

**Sight: a cone in front**
- It only spots a target (a carrier or a loose box alike) within `spot_range` (5 m, flat) and inside `@export sight_cone_degrees = 100.0` (full width) around the way it faces (flat). A target right under it counts as in front.
- While chasing, a better target only takes over if it's also in the cone.
- Losing track is unchanged: beyond `lose_range`, into a safe zone, or no longer a target. Breaking line of sight doesn't lose it (later, maybe).

**Spotted: "!" and a freeze**
- On spotting a target from patrol (or after getting up, a rest or eating), it goes to a new state ALERTED: it stands still, turns to face the target, and a "!" (Label3D, enemy-coloured) pops over its head, for `@export alert_time = 0.5` (s). Then it chases. If the target stops being a target within `lose_range` meanwhile, it loses track.
- A better target taking over mid-chase doesn't alert again.

**Sight wedge**
- A faint flat wedge on the ground in front of it shows its cone: radius `spot_range`, width `sight_cone_degrees`, a few cm up, unshaded, transparent (`@export sight_wedge_alpha = 0.12`), dark purple, no shadows. It's built in code from those values, so tuning them updates it.
- It shows while it's looking (ENTERING, PATROLLING) and is hidden otherwise.

**Knocking over: walk into it**
- One action, automatic, for elves carrying or not, for pests and the raider alike: an elf with an active pest or active raider within `@export knock_range = 1.0` (m, flat) that it faces (`Elf.faces()`, `facing_cone_degrees`) knocks it over (`knock_down`, away from the elf, `by_throw` false), leaning into it. No cooldown: a knocked-over one isn't active, so it can't be knocked again until it's up.
- The action button no longer shoves: empty-handed it goes straight to grabbing a cart or picking up; carrying it only holds, loads, throws or lobs. `shove_range`, the bump (`bump_range`, `bump_cooldown`, `bump()`, `bump_ready()`, `Pest.bump_back`, BUMPED and its exports) all go.
- A lunge that reaches a carrier who faces the pest knocks the pest over (through the same knock); otherwise the box is knocked loose as before.
- Knocked over for longer: `Pest.down_time = 4.0` and `BoardThief.down_time = 4.0` (s).
- Score unchanged: a pest knock-over is "pest" (+10, "Shoo!"), the raider's is "thief"; thrown boxes still bonk.

**Beats on the boards**
- Each layout keeps 3 routes, now 2 points each, about 5–6 m apart, along streets, never inside a safe zone (0.5 m margin), and none pointing straight at the post office's door.

### Steps (round 2)

### 9. Beats, pauses, sight cone and alert (implementer) [after: 8]
- **Files:** `entities/hazards/pest/pest.gd`, `tests/hazards/pest_patrol_test.gd`, and any pest test that breaks from the cone or the alert (`pest_lunge_test`, `pest_eat_test`, `pest_spawner_test`, `pest_board_test`): put the pest facing its target, or wait out `alert_time`, reading values from the node.
- **Done when:** a pest pauses `patrol_pause` at each route point facing the way it came; it spots only inside its cone; it alerts for `alert_time` before chasing.
- **Tests (pest_patrol_test):**
  - **Pause:** with a 2-point route, it stands still at a point for about `patrol_pause` (±0.2 s), facing the way it walked in, then heads to the other point. Fails if it doesn't stop or turns early.
  - **Cone:** a carrier 3 m directly behind it is never targeted over 1 s while it's paused; the same carrier 3 m in front is. A loose box behind it is ignored too.
  - **Alert:** after spotting, `state()` is ALERTED and it doesn't move for about `alert_time`, then CHASING.
  - Existing checks keep passing with the pest set up facing its target.

### 10. "!" and sight wedge (implementer) [after: 9]
- **Files:** `entities/hazards/pest/pest.gd`, `entities/hazards/pest/pest.tscn`, `tests/hazards/pest_patrol_test.gd`.
- **Done when:** the "!" shows only while ALERTED; the wedge shows only while ENTERING/PATROLLING, matches `spot_range` and `sight_cone_degrees`, and casts no shadow.
- **Tests:** the "!" node is visible during ALERTED and hidden otherwise; the wedge is visible while patrolling and hidden while chasing or down; its mesh's farthest vertex is about `spot_range` from the pest.

### 11. Walk-into knock-over (implementer) [after: 10]
- **Files:** `entities/elf/elf.gd`, `entities/hazards/pest/pest.gd`, `entities/hazards/board_thief/board_thief.gd` (down_time), `entities/hazards/pest/pest.tscn` / thief scene only if they override `down_time`, `tests/hazards/pest_lunge_test.gd`, `tests/hazards/pest_eat_test.gd`, `tests/hazards/board_thief_stop_test.gd`, and any other test using the shove or bump.
- **Done when:** walking into a pest or raider you face knocks it over, carrying or not; one beside or behind you isn't; the button never shoves; a face-on lunge knocks the pest over; down_time is 4 s on both.
- **Tests:**
  - **Pest, carrying and not:** an elf facing a pest at 0.8 m knocks it over (DOWN) whether carrying or not; the carrier keeps its box.
  - **Not in the cone:** a pest 0.8 m behind the elf isn't knocked over.
  - **Raider:** the same two checks for a BoardThief; a carrying elf now knocks it over too.
  - **Button:** an empty-handed elf pressing the button beside a pest or thief doesn't knock it over (with it behind the elf, so walking doesn't either).
  - **Lunge:** a face-on lunge leaves the pest DOWN and the carrier still carrying; a lunge from behind knocks the box loose.
  - **Stays down:** it stays DOWN for about `down_time`.

### 12. Beats on both layouts (main session) [after: 11]
- **Files:** `levels/greybox_board/layouts/split.tscn`, `levels/greybox_board/layouts/open.tscn`, `tests/hazards/pest_board_test.gd`.
- **Done when:** each layout has 3 two-point beats; the board test's route checks pass (now also: each beat 4–7 m long).

### 13. Docs (docs-keeper) [after: 12]
- mechanics, decisions (two-point beats, sight cones, one walk-into knock-over, 4 s stun), ideas (a sneak-up-from-behind reward; losing a pest by breaking line of sight).

### Round 3 (tuning, main session)

To try in play (2026-12-18): only an empty-handed elf knocks a pest or the raider over. Carrying, a pest's touch (`Pest._touch_carriers`, within `hit_range`) or lunge knocks the box loose whichever way the elf faces. Lunge `lunge_distance = 2.53`, `lunge_speed = 5.95` (15% further, 15% slower). Tests: `pest_lunge_test` (a face-on lunge knocks the box loose, then the empty-handed elf knocks the pest over; a touch knocks it loose; a carrier facing a pest in knock_range can't), `pest_eat_test`, `board_thief_stop_test`.

Round 3 fixes (2026-12-19, from the user's play): `Elf.knock_loose_grace = 1.0` (no knock-overs for that long after `knock_carried_loose`), so a face-on lunge only takes the box. The pest's BonkZone is a 20 m tall cylinder (radius 0.6) so throws can't pass over it. `Package.knocked_loose` stops a knocked-loose box hitting the pest it starts inside of. Tests: `pest_lunge_test` (no knock-over during the grace, then one after), `pest_eat_test` (`_lobbed_over`).

## Out of scope / open questions

- More pest types (snatchers, nibblers, blockers), one at a time later.
- Pests that go after customers.
- Tips for bonks, and upgrades (broom, stun bell, decoy boxes, sturdier boxes), which come with between-day choices.
- Navigation round walls: pests move in straight lines with fence hops, as the thief does. If routes or chases get stuck on a layout's walls, revisit.
- Whether pests should thin out late in the day, or come in waves. Tune after the first playtest.
- Touch controls need nothing new: knock-overs are automatic (an elf walks into the pest or the raider), so there's no button to add.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Safe zones | godot-implementer | 59k / 21 | none |
| 2. Pest body | godot-implementer | 130k / 42 | pests slide along a safe zone edge instead of stalling (slide_memory); test checks it gets round a yard |
| 3. Lunge and bump | godot-implementer | 109k / 37 | none (added Elf.bump(); box lands 1.5 m from the elf, not the pest, so the elf does not walk it straight back up) |
| 4. Eating and knocked over | godot-implementer | 145k / 74 | none (a box being eaten does not age; the eaten box vanishes before its customer gives up) |
| 5. Spawner and score | godot-implementer | 94k / 21 | none (also fixed a throw bouncing off a pest being graded as a landing) |
| 6. The raider | main session | - | ways in at (±12, -7) to gates (±6.5, -7): the spec's z -4.5 ran through Home1/Home3 on Split; old thief tests opt in with takes_loose |
| 7. Routes and the board | main session | - | route legs checked as well as points; pests also get creek pushes; the board test loads a fresh board for the layout switches |
| 8. Docs | docs-keeper | 143k / 48 | none |
| 9. Beats, pauses, cone, alert | godot-implementer | 96k / 21 | none |
| 10. "!" and sight wedge | godot-implementer | 76k / 26 | none (the "!" is the eye yellow-green with a purple outline, so it reads on the dark beetle) |
| 11. Walk-into knock-over | godot-implementer | 144k / 30 | board_thief.tscn overrode down_time 1.2, set to 4.0; "shove" wording in the score and day comments |
| 12. Beats on both layouts | main session | - | none |
| 13. Docs | docs-keeper | - | none |
