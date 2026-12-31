# Spec: the copter flight
Status: built, played once (2026-12-30). Branch: `feature/copter-flight`.

## Goal
A won week ends with the copter flying, instead of a picture of it. The team watches how well the thing they built holds up: a short takeoff on their own board, a flight where each part has its moment, and a landing that is soft, bouncy or a crash. Then a clock-face map shows how far they got. Miles add up over won weeks towards a second place, the marsh.

It's watched, not played: the four parts alone decide the miles. The direction was agreed with the user on 2026-12-28, and the answers and looks here on 2026-12-30, from a playable mock made of the game's own models.

![A copter of scrap parts: takeoff, the four moments, and the crash](copter_flight/all_scrap.jpg)

![Two fine parts: bouncing, and losing parts](copter_flight/bouncy.jpg)

![Four fine parts: the loop, falling to bits after a perfect landing, and the map](copter_flight/soft_and_map.jpg)

The mock's code is in [mock_page.html](copter_flight/mock_page.html), without its pictures: `Sim` has the rules, and `flight()`, `landing()` and `takeoff()` the exact movements. Copy the movements from there where this spec gives none. Its lengths are in pixels: 75 to a metre.

## Rules

### When it plays
- **Friday's results come first** when the week is won. They keep their rows and the picture of the copter, but not its verdict, which would give the ending away. The button reads "Take off!".
- Then the takeoff, the flight, the landing and the map. The map's button is "New run", which starts one on Monday.
- A lost week has no flight. Nothing changes from Monday to Thursday.

### Miles
- A flight is 10 miles for each scrap part and 25 for each fine one: 40 to 100. A missing part (only possible with the debug tools) counts, and looks, as scrap.
- **The marsh is 80 miles away.** Three fine parts reach it in one week, and two weeks of scrap land exactly on it.
- Every mile is saved, past 80 too. On the map the copter waits at the marsh.
- **They're saved the moment the week is won,** once, before the results show. Skipping or quitting loses nothing and counts nothing twice.
- **Debug weeks save none:** any run that had debug money, used the debug skip to end a day, or started from `?day=N`. Its flight still plays, and its map shows where it would have got to.

### Lengths
The user's, from the mock, but for `opening_time`, added on 2026-12-30 after they saw the videos: the first bump came as soon as the clouds opened. 31.5 s in all. All are `@export` on `Flight` (the takeoff's on `Takeoff`).

| Part | Seconds |
|---|---|
| `takeoff_time` | 4.0 |
| `opening_time`, only flying, no caption | 2.5 |
| `moment_time`, for each of the four | 4.0 |
| `landing_time` | 6.0 |
| `map_time`, the copter moving on the map | 3.0 |

### The four moments
In this order, each with a caption at the bottom of the screen. The miles count up at the top all the while.

| Part | Fine | Scrap |
|---|---|---|
| Wheels | "The wheels skip off the treetops": two easy dips | "The barrel lids clatter over the treetops": five hard bounces, leaves flying |
| Engine | "The engine hums along": a gentle climb | "The kettle boils over and cuts out": it drops twice, trailing steam |
| Propeller | "A loop, just because it can" | "The umbrella flips inside out": "FWUMP", a long sinking wobble, then it flips back |
| Horn | "One honk and the birds scatter": "HONK!" | "The cowbell attracts pesky birds": five land on the copter, each with a jolt, weigh it down and peck at it so it shakes |

### Landings

| Fine parts | Landing |
|---|---|
| 4 | **Soft.** It floats down: "Perfect landing!". The crew hop off with their arms up. "creak...", and it falls to bits: "...clunk" |
| 2 or 3 | **Bouncy.** "BOING", "Boing", "boing", losing a part at each bounce, scrap ones first. The crew hop off and the rest falls to bits |
| 0 or 1 | **Crash.** "AAAAAA!", trailing smoke, "BOOM", a flash, smoke, and parts everywhere. The crew pop out sooty but fine. "cough" |

- A wooden sign stands where it lands: "55 miles", or "The marsh!" when this flight gets there, with pools behind it. Once the marsh has been reached, later flights land beside pools too.

### The map
- A big wooden clock face, looked down on: the woods at 12, the marsh at 3, the root caves at 6, the frost wood at 9 and the Old Clock in the middle. The last three are dark shapes, the two outer ones marked "?".
- The copter moves round the rim from where the last week left it to where it is now, drawing a dark line behind it.
- At the left, "+55" and "miles this week". At the right, the miles still to go, or "Reached!", "The marsh is found" and "Opens in a later update".
- Then the verdict, by fine parts:

