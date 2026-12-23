# Spec: combat, round 2
Status: built and played 2026-12-22 (three playtests, see [playtests](../playtests.md)); the numbers were tuned after the first two, so the current ones are in [mechanics](../../built/mechanics.md#combat). Branch: `feature/combat`.

## Goal

The first playtest of [combat](combat.md) found beetles too easy: you can sneak up behind them and mash Use until they fall. After this round a beetle notices you from any side, a fight is hit, sidestep, hit again, and both its attack and your hits are easy to read on a TV.

What a player does: walks up and whacks a beetle, which flashes white and flies back. A ring at the elf's feet starts to refill. The beetle comes back, rears up glowing red, and a red strip on the ground shows where it will lunge. The player steps aside, the ring fills, and they whack it again.

Design refs: [visual style](../../design/visual-style.md), [cast](../../design/cast.md#beetles-built), [mechanics](../../built/mechanics.md#pests), [decisions](../decisions.md).

### Asked for by the user (2026-12-22)
- Beetles see in a circle round them, not a cone.
- A whack reaches further than picking up, and doesn't look tied to a highlight.
- Enemies aren't highlighted. Things to pick up, gather from or use still are.
- After a hit connects, a ring has to fill before that elf can hurt an enemy again.
- The whole body shows an attack coming, not just the eyes.
- A beetle that's hit shows it clearly: a flash and a bigger knockback.

### Changes to earlier decisions, to approve with this spec
- **A whack no longer always interrupts a beetle.** Once it rears up, a hit still hurts it but the lunge comes anyway. Before that, a hit knocks it back as now.
- **Beetles take 3 hits, not 2, and the guard takes 6, not about 4.** The guard loses its shell and its "Clunk!", so two elves can hurt it twice as fast. The extra health makes up for that.
- **The guard no longer looks away from its rock.** With a circle, facing means nothing. You sneak by timing its walk.

## Rules

All numbers are starting values.

### Sight
- `Pest.spot_range`: 5 becomes 3.5 (m), and the guard's 3.2 becomes 2.9. Anything inside it is seen, whichever way the beetle faces. `sight_cone_degrees` is deleted.
- `alert_time`, `lose_range` and the safe zones don't change. The guard's `leash_range` goes from 3.2 to 3.6 (added while building): it has to be past the end of its beat plus `whack_range`, or an elf just outside it whacks the guard for free.
- What that means on Wild, worked out from the beats and every spot an elf can harvest from:
  - Far rock, guard only: about a third of those spots, on the west side, go unseen for 3 s or more at a time, and 4.75 s at best. Nowhere is always safe. At 2.5 m some spots always would be, so don't go that low.
  - Near rock: with a beetle on the upper beat, no spot goes unseen for even 3 s. With only one on the lower beat, the far side of the rock is safe.
  - The normal beetles' circles also reach the far rock, so a safe moment there needs them to be at the other end of their beats too.
- **Hit by a throw,** a beetle goes for the nearest elf that's a target within `lose_range`. Today it only turns to look back along the throw, and with shorter sight a throw from out of range would be free. The guard's leash still applies.
- `pause_facing`, `guard_facing` and `_look_way` have nothing left to do, and are deleted.
- **Beats moved in** (added while building): with a 2 m whack, an elf standing in a safe zone could beat the guard in 9 s without being attacked, and beetles from the upper bridge. All three beats on Wild now stay more than 2 m from any safe place an elf can walk to, and `wild_test` checks it.

### Whacking
- `Elf.whack_range`: 1.5 becomes 2.0 (m), for beetles and the raider. `whack_cone_degrees` stays 140.
- Trees keep 1.5, as a new `@export chop_range = 1.5` (m).
- A whack that has a target hops towards it: `@export whack_step = 0.7` (m) at most, stopping 1.0 m short of it. A swing at nothing still hops `whack_hop` forward.
- Beetles and the raider are never outlined. `use_target()` still returns them, since that's what Use would do, but `update_outline()` leaves out any `Hazard`. Trees, rocks, bins and tables keep their outlines.
- With a beetle in reach Use whacks rather than harvests, so the rock beside you isn't outlined for Use just then. That's intended, so the outline never promises the wrong thing.

### Recharge
- When a whack takes health from a beetle or stops the raider, that elf's recharge starts: `@export recharge_time = 1.2` (s).
- Until it's full, a press with an enemy in reach is only a swing: it hops and leans, and the enemy is untouched. The ring pulses to say why. Pressing early doesn't restart it.
- Only whacks on enemies start it or wait for it. Misses, trees, gathering, table work and throws don't.
- Each elf has their own, so two elves can take turns on one beetle.
- Being knocked out clears it.
- `whack_cooldown` (0.4 s between swings) stays.
- `Pest.hurt_immunity`, `shrugged_off` and the `shrug_*` exports are deleted: the ring does that job for every enemy.

### Fighting a beetle

| Export | Beetle now | Beetle new | Guard now | Guard new |
|---|---|---|---|---|
| `max_health` | 2 | 3 | 4 | 6 |
| `lunge_range` (m), where it starts to rear up | 2.0 | 2.4 | 2.0 | 2.4 |
| `windup_time` (s) | 0.6 | 0.8 | 1.0 | 1.0 |
| `stagger_distance` (m) | 0.8 | 2.0 | not pushed | not pushed |

- **No stunlock:** from the hit, a beetle must be rearing up before that elf's ring is full, even if the elf runs straight after it. So a beetle coming out of a stagger skips `alert_time` and chases the elf that hit it at once. That leaves about 0.6 s to spare (dazed for 0.6 s, ring full at 1.2 s). A later upgrade to `recharge_time` has to stay above `stagger_time`, with room to spare.
- `lunge_range` is past the elf's 2 m reach, so a beetle coming at an elf that stands still always gets to rear up first.
- **Committed:** a hit while it's `WINDING_UP` or `LUNGING` takes health but doesn't stagger it. The hit that finishes it still knocks it over.
- **Committed to the leash too** (added while building): once it's `WINDING_UP`, its target stepping past `leash_range` or `lose_range` doesn't call the lunge off, or stepping over the guard's leash and back would be a free win. A safe zone or a knock-out still does.
- Otherwise a hit staggers it as now, further back. It's never pushed into a safe zone.
- What the numbers should give, and the tests check:
  - mashing costs at least one heart per beetle, whether the elf stands still or keeps walking at it;
  - mashing at the guard gets a lone elf with full hearts knocked out;
  - hitting, then sidestepping each lunge, beats either one with every heart left.

## Look

Red on a beetle always means "about to attack". White means "you hurt it".

- **Sight circle:** the ground wedge becomes a full circle with the same faint dark violet, plus a slightly stronger thin edge so its size reads. It shows while the beetle is looking, as now.
- **Recharge ring:** a `ProgressRing` flat on the ground round the elf's feet, in its colour, about 0.7 m in radius, just outside the elf's own. It empties on the hit, fills clockwise and disappears when full. A press that's too early makes it grow by about 15% and shrink back in 0.15 s.
- **Rearing up:** over the first 0.25 s of the wind-up the front of the body lifts about 30 degrees, pivoting at the back legs, and the jaws swing wide open. It holds that, shaking, with a pulsing red glow over the whole body. It slams down flat as the lunge starts, and the jaws snap shut. The guard does the same, more slowly, lifting about 20 degrees.
- **Lunge strip:** a flat red strip on the ground from the beetle to where the lunge can reach: `lunge_distance + hit_range` long and twice `hit_range` wide, with a rounded end. It's faint at first and fills from the beetle outwards over the wind-up. It turns with the beetle, then goes solid when the aim locks (`aim_lock_time`). It stops at a safe zone's edge, and goes when the lunge ends.
- **Being hit:** the body goes white for 0.12 s and holds still, squashed, for 0.07 s. The hold is part of `stagger_time`, not added to it. Then it flies back with four or five small round puffs of pale dust where it stood. The guard flashes, squashes and puffs, but stays put. The hit that finishes a beetle does the same before it falls.
- No placeholders. The elf's tip-over from round 1 stays one.

## Where it fits

- `entities/elf/elf_whack.gd` (`class_name ElfWhack`, node "Whack" in `elf.tscn`), a child node like `ElfHearts`, reached with `elf.whack()`. It has `recharge_time`, `is_ready() -> bool`, `progress() -> float`, `start()`, `clear()`, `pulse()` and `ring() -> ProgressRing`.
- `entities/elf/elf.gd` `_handle_use()`: with a hazard in reach and the recharge not full, it swings and pulses the ring, and doesn't fall through to gathering or a table. `knock()` starts the recharge when the hit counted.
- `entities/elf/elf_reach.gd`: `_nearest_to_whack()` takes the range as a parameter; `update_outline()` skips hazards.
- `entities/hazards/pest/pest.gd`: sight, the fight rules, the poses and the glow. `_update_visual()` sets the Visual's basis every frame, so the rear-up goes in there with the squash, never as a tween.
- **Glow and flash:** one `StandardMaterial3D` per beetle, unshaded and see-through, set as `material_overlay` on every mesh under its Visual. Joined toy models share their main material, so that one can't be tinted, but the overlay belongs to each mesh instance. This is why round 1's "no colour flash" note no longer holds.
- **Jaws:** `BeetleModel` and `GuardModel` build each pincer under its own pivot node (`JawLeft`, `JawRight`) and pass both to `ToyJoin.join()`'s `keep`. Each jaw is then joined on its own. Both models get `open_jaws(share: float)`.
- `entities/hazards/pest/lunge_strip.gd` (`class_name LungeStrip`) and `entities/hazards/pest/hit_puff.gd` (`class_name HitPuff`, frees itself), both built in code.
- `PestSpawner`, `BoardLayout` and `LayoutLoader` lose `guard_facing`.
- Other code that reads `use_target()` or `shown_use_target()` keeps working unchanged.

## Steps

Every step ends with the whole suite green. A test whose expectation a step changes on purpose is in its Files. Tests that aren't about health, range or recharge set their own numbers rather than being loosened. If any other test fails, report it.

### 1. Longer reach, no enemy highlight (implementer) [after: -]
- Files: `entities/elf/elf.gd`, `entities/elf/elf_reach.gd`, `tests/elf/whack_test.gd`, `tests/elf/outline_test.gd`, `tests/elf/throw_load_test.gd`, `tests/props/tree_test.gd`.
- Done when: a whack lands from 2 m with nothing outlined.
- Tests:
  - a beetle 1.9 m ahead is hit, and one 2.2 m ahead isn't;
  - the elf ends the hop closer, but not inside the beetle;
  - with a beetle in reach, `use_target()` is the beetle and the outline doesn't have it (fails if the filter goes); the same for the raider;
  - a tree 1.8 m ahead isn't chopped, and one in `chop_range` is outlined.

### 2. The recharge ring (implementer) [after: 1]
- Files: `entities/elf/elf_whack.gd`, `entities/elf/elf.gd`, `entities/elf/elf.tscn`, `entities/hazards/pest/pest.gd`, `entities/hazards/pest/guard.tscn`, `tests/elf/recharge_test.gd`, `tests/elf/whack_test.gd`, `tests/hazards/pest_health_test.gd`, `guard_test.gd`, `guard_fight_test.gd`.
- This step deletes `hurt_immunity`, `shrugged_off` and the `shrug_*` exports, and what those three hazard tests check about them.
- Done when: after a hit, that elf's next hit only counts once its ring is full. Picture on both renderers.
- Tests, `tests/elf/recharge_test.gd`:
  - a second whack after `whack_cooldown` but before `recharge_time` takes nothing, and one after it counts;
  - an early press doesn't delay the refill;
  - a second elf can hit the same beetle meanwhile;
  - a miss and a tree chop don't start it, and a tree can be chopped while it fills;
  - the ring shows only while filling, and is gone after a knock-out.

### 3. Seeing all round (implementer) [after: 2]
- Files: `entities/hazards/pest/pest.gd`, `entities/hazards/pest/guard.tscn`, `systems/pests/pest_spawner.gd`, `systems/board_layout/board_layout.gd`, `systems/board_layout/layout_loader.gd`, `tests/hazards/pest_patrol_test.gd`, `pest_hurt_test.gd`, `pest_health_test.gd`, `pest_leaves_boxes_test.gd`, `guard_test.gd`, `guard_spawn_test.gd`, `tests/layouts/wild_test.gd`.
- Done when: a beetle notices an elf right behind it, and the circle on the ground matches. Picture on both renderers.
- Tests:
  - an elf behind it inside `spot_range` is noticed, and one just outside isn't;
  - the drawn circle's radius is `spot_range` and follows a change;
  - hit by a throw from past `spot_range`, it goes for the nearest elf within `lose_range`; the guard ignores one past its leash;
  - `wild_test`: with the guard walking its beat, at least a quarter of the spots an elf can harvest the far rock from go unseen for 3 s or more at a time (fails if its sight grows too far), and none is always unseen (fails at 2.5 m).

### 4. Fight rules (implementer) [after: 2, 3]
- Files: `entities/hazards/pest/pest.gd`, `entities/hazards/pest/guard.tscn`, `tests/hazards/beetle_fight_test.gd`, `guard_fight_test.gd`, `guard_test.gd`, `pest_health_test.gd`, `pest_lunge_test.gd`, `pest_hurt_test.gd`, `tests/ui/heart_rows_test.gd`.
- `guard_test`'s leash checks place the guard at `lunge_range + 0.7`, which is now out of its sight: move it closer.
- Done when: the three results under "Fighting a beetle" hold with real key presses. If a number has to move to get there, report which and why.
- Tests:
  - `beetle_fight_test.gd`: a standing masher loses a heart or more, and so does one that keeps walking at the beetle (fails if it can be stunlocked); an elf that hits and sidesteps loses none, and the beetle did lunge at it;
  - `guard_fight_test.gd`: the masher is knocked out before the guard falls; the careful elf wins with every heart;
  - a hit in the wind-up takes health and the lunge still comes; one while it's chasing staggers it `stagger_distance`; the last hit in a wind-up knocks it over with no lunge.

### 5. Rearing up red (implementer) [after: 4]
- Files: `entities/hazards/pest/pest.gd`, `beetle_model.gd`, `guard_model.gd` (all in `entities/hazards/pest/`), `tests/hazards/pest_warning_test.gd`.
- First check that `material_overlay` shows on a joined toy mesh in Compatibility. Steps 5 and 7 both need it, so stop and report if it doesn't.
- Done when: in pictures from the board's camera, anyone can tell a beetle that's about to lunge from one that isn't. Both kinds, on both renderers.
- Tests:
  - the body lifts, the jaws open and the glow is on in the wind-up, and all three are back to normal after the lunge and after being beaten mid-wind-up;
  - one beetle's glow doesn't show on another (fails if the material is shared).

### 6. The lunge strip (implementer) [after: 5]
- Files: `entities/hazards/pest/lunge_strip.gd`, `entities/hazards/pest/pest.gd`, `tests/hazards/lunge_strip_test.gd`.
- Done when: a picture from the board's camera shows where the lunge will go, for both kinds, on both renderers.
- Tests:
  - the strip points the way the lunge then goes, and is as long as its reach;
  - it's cut short at a safe zone;
  - it's gone after the lunge, and after the beetle is beaten or loses track mid-wind-up.

### 7. Hits you can feel (implementer) [after: 6]
- Files: `entities/hazards/pest/pest.gd`, `entities/hazards/pest/hit_puff.gd`, `tests/hazards/pest_hit_look_test.gd`.
- Done when: the white flash and the dust are plain in pictures from the board's camera, on both renderers.
- Tests:
  - a hit turns only that beetle white, and it's gone after the flash time;
  - a hit in the wind-up goes white, then back to red;
  - it holds still first, then travels the full `stagger_distance`;
  - the puffs are gone within a second.

Then the main session plays whole days with the scripted elf, and the docs-keeper updates mechanics, decisions, roadmap, `cast.md` and `combat.md`'s status.

## Out of scope / open questions

- Upgrades for recharge time and reach. Both are exports on the elf, so a later shop can change them. The docs step adds them to `progression.md`.
- Sounds, a camera nudge, an elf ragdoll, and any change to how many beetles come out.
- For the playtest:
  - Do lamps run short now that beetles take longer to beat?
  - Is 1.2 s a rhythm or a wait?
  - Can someone with a big box still dodge? They walk at half speed, so perhaps not.
  - Is the near rock still worth going to alone late in the week?
  - Can the guard still be hit for free with throws from outside its leash?

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 107k / 14 | None |
| 2 | implementer | 156k / 21 | Set `thief_stop_test` to no recharge (it wasn't in the step's files), and a stale comment. The ring is 0.7 m, not 0.6, to clear the elf's own ring |
| 3 | implementer | 185k / 28 | Stronger circle edge (0.6, 8 cm): it was lost on the purple ground in Forward+. Set-ups in `fishing_test` and `guard_fight_test`, two stale comments |
| 4 | implementer | 176k / 29 | Guard leash 3.2 to 3.6 m, closing a free win from just outside it. Separate commit: throws went through a charging beetle about 4 times in 10 (an older bug) |
| 5 | implementer | 197k / 52 | Mesh count in `enemy_looks_test` (two jaws more) |
| 6 | implementer | 141k / 35 | None. It also has a stronger edge line, so the unfilled part shows on the purple ground |
| 7 | implementer | 145k / 27 | Smaller dust puffs: they looked like marbles |
| After | main session | - | Whole days by script. Beats moved in, see Sight |
| After the playtest | main session | - | Lunge 9 m/s (guard 8), rest 0.4 s (guard 1 s), and no new alert on an elf still in sight. `mechanics.md` has the current numbers |
| After the third playtest | main session | - | The beetle's rest 0.65 s. A beaten beetle or guard bursts into smoke (`smoke_burst.gd`) and no longer flees |
