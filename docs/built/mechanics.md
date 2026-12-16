# Mechanics as Built

How the game works today, with the current numbers. The [design docs](../design/gameplay.md) say what the game is meant to be; this says what's actually in it. Update it whenever a mechanic or a default changes.

Numbers are the defaults in the inspector (the scene's values where it overrides them), so check there before relying on one.

## The greybox board (main scene)

The game starts on the greybox board, the first test of the couch co-op game ([design](../design/gameplay.md)). It's a placeholder neighbourhood on one screen. Customers wait at the homes and elves deliver to them for a shared team score (see [Deliveries on the board](#deliveries-on-the-board)). The board plays a run: five days, Monday to Friday, one after another (see [The run on the board](#the-run-on-the-board)). Each day is a countdown, then the day's customers, ending on the bell or on the third strike (see [The day on the board](#the-day-on-the-board)). The test ride (the cart sections below) still runs from `levels/test_ride.tscn`, but it's no longer the main scene.

- **Two elves:** placeholder bodies (a capsule with a pointy hat and a flat ring under them). Player 1 is orange, player 2 blue.
- **Keyboard:** player 1 uses W, A, S and D; player 2 uses the arrow keys. Two people can share one keyboard.
- **Controllers join by pressing a face button** (A, B, X or Y). A controller no elf has gives it to the lowest-numbered elf without one, and its left stick drives that elf (stick deadzone 0.2). Pressing a button on a free controller after one disconnects claims the freed elf again.
- **Walking is relative to the screen:** up is away from the camera. An elf walks at up to 3 m/s, speeding up and slowing down at 30 m/s², and turns to face its way at 12 rad/s. It keeps facing the way it last walked when it stops. A half-tilted stick walks at half speed.
- **Bumping:** elves are blocked by homes, the post office, the board's edge, the walls of the layout (hedges, fence runs and gate posts; see [Layouts](#layouts)) and each other, and slide along walls. They don't push characters, and characters block them.
- **The board:** a 24 m by 18 m square of ground. Around its edge are three loose rows of pine trees, 2.2 m apart, placed by a fixed seed so they look the same every time. Invisible walls 3 m high on the edge keep the elves on the board. Trees have no collision of their own.
- **Homes:** five greybox homes and a post office, built from simple shapes (where they stand depends on the [layout](#layouts)) (walls, a prism roof, a door with a window either side, a doorstep and a mailbox post). A home defaults to 3 m wide, 2.5 m deep, 1.9 m walls and a 1.1 m roof, with a 1.4 m door. The post office is a small kiosk, 4.8 m by 2 m with 2.0 m walls and a 1.0 m roof, and no yard. It stands against the board's back edge, its back wall at z -9 and its front wall at z -7 (so its origin is the middle of the front wall), and its mailbox post stands beside it, 2.9 m to the left and 0.4 m out, at (-2.9, 0, 0.4). The five homes have a fenced front yard 4 m deep (the post office has none): the fence is 0.45 m high with a 1 m gate in the middle, and the mailbox stands on the fence line beside the gate. Without a yard, the mailbox post stands out in front of the wall, at (-1.6, 0, 1.8) from the home's origin (the middle of the front wall). Each of the five homes has its own bold roof colour (red, yellow, green, purple and teal), and the post office roof is slate grey (see [Addressed packages](#addressed-packages)).
- **Mushroom folk:** three bystanders (the same characters as the test ride) stand around the square. Customers aren't placed by hand; they come from the homes (see below).
- **Package shelf:** a long brown table that's the post office's counter, against the kiosk's front wall and centred on it, with five slots 0.9 m apart and packages resting on top 0.8 m up. It replaces the old package pile, so there's no pile on the board. The shelf holds the packages customers are waiting for (see [Addressed packages](#addressed-packages)).
- **No invisible walls:** the post office is at the board's edge, so every spot on the ground is reachable and the old invisible block behind the shelf is gone. A package that still ends up out of reach is returned by the safety net (see [Lost packages](#lost-packages)).
- **Camera:** a fixed three-quarter view looking down at 55 degrees, with a 40 degree field of view.
  - **Whole board** (the default): the camera frames the whole 24 m by 18 m board with 1 m to spare, and reframes if the window's shape changes.
  - **Zoom to fit** (Select / Back on a controller, or C): the camera follows the middle of the elves and moves in or out to keep both on screen with 3 m around each, but never closer than 10 m. It isn't the default and may be removed later.
  - **Tilt-shift** (R3 or T): a blur that keeps a band 6 m either side of the look-at point sharp, fading over 4 m. The blur is 0.12 strength.
  - A small, faint label in the top-left shows the camera mode, whether tilt-shift and aim assist are on, and whether patience is on, with the keys for each.
- **One screen, always:** the board never pans, scrolls or splits the screen.
- **Anti-aliasing:** 4x MSAA, for smoother edges (`project.godot`, `msaa_3d`).

## Layouts

The square, the camera and the screen are the same in every layout. What changes is where the homes, the post office, the shelf, the walls and the water are, so trips are longer and routes matter. The board has four layouts, in switching order. Split is the default: a new install, or a game with no saved choice, starts on it.

- **Split** (the default): two little neighbourhoods across a creek that runs off the right edge, with one bridge across it. Wading the creek is the other way across.
- **Open:** a plain square, every home a few steps from the counter, as the board was before layouts.
- **Far side:** the post office in a back corner and the homes spread out, the far ones a long walk from the counter, with one long hedge down the middle.
- **Winding:** hedge-lined lanes that branch, with a gate and two gaps, and some lawns that a throw over a hedge reaches far more directly than a walk.

**Switching:** hold **N** on the keyboard or **D-pad right** on a controller for a second (1 s) to switch to the next layout, or **B** or **D-pad left** for the previous one (both wrap round the list, so Winding's next is Split). On a phone, the next and previous map buttons do the same (see [Phone controls](#phone-controls-on-the-board)). That starts a new run on Monday with a score of 0, and reloads the board. The choice is saved, so the next time the game starts on the layout you last picked. The corner stamp (bottom right) shows the build's version, then the layout's name (e.g. `main · ceb8ea9 · Winding`). Holding for less than a second does nothing, so a stray press on the couch doesn't restart the run.

**Pacing:** each layout has its own week (see [The run on the board](#the-run-on-the-board)). All four are the same for now, the calmer starting week.

**Best run:** each layout keeps its own best run total. Open keeps the old key (`best_run`), so today's best carries over, and the others save as `best_run_<layout>` (e.g. `best_run_split`, `best_run_winding`).

**Walk distances (F3):** press F3 (D-pad down on a controller, or the "m" button on a phone) to show, over each home, the walking distance from the counter (the spot 1 m in front of the shelf's middle) to that home's gate (the middle of its yard's front edge, or 1 m in front of the doorstep for a home without a yard). The label reads e.g. `14.5 m · 9.7 s`: the metres, then the time to carry a package there at carrying speed. Each walk is also drawn as a line along the ground from the counter to the gate, in the home's roof colour. It's worked out around the obstacles once, each time the view is shown. "no path" in red means the home can't be reached on foot (and has no line). F3 works in every build.
- The walk is measured on a 0.25 m grid over the board. A cell is blocked if an elf's body (its radius, at 0.5 m height) would touch a building or a wall. Diagonal steps count as √2 cells, so the route can't cut corners.
- Creeks count as walkable and their push is ignored.

## Layout pieces

Pieces are placed by hand in a layout's scene, and can be resized in the inspector.

- **Hedge:** a green wall, 3.0 m long (`length`), 0.9 m high (`height`), 0.6 m thick (`thickness`). Elves can't walk through it. Packages fly over it, and land past it, so it's for throw-over shortcuts. It's on the fences layer, so the board thief hops it like a yard fence (its hop is 0.6 m high, lower than a hedge, so it can look like it clips through).
- **Fence run:** the same wall, 0.45 m high and 0.08 m thick, in the yard fence's colour.
- **Path strip:** a flat strip of path, 4.0 m long and 1.4 m wide (`width`), decoration only: no collision, and walkable.
- **Gate:** a gap in a wall, 1.2 m wide, with two posts and a door. The door has no collision: it swings open 90° while an elf is within 1.2 m (`open_range`), and swings shut when no one is near, over 0.25 s (`swing_time`). Gates between two hedges make a walk-through gap.
- **Creek:** a straight strip of water, 4.0 m long (Split's pieces are 4.2 m) and 1.6 m wide, flowing along its own length. Pieces are placed end to end (a little overlap) for bends. Water is walkable, but:
  - **Elves** in the water are pushed along the flow at 1.5 m/s (`push_speed`), on top of their own walking: faster with the flow, slower against it, and drifting when they cross it. Carrying makes no difference.
  - **Loose packages** (on the ground or settling, not in the air, in an elf's arms or on the shelf) drift along the flow at the same speed, and can be picked up anywhere along the water.
  - **The board thief** wades across, and is pushed sideways at the same speed, so a getaway over water is slower. It doesn't steer around the water.
  - Where pieces overlap, a body takes the push of the strongest piece it's in, never the sum of them.
  - **Drain:** a creek piece set to drain (its last piece) returns a loose package that reaches its downstream end: the package vanishes and its order goes back on the shelf if its customer still waits. Without a drain piece, a package stops against the board's edge wall.
  - An animated stripe shows the flow.
- **Bridge:** a plank deck across a creek, flush with the ground, 2.4 m long and 1.4 m wide. Elves and the thief on a bridge aren't pushed by the water. Packages under it still drift.

**Layout pieces in the board:** the board's edge walls (see [The greybox board](#the-greybox-board-main-scene)) still keep elves on the square. The layouts add walls and water inside it, never a bigger square.

## The run on the board

A run is the week the board plays, one day after another. A new run starts on Monday when the board loads with no run going.

- **Five days:** Monday, Tuesday, Wednesday, Thursday and Friday, each a little busier than the one before. There's no Sunday finale or boss yet.
- **Each day's numbers:** each day plays as described under [The day on the board](#the-day-on-the-board), with its own numbers from the table below. They're starting values in each layout's week (`data/run/layouts/<layout>_week.tres`), to tune in play. The four weeks are the same for now, and they're calmer than the first greybox week (one less waiting at the peak, 10 s more patience, 5 s more before a thief). The thief's delays are the first thief's delay after "Go!", then the gap after each thief is gone.

| Day | Customers | Phases (customers) | Waiting at once | Patience | Thief: first, then every |
|---|---|---|---|---|---|
| Monday | 11 | 3, 6, 2 | 1, 1, 2 | 55 s | 30 s, then 30 s |
| Tuesday | 14 | 3, 8, 3 | 1, 2, 2 | 50 s | 25 s, then 25 s |
| Wednesday | 15 | 3, 9, 3 | 2, 2, 2 | 48 s | 23 s, then 23 s |
| Thursday | 17 | 4, 10, 3 | 2, 3, 2 | 46 s | 21 s, then 21 s |
| Friday | 20 | 4, 12, 4 | 2, 3, 3 | 44 s | 20 s, then 19 s |

- **Between days:** when a day ends with the bell (not on Friday, and not on three strikes), its results screen shows the day's name and "done", the day's numbers and the run total so far, and a button reading "Start Tuesday" (or the next day's name) starts the next day. That's the only between-day step for now; there are no perk or equipment choices yet.
- **Strikes reset each morning:** every day starts with none. The third strike in any day ends the run, though (see below).
- **Three strikes:** the run is over at once: "Three strikes!" on the results screen, with the run total, Days (the days finished by the bell, for example "2 / 5") and Best. "Play again" starts a new run on Monday. Nothing is carried over to the next run yet; long-term progression will soften that later.
- **Week done:** the bell on Friday ends the run as a win: "Week done!", with the same rows, Days "5 / 5" and Best. "Play again" starts a new run on Monday.
- **Run total:** the team score carries from day to day. The score at the top of the screen is the run total, and each day starts from the total so far. The results screen's Day score is what that day added.
- **Best run:** the best run total is kept on the device in `user://board_best.cfg` (key `best_run` on Open, `best_run_<layout>` on the others; see [Layouts](#layouts)). It's saved only when the run ends, and only if the total is above 0 and beats the saved one. "New best!" shows when it does.
- **Between reloads:** the run is kept in memory, so it survives the reloads between days, but closing the game drops it (there's no menu to quit a run yet). On the web, `?day=N` (1-based, clamped to the week) starts a new run on day N when the board loads with no run going.
- **Debug skip (for playtesting):** F2, or L3 and R3 pressed together on a controller, skips ahead. The current day ends as if the bell rang (its numbers so far count, and no strikes are added), and the next day starts at once, with no results screen. On Friday it ends the day by the bell instead, so "Week done!" shows. On the results screen it presses the button, once that's armed. On a phone it's a hold button in the top-right corner (see [Phone controls](#phone-controls-on-the-board)). The skip is on in every build for now (`enabled` on `RunDebugSkip`); turn it off before a public release. The L3 and R3 press together leaves aim assist and tilt-shift as they were: a stick press while the other stick is held doesn't toggle either.

## The day on the board

A day is one round on the board, and nothing is in play until its countdown ends.

- **Countdown:** the board loads with the elves free to walk, but no customers and no thieves. A big banner counts "3", "2", "1", one number a second, then shows "Go!" for 0.8 s, and the day starts. A smaller line above the count shows the day's name ("Monday"), during the count and "Go!". The morning prep is this plain countdown for now. An untimed prep is an idea for later (see [ideas](../project/ideas.md)).
- **Customers in phases:** the day has the customers in its row of the [run table](#the-run-on-the-board) (14 on Tuesday). On Tuesday, 3 come out one at a time (at most one waiting). Then 8 come out with up to 2 waiting at once, and the last 3 with up to 2 waiting. The first comes out at "Go!". A new one comes out 4 s after a waiting slot frees, whether it was served or gone. Where a phase allows more customers than are waiting, the extra ones come out 4 s apart.
- **Thieves:** the first is due the day's first delay after "Go!" (30 s on Monday, 20 s on Friday), and the rest come as described under [Board thief](#board-thief).
- **Strikes:** each customer who gives up (their patience ran out, or a thief got away with their package) is a strike. The strikes show at the top of the screen (see [Scoring](#scoring)). The third strike ends the day at once, and the run with it: "Three strikes!".
- **The bell:** when the last of the day's customers is served or gone, and none is still waiting, the day is done: "Day done!".
- **The day bar:** a wide strip across the top of the screen, above the score, fills from left to right with the share of the day's customers that have been served or lost. A "Bell" label sits at its right end. The score sits under the day (see [Scoring](#scoring)). The bar is empty during the countdown. It isn't a timer, and it doesn't count customers down. Left of the bar, mirroring "Bell", the day shows as "Monday · 1/5" (the day's name, then its number out of the run's days).
- **The sun:** the board's sun follows the day's progress (the day bar), not a clock, and swings steadily across the sky over the day. Sunrise and sunset are short: only the first 16% and the last 16% of the day are warm and low. During the countdown it's 25 degrees up and warm. When the countdown ends, the sun goes straight to where 16% of the day would put it (60 degrees, plain daylight), easing there over a few seconds, and stays there until the day's progress passes 16%; so the sunrise is over as the day starts rather than lasting through the first deliveries. From 84% it sinks back to 25 degrees, warm, at the bell. Between those, most of the day is plain daylight with the sun high (60 degrees). The sun is at full brightness all day, so it never dims, and its colour warms only at the ends. The sky's horizon warms with it at the ends. The sun eases toward the day's progress with a 3 s time constant, so one delivery (an eleventh of a Monday) never snaps the sun across the sky. It never goes dark: there's no night.
- **The day's colour:** the whole picture also takes a warm colour, so the time of day shows even where there are no shadows (the web build). It's a light overlay blended over the picture, not a multiply, so the ends of the day are lit a little rather than darkened. In the countdown and at the end it's sunrise (1.0, 0.62, 0.42) in the morning half or sunset (1.0, 0.5, 0.3) in the afternoon half, at 22% opacity. It fades to nothing in the first few seconds after the countdown and comes back from 84% of the day, so midday is untinted. The overlay sits under the HUD, so the text and popups stay their own colours.
- **Phone controls on the board:** on a phone the board has on-screen controls for player 1's elf (see [Phone controls](#phone-controls-on-the-board)).
- **When the day ends:** no new customers come out, the waiting customers' patience stops (their rings are hidden), and no new thieves come. A thief already out carries on, but nothing it does counts any more. Customers still waiting at the third strike stay on their doorsteps, with no ring, until the board reloads. Elves can still walk and deliver.
- **Results:** 2 s after the day ends, a results screen appears over the board. Its title is "Monday done!" (the day's name, at the bell), "Week done!" (the bell on Friday) or "Three strikes!" (red). The rows are Day score, Served (for example "11 / 14"), Strikes (for example "2 / 3"), Thieves stopped and Run total. At the end of the run, Days and Best are added, and "New best!" shows if the run beat the best (see [The run on the board](#the-run-on-the-board)). The button reads "Start Tuesday" between days and "Play again" when the run is over. The panel is centred on the screen and scales down (never up) to fit within 92% of the screen's width and height, so it isn't cut off in a short window (a phone in landscape included).
- **Best run:** kept on the device in `user://board_best.cfg` (key `best_run` on Open, `best_run_<layout>` on the others), and saved only when the run ends (see [The run on the board](#the-run-on-the-board)). Between days, no best shows.
- **Start or play again:** pressing the button, Enter, or any elf's action button reloads the board: on to the next day between days, or a new run on Monday after the run ends. A press only counts 0.8 s after the results appear, so one already in flight at the bell doesn't skip the screen. Each elf keeps the controller it had, so no one has to press A to join again. A controller that's no longer connected is forgotten.

## Deliveries on the board

Each elf has one action button: A on a controller, or Space for player 1.

- **Getting a package:** empty-handed within 1.4 m (flat) of a package on the shelf, a press takes the nearest one (unless a board thief is within 1.5 m, in which case the press shoves it instead; see [Board thief](#board-thief)). Walking past a shelf package doesn't take it. An empty-handed elf also picks up a loose package just by walking over it, once it has lain on the ground for 0.4 s, within 0.8 m, unless another elf is carrying it. An elf carries one package at a time, and walks at half its walk speed while carrying (1.5 m/s).
- **Handing over:** walk within 1.3 m of the waiting customer the package is addressed to and hold the button for 2.5 s. The customer turns to face the elf and bobs to greet them while a ring fills over their head. Then the package goes straight into their arms. Letting go, or walking out of reach, cancels. A press near a customer starts this hold rather than a throw, so a quick tap there does nothing.
- **Posting at a mailbox:** within 1.2 m of the mailbox of the waiting customer the package is addressed to, with no customer in reach, hold the button for 1 s. The package shrinks into the box and is gone, and the ring fills over the mailbox. With the aim assist off, thrown packages and lobs pass through mailboxes, so the mailbox is otherwise only ever a hold; with the aim assist on, a throw aimed at the right customer's mailbox can land in it and post the package (see Aim assist). A throw into another home's mailbox passes through it and lies loose.
- **Throwing:** with the aim assist off (the default), a tap throws the package 3.5 m straight ahead on a 50 degree arc, and it's graded where it lands. A package that hits a waiting customer drops at their feet, unbonked, and counts as lawn. With the aim assist on (L, or L3 on a controller), a tap throws at the target the elf is facing, and with no target it lobs the package 2.0 m ahead.
- **Aim assist (off by default):** when on, an elf picks a waiting customer or mailbox within 8 m and 50 degrees of where it faces, and a ring on the ground shows the odds of a hit while it carries a package. Close up the odds are 0.9 for a doorstep, 0.98 for a mailbox and 0.9 for a bystander, dropping further out to 0.25, 0.6 and 0.4. The odds are cut by up to 30% at full walking speed, so by up to 15% while carrying, since a carried package halves the top speed. A miss lands at a window, the lawn or the ground beside the target. The aim assist doesn't yet skip houses the package isn't for, so it can aim at the wrong one.
- **Landing:** a thrown package that lands loose lies for 4 s, then shrinks away.
- **Thieves:** a thrown package that hits a board thief knocks it over and bounces off, still loose. It never counts as a lawn or wrong-house landing (see [Board thief](#board-thief)).

### Scoring

The elves share one score, shown at the top of the screen. It starts at 0 on Monday and carries from day to day, so on the board it's the run total (see [The run on the board](#the-run-on-the-board)). It never goes below 0. Each result adds its points:

- Hand-over: +100.
- Doorstep (a thrown package caught by a customer): +100. Board customers don't catch throws, so this can't happen on the board yet.
- Mailbox (posted): +60.
- Lawn (a package landing on the customer's lawn or porch, or a throw that hits them and drops at their feet): +30.
- Window (a miss at a doorstep, with the aim assist on, that breaks the window it was aimed at; the customer shouts and keeps waiting): −20.
- Wrong house (a package landing on another waiting customer's lawn or porch, or dropped at their feet): 0. Popup "Not mine!" in grey.
- Bonk (any other hit, such as a bystander): 0.
- Gotcha (a board thief knocked over by a shove): +20.
- Nice shot (a board thief knocked over by a thrown package): +60, three times the shove.
- Stolen (a board thief gets away with a package): 0, popup "Stolen!" in red. The price is the customer it costs (see [Board thief](#board-thief)).

Each delivery pops up its word, with the points under it in bigger gold text (red when lost). A "Missed" count sits under the score, shown only once it's above 0. On the board, which has a day, the score moves off to the left: it sits under the day ("Monday · 1/5"), right-aligned to the bar's left end, so the middle of the screen (the post office counter) stays clear. The strikes take the Missed count's place: three X marks, 36 px, centred right under the bar, struck ones red and the rest dim grey, with the newest popping when it's struck (see [The day on the board](#the-day-on-the-board)).

### Addressed packages

Each package a customer waits for belongs to that customer.

- **Colours:** the five board homes have bold roof colours: red, yellow, green, purple and teal. Each package takes its home's roof colour on its box, which is 0.6 m wide, 0.42 m tall and 0.48 m deep. No roof uses an elf's colour (orange or blue).
- **The shelf:** when a customer comes out, a package addressed to them goes on the shelf at the post office, in the first of its five slots that's free. If every slot is full, the order waits in a queue and goes on the shelf when a slot frees. Shelf packages sit still, touch nothing, and aren't picked up by walking past (see Getting a package above).
- **Right house only:** a carried package starts a hand-over or a mailbox hold only at its own customer (or their mailbox). Pressing at a different waiting customer, or their mailbox, within reach starts nothing: that customer shouts "Not mine!" (at most once a second per customer), and the elf keeps the package.
- **Wrong house, thrown:** a throw that lands on another waiting customer's lawn or porch, or hits them and drops at their feet, scores nothing. The customer shouts "Not mine!" and the package stays where it fell, for anyone to pick up. A throw onto the right home's lawn or porch is a lawn delivery as before.
- **A customer gives up:** the package addressed to their home vanishes wherever it is: from the shelf (its slot frees for a queued order), from an elf's hands (the elf lets go), from a board thief's hands (it runs on) or from the ground. It shrinks away over 0.4 s. A thief that gets away with a package costs that customer this way (see [Board thief](#board-thief)). A package already delivered isn't affected.

### Customers and patience

- Customers wait each at their own home. On the board the day's phases set how many wait at once (see [The day on the board](#the-day-on-the-board)). A new one comes out at a random free home 4 s after a waiting slot frees, whether served or gone. Served customers' windows are mended. Board customers show no package icon over their head.
- Each waiting customer has a patience ring over their head, starting at the day's patience time (55 s on Monday, 44 s on Friday; see [The run on the board](#the-run-on-the-board)). It's green, turning yellow below half left and red below a quarter left. It pauses while an elf is handing over to that customer, and while patience is switched off.
- At zero the customer gives up: they go inside after a 1.5 s linger, shrink away over 0.4 s, and count as missed on the score (a strike on the board). Their package vanishes too (see [Addressed packages](#addressed-packages)).
- **Served customers leave on a balloon.** After a hand-over, a mailbox post or a lawn pick-up (where they grumble first), the customer shouts about their new job ("Promoted!", "A new job!", and so on). A Hollow Post balloon pops out of the package, and the customer strains on tiptoe before it lifts them off, drifting towards the Old Clock. They keep their cap on. Their ragdoll is removed once they're high up.
- **Patience toggle:** P, or D-pad up on a controller, switches patience off for every customer. Off, the countdown stops and the rings are hidden; on again, it resumes from where it stopped. With patience off on the board, only thieves can cause strikes. It's on by default.

## Board thief

A hooded thief sneaks in at the board's edge, steals a package and runs off with it. It's a separate thief from the cart game's (see [Thieves on the cart](#thieves-on-the-cart)), though it's drawn with the same look.

- **Coming in:** one thief at a time, from one of four points at the board's edge: in Open, the middle of the left or right side, or front left or front right (each layout has its own four points). When one is due, it picks its way in away from the elves. It picks at random among the points whose gate is at least 4 m from every elf (flat); if every gate is within 4 m of an elf, it takes the one farthest from its nearest elf. A big orange-red "!" bobs over that gate for 1.2 s as a warning, then the thief pops out of the trees, shouts "Hehe!" and walks in at 2.2 m/s (an elf walks at 3 m/s). It can be stopped from the moment it appears.
- **How often:** the first is due the day's first delay after "Go!", and the next is due the day's interval after the last one is gone (both per day, in the [run table](#the-run-on-the-board); on Tuesday, 25 s and 25 s). The warning shows when a thief is due, so it comes in 1.2 s after that. If there's nothing to steal when its turn comes, it waits until there is, and no warning shows until then.
- **What it's after:** the package nearest to it (flat) out of those on the shelf and those lying loose on the ground, as long as a loose one has lain for at least 1 s. Only packages inside its steal area count: in Open, the board from 9 m either side of the middle and from 7.5 m behind the middle to 6.2 m in front of it (Far side and Winding are wider: 11 m either side, 8.5 m behind and 7.5 m in front). It never goes for a package in an elf's arms, one in the air, or one a customer has claimed. If its target is taken or vanishes, it picks another at once. With nothing left, it lurks (see below).
- **Lurking:** with nothing to steal, it walks at 2.2 m/s to a spot by the nearest shelf: just past the end of the shelf's slots, on the end nearer it (0.8 m past the last slot), and 0.7 m out in front, so never in front of a slot. It shouts "Hmm…" on arrival and waits there, facing the shelf. The moment a package is stealable it goes for it. It waits up to 15 s, counted from arriving; then it shouts "Drat!" and leaves empty-handed. With no shelf on the board, it leaves at once with "Drat!". A thief that's knocked over while lurking runs off as usual.
- **Taking it:** it walks to within 0.5 m of the package (in front of the shelf slot, or right at a loose one) and rummages for 1 s, rocking from side to side. Then the real package goes over its head, in its house colour, and it shouts "Mine!". If that package goes while it's rummaging, it picks another.
- **Getting away:** it runs back the way it came, at 2.8 m/s, so players can see where it's headed. At the edge it's gone with the package, and that customer gives up at once and counts as missed (a strike on the board), even with patience switched off. An address-less package just disappears. If the customer has already gone, nothing more happens. Once the day has ended, a thief getting away changes nothing.
- **Guarding doesn't scare it:** it comes whether or not an elf is near the post office. Elves walk through it; it steers round characters within 1 m, hops over yard fences, and hops over hedges and fence runs too (see [Layout pieces](#layout-pieces)). It wades across creeks, which push it (see [Layout pieces](#layout-pieces)).
- **Shove:** an elf with empty hands who presses the action button with the thief within 1.5 m (flat) knocks it over, away from the elf, whichever way the elf faces. The shove comes before picking up from the shelf, so a press at the post office with a thief in reach shoves and takes nothing. The elf leans into it for a quarter of a second.
- **Throw:** a package that hits the thief knocks it over the same way, and the package bounces off, still loose, so it can be picked up and delivered. This works point blank too.
- **Knocked over:** it tips over in 0.2 s and lies there for 1.2 s. A package it's carrying drops loose where it stood, still addressed, and is picked up by walking over it. Then it gets up and runs off the way it came, empty-handed. It can't be hit or steal again.
- **Score:** knocking it over with a shove is "Gotcha!", +20. Knocking it over with a thrown package is "Nice shot!", +60, three times the shove. Both count as a thief stopped on the results screen. Getting away with a package is "Stolen!", 0 points, in red.
- **Its customer's package:** if the customer gives up while the thief has their package, it vanishes from the thief's hands and the thief runs on. Patience keeps running while the thief has the package.

## The handcart (shelved)

The handcart is in the code but off the board. Its scene (`entities/handcart/handcart.tscn`) is no longer placed on the greybox board, so nothing in the game uses it: no cart stands by the counter, and no elf can push, park or load one. It was taken off after a playtest, and it can come back as one node. See the [spec](../project/specs/handcart.md) for how it works and the [decisions](../project/decisions.md) for why it was shelved.

## Lost packages

A safety net for packages no one can reach, so a bad throw costs only time.

- **What counts:** a package lying loose (not flying, not in an elf's hands or a thief's, and not claimed or delivered), whose centre is more than 1.0 m above the ground (on a roof or the kiosk), or outside the board (x from -12 to 12 and z from -9 to 9), for 3 s.
- **What happens:** the package vanishes. If its customer is still waiting, the order goes back on the shelf for the same home (or into the queue if the shelf is full). If the customer is gone, the package just vanishes.
- **The timer:** it starts over if the package comes back within reach, or an elf picks it up.

## Phone controls on the board

On a phone, the board shows on-screen controls for player 1's elf only (player 2 has no touch controls yet). They're the same device rules as the cart's controls: shown in the web build on iOS or Android, once the screen has been touched, or with `?touch` in the page address (a mouse acts as a finger). They hide while a controller is in use and come back on touch. Held upright, the "turn your phone sideways" prompt shows and pauses the game, as on the cart.

- **Left half: a joystick.** Touch anywhere on the left half and a ring appears under the thumb, with a knob that follows the finger and stops at the ring's edge (110 px radius). Tilting it walks the elf that way. A small tilt (under 15% of the ring) doesn't move it. Lifting the finger stops the elf.
- **Right half: the action button.** Any touch on the right half holds the elf's action button for as long as the finger stays down. A quick tap is a press, and a hold covers hand-overs and mailbox posts. A ring (70 px radius) sits under the finger, gold while held. The debug buttons along the top right (below) take touches on them, so a touch there doesn't act the elf.
- **Debug buttons (for playtesting):** small round buttons (30 px radius) in a row along the top, starting 20 px from the top and right edges and running leftwards 24 px apart. Each shows with the other phone controls only when what it drives is on the board, and the row closes up around a missing one:
  - **Skip (">>")**, whenever the debug skip is on (see [The day on the board](#the-day-on-the-board)). Hold a finger on it for 1 s: a gold ring fills clockwise, and at 1 s the day skips, once, as the debug skip does on a keyboard.
  - **Next map (">")** and **previous map ("<")**, when the board has more than one layout. Hold for 1 s, with the same filling ring, to switch layout as holding N or B does.
  - **Distances ("m")**: a tap shows or hides the walk distances, like F3. Its ring is gold while they show.

  Lifting early from a hold button cancels it, and holding on doesn't fire again. A touch where a hidden button would be acts the elf as the rest of the right half does.
- **Both at once:** one finger on each half works, so a thumb can steer while the other holds the action.
- **At rest:** a faint joystick and action ring show in each half, so it's clear where to touch.
- **Play again:** the results screen's Play again button still takes taps, and the action half presses it too.

## The cart

- Rides along the road's centre line and steers freely within its width, at up to 3.5 m/s sideways. Cruise speed is 4.2 m/s, braking down to 2.8 and accelerating up to 6.3. With no input it eases back to cruise.
- Holding a throw drifts the cart, and the drift is the aim: the throw fires out of the cart's side, turned by the body's swing (1.5 times as far as the body turns). While drifting the cart eases down to 3 m/s. See [gameplay.md](../archive/cart-gameplay.md#current-aiming-being-tested-against-moving-targets) for how the drift builds and switches sides.

## Knocked off the cart

- A thief that grabs a package knocks the elf off the cart (see [Thieves on the cart](#thieves-on-the-cart)). The elf tumbles out onto the road on the side away from the thief, landing about 1.2 m out from the cart, spinning and ending on its side over 0.4 s. The camera kicks and a puff of dust rises where it lands.
- While the elf is off, the cart brakes to a stop at 12 m/s² (below the minimum speed too), and steering and throwing don't work. A throw being charged is dropped without throwing.
- After 1.5 s the elf hops back into its seat over 0.3 s, and the cart picks up again from its minimum speed of 2.8 m/s.
- If the cart is halted for the bell while the elf is off, the elf still climbs back, but the cart stays stopped.
- Nothing else knocks the elf off yet. Rams and bird hits still only slow the cart, and a bump never speeds up a stopped cart.

## The camera

- Sits 6 m behind the cart and 4 m up, looking 5 m ahead of it at road level, so upcoming characters and birds show early. It follows the cart closely and slides fully sideways with it, staying centred over the cart.
- The view is narrower than it was: 50 degrees field of view at slow speed, widening to 58 at full speed, when the camera also pulls back by 0.6 m more.
- Holding a throw shifts the view 0.5 m toward the side being charged.
- Hits kick the camera: a bonk with strength 0.6, a cart ram 1.0, and a cart ram into a mushroom bird 0.8.
- An optional shoulder offset can move the view sideways for an over-the-shoulder look. It's 0 (centred) by default and no scene sets it.

## Throwing

- Holding a throw button charges the throw. It lands out to the side of the cart at 3 m for a tap, growing to 13 m at full charge (0.9 s).
- The throw leaves at 15 degrees above horizontal. A landing ring on the road shows where it will land.
- Pressing the other throw button while charging switches sides and keeps the charge. Letting go throws.
- After a throw there's a 0.25 s pause before the next charge can start.
- A package that meets a mushroom bird on the way is knocked out of the air by it, so a bird between the cart and a customer blocks the throw (see [Mushroom birds](#mushroom-birds)).

## Deliveries

- A direct hit on a waiting customer is caught, and a balloon carries them off (Bonk, combo continues).
- A package landing within 2 m of a waiting customer, on open ground, is claimed: they walk over and pick it up, grumbling (Close enough, combo broken). A landing on a lawn or porch counts for that home instead.
- A package into a waiting customer's mailbox is a mailbox delivery, and raises the combo.
- A package landing on a waiting customer's porch is a delivery that keeps the combo. One landing on their lawn is a delivery that breaks it.
- A package landing on a home that isn't waiting, or anywhere else, is a miss and breaks the combo.
- Customers wear the red spotted mushroom cap and wave with a package icon over their head; mailboxes of customer homes have their flag up.

## Mischief

- Bonking a standing bystander with a package: 10 points. Knocking one over with the cart: 5, and the cart loses 35% of its speed. Hitting someone already down: nothing. The cart can knock over a waiting customer too, for the same 5 points; the customer isn't delivered.
- Bystanders wear other hats (gnome, beret, top hat, acorn) in other colours, on normal, tall or round bodies, picked by name so they look the same every run.
- Knocking a mushroom bird out of the air with a package: 5 points. Running one over with the cart scores nothing (see [Mushroom birds](#mushroom-birds)).
- Bonking a thief over with a package: 5 points, and that package is refunded to the supply (see [Thieves on the cart](#thieves-on-the-cart)).

## Mushroom birds

- A chubby bird with a red spotted cap and wings, its cap about as wide as a character's mushroom hat. Its collision reaches 0.6 m.
- Each bird hovers at head height (1.4 m) beside the road, bobbing and flapping its wings, and wanders back and forth across the road at 1.2 m/s between two spots, each 1 m beyond the road's edge on opposite sides. At each end it pauses for 1.5 s and turns round.
- When the cart is coming (ahead of the bird) and within 10 m, the bird stops, turns to face the cart and stares. Once the cart has passed, or it's out of range, it goes back to wandering.
- A package that hits a bird tumbles it out of the air: it falls spinning for 0.7 s and disappears, and the package bounces off. That's 5 points of mischief.
- The cart running into a bird makes it squawk "SQUAWK!" and fly up and away for 0.8 s, then it disappears. The cart loses half its speed (never below 2.8 m/s) and lurches, with a puff of spores and red cap flecks and a camera kick. It's a stumble, so there's no freeze-frame, and no points. For comparison, the cart loses 35% of its speed when it knocks over a person.
- A bird that's been bonked or rammed stays gone until the next lap starts, when it's back at its starting spot.
- The chunk places birds under its Troublemakers node. The test chunk has three, along the road at 12 m, 52 m (on the left) and 64 m.
- Not in yet: birds flying alongside the cart, dive-bombing, sound and real models.

## Thieves on the cart

The cart game's thief. The board has its own (see [Board thief](#board-thief)).

- A package thief, about the height of a mushroom folk (about 1.8 m to the hood tip), with a dark purple hooded cloak, a brown sack on its back and a package held over its head once it has one.
- It hides crouched in the undergrowth beside the road, with only a jiggling hood tip showing. It can't be hit while hidden.
- The test chunk has two: one on the right at 26 m and one on the left at 82 m, each 1.5 m out beyond the road's edge.
- When the cart is still before the thief's spot and within 14 m, it pops up, shouts "Hehe!" and becomes hittable.
- It then dashes sideways across the road toward the cart's side at 2.5 m/s, facing the cart. It can reach as far as 1.5 m past the other road edge, so a quick swerve of the cart (3.5 m/s sideways) can beat it.
- If the cart gets within 1.3 m of it while it's dashing, it takes one package from the supply (if there is one), knocks the elf off the cart and shouts "Mine!", holding the package over its head. With an empty supply it shouts "Bah!" and takes nothing. Either way it grabs only once per lap.
- If the cart passes its spot before it grabs, it shouts "Drat!" and runs off empty-handed.
- It flees diagonally ahead along the road, 25 degrees out toward the side of the cart it's on, at 3 m/s for 5 s, then disappears. It can be bonked while fleeing.
- A package that hits it while it's dashing or fleeing knocks it over: it tips 90 degrees away from the hit over 0.2 s, lies there for 0.8 s and disappears. The package that did it is refunded to the supply, scores 5 points of mischief, and can't be picked up again. A thief that's already down scores and refunds nothing.
- A thief carrying a stolen package drops it when it goes down. The package lands loose in the cart's lane, where riding over it picks it up.
- The cart touching a thief isn't a ram: there's no slowdown and no bump. Only the grab matters.
- Thieves come back at their spots at the start of each lap, like birds and bundles.

## Packages

The cart starts with 8 (shown at the top of the screen). Each throw uses one. With none left you can still hold a throw to drift, but letting go throws nothing. A package that lands loose lies on the ground for 4 seconds, shrinking away at the end, and can be picked back up by riding over it in that time (after its first 0.25 s on the ground). One a customer or mailbox took can't be picked up, and neither can one that knocked a thief over (it was refunded). Bundles of 3 sit on the road, placed so getting them means a detour or a dodge. They come back each lap.

## The shift

A shift lasts 60 seconds, counted down on a clock at the top of the screen that turns red and pulses in the last 10. There's no finish line: the road loops, fading to dark just before its end and back in on the start with a "Lap 2" banner, so a customer you rode past gets another chance next lap. Served customers stay served. When the bell rings ("DING!") the cart rolls to a stop and throwing stops.

## Customers and getting fired

At the bell, every customer still waiting (people and mailboxes with the flag up) counts as missed; the people stop waving and complain. Deliveries to people (caught or close enough) and to customers' homes (mailbox, porch or lawn) count towards the shift's minimum, 4 on the test route. Fall short and the results say "Fired!"; otherwise "Shift over!".

## Results screen

The results screen shows delivered (and how many direct), mailboxes, mischief, best combo, packages left, missed, the minimum needed and laps ridden, with a big "Ride again" button (or either throw button).