| Fine | Verdict |
|---|---|
| 4 | "Flew like a dream!" |
| 3 | "Flew beautifully. Mostly." |
| 2 | "It flew! In places." |
| 1 | "More of a long fall." |
| 0 | "A kettle, an umbrella and a lot of hope." |

- "New run" can be pressed once the copter has stopped and `arm_delay = 0.8` s has passed.

### On board
- **The crew is who played:** each elf that walked, grabbed or used anything under a player's control that week. If nobody did, it's player 1. One plays alone: the front seat is taken and the tail is empty.
- **Grab** makes your elf hop and wave. **Use** honks: "HONK!" with the fine horn, "CLONK" with the cowbell. The horn or bell swings on each press. Both work through the takeoff and the flight, but not the landing, and never change the miles or the timing.
- **Skipping:** Start or Escape goes straight to the map, at any time, without asking. There's no pause menu during the flight. A press held from the results screen does nothing until it's let go.
- **On a phone:** a tap on the right half is Grab and on the left half is Use, and a small ">>" at the top right skips.

### Sound
The user chose to pick every sound before the flight is built (step 1). A sound for each of: the propeller starting, the engine running (loop), the kettle running (loop), the kettle cutting out, treetops brushed, barrel lids clattering, the umbrella flipping, the loop, the horn, the cowbell, birds taking off, birds landing, a bounce, the crash, a soft touchdown, falling to bits, and reaching a new place. And a tune for the flight, in place of the forest's.

## Look
All from the toy box (`docs/design/visual-style.md`), at sunset, as Friday's end is.
- **The copter in the air** is the board's own, with its trestles gone, its mast about twice as tall (the propeller 2.5 m up) so the crew fit under it, and the parts the run won. It's the same copter from the takeoff on.
- **The crew** are the elves' own models at 0.85 size, in their hat colours: player 1 in the seat, player 2 astride the tail behind the engine. Poses: sitting, one hand up, both hands up.
- **The takeoff camera** drops to a low view beside the copter, as in the first picture: about 10 degrees down, the copter in the middle, the post office behind. The HUD, the board's elves, beetles and raider are hidden. White clouds wipe over to the flight.
- **The flight camera** is side-on, 10 degrees down, and follows along. The copter stays left of the middle, flying right. Three rows of pines pass behind it at different speeds, under a pink sky with a low sun and clouds.
- **Its room:** the loop mustn't leave the screen or cross the miles.
- **Words:** a storybook's, chosen by the user from mocks on 2026-12-30. Captions are brown ink on a torn strip of the page with a big red first letter (`PaperStrip`, Berkshire Swash), and slide up from under the screen. The miles are on a tag of the same paper. Sounds and jokes ("HONK!", "FWUMP", "BOOM", "Perfect landing!") are chunky letters cut out of coloured paper, each at its own angle (`CutOutWord`, Chango). The map's words should match.

![The chosen words](copter_flight/words.jpg)

- **The map** is new: a carved wooden face with a small diorama for each place. No roof or hat colours on it.
- **Behind the map** is a night cut out of paper, as in a pop-up book: hills of pines, stars on strings, and cogs that turn, a gold one for the moon. The user chose it from mocks on 2026-12-30. It stays darker and calmer than the words.

![The map, with its paper night](copter_flight/map_night.jpg)

