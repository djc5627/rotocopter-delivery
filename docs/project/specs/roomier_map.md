# Spec: a roomier map, livelier customers and a flatter camera
Status: built. Branch: `feature/roomier-map`.

## Goal

From the 2026-12-22 playtest: the map felt cramped, the homes were clustered with dead space round the post office, the bins were hard to tell apart, and customers had no urgency and no clear home.

After this, the board is wider with room to dodge in the danger zone, the town is a wide square, the bins are bigger, and customers hop out of their own front door and keep nagging until they're served. The camera is flatter, so the back of the map looks almost as big as the front.

![Mock of the new layout and camera](roomier_map/mock.jpg)

The picture is a mock made from today's models moved by a script. The hop, the nagging and the front door aren't in it.

Design refs: [visual style](../../design/visual-style.md), [mechanics](../../built/mechanics.md), [playtests](../playtests.md#to-act-on), [decisions](../decisions.md).

### Chosen by the user (2026-12-22)
- **Camera:** 65 degrees as today, with a long lens, and the picture moved down so the danger zone clears the order tickets. Picked from pictures of 42 to 65 degrees.
- **Map:** a bit wider, about 28 x 17 m.
- **Homes:** down the left and front, still one town. Green stands level with yellow; red and purple face inward.
- **Bins:** the same row behind the table, about 1.5 times bigger and 2.2 m apart.
- **Danger zone:** about 11 x 8 m, with one more small beetle.
- **Customers:** hop out of the door, then jump, wave and make a noise every 8 s or so. They speed up the longer they wait, and all go frantic in the last minute. Nobody leaves.
- **Sound:** the user picks it from options at the end; a stand-in until then.

### Set by Claude, approved with this spec
- The map is 16.5 m deep, not 17, so its front edge stays on the screen with the picture moved down.
- One more beetle means one more every day: 2, 2, 3, 3, 4 (from 1, 1, 2, 2, 3), so Monday gets harder too.
- The front door swings open when a customer comes out.
- A customer reaches full nagging speed after 90 s of waiting, and the frenzy is the day's last 60 s.

### Changes to earlier decisions
- "The board stays 24 x 18 m, not a bigger board" (board layouts spec): it grows to 28 x 16.5 m, still on one fixed screen.
- The camera's 40 degree lens, its aim and its 24 x 18 m framing (2026-12-18). The 65 degree angle stays, and so does turning down full orthographic.

## Rules

All numbers are starting values. Positions are board space (x, z) in metres; the back is negative z.

### Camera
- **Changed by the user, 2026-12-23**, after trying views in play: 60 degrees, `fov` 8, `zoom` 1. Zoom to fit is on by default and no longer follows the elves: it eases out to `zoom` 0.8 while an elf is near the edge of the picture. This replaces the 65 degree, 12 degree lens view above, the mock's view, `zoom` 1.08 and `min_distance`.
- `board_size` becomes (28, 19) with the new layout. `focus` stays (0, -2.3), the user's value: on the new map the danger zone clears the order tickets and the front edge stays on the screen.
- The camera then sits over three times as far away, so anything measured from it has to move too:
  - Fog starts at 45 m, which would now cover the whole board. The rig gets `@export var fog_start_past_look = 18.0` and `fog_end_past_look = 113.0` (m past the look-at point: today's values), and sets the environment's fog from its distance whenever that changes. The WorldEnvironment is found through an export; null means leave fog alone.
  - The sun's `directional_shadow_max_distance` (60) is set the same way: `shadow_past_look = 33.0`.
- The rig moves `camera.near` out with its distance, keeping it safely in front of the nearest trees. At the default near plane, flat things on the ground could flicker from this far away, most likely on the web build.
- Tilt-shift is already measured from the look-at point, so it doesn't change.

### Board
- The ground is 28 x 16.5 m, x -14 to 14 and z -9.9 to 6.6 (from 24 x 15.2). `BoardGround.board_size` / `board_center` and `BoardEdge.size` / position both take it.
- `BoardEdge` gets `@export var front_gap = 2.0` (m): the front trees start that much further out, so they don't cover the front edge. The walls stay on the edge.
- `GroundScatter.keep_clear` follows the post office: x -6.8 to 2.2, z -7 to -0.5.

### Layout (Wild)
| Thing | Where |
|---|---|
| Post office | (-2.3, -3.6) |
| Elf spawns | (-4.1, -2.7), (-0.5, -2.7) |
| Yellow home (Home2) | (-11.6, -1.7), facing the camera |
| Green home (Home3) | (-7.4, -1.7), facing the camera |
| Red home (Home1) | (-12.0, 3.6), turned 70 degrees to face right |
| Purple home (Home4) | (-2.4, 3.6), turned 70 degrees to face left |
| Woods ground | centre (-10.4, -7.2), 7.0 x 5.2 |
| Trees | (-13, -8.6), (-10.6, -9.0), (-8.2, -8.4), (-11.8, -6.2), (-9.0, -5.9) |
| Danger ground | centre (8.6, -5.8), 10.75 x 8.3, up to the safe zones' edges |
| Spore rocks | near (6.6, -7.6), far (11.6, -6.0) |
| Creek | down x 3.2, along z -1.6, then down x 10.6 into the pond |
| Bridges | side (3.2, -8.6), front (6.0, -1.6) |
| Pond and fishing spot | (10.6, 3.6) and (7.7, 3.6) |
| Beetle beats | (5.6, -8.9) to (11.0, -8.9); (9.8, -3.9) to (5.6, -4.6); (5.3, -5.6) to (9.3, -5.6) |
| Guard's beat | (13.0, -7.7) to (13.0, -5.1), the same offsets from the far rock as today |

- Red and purple are turned 70 degrees, not 90, so their doors still show.
- **Paths:** one along z 1.4 from the square to the front bridge, a spur to the counter, one to the pond, and one along z -8.6 to the side bridge.
- **Safe zones:** village x -14.3 to 3.2 and the full depth; pond x 3.2 to 14.3 and z -1.6 to the front. As now, they meet the danger zone along the middle of the creek.
- **Raider:** `steal_area` is x -6.8 to 2.2, z -6.6 to 0.4. Its edges are (-14, 1.4) and (-7, 6.6), its gates (-11, 1.4) and (-7, 5).
- **Pest edges:** (9, -10.9) and (14.5, -6).
- **Rules that must still hold** (`wild_test` checks them): every beat is more than whack reach from any safe place an elf can walk to; a beat passes behind and in front of the near rock; the guard's leash reaches the far rock but not the near rock's bridge side; a share of the far rock's spots go unseen by the guard for 3 s. New: from each rock, some spots are out of sight of the middle beat at each of its ends, so you can still sneak by timing. If a number above breaks one, move the beat, not the rule. (The middle beat moved in step 4: at z -6 both rocks were always in its sight from its near end, and 3 m is shorter than the 4 m a beat must be.)
- **Beetles a day:** `PestSpawner.max_by_day` goes from 1, 1, 2, 2, 3 to 2, 2, 3, 3, 4, besides the guard.

### Bins
- `ItemBin` gets `@export var size_scale = 1.0`: it scales the holder, sign, item picture, count and collision box together. The body's shape is resized, not its node scaled, since physics bodies shouldn't be scaled.
- The post office's four bins use 1.5 and stand at x -3.3, -1.1, 1.1 and 3.3 from its middle. The spore rocks, which are bins too, stay at 1.
- The gap between two bins is about 0.85 m, and an elf is 0.64 m wide, so you can walk between them.
- The post office's safe and deposit zone widens to 8.6 x 6.2 m to cover them.

### Coming out
- The customer's body is at its waiting spot at once, as today, so handing over, throwing and scoring don't change. Only its visual starts at the door and travels out.
- `Character.come_out(from: Vector3)` plays it over `@export var come_out_time = 0.7` (s): it grows from 0.3 to full size in the first 0.2 s, makes two hops of `come_out_hop = 0.5` (m) to its spot, and squashes a little on landing. The speech bubble shows when it lands. The offset goes on after `_animate()`, which resets `_visual` every physics frame, the way `_bob_greeting()` does. A knock-down cancels it.
- `Home.open_door()` swings the door out 100 degrees on its hinge in 0.15 s, holds it for 0.8 s, and shuts it in 0.25 s. Behind it is a flat dark doorway. Only mushroom homes do it; on a block home it does nothing.
- `CustomerSpawner` calls both when a customer comes out.

### Nagging
- A new child of `Character`, `CustomerNag` (`entities/characters/customer_nag.gd`), only on customers. While the customer waits, it makes them jump, squash and land, with the arms flung up. Like the hop out, it goes on after `_animate()` and `_wave()`, and a knock-down cancels it.
- The speech bubble rises with the jump: `head_top()` is measured from the body today, so it has to add the visual's height, or the head jumps into its own bubble.
- `interval = 8.0` and `interval_min = 3.0` (s); `jump = 0.6` and `jump_max = 1.0` (m; 0.35 and 0.65 at first, which barely showed from the 60 degree camera). Both run from the first to the second by urgency, 0 to 1.
- Urgency is how long this customer has waited over `full_after = 90.0` (s), capped at 1. In the day's last `frantic_time = 60.0` (s, on `Day`) it's 1 for everyone.
- First nag 4 s after coming out, plus 0.7 s for each customer already waiting, so neighbours don't jump together. No random numbers: they'd shift the level's fixed-seed rolls.
- It pauses while the customer is being handed a package, is knocked down, or the day has ended, and stops for good once they're served.
- Each jump plays `Sfx` `customer_nag` (gap 1.0 s, pitch vary 0.08), so a full square doesn't turn to noise. **Stand-in sound** until step 7.

## Look

- **Open door and dark doorway:** made with `ToyMesh` and `ToyMaterial` like the rest of the mushroom house; the doorway is a deep warm brown, not black.
- **The jump:** a toy bounce, squash and stretch, no new models.
- **Bins:** the same models, bigger. Check their bevels still look right at 1.5.

## Where it fits

- `camera/camera_rig.gd`; `world/neighbourhood/board_edge.gd`, `home.gd`, `mushroom_house.gd`; `entities/post_office/item_bin.gd`; `entities/characters/character.gd` and the new `customer_nag.gd`; `systems/delivery/customer_spawner.gd`; `systems/day/day.gd`; `common/audio/sfx.gd`.
- Shared scenes: `levels/greybox_board/greybox_board.tscn`, `layouts/wild.tscn`, `entities/post_office/post_office.tscn`.
- `greybox_board.tscn` and `wild.tscn` already have uncommitted editor re-saves (IDs and line order only). They go in with the first step that edits each file. `elf.tscn`'s re-save stays out.

## Steps

### 1. Camera (main session) [after: -]
- Already built with the playtest camera options (`4fec4c7`): fog, shadows, the near plane and the closest zoom move with the camera, with their tests. The rig finds the fog through the world's environment, not an export.
- Left: the 65 degree long lens becomes the scene's own camera. The options stay for comparing, with the old view as the last one. `board_size` and `focus` stay at today's board (24 x 18, aimed 2.3 m up) until step 3 moves the map.
- Files: `camera/camera_rig.gd`, `tests/camera/`.
- Done when: the board shows through the long lens with fog and shadows as they look today, on Forward+ and Compatibility. On both, look by name for flicker on elf rings, sight circles, lunge strips, paths and water, and for blurry shadows.
- Tests: fog and shadow distances follow the camera when the framing changes (fails if they stay fixed); the near plane is in front of everything on the board and its trees; with no environment set, nothing breaks; the existing framing checks.

### 2. Bigger bins (implementer) [after: -]
- Files: `entities/post_office/item_bin.gd`, `tests/packing/bin_size_test.gd`.
- Done when: a bin at `size_scale` 1.5 is 1.5 times bigger in every part, and one at 1 is unchanged.
- Tests: the collision box and the holder's bounds are both 1.5 times bigger (fails if only one scales); two bins with different scales don't share a shape; the body's node scale stays 1; an elf can still take from and deposit in a 1.5 bin.

### 3. The new layout (main session) [after: 1, 2]
- Files: `wild.tscn`, `greybox_board.tscn`, `post_office.tscn`, `board_edge.gd`, `camera/camera_rig.gd` (`board_size` and `focus`), `tests/layouts/wild_test.gd`, `tests/neighbourhood/board_edge_test.gd`, and any test with an old position in it.
- Done when: the game matches the mock, and every rule under Layout holds.
- Tests: all four homes' customer spots are on the board, safe and reachable on foot; no customer spot is hidden behind a home from the camera (a ray from the camera to the customer's chest); an elf fits between two bins; the front trees start `front_gap` further out; the walls don't move.

### 4. One more beetle (main session) [after: 3]
- Files: `wild.tscn` (the third beat), `systems/pests/pest_spawner.gd`, `tests/layouts/wild_test.gd`, pest tests that count beetles.
- Done when: Monday starts with two beetles and the guard, Friday with four.
- Tests: the count each day; three beats, all out of whack reach of safe places; from each rock, some harvest spots are further than `spot_range` from each end of the middle beat (a north-south beat between the rocks fails this for the far rock).

### 5. Coming out of the door (implementer) [after: 3]
- Files: `character.gd`, `home.gd`, `mushroom_house.gd`, `customer_spawner.gd`, `tests/characters/come_out_test.gd`, `tests/neighbourhood/home_door_test.gd`.
- Done when: a wave's customers hop out of opening doors to their spots.
- Tests: the body is at its spot on the first frame while the visual starts at the door; the visual ends exactly on the body; a package handed over or thrown mid-hop still counts; a knock-down mid-hop cancels it; the door opens and shuts again; a block home doesn't error.

### 6. Nagging (implementer) [after: 5]
- Files: `customer_nag.gd`, `character.gd`, `customer_spawner.gd`, `day.gd`, `sfx.gd` and a stand-in `customer_nag.wav`, `tests/characters/customer_nag_test.gd`.
- Done when: waiting customers jump and call out, faster as they wait and in the last minute.
- Tests: the first nag's time; `head_top()` rises by the jump's height; a customer who has waited `full_after` nags every `interval_min`; one who has just come out in the last minute does too; none while being handed a package, knocked down or after the day ends; none after being served; the level's random rolls are the same with and without it.

### 7. The nag's sound (main session, with the user) [after: 6]
- `/pick-sounds` for `customer_nag`: about 10 options from the user's library. Replace the stand-in.

### 8. Docs (docs-keeper) [after: 7]

## Out of scope / open questions

- No patience, tips or leaving customers. If nagging isn't enough pressure in play, tips are the next thing to try.
- No moving camera, and no new kinds of enemy.
- To check in play: whether four beetles and a guard are too many on Friday, whether nagging gets annoying over five minutes, and whether the longer walks need faster elves.
- The empty front-left strip below the square is left for later buildings.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 Camera | main session | - | Fog, shadows and near plane came earlier, in `4fec4c7` |
| 2 Bigger bins | implementer | 89k / 9 | None |
| 3 Layout | main session | - | Also `LostPackages.board_area`, which the spec missed; `focus` unchanged |
| 4 One more beetle | main session | - | Middle beat moved and lengthened to keep the sneaking rule |
| 5 Coming out | implementer | 169k / 31 | Two older tests now wait for the landing before looking for the bubble. The door is a 7 cm panel so it can swing |
| 6 Nagging | implementer | 134k / 15 | Jump raised from 0.35 and 0.65 m after looking at pictures. The sound is a stand-in (option A of round 1) until step 7 |
| 7 Nag sound | main session | - | User's pick, 2026-12-23: the cartoon voice or the finger whistle, at random |
| Playtest changes, 2026-12-23 | main session | - | These replace the numbers above. Nagging every 20 s down to 8, first after 8 s; bubbles sized in the world; the woohoo on a delivery. The post office moved back against the forest (bins 2.5 m apart, table and counter side by side), the side bridge to z -4.9, and the left thief's gate to (-8, 1.4), clear of the green house |
