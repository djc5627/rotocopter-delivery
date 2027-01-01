# Spec: copter part upgrades
Status: approved (2026-12-31). Both halves built: the first on 2026-12-31, the second on 2027-01-01. Waiting for the user's playtest. Branch: `feature/copter-part-upgrades`.

## Goal
Weeks play too much alike at the start, and it isn't clear that the copter is what you're working for. So the copter becomes a customer.

- **The week starts with a whole copter made of junk.** You fix it up by Friday.
- **Each day two crates land beside it,** holding two versions of the same part. Each has an order. Fill one and that part goes on, there and then, for the whole team. The other crate leaves for good.
- **Each version changes how you play,** and the two always pull in opposite directions. You can read what both do before you choose.

It replaces the gold customer, scrap parts earned by passing a day, and the parts' old boosts. Nothing else is added: no new menu and no new button.

![The board](copter_part_upgrades/board.jpg)

![Each pair of parts: propeller, engine, wheels, horn](copter_part_upgrades/parts.jpg)

![The cards when you walk up](copter_part_upgrades/cards.jpg)

It's built in two halves with a playtest between them. The first half has the crates, the engine and the propeller. The second has the wheels and the horn.

## Rules

### The junk copter
- A new run starts with all four parts as junk (`RunState.PART_SCRAP`): barrel-lid wheels, a kettle, an umbrella and a cowbell. Junk does nothing for you.
- Passing a day no longer earns a part. A part nobody bought stays junk.
- The old boosts are gone, for junk and good parts: walking speed, carrying speed, throwing distance and the horn's extra 30 s.
- The flight keeps its rules: 10 miles for each junk part, 25 for each good one, so 40 to 100. Which version you picked makes no difference to the miles.

### The crates
- **When:** once the first wave is over on every day, Monday included. That's when all of its customers are served or have gone home, or when the second wave comes out (by itself or by the bell), whichever is first. Nothing stands there before that.
- **What they offer:** both versions of one part. Each day takes the next part in the run's shuffled order (`RunState.part_order`). Once the order has run out, a day offers the first part in it that's still junk, and with none left no crates come. With four parts that makes Friday the second chance.
- **Parts with no versions are left out of the order.** So in the first half's build, Monday and Tuesday offer the engine and the propeller in either order, and later days offer whichever was missed.
- **The orders:** each crate wants boxes of one single item, `DayPlan.crate_boxes = 3` of them (2 on Monday). The two crates want different items, picked from the day's open ones (`DayDemand.open_items()`). The pick has a generator of its own, seeded with `hash([day_seed, "crates"])`, so no other roll moves.
- **Filling one:**
  - Grab, facing a crate within `hand_over_range`, puts in every box from your arms that it still needs, at once.
  - Any loose sealed box it needs that comes to rest or lands within `take_range = 1.4` m of it hops in. That covers a throw, a lob and setting one down.
  - A box it doesn't need is ignored. Grab at a crate with only wrong boxes does nothing, and the crate's sign shakes.
  - Both crates can be part filled. Nothing is final until one is full.
- **A box that's in is counted, not kept as a `Package`,** so no raider, beetle or Grab can reach it. The crate remembers whether each was fragile.
- **No money** for the copter's boxes, and they don't count as customers served.
- **When one is full** its part is won (`RunState.win_part()`) at once, so a day that ends during the show still keeps it. The boxes in the other crate pop out onto the ground beside it as sealed boxes, as fragile as they were. That crate then floats off.
- **If the day ends with neither full,** both are gone in the morning, with what was in them.
- **Loose items** in your arms are set down by Grab as today, crate or no crate.
- **Crates are solid** once they've landed. As one comes down it gently pushes any elf or loose box out from under it.
- The bell doesn't care about crates: it can call a wave or end the day with a crate half full.

### The numbers for passing a day
The gold customer counted as one of the day's customers. Without them each day has one fewer, so `min_served` drops by one in both week plans and the number you can lose stays the same.

| Day (Wild) | Customers | Minimum | You can lose |
|---|---|---|---|
| Monday | 8 | 4 | 4 |
| Tuesday | 12 | 7 | 5 |
| Wednesday | 14 | 8 | 6 |
| Thursday | 16 | 10 | 6 |
| Friday | 17 | 11 | 6 |

### The eight parts
The title and the line are what the cards say.