## Where it fits
- **The takeoff plays on the board; the rest is a scene of its own.** Changing scene frees the board, which keeps the web build light. `RunState` is static, so it survives the change.
- **`FlightPlan`** (`systems/flight/flight_plan.gd`, `RefCounted`): the rules and nothing drawn. Made from the parts and the lengths, it gives `miles`, `fine_count()`, `landing()` (SOFT, BOUNCY, CRASH), `phase_at(t)`, `share_at(t)`, `miles_at(t)`, `caption(part)`, `verdict()` and `length()`.
- **`MilesFlown`** (`systems/flight/miles_flown.gd`, static only): `total()`, `add(miles)`, `MARSH = 80`, and `path = "user://progress.cfg"`, section `flight`. An empty path keeps the total in memory only: `GameTest` sets that, so no test touches the real file.
- **`RunState`** gains `crew: Array[int]` (player indexes), `debug_skipped`, `is_debug_run()`, and `flight_from` and `flight_miles` (the total before this week, and what the week flew). A new run clears them all.
- **`Run`** notes who plays, and on a won week works out and saves the miles before `run_ended`.
- **`FlyingCopter`** (`entities/copter/flying_copter.tscn/.gd`): the copter as above. `setup(levels, crew)`, `spin` (turns a second), `flip_umbrella(on)`, `pose(player, pose)`, `hop(player)`, `drop_part(id)`, `fall_apart(power)`, `take_crew_off()`, `soot()`. Loose parts are moved by script, not physics, so every flight looks right.
- **`ElfFigure`** (`entities/elf/elf_figure.gd`): the elf's `Visual` from `elf.tscn` on its own, tinted and posed, with none of its scripts.
- **`Takeoff`** (`systems/flight/takeoff.gd`, a node on the board): plays on `DayResults.takeoff_pressed`, then changes to the flight's scene (`change_scene`, off in tests).
- **`Flight`** (`levels/flight/flight.tscn/.gd`): runs a `FlightPlan` against the clock, and drives the copter, the forest, the words and the map. `skip()`, and the signals `landed`, `map_shown` and `new_run`. Its parts are `FlightMoments` and `FlightLanding` (`levels/flight/`), `PassingForest` (`levels/flight/`, a few `MultiMesh` rows that repeat), `FlightWords` (`ui/flight/`) and `FlightSounds` (`levels/flight/`: the two loops and the tune; the rest go through `Sfx`).
- **`WorldMap`** (`ui/world_map/world_map.tscn/.gd`): `show_flight(from, miles, verdict)`.
- **`FlightButtons`** (`systems/flight/flight_buttons.gd`): Grab and Use for each of the crew, without elves: the `p1_*` and `p2_*` actions, the controller from a new `PlayerJoin.joypad_of(index)`, and taps.
- **`DayResults`**: `takeoff_pressed`, and no verdict. **`CopterCard`** loses its `VERDICTS`.
- **`RunDebugSkip`**: during the takeoff or flight it skips to the map, and on the map it starts a new run.
- No new input actions and no new physics layers.

## Steps

### 1. Pick the sounds (main session, with the user) [after: -]
- Files: `common/audio/sounds/*`, `common/audio/loops/*`, `common/audio/music/flight/*`, `common/audio/sfx.gd`, `common/audio/SOURCES.md`.
- `/pick-sounds` for the list under Sound, in rounds until each is chosen. The tune goes in a folder of its own so the pause menu doesn't list it.
- Done when: every one is in `Sfx.SOUNDS` or a file for `FlightSounds`, with its licence noted.
- Tests: the existing sounds test covers new entries.

### 2. The rules and the miles (implementer) [after: -]
- Files: `systems/flight/flight_plan.gd`, `systems/flight/miles_flown.gd`, `systems/run/run_state.gd`, `systems/run/run.gd`, `systems/run/run_debug_skip.gd`, `tests/test_base.gd`, `tests/flight/flight_plan_test.gd`, `tests/flight/miles_flown_test.gd`, `tests/run/crew_test.gd`.
- Done when: winning a week saves its miles, with nothing to see yet.
- Tests: all 16 sets of parts give the right miles, landing and verdict; the miles count up to exactly the total by the landing; a missing part counts as scrap; the lengths add up; a won week saves once, however often the day's end is reported; a lost one saves nothing; 40 and 40 reach the marsh; debug money, a skipped day and `?day=5` each save none, though a clean week does; the total survives being read again from the file; the crew is only who played, a beetle's knock doesn't count as playing, and an empty crew is player 1.

### 3. The copter that flies (implementer, picture by the main session) [after: -]
- Files: `entities/copter/flying_copter.tscn`, `entities/copter/flying_copter.gd`, `entities/elf/elf_figure.gd`, `tests/copter/flying_copter_test.gd`.
- Done when: pictures match the mock with all fine, all scrap and mixed parts, one and two aboard, in each pose, the umbrella both ways, and sooty.
- Tests: no trestles; each place has the model for its level; the propeller turns with `spin`, and nothing else does; heads stay under the blades; one aboard leaves the tail empty; a dropped part leaves the copter and comes to rest on the ground; after `fall_apart()` nothing is left in its place.

### 4. The flight's scene (main session) [after: 2, 3]
- Files: `levels/flight/flight.tscn`, `levels/flight/flight.gd`, `levels/flight/passing_forest.gd`, `levels/flight/flight_moments.gd`, `ui/flight/flight_words.gd`, `tests/flight/flight_test.gd`.
- The sky, forest, camera, miles, captions, big words and the four moments, fine and scrap. It ends where the landing starts.
- Done when: it plays like the mock at both ends (all fine, all scrap), on Forward+ and Compatibility, and holds 60 fps in the web build on this PC.
- Tests: over all 16 sets, the copter stays on the screen and clear of the miles, the loop too; each caption shows in its own moment; the forest has no gap at any point of the flight.

