# Spec: feedback sounds
Status: built. Branch: `feature/combat` (the user's choice: the sounds are playtested together with combat).

## Goal

The game gets its first sounds: 19 short ones, each telling players about something that matters. Nothing is there only for atmosphere, and there's no music yet. The user picked every sound by ear from their Sonniss GDC library.

What a player notices: a cheeky voice warns that the raider is coming, a screech says a beetle has seen someone, coins say a delivery paid. Someone looking at the other side of the TV still knows what happened.

Design refs: [mechanics](../../built/mechanics.md), [roadmap](../roadmap.md) ("Juice to add").

## Rules

### When each sound plays

| Id | Plays when | Sound |
|---|---|---|
| `count_tick` | the countdown shows 3, 2 and 1 (once each) | Wooden stick block |
| `go` | the day starts ("Go!") | Hand bell |
| `new_customers` | customers come out; once for a whole wave | Counter bell |
| `item_moved` | an elf takes anything into its arms with Grab; an item goes into an open box, by any way; an item lands in a bin (one per item) | Soft, low mouth pop |
| `box_packed` | a package is finished at the packing table | Tape tear and box drop |
| `delivery_paid` | a delivery result is worth more than $0 | Gold coins drop |
| `fish_cast` | the bobber lands on the water | Single drop splash |
| `fish_bite` | a fish bites | Water droplet |
| `thief_warning` | the "!" appears at a gate | Cheeky creature |
| `thief_grab` | the raider picks up a box ("Mine!") | Whir and grab with the cute voice |
| `beetle_alert` | a beetle or the guard spots someone (the start of ALERTED) | Insect screech |
| `beetle_windup` | a beetle or the guard rears up (the start of WINDING_UP) | Short screech that builds up |
| `beetle_dies` | a beetle or the guard is beaten | Insect screech, lower and slower |
| `whack` | a hit on a beetle, the guard or the raider counts, by a whack or a thrown package | Body punch |
| `whack_early` | Use is pressed with an enemy in reach before the recharge ring is full | Blocked punch |
| `elf_hurt` | an elf loses hearts and has some left | Little fighter bump |
| `knocked_out` | an elf loses its last heart (instead of `elf_hurt`) | Little fighter falls, dizzy wobble |
| `day_won` | the day ends with everyone served (every day, not only the last) | Casual game win and woohoo |
| `day_lost` | the day ends out of time | Party horn runs out of air |

`whack_early` was picked for the guard's "Clunk!", which combat round 2 removed. The user gave it this new use on 2026-12-22.

Silent on purpose: a wrong item, putting things down, chopping, swinging at nothing, a stolen or eaten box, a new empty box from the table, footsteps, menus.

### How they play

- Not positional: everyone shares one TV, so a sound is as loud wherever it happens.
- Each sound has a volume (`db`, starting at 0; after the first playtest `item_moved` and `fish_cast` are -8 and `fish_bite` -6), a `gap` (the shortest time in s between two plays; a play inside it is skipped) and a `vary` (how far each play's pitch is randomly shifted, as a share). They're one table in `Sfx`, like `GraphicsQuality.PRESETS`, so they can be tuned in one place.
- Starting values: `gap` 0.05 s, except `new_customers` 0.5 s, `beetle_alert` 0.3 s, `beetle_windup` 0.15 s and `item_moved` 0.04 s. `vary` 0, except `item_moved`, `whack`, `whack_early`, `elf_hurt` and the three beetle sounds, 0.06.
- `vary` uses its own `RandomNumberGenerator`, so it never shifts the level's random rolls.
- Paused game: sounds pause and carry on when it resumes.
- Between days, when the board reloads, a sound that's playing carries on.

### Volume

- The pause menu gets a row, "Sound: High". Left and right (keyboard, stick or d-pad, any controller) step through Off, Low, Medium and High, stopping at the ends. A tap or click on the row goes to the next one, and from High back to Off; on the left arrow it goes down one.
- Each change plays `item_moved` at the new volume, even though the game is paused, so players hear what they chose.
- It starts at High. Shares of full volume (starting values): 0, 0.3, 0.6, 1.0. Off mutes the Master bus.
- The choice is remembered in `user://sound.cfg` (in the browser on the web).

## Look

Only the pause menu's new row: the same font, colours and outline as its "Start / Esc to resume" hint, at the hint's size, with an arrow either side (drawn, since the game's font has none).

## Where it fits

- `common/audio/sfx.gd`: `class_name Sfx extends RefCounted`, static only, like `RunState`. **Not an autoload:** test scripts are compiled before autoloads exist, so any class naming one would fail to compile in the tests. It also means `project.godot` and the board scene, which have other work in progress, aren't touched.
  - `Sfx.play(id: StringName)`: the only thing game code calls. An unknown id is a `push_error`.
  - It lazily adds one `SfxPlayers` node (deferred, since a caller may be inside `_ready`) under the tree's root, holding a small pool of `AudioStreamPlayer`s (12, `pool_size`). Each play uses a free one, or the one that has played longest. A pool instead of `AudioStreamRandomizer`, so each play keeps its own pitch and it works with the web build's sample playback.
  - `Sfx.play_count(id)` and `Sfx.reset()`: how many plays got past the gap, for tests. Times are counted in physics frames, not wall-clock time, so tests are repeatable.
- `common/audio/sounds/<id>.wav`: 19 files, 44.1 kHz mono 16-bit, about 1.3 MB in all, already trimmed and levelled.
- `common/audio/SOURCES.md`: for each file, the Sonniss bundle, the original file name and the licence.
- `common/audio/sound_volume.gd`: `class_name SoundVolume extends RefCounted`, static, with the levels, `apply`, `load_choice` and `save_choice`, like `GraphicsQuality`.
- Everything else is a one-line `Sfx.play(...)` where the event already happens. No new signals.

| Sound | Where the call goes |
|---|---|
| `count_tick`, `go`, `day_won`, `day_lost` | `systems/day/day.gd`: when `ceili(_countdown)` changes to a value above 0, `_start_day`, `end_day` |
| `new_customers` | `customer_spawner.gd`: by `customer_spawned.emit` (the gap makes it one per wave) |
| `delivery_paid` | `deliveries.gd`: `_result`, if `points[result] > 0` |
| `item_moved` | `ElfGrab._take` (only if the elf ends up carrying), `ElfGrab.press` where a carried item goes into a box, `Package.hop_in_from`, and `DepositZone._hop` when the item lands |
| `box_packed` | `packing_table.gd`: `_seal`, once whichever way it leaves the table |
| `fish_cast`, `fish_bite` | `fishing_spot.gd`: the end of `cast_tick`, and the change to `Phase.BITE` |
| `thief_warning`, `thief_grab` | `thief_spawner.gd` `_start_warning`, `thief.gd` `_take` |
| `beetle_alert`, `beetle_windup`, `beetle_dies` | `pest.gd`: `_alert_to`, the change to `WINDING_UP` in `_update_chasing`, `knock_down` |
| `whack` | `pest.gd` `take_hit` and `thief.gd` `knock_down`, once the hit counts |
| `whack_early` | `elf.gd` `_handle_use`, by `_whack.pulse()` |
| `elf_hurt`, `knocked_out` | `elf_hearts.gd` `hit` |

## Steps

### 1. The sounds and the player (main session) [after: -]
- Files: `common/audio/sfx.gd`, `common/audio/sounds/*.wav` (with `.import`), `common/audio/SOURCES.md`, `tests/common/sfx_test.gd`.
- Main session because the clips come from the gitignored `review/sounds/round5/wav/`.
- Done when: `Sfx.play(id)` works for all 19 ids, in the tests and in a running game.
- Tests: every id in the table loads a stream, and every file has an id (fails on a typo or a missing file); a second play inside the gap isn't counted and one after it is; 20 plays at once never use more than `pool_size` players; the global random sequence is the same with and without plays.

### 2. Fight sounds (implementer) [after: 1]
- Files: `entities/hazards/pest/pest.gd`, `entities/hazards/thief/thief.gd`, `systems/thief/thief_spawner.gd`, `entities/elf/elf.gd`, `entities/elf/elf_hearts.gd`, `tests/hazards/hazard_sounds_test.gd`.
- Done when: the nine fight and raider sounds play on their events.
- Tests, by `play_count` before and after: spotting an elf counts one `beetle_alert`, then one `beetle_windup` per lunge; a whack that counts adds one `whack` and no `whack_early`; a press while the ring fills adds one `whack_early` and no `whack`; the last hit adds `whack` and one `beetle_dies`; losing a heart adds only `elf_hurt`, and the last one only `knocked_out`; the raider's "!" and its grab add one each.

### 3. Delivery and day sounds (implementer) [after: 1]
- Files: `systems/day/day.gd`, `systems/delivery/customer_spawner.gd`, `systems/delivery/deliveries.gd`, `entities/elf/elf_grab.gd`, `entities/package/package.gd`, `common/components/deposit_zone.gd`, `entities/post_office/packing_table.gd`, `world/props/fishing_spot/fishing_spot.gd`, `tests/delivery/delivery_sounds_test.gd`, `tests/day/day_sounds_test.gd`.
- Done when: the ten other sounds play on their events.
- Tests: a full countdown adds three `count_tick` and then one `go`; a wave of 3 adds one `new_customers`; a paid delivery adds one `delivery_paid`, and a wrong item none; taking an item, putting it in a box, and emptying a box of 3 into the bins add 1, 1 and 3 `item_moved`; setting it down adds none; packing adds one `box_packed`; a cast and a bite add one each; a passed day adds only `day_won`, and a lost one only `day_lost`.

### 4. Volume in the pause menu (implementer) [after: 1]
- Files: `common/audio/sound_volume.gd`, `common/audio/sfx.gd`, `ui/pause/pause_menu.gd`, `ui/touch_controls/touch_controls.gd` if taps need it, `tests/ui/sound_volume_test.gd`.
- `PauseMenu` gets `@export var sound_path := "user://sound.cfg"`, so the test uses its own file.
- Done when: the row changes the volume with the keyboard, a controller and touch, and it's still set after a restart. The main session checks a picture of the paused game.
- Tests: right at High stays High, left goes to Medium, and the Master bus volume matches; Off mutes the bus; a second menu with the same file starts at the saved level; a broken file gives High; left and right do nothing while the game isn't paused.

Steps 2, 3 and 4 share no files, but they're done one at a time so each can be reviewed.

`pest.gd` and `elf.gd` also belong to the combat work on this branch. Before steps 2 and 3, check `git status`: if a file the step edits has someone else's uncommitted changes, stop and ask. Commit only the step's own files, never `git add -A`.

## Out of scope / open questions

- Music, ambience, menu sounds, and the Deck's rumble.
- **For the playtest:** is the plop tiring on pick up? (Drop that one first.) Can people tell the beetle's three screeches apart? Are the sounds at the right volume next to each other? They're levelled by measurement, and nobody has heard them in the game yet.
- **Web:** browsers keep a page silent until the first click, tap or key press, so the first countdown there may have no sound.
- **Licence:** the clips come from Sonniss's GDC bundles. The 2016 to 2023 licence allows editing, commercial use without credit, and distributing over any public medium. The 2024 one (only the hand bell) allows use in a project and forbids selling the sounds as they are; it doesn't mention sharing the files. The first bundle (the counter bell and the droplet) only says "royalty-free single license". This repo is public, so those three files are visible in it.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | main session | - | - |
| 2 | implementer | 87k / 13 | none |
| 3 | implementer | 116k / 20 | none |
| 4 | implementer | 86k / 9 | tapping the left arrow turns it down |