| Part | Version | Id | Title | Line |
|---|---|---|---|---|
| Engine | 1 | `six` | Carry six | Twice as many at once |
| | 2 | `light` | Travel light | Run with one or none |
| Propeller | 1 | `lob` | Hold to lob | Throw a box anywhere |
| | 2 | `wind` | Wind up | Hand over, go very fast |
| Wheels | 1 | `pack` | Pack anywhere | Hold Use with your arms full |
| | 2 | `roll` | Finds roll home | What you gather comes to you |
| Horn | 1 | `freeze` | Freeze the town | Honk: all stops for 10 s |
| | 2 | `ready` | Everything's ready | Honk: it's all there to gather |

**Carry six.** `Elf.stack_size` goes from 3 to 6, for boxes and for loose items. Speed with a load stays 0.75 of walking.

**Travel light.** With one thing in your arms or nothing, you go at `light_speed_scale = 1.4` times `walk_speed` (4.2 m/s). With two or more you walk as today (2.25 m/s).

**Hold to lob.**
- A quick press throws as today. With this part it throws when the button comes up, not when it goes down, because the game has to see whether you're holding.
- Holding Use for `aim_after = 0.15` s starts aiming. You stand still, and a marker appears where a normal throw would land. The stick moves it at `aim_speed = 11` m/s, anywhere inside the board's edge.
- Within `aim_stick = 1.4` m of a waiting customer that something in your arms is for, or a crate that needs it, the marker sits on them and turns green. Otherwise it's orange.
- Letting go throws. The box is in the air for `air_time = 1.6` s, wherever it goes.
- From a stack it throws the box for whoever the marker is stuck to, or else the top one. Loose items can be lobbed too, so you can send a fish home over the creek.
- **It flies over homes and trees.** On its way up, and down to `lob_hits_below = 1.2` m, it touches nothing. Below that it lands, is caught or bonks as any throw does. The marker can't be put inside a home.
- It's graded and paid as a throw. In a fragile week it breaks if nobody it's for catches it.
- Grab stops the aim and does nothing else. Being hit, being knocked out or the day ending stops it too. The box stays in your arms, unless the hit knocks it out as today.

**Wind up.**
- Handing over a box by hand winds up the elf who did it, for `wound_time = 8` s. Another hand-over starts the 8 s again. It counts for a household once, and putting boxes in a crate by hand counts too. Throws and lobs don't.
- Wound up, you move `wound_speed_scale = 1.6` times as fast, whatever you carry. Hauling, harvesting and packing go `wound_work_scale = 2` times as fast, and each hit on a tree counts double. The chop dial keeps its beat.
- Nothing makes an elf faster than `fastest_speed = 5.4` m/s, so it doesn't run away with Travel light.
- The elf has a gold key turning on its back, which slows down as the time runs out.

**Pack anywhere** (second half).
- Holding Use with loose items in your arms boxes them up where you stand, with the same ring and the same time as the stump (`ItemSlots.seal_time`, so the tape gun helps). You can't walk meanwhile. A quick press still throws, as the button comes up.
- The whole armful is boxed in one go: if together they make a recipe they become one recipe box, else each becomes a box of its own. An item that makes nothing by itself stops the hold, and shakes.
- The stump still works.

**Finds roll home** (second half).
- Any loose item outside the post office that has lain still for `roll_after = 1.0` s rolls to its bin in a straight line at `roll_speed = 1.6` m/s, hopping over the creek and anything in the way. That's slower than walking it.
- Elves can still pick it up, and beetles and the raider still take it. One with no open bin stays where it is.

**The horn** (second half).
- Hold Use at the copter for `honk_time = 0.5` s to honk. It then needs `recharge_time = 60` s. The first honk is ready as soon as the part is on.
- **Freeze the town:** for `freeze_time = 10` s the customers' patience, the day's clock, the waves still to come, the beetles and the raider all stand still. The elves don't.
- **Everything's ready:** every tree drops the logs it has left, the net is full, the spore rocks are full and the fireflies sit still for 10 s.
- While it recharges, an empty-handed press shakes the horn and pops up the seconds left.

### What Use does
One button does all of this, so the order matters. The first line that fits wins.

| In your arms | What Use does, in order |
|---|---|
| Nothing | As today: the big fish, whack an enemy, the chop dial, then whatever is best to chop, catch, gather or box up. Then the bell. Then the horn, if the team has it. Then a swing |
| Loose items | A pile on the stump in front, a bell in front that can be rung, a horn in front that's ready. Else a quick press throws, and a hold packs (Pack anywhere) or aims (Hold to lob). Packing wins if the team has both |
| Sealed boxes | The same three. Else a quick press throws, and a hold aims (Hold to lob) |