### 5. The landings (main session) [after: 4]
- Files: `levels/flight/flight_landing.gd`, `levels/flight/flight.gd`, `tests/flight/flight_landing_test.gd`.
- Done when: pictures of each match the mock, with one and two aboard.
- Tests: each number of fine parts gets its landing; bouncing drops three parts, scrap first; at the end nothing is left in the air and everyone aboard is standing, on the screen; the sign says the miles, or the marsh only on the flight that reaches it.

### 6. The map (implementer, picture by the main session) [after: 2]
- Files: `ui/world_map/world_map.tscn`, `ui/world_map/world_map.gd`, `tests/ui/world_map_test.gd`.
- Done when: pictures match the mock for a first week of 40, a second that reaches the marsh, and a later week.
- Tests: the copter starts at the old total and stops at the new one, and never past the marsh; 0 is the woods and 80 the marsh; the words for short of it, reaching it and past it; "New run" can't be pressed while it moves; everything fits at 4:3 and on a phone with a notch.

### 7. On board and skipping (implementer) [after: 5, 6]
- Files: `systems/flight/flight_buttons.gd`, `systems/players/player_join.gd`, `levels/flight/flight.gd`, `tests/flight/flight_buttons_test.gd`.
- Grab, Use, Start and taps, then the map and "New run".
- Done when: the scene plays from start to new run by itself.
- Tests: each player's button moves only their elf; someone not aboard does nothing; mashing both all the way changes neither the miles nor the length; a button held since before the scene does nothing until pressed again; a controller remembered from the board works; Start in any phase goes to the map with the full miles; "New run" starts on Monday with nothing kept but the miles.

### 8. From the board into the air (main session) [after: 7]
- Files: `systems/flight/takeoff.gd`, `levels/greybox_board/greybox_board.tscn`, `ui/day_results/day_results.gd`, `ui/day_results/copter_card.gd`, `systems/run/run_debug_skip.gd`, `tests/flight/takeoff_test.gd`, `tests/ui/day_results_test.gd`, and other tests that press "Play again" on a won Friday.
- Done when: a won Friday goes from the results to a new Monday through all of it, on the board, with pictures of the takeoff on both renderers.
- Tests: the button reads "Take off!" only when the week is won; the results show no verdict; the HUD, elves, beetles and raider are hidden; the crew on the copter is the week's; Start skips to the map; the debug skip gets through; a lost Friday goes straight to a new run.

### 9. Sounds in place (implementer) [after: 1, 8]
- Files: `levels/flight/flight_sounds.gd`, `levels/flight/flight.gd`, `levels/flight/flight_moments.gd`, `levels/flight/flight_landing.gd`, `systems/flight/takeoff.gd`, `ui/world_map/world_map.gd`, `tests/flight/flight_sounds_test.gd`.
- Done when: each sound plays on its moment, and the forest's music is back on Monday.
- Tests: each moment, fine and scrap, plays its own sound once; the kettle's loop stops while it's cut out; the loops and the tune end with a skip; both follow the pause menu's volumes.