What a press is for is decided as the button goes down, and stays so until it comes up. So holding on after a box is packed or the bell has rung never slides into aiming. A tap on the touch screen (`Elf._use_tapped`) is always a quick press.

A team with neither Hold to lob nor Pack anywhere throws as the button goes down, exactly as today.

### The moment a part goes on
The user picked "the full show" from the mock. The game never pauses for it. Times are from the last box going in, for `show_time = 3.0` s in all:

| At | What happens |
|---|---|
| Each box before that | The crate hops and rattles, harder with each box, and the junk part on the copter rattles with it |
| 0 s | The crate bursts into planks and straw. The part rises out of it, glowing gold |
| 0.55 s | It hangs over the copter, turning |
| 1.17 s | The junk part is knocked off and bounces away |
| 1.35 s | The part slams on: dust, a squash, a hop of the copter, and a nudge of the camera (`nudge = 10` px, fading over 0.35 s). **The ability works from here.** Its title pops up in gold |
| 1.35 s on | A gold ring sweeps over the board at 11 m/s. Each elf it passes glows and hops, with the title over it, and customers hop |
| 1.85 to 3 s | The other crate floats off under a red balloon |

## Look
Follow `docs/design/visual-style.md` and the stills above.

- **The board moves round** (`wild.tscn`, positions as x, z):

| What | Now | New |
|---|---|---|
| Copter | (2.4, 3.6), turned 12° | (-11.45, -8.2), turned 4°, 1.35 times as big |
| Left and right crate | | (-14.0, -7.25) and (-8.85, -7.25) |
| Tree1, Tree4 | (-13, -8.6), (-10.3, -8.9) | (1.0, 5.2), (3.7, 4.7) |
| Saw, WoodsGround | (-11.5, -7.7), (-11.4, -8.4) | (2.4, 6.1), (2.4, 5.2) |
| Tree2 and FrontTreeGround | (-1.6, 4.9) | (-5.0, 5.2) |
| Tree line (`BoardEdge.size.x`) | 28 | 30, so 1 m further back on each side |

- **The copter** has a tall mast, so what's on it can be seen: the propeller sits at (-0.05, 2.5, 0), where the flying one has it. The junk umbrella is 0.72 times its old size everywhere, the flight included. On the board only, it's tipped 14° towards the camera.
- **The crates** are open trays of rough planks with straw in them, 1.65 m wide, with the part itself set out on top. They arrive hanging from a balloon and land with a bump.
- **The parts:** a different toy for each version, as in the still. [part_models_mock.gd.txt](copter_part_upgrades/part_models_mock.gd.txt) has the rough shapes, sizes and colours that were in the picture. They need tidying, not redesigning. The same model goes on the copter, in the pause menu, on the results and in the flight.
  - Lob: two big spoons for blades, one holding a box. Wind up: a propeller with a big gold key. Carry six: the engine under a stack of boxes, with two arms. Travel light: the engine with white wings. Pack anywhere: an open cardboard box on wheels, with a roll of tape. Finds roll home: a plank on four wheels carrying a fishbowl and a jar. Freeze: an ice-blue horn with icicles. Everything's ready: a gold horn with a fish, a log and a jar tumbling out.
- **The signs:** over each crate, a white bubble with one sticker for each box it wants, and a green tick for each it has. No picture of the part. With an elf within `card_range = 2.2` m of either crate, both bubbles open into cream cards with the title, the line and the order. The cards must not cover the lamp bin or its sign.
- **Lob marker:** a flat ring on the ground with a dotted arc to it, orange, and green when it's stuck to someone.
- **No placeholders** when a half is finished. Sounds are picked with `/pick-sounds` before each playtest: a box going in, the burst, the slam, being wound up, and later the two honks. Until then they use existing ones.

## Where it fits
- **`PartVersion`** (new resource, `systems/copter/part_version.gd`): `id`, `title`, `line`, `model` and `crate_pose` (a `Transform3D`: how the model sits in its crate). The model's origin is where it fits on the copter, as `CopterPart.model`'s is. One `.tres` for each in `data/copter/versions/`.
- **`CopterPart`** gets `versions: Array[PartVersion]` (none or two) and `version(id)`. `model_at(level, version := &"")` gives the version's model for a good part. `boost`, `fine_amount`, `scrap_amount`, `Boost` and `effect_text` go.
- **`RunState`** gets `versions: Dictionary[StringName, StringName]` (part to version), cleared in `start_new_run()` **and** `reset()`. `win_part(id, version := &"")` sets both, and `has_version(version_id)` asks. `todays_offer()` follows the rule above. `earn_scrap()` goes. `copter_points()` stays as it is, so saved records still compare.
- **`PartCrate`** (new, `entities/copter/part_crate.gd` and `.tscn`, group `part_crates`): `setup(version, item, count)`, `needs(package) -> bool`, `take(package)`, `count_in()`, signals `box_in` and `filled`, plus `spill()` and `float_off()`.
- **`PartCrates`** (new, `systems/copter/part_crates.gd`): decides when crates come and what they want, sets them out beside the copter, wins the part (it asks `todays_offer()` once a day and keeps the answer), and emits `part_won(part, version)` at the slam. It takes over from `PartOffers`, group `part_offers` included.
- **None of these, nor `Copter`, may mention `Elf`.** Elf refers to them, and a circle can make Godot crash while quitting (see `DayBell`). `Package` is fine, as in `ItemBin`.
- **`CustomerSpawner.first_wave_over() -> bool`:** the second wave is out, or the first is and nobody from it is waiting or held over for a free home.
- **`ElfHandOver`** finds a crate in front as it finds a customer, and emits a new `Elf.boxes_put_in(crate)`. A waiting customer in reach comes before a crate.
- **`RunBoosts`** stops multiplying the parts' amounts. It sets each elf's `stack_size`, `runs_light`, `can_lob`, `winds_up` and `packs_anywhere` from `RunState.versions`, again on `part_won` and on any elf that joins. The upgrades stay as they are.
- **Speed** is worked out in `Elf.top_speed()`, from the load and the time left wound up. Never in `walk_speed`, which `RunBoosts` and tests read.
- **`ElfLob`** (new child node of the Elf) holds the aim and its marker. `ElfThrow` gets `lob_to(point)`. `ThrowArc.launch_velocity()` works from an angle, so it needs a second function that works from the time in the air. `Package` gets `lobbed`: until it's coming down below `lob_hits_below`, `_fly()` skips `_hazard_thrown_into()`, `_first_hit()` and `_find_catcher()` alike.
- **`Copter`** gets `show_parts(levels, versions := {})` and an exported `size` that scales the frame and the spots and sizes the collision box (never the node's own scale). `FlyingCopter` and `CopterCard` use size 1. `FlyingCopter.setup()` reads the versions from `RunState` itself, so the takeoff, the flight and the map need no change for them.
- **The mast:** the tall one goes into `copter.tscn`. `FlyingCopter` then loses `MAST_STRETCH` and `PROPELLER_AT`, or it would stretch it twice.
- **What reads the gold customer now:** `CustomerIcons` (the offer circle), `OrderTickets`, `PartTicket`, `BoxBubbles.is_wanted()`, `SideJobs`, `Hud`, `RunDebugSkip`, `DayBanner`, `DayResults`, `CopterCard`. `BoxBubbles` should ask the crates instead, so a box a crate needs gets its tick. `PartTicket` goes.

## Steps
Read `tests/CLAUDE.md` first. Each step is one commit. The suite passes after each.

### First half

#### 1. Versions in the data (implementer) [after: -]
- Files: `systems/copter/part_version.gd`, `systems/copter/copter_part.gd`, `systems/run/run_state.gd`, `data/copter/versions/{six,light,lob,wind}.tres`, `data/copter/{engine,propeller}.tres`, `tests/run/part_versions_test.gd`.
- Done when: the four versions load and a run remembers which was won. Nothing changes in play. Old functions stay for now. The versions use the good part's model until step 2.
- Tests: winning sets the level and the version; a new run and `reset()` both forget versions (win one first); `model_at()` gives the version's model; every version has a title and a line.

#### 2. Four models (implementer) [after: 1]
- Files: `entities/copter/parts/{engine_six,engine_light,propeller_lob,propeller_wind}.tscn`, their `.tres`.
- Done when: they match `parts.jpg`, made of `ToyPart`s under a `ToyModel`, and sit right on the copter and in a crate. The main session judges pictures from the game's camera in both renderers.
- Tests: `tests/run/part_versions_test.gd`: each scene loads, stays clear of the other three parts when it's on the copter, and fits its crate with `crate_pose`.

#### 3. The crate (implementer) [after: 2]
- Files: `entities/copter/part_crate.gd`, `.tscn`, `tests/copter/part_crate_test.gd`.
- Done when: it lands, takes the boxes it needs, rattles, bursts, spills and floats off.
- Tests: a needed box set down within `take_range` goes in and its `Package` is gone; one just outside doesn't; a wrong one, a loose item and one more than it needs stay out; `filled` comes once; `spill()` gives back as many sealed boxes as went in, a fragile one still fragile.

#### 4. The signs (implementer) [after: 3]
- Files: `ui/crate_signs/crate_signs.gd`, `tests/ui/crate_signs_test.gd`.
- Done when: they match `cards.jpg`. It draws as `BoxBubbles` does.
- Tests: one sticker for each box, with ticks for those in; cards for both when an elf is near either, bubbles when it leaves; nothing once a crate is filled.

#### 5. When crates come and what they want (implementer) [after: 3]
- Files: `systems/copter/part_crates.gd`, `systems/delivery/customer_spawner.gd` (only `first_wave_over()`), `systems/run/day_plan.gd` (`crate_boxes`), `tests/copter/part_crates_test.gd`.
- Done when: in a small world, the pair comes at the right time with the right orders, and filling one wins it.
- Tests: nothing before the first wave is out or while one of it waits; they come when all are served, when all have given up, and when the second wave comes first; not once the day is over; two different items, the same for the same seed; the part is in `RunState` before the show ends; no crates with nothing left to offer.

#### 6. Boxes in by hand (implementer) [after: 3]
- Files: `entities/elf/elf_hand_over.gd`, `elf_reach.gd`, `elf.gd` (the signal), `tests/elf/crate_give_test.gd`.
- Done when: Grab at a crate gives all it needs from a stack and keeps the rest.
- Tests: two of three go in and the wrong one stays; with only wrong boxes nothing moves, and none is set down; behind the elf it doesn't count; a customer in reach comes first; the outline shows the crate; loose items are set down as today. Run it about 20 times and look for a crash on quitting (exit 139).

#### 7. The copter's new shape (main session) [after: 2]
- Files: `entities/copter/copter.gd`, `copter.tscn`, `flying_copter.gd`, `parts/propeller_scrap.tscn`, `ui/day_results/copter_card.gd`, `tests/copter/`.
- Done when: the mast is tall, `size` works, and versions show on the board, in the flight and on the results. `CopterCard.view_height` fits the taller mast. Compare pictures of the takeoff, the flight and the umbrella's flip with before.
- Tests: `flying_copter_test.gd` still passes; the propeller is at the same height on both; the collision box follows `size`.

#### 8. The moment (implementer) [after: 5, 7]
- Files: `entities/copter/part_show.gd`, `copter.gd`, `systems/copter/part_crates.gd`, `camera/camera_rig.gd` (`nudge(px)`), `tests/copter/part_show_test.gd`.
- Done when: it plays as the table says, with play going on under it.
- Tests: `part_won` comes at the slam and only once; the junk model is gone and the version's is on after it; the camera is back exactly where it was; a copter freed halfway leaves no errors.

#### 9. Carry six and Travel light (implementer) [after: 1]
- Files: `systems/run/run_boosts.gd`, `entities/elf/elf.gd`, `ui/box_bubbles/box_bubbles.gd`, `tests/elf/engine_parts_test.gd`.
- Done when: both work from `RunState.versions`, for elves there and elves that join. `RunBoosts` sets `can_lob` and `winds_up` too, for steps 10 and 12 to use. The old boosts stay until step 13b.
- Tests: a sixth box is taken and a seventh isn't; speed with none, one and two things, with and without the part; applying twice changes nothing. the bubble over six boxes shows all six (`max_pictures` is 3 today; use two rows if one is too wide). Picture: six boxes in the arms, with their bubble. If the tower hides too much, make it two piles of three.

#### 10. Wind up (implementer) [after: 6, 9]
- Files: `entities/elf/elf_wound.gd` and its key model, `elf.gd`, `elf_gather.gd`, `elf_pack.gd`, `elf_chop.gd`, `tests/elf/wound_test.gd`.
- Tests: only the elf who handed over is wound; a throw winds nobody; a second hand-over starts the time again; a crate counts; packing takes half the time; speed never passes `fastest_speed` with Travel light; it ends when knocked out.

#### 11. A box that flies over homes (implementer) [after: 1]
- Files: `common/utils/throw_arc.gd`, `entities/package/package.gd`, `entities/elf/elf_throw.gd`, `tests/delivery/lob_flight_test.gd`.
- Done when: `lob_to(point)` lands within 0.3 m of any open point on the board, `air_time` later.
- Tests, on the real board: from the post office to every home's doorstep it reaches the customer and is delivered; a normal throw at the same home still hits the roof; it can bonk a beetle where it lands but not one it flies over, nor one beside the thrower; a fragile one is caught by the customer it's for, and breaks beside them.

#### 12. Aiming (implementer) [after: 3, 6, 9, 11]
- Files: `entities/elf/elf_lob.gd`, `elf.gd`, `elf_reach.gd`, `tests/elf/lob_aim_test.gd`.
- Done when: it feels like the mock.
- Tests: a quick press throws once, as it comes up; without the part it throws as it goes down; the elf stands still while aiming; the marker stays on the board and out of homes; it sticks only to someone the load is for; a stack throws their box; Grab, a hit and the end of the day each stop it, with the box kept; holding on after packing or ringing never starts an aim; a touch tap throws; the stump and a bell that can be rung still come first.

#### 13a. The board moves round (main session) [after: 7]
- Files: `levels/greybox_board/greybox_board.tscn`, `layouts/wild.tscn`, `systems/flight/takeoff.gd`, `tests/layouts/`, other tests it breaks.
- Done when: the board matches `board.jpg` without the crates, and still plays with the gold customer.
- Watch for:
  - **Edges:** the walls move to x ±15, so `thief_edges`' (-14, 1.4) goes to -15 and `pest_edges`' (14.5, -6) to 15.5. `VillageSafeZone` must reach the new left edge, and `BoardGround.board_size.x` goes to 30 so the left crate stands on lawn.
  - **Camera:** an elf filling the left crate mustn't make it zoom out. Today it does from about x = -13.9. Try `edge_out = 0.1` and `edge_in = 0.14`, which count for the whole board.
  - **Takeoff:** its camera stands 6.2 m in front of the copter, which is now inside the yellow cottage (Home2). Hide the homes near it and anything in group `part_crates`, and ease the flying copter from 1.35 to 1 as the camera comes down.
  - **Walking distances** to the trees changed.
- Tests: an elf at each crate's spot doesn't zoom the camera out; nothing stands between the takeoff's camera and the copter.

#### 13b. Crates in play (main session) [after: 4, 5, 8, 10, 12, 13a]
- Files: `greybox_board.tscn`, `systems/run/run.gd`, `run_state.gd`, `run_boosts.gd`, both week plans, the tests these break.
- Done when: a whole week can be played with crates, and no gold customer comes. A run starts with junk, the old boosts are gone, and the minimums are the new ones.
- Tests: a board test that fills a crate and then uses the ability; no crates on the first frame of any day.

#### 14. Take out the gold customer (main session) [after: 13b]
- Files: everything in the last point of "Where it fits", `CustomerSpawner`'s part code, `Character.offer`, `DayPlan.part_from` and `part_to`, `PartOffers`, `CopterPart`'s old fields, `RunState.earn_scrap()`, and their tests.
- Done when: a search for `part_customer`, `offer_`, `scrap_amount`, `fine_amount` and `earn_scrap` finds nothing. Mostly deletions, so it may pass 200 lines.
- Tests: delete `part_customer_test.gd` and `part_ticket_test.gd`. Elsewhere take out only the gold customer's checks.

#### 15. What the screens say (implementer) [after: 14]
- Files: `ui/day_banner/day_banner.gd`, `ui/day_results/day_results.gd`, `copter_card.gd`, `ui/copter_strip/copter_strip.gd`, their tests.
- Done when: Monday's banner says "Fix up the copter by Friday!". The results show the big copter every evening, with today's part named under it ("Hold to lob! Throw a box anywhere."). The copter row counts good parts out of 4. The pause menu's strip has each good part's title under it.
- Tests: the texts with a part won and with none; the picture shows the version.

#### 16. Ready to play (main session) [after: 15]
- Pick the sounds with the user. Look at pictures of everything above in both renderers. Run the docs-keeper. **Then stop: the user plays it.** No release until the second half is in.

### Second half
Check these rules against the playtest before building them.

#### 17. Four models (implementer) [after: 16]
- As step 2: `wheels_pack`, `wheels_roll`, `horn_freeze`, `horn_ready`, with their versions. The order then has all four parts by itself.

#### 18. Pack anywhere (implementer) [after: 17]
- Files: `entities/elf/elf_pack.gd`, `elf.gd`, `run_boosts.gd`, `tests/elf/pack_anywhere_test.gd`.
- Tests: three fish become three boxes, a fish and a log become one recipe box; nothing is ever half boxed; a quick press throws; letting go early changes nothing; the stump comes first; it wins over aiming.

#### 19. Finds roll home (implementer) [after: 17]
- Files: `systems/copter/roll_home.gd`, `entities/package/package.gd`, `run_boosts.gd`, `tests/copter/roll_home_test.gd`.
- Tests, on the real board: from each place things are gathered, one ends up counted in its bin; it's slower than an elf carrying it; it can be picked up on the way; boxes and things with no open bin stay put.

#### 20. The horn (implementer) [after: 17]
- Files: `entities/copter/copter_horn.gd`, `elf_reach.gd`, `elf_pack.gd`, `day.gd`, `customer_spawner.gd`, `pest.gd`, `thief.gd`, `tree`, `fishing_spot`, `item_bin` and `firefly` scripts, `tests/copter/horn_test.gd`. Split it in two if it passes 200 lines: the honk with the freeze, then Everything's ready.
- Tests: the clock, patience, waves, a beetle and the raider all stand still and then go on; elves don't; it can't be honked again until it's recharged; each gathering place is full after the other one; with full arms Use honks only if it's ready and in front.

#### 21. Ready to play again (main session) [after: 18, 19, 20]
- As step 16. Then recheck the shop's prices, since the copter's boxes earn nothing and the old boosts are gone.

## Out of scope / open questions
- **For the playtest:**
  - Do players leave the copter until everyone is served, and is that a problem?
  - Is a day too hard without the old boosts and with 2 or 3 more boxes to make?
  - Does throwing as the button comes up feel late?
  - Is one version of a pair always the right pick?
- **Later:** the copter sagging and dripping until it's fixed, mending one of two bridges to choose the place, movable furniture, the marsh, stamps between runs.
- **Not doing:** a longer day, longer patience, a choice before Monday starts, anything about the raider.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | implementer | 64k / 10 | None. The crates' offer rule is `RunState.crate_offer()` until step 13b swaps it into `todays_offer()` |
| 2 | implementer | 181k / 45 | None. The engines sit turned 65° on the copter, or the wings and arms would hit the mast and the rear elf. Blades clear the crew's hats by only 1 to 2 cm, so the propeller can't go lower. In the crates all four are 1.3 times their size on the copter |
| 3 | implementer | 283k / 42 | `take_range` is 1.4, not 1.2: a box set down against the crate's side has its middle 1.25 m away and stayed out. A fragile throw at a crate that needs it goes in instead of breaking (`PartCrate.catch_thrown()`), without `Package.landed`. For step 8: wait `box_hop_time` after `filled` before `burst()`, and reparent the part first. For step 13a: `LostPackages.board_area` has to reach the new left edge |
| 4 | implementer | 165k / 34 | None. A long line goes on two rows and a long title gets smaller, so the second half's words fit too. For step 13b: `CrateSigns` goes after `BoxBubbles` in the board's scene |
| 5 | implementer | - | None. A crate filled by a box still in the air after the day has ended wins nothing. The spec's 3 s is longer for the other crate: it's off the screen about 3.7 s after the fill. For step 13b: `PartCrates` replaces `PartOffers` on the board, and `Run` copies `crate_boxes` to `PartCrates.boxes` |
| 6 | implementer | 155k / 29 | The outline goes round the tray and its part, not the tray alone: that drew a line across the part. Also changed: `elf_grab.gd`, `elf_outline.gd`. Facing a crate that needs none of your boxes, Grab does nothing else either: turn away to stack or set down |
| 7 | main session | - | `FlyingCopter` keeps `PROPELLER_AT`: tests and the crew's clearance read it. The pause menu's strip shows versions too. The umbrella only tips on the board's copter (`Copter.umbrella_tip`). Pictures of the flight and the umbrella's flip match the old ones, but for its size |
| 8 | implementer | 295k / 54 | None. Also changed: `Elf.cheer()`, `Character.cheer()`. A part hangs 5 m up, clear of the propeller, and the junk one is knocked towards the camera on the burst crate's side. The ring needs until 4.4 s to reach the far corner. To judge in play: the 10 px nudge and the elves' hop, in which a carried box stays put |
| 9 | implementer | 208k / 38 | None. A load of more than three stands in two piles side by side (`Elf.max_pile_height`): the six-box tower hid the elf. Its bubble has two rows. A part won in a version already gives no old boost. For the playtest: Travel light (4.2 m/s) outruns the fireflies' dart (3.4), so they can be run down |
| 10 | implementer | - | None. The key is made on the first winding, so the flight's crew has none. Its sound is `umbrella_flip` until step 16. To judge in play: the key nearly vanishes edge-on for a moment, twice a turn, when the elf faces us with boxes | 
| 11 | implementer | - | None. Two small gaps left as they are. A long lob can clip a home or tree standing just before its landing spot in the last 1.2 m (9 of 1406 open spots from the post office). With three at one home, one thrown from the far right for a certain customer can go to a housemate who wants a surprise |
| 12 | implementer | - | The marker also keeps out of the overgrown corner. A tap throws as the button comes up. lob_aim_test takes 4.6 s, over the 2 s guide. |
| 13a | main | - | The raider's front way in moved left of the tree now at (-5, 5.2). The pond safe zone reaches the new right edge too. The gap behind the copter is 1 m, enough for an elf, and nobody can be shut in when the crates land. For a moment as a takeoff starts, the hidden yellow cottage leaves its shade on the grass |
| 13b, 14 | main | - | Done together in one commit: most checks the crates broke were about the gold customer that 14 takes out. The group `PartCrates` is in is now `crate_droppers`. The old boosts (walking, carrying, throwing, day length) went with their fields, so scrap and good parts without a version do nothing |
| 15 | implementer | 197k / 49 | None. The big copter stands beside the rows, since under them it doesn't fit a phone. Copter and Best show good parts out of 4, worked out from the points, which are still what's saved and compared: an old best of 7 or 8 points can't be beaten until the second half. The pause strip is two by two, so its titles can be read |
| 16 | main | docs-keeper 364k / 97 | Pictures looked at in both renderers. Docs brought up to date. The sounds were picked by the user in three rounds, 2027-01-01. No failed checks in 80 repeat runs; `copter_strip_test` crashed Godot on quitting in 3 of 20 |
| 17 | implementer | 242k / 56 | None. The new wheels are a cart on the camera's side only, and the horns are 0.72 times the mock's size on the copter, or they'd be in the crew. Pictures of all 16 pairings looked at in both renderers. At the far end of a honk in the flight a horn's bulb dips into the front elf, as the old ones' do |
| 18 | implementer | 216k / 35 | None. Also changed: `elf_lob.gd` (the two share one wait), `elf_reach.gd`, `package.gd`. Every item today makes something by itself, so the shake can't be seen yet. With the elf facing away, its box bubble covers part of a recipe's name |
| 19 | implementer | 297k / 56 | `LostPackages` skips what's rolling, instead of a rolling item blinking out of reach to fool it. Items hop over elves and customers too, and close ones for one bin set off 0.75 m apart. Nothing takes a rolling one but elves: beetles and the raider only go for sealed boxes. roll_home_test takes about 6 s, over the 2 s guide. To judge in play: hops over homes rise 3 to 4 m. Rolling makes no sound |
| 20a | implementer | 396k / 76 | None. The honk and Freeze the town, well over the 200 lines the spec guessed. Also changed: `household.gd`, `customer_nag.gd`, `patience_colors.gd`, `customer_icons.gd`, `day_dial.gd`, `hud.gd`, for ice-blue timers and a clock that counts the freeze down. `horn_range` is 1.3 m from the copter's body. Nobody goes home during a freeze. A frozen beetle can be beaten, and a raider knocked over in the ice stays down until the thaw. The 60 s count from the honk, the freeze included. The next day starts with it ready |
| 20b | implementer | 241k / 44 | None. A standing tree drops the logs it has left and is a stump, and a stump grows back full, so every tree has something to gather. The old tree and a hooked big fish are left alone. New: `common/components/ready_burst.gd`, a gold ring at each place. A net filled with nobody there is lost after its usual 14 s. To judge in play: still fireflies look only slightly brighter than flying ones |
| 21 | main | - | Pictures of each step looked at in both renderers. New `parts_together_test.gd`: a ready honk with Finds roll home, and freeze, six, pack and lob at once. No failed checks in 140 repeat runs of seven tests; `copter_strip_test` crashed Godot on quitting in 2 of 20, as before. Shop prices stay: serving everyone with every star still buys about one upgrade an evening (left over about $36, $78, $82 and $120). The two honks are Claude's guesses, with a first round of ten each for the user to pick from |