## Out of scope / open questions
- **The marsh itself,** choosing where to start a run, and stamps. The map only shows.
- **A saved week.** Closing the game mid-week still loses it. Only the miles are kept.
- **More moments for each part.** One each for now, the user's choice.
- **Distances past the marsh.** The earlier sketch had 200 and 320 miles. Since the miles keep adding up, a team that plays a lot will have opened later places before they're built.
- **Is it worth watching every week?** 31.5 s is short, and Start skips it. The playtest should say after three or four won weeks.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | main session, with the user | - | Three rounds. The two engines are seamless loops in `common/audio/loops/`, and the bounce is `copter_bounce`, `_2` and `_3`. The tune isn't chosen yet |
| 2 | implementer | 143k / 22 | Only new presses while the day runs count as playing: Enter held since the results screen put player 2 aboard. Everything else as built |
| 3 | implementer | 141k / 23 | Players were counted from 0, but `player_index` and the crew start at 1: hat colours would have been swapped. A check for each hat added |
| 4 | main session | - | The test found the mock's loop touching the miles, so it rises less. Birds perch on the engine, hub and front hat when the propeller is fine. Also made: `PassingStrip`, `FlightSky`, `FlightBird` (`levels/flight/`) and `CloudWipe` (`ui/flight/`, for step 8 too). It first draws a frame of each moment behind the clouds (12 frames), or the web stalls as each thing appears. The web build ran at about 117 fps at 1080p, measured in headless Edge on this PC. The words were plain outlined text at first, and were redone as a storybook's after the user saw the videos. For step 5: a scrap horn leaves the copter 1.13 m low with five birds on it, and the landing has to start from there. For step 7: `show_at()` sets every pose each frame, so a button's wave needs a place in it. For step 9: no sounds while it draws ahead. For step 8: the web's Graphics button shows over the flight |
| 5 | main session | - | Outside its files: `FlyingCopter` (`moves_loose`, `age_loose()`), `ElfFigure` (one shared soot shader), `FlightWords` (`flash()`, and a word's share) and `FlightMoments` (the birds leave as it comes down). The copter sits lower once its wheels are gone, or it bounced on air. The bouncy copter falls to bits at 0.75, not 0.76, so a fine propeller is still by the end. `Flight` holds the last picture after the landing and sends `landed` once. The web wasn't timed again. For step 7: the landing has the crew's poses once they're off (`FlightLanding.is_crew_off()`), and `start()` takes the miles of the weeks before. For step 9: each bounce, the BOOM and the fall to bits is a `FlightLanding.Cue`, which also plays while it draws ahead |
| 6 | implementer | 227k / 42 | The user asked for more than a plain background, so the main session added `MapBackdrop` and `PaperCut` (`ui/world_map/`): each piece is drawn once, then only turned. The button's plain font changed to the storybook's. Also made: `MapFace` and `MapPlaces` (`ui/world_map/`). "Woods" is under its island, where the copter doesn't cover it. The notch was only tried with made-up sizes. For step 7: call `setup()` before `show_flight()`, set `map_time`, and use `press_new_run()` for Grab and Use. The map's first frame may hold the web up, and it can't be drawn ahead behind the clouds yet: it's on layer 2, above them |
| 7 | implementer | 219k / 31 | The wave was a hand on the cheek, too small to see who honked: now it's up in front of the face and swings, for 0.5 s. Also made: `FlightEnding` (`levels/flight/`: the fade, and the map drawn ahead). `TouchControls.is_touch_device()` is static, and remembers a touched web page across scenes, so the board's touch controls show at once after a reload. The web wasn't run. For step 8: `Flight.skip()` and `is_on_map()` are there for the debug skip, and the flight has no "turn your phone" prompt. For step 9: `honked` comes with every press, so mashing needs a limit on the sound; end the loops and the tune on a skip too, since `landed` isn't sent then |
| 8 | main session | - | The board's copter faces left, but the picture and the flight have it facing right, so it's swapped the moment the results close and the camera starts to drop. A skipped takeoff fades straight to the map (`Flight.starts_on_map`). Outside its files: the flight's scene has a `RunDebugSkip` of its own, `Flight.press_new_run()`, `FlightWords.shows_miles`, and `FlightButtons` puts the web's Graphics button away (`QualityMenu.put_away()`). The test found the pause menu can't be freed: the board's tickets hold on to it, so it's only switched off. The touch controls are freed, so the takeoff and flight have no "turn your phone" prompt. The web build and a real phone weren't tried. For step 9: `Takeoff.honked` is as `Flight.honked`, `Takeoff.left` says whether it was skipped, and with `starts_on_map` the flight sends `map_shown` while it's still in `_ready()` |
| 9 | implementer | 165k / 26 | The effects only: the tune is still to be picked. Its place is made (`common/audio/music/flight/`, `Music.play_interlude()`), and without a file the board's own track carries on. The user's choices for it, 2026-12-30: silly or jaunty, one for every flight, cut dead at the landing, so its fade is 0.15 s, not 0.4. The timing was checked in a recording, but only by its waveform. Four lid clatters, not five: the movement has four hard hits. When the tune is added: it goes in `Music.TRACKS`, `music_choice_test` has to allow it, and a CC BY one needs somewhere to show its credit. The web wasn't tried |
| Tune | main session | - | The user picked "Jumping Jamboree" by tcarisland (CC BY 4.0) from eleven, 2026-12-30, and approved the effects. It plays at the level they heard it at, louder than the board's music. The pause menu always shows its credit, and its debug title is smaller to make room. The user also wants music on the map now, which was to be silent: still to be picked |
| Map tune | main session | - | The user picked "Recorder Jam" by Of Far Different Nature (CC0) from two rounds, 2026-12-30. It starts as the map appears, after a landing or a skip, and is cut to loop at 32 s. Kidz Newz Cycle is kept for another screen |
