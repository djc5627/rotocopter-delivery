# Mechanics as Built

How the game works today, with the current numbers. The [design docs](../design/gameplay.md) say what the game is meant to be; this says what's actually in it. Update it whenever a mechanic or a default changes.

Numbers are the defaults in the inspector (the scene's values where it overrides them), so check there before relying on one.

## The greybox board (main scene)

The game starts on the greybox board, the first test of the couch co-op game ([design](../design/gameplay.md)). It's a placeholder neighbourhood on one screen. Customers wait at the homes until they're served, and elves deliver to them for shared team money (see [Deliveries on the board](#deliveries-on-the-board)). The board plays a run: five days, Monday to Friday, one after another (see [The run on the board](#the-run-on-the-board)). Each day is a countdown, then a five-minute clock while the day's customers come out in waves. The day ends early when everyone is served, or when the clock runs out with anyone still unserved, which ends the run (see [The day on the board](#the-day-on-the-board)).

- **Two elves:** placeholder bodies (a capsule with a pointy hat and a flat ring under them). Player 1 is orange, player 2 blue.
- **Keyboard:** player 1 uses W, A, S and D; player 2 uses the arrow keys. Two people can share one keyboard.
- **Pause:** Start on any controller, or Escape on the keyboard, pauses the whole game and shows "Paused" over a dimmed screen, with "Start / Esc to resume" under it. Press it again to carry on. Big text, so it reads from the couch. Only the board has it (`PauseMenu` in `levels/greybox_board/greybox_board.tscn`).
- **Controllers join by pressing a face button** (A, B, X or Y). A controller no elf has gives it to the lowest-numbered elf without one, and its left stick drives that elf (stick deadzone 0.2). Pressing a button on a free controller after one disconnects claims the freed elf again.
- **Walking is relative to the screen:** up is away from the camera. An elf walks at up to 3 m/s, speeding up and slowing down at 30 m/s², and turns to face its way at 12 rad/s. It keeps facing the way it last walked when it stops. A half-tilted stick walks at half speed.
- **Bumping:** elves are blocked by homes, the post office's bins, packing table and counter, the board's edge, the walls of the layout (hedges, fence runs and gate posts, the pond's bank, and the trunks of choppable trees and stumps; see [Layouts](#layouts)) and each other, and slide along walls. They don't push characters, and characters block them.
- **The board:** a 24 m by 15.2 m rectangle of ground, from z -9 at the back to z 6.2 at the front (its front edge was moved 2.8 m in so the closer camera shows it). Around its edge are three loose rows of pine trees, 2.2 m apart, placed by a fixed seed so they look the same every time. Invisible walls 3 m high on the edge keep the elves on the board. The border pines have no collision of their own; the choppable trees in the woods do (see [Choppable trees and logs](#choppable-trees-and-logs)).
- **Homes:** four greybox homes on Wild, built from simple shapes (where they stand depends on the [layout](#layouts)): walls, a prism roof, a door with a window either side, a doorstep and a mailbox post (`has_mailbox`, on by default; with it off, no post is built and nothing can be posted there). Its waiting customer stands on the doorstep, or `customer_distance` metres out in front of it. A home defaults to 3 m wide, 2.5 m deep, 1.9 m walls and a 1.1 m roof, with a 1.4 m door. On Wild they're [cottages](#cottages) instead. A home with a yard has a fenced front yard: the fence is 0.45 m high with a 1 m gate in the middle, and the mailbox stands on the fence line beside the gate. Without a yard, the mailbox post stands out in front of the wall, at (-1.6, 0, 1.8) from the home's origin (the middle of the front wall). Each home has its own bold roof colour (red, yellow, green, purple and teal); Wild's four are red, yellow, green and purple (`roof_color` in `levels/greybox_board/layouts/wild.tscn`).
- **Post office:** an open stand in the middle of the board, with no walls and no roof. Its item bins, packing table and package counter are described in [The post office](#the-post-office). It isn't a home, and it has no mailbox.
- **Bystanders:** three mushroom folk stand in the town square, placed by each layout. Customers aren't placed by hand; they come from the homes (see below).
- **Package counter:** a brown counter at the front of the post office, with three slots 1.05 m apart for packed boxes, so 3.15 m long (see [The post office](#the-post-office)). Packages wait there; there's no package shelf or pile on the board.
- **No corner blocks:** every spot on the ground is reachable, except the pond's water inside its bank, where a package that lands drains (see [The pond](#the-pond)). A package that still ends up out of reach is returned by the safety net (see [Lost packages](#lost-packages)).
- **Camera:** a fixed three-quarter view looking down at 65 degrees, with a 40 degree field of view (perspective).
  - **Whole board** (the default): the camera works out the distance that frames a 24 m by 18 m rectangle round the board's centre with 1 m to spare, then sits 1.08 times closer than that (`zoom`, pulled back from 1.19 so there's a margin at the top of the screen for the HUD), looking at a point 1.5 m up the board (`focus`), so the board's sides are cropped a little. It reframes if the window's shape changes.
  - **Zoom to fit** (Select / Back on a controller, or C): the camera follows the middle of the elves and moves in or out to keep both on screen with 3 m around each, but never closer than 10 m. It isn't the default and may be removed later.
  - **Tilt-shift** (R3 or T): a blur that keeps a band 6 m either side of the look-at point sharp, fading over 4 m. The blur is 0.12 strength.
  - A small, faint label in the top-left shows the camera mode and whether tilt-shift is on, with the keys for each.
- **One screen, always:** the board never pans, scrolls or splits the screen.
- **Anti-aliasing:** 4x MSAA, for smoother edges (`project.godot`, `msaa_3d`).
- **Removed:** the aim assist (L, or L3 on a controller), the patience toggle (P, or D-pad up) and the F3 walk-distance view (D-pad down, or the phone's "m" button) are gone, so there's no aim help for throws and customers don't give up.

## Layouts

The square, the camera and the screen are the same in every layout. What changes is where the homes, the post office, the walls and the water are, so trips are longer and routes matter. The board has one layout, Wild. Split and Open were deleted, so every test and every playtest runs on Wild.

- **Wild** (the only layout): a board in zones, in board space (x -12 to 12, z -9 at the back to 6.2 at the front). Each job has its own place:
  - **Town** (front left): four [cottages](#cottages) round a square, about (-7, 3), with the three bystanders. Every customer waits here, and no beetle comes in (see [Safe zones](#safe-zones)). The raider comes in through its left and front edges.
  - **Woods** (back left, x -12 to -3.9, z -9 to -2.3): a dirt-brown [ground patch](#ground-patches) with five [choppable trees](#choppable-trees-and-logs).
  - **Danger zone** (back right, x 4 to 12, z -9 to -2.55): a pale mauve [ground patch](#ground-patches) with the [spore patch](#spore-patch) near its middle, at (8.5, -6), and two beetle beats round it (see [Pests](#pests)). Only beetles come here. The creek runs down its left side and along its front.
  - **Creek:** down x 4 from the back edge to z -2.5, then along z -2.5 to x 9.2, then towards the front into the pond. Two bridges (see [Layout pieces](#layout-pieces)) cross it: the side bridge at (4, -8.1), from the woods' path, and the front bridge at (5.5, -2.5), from the post office's path.
  - **Pond** (front right): the [pond](#the-pond), centred on (9.2, 3.4), with the [fishing spot](#fishing-spot) on its left bank.
  - **Post office** in the middle: the open [stand](#the-post-office) at (0, 0, -3), facing the front. Both elves start on it, at (-1.2, -2.4) and (1.2, -2.4).

  The post office's lamp, spore jar and fishbowl bins are all stored (see [The post office](#the-post-office)). The old full-width creek, its single bridge and the homes across it are gone. Its homes are cottages, open on the board: no fences, gates or mailboxes, and customers wait a step out from the door (see [Cottages](#cottages)).

Far side, Winding, Split and Open have been retired (see [decisions](../project/decisions.md)).

**Switching:** hold **N** on the keyboard or **D-pad right** on a controller for a second (1 s), or **B** or **D-pad left**, to restart the run on Wild. With one layout there's no other to switch to, and the phone's map buttons don't show (see [Phone controls](#phone-controls-on-the-board)). The restart starts a new run on Monday with $0, and reloads the board. Holding for less than a second does nothing, so a stray press on the couch doesn't restart the run. The layout switch stays in the code for when there's more than one layout again.

**Pacing:** Wild uses the week in `data/run/layouts/wild_week.tres` (see the table in [The run on the board](#the-run-on-the-board)).

**Best record:** Wild keeps its best record under `best_days_wild` and `best_money_wild` (see [The run on the board](#the-run-on-the-board)). The old `best_run` key, which Open used, is no longer read, so an Open best doesn't carry over.

## Layout pieces

Pieces are placed by hand in a layout's scene, and can be resized in the inspector.

- **Hedge:** a green wall, 3.0 m long (`length`), 0.9 m high (`height`), 0.6 m thick (`thickness`). Elves can't walk through it. Packages fly over it, and land past it, so it's for throw-over shortcuts. It's on the fences layer, so the board thief and the pests hop it like a yard fence (its hop is 0.6 m high, lower than a hedge, so it can look like it clips through).
- **Fence run:** the same wall, 0.45 m high and 0.08 m thick, in the yard fence's colour.
- **Path strip:** a flat strip of path, 4.0 m long and 1.4 m wide (`width`), decoration only: no collision, and walkable.
- **Gate:** a gap in a wall, 1.2 m wide, with two posts and a door. The door has no collision: it swings open 90° while an elf is within 1.2 m (`open_range`), and swings shut when no one is near, over 0.25 s (`swing_time`). Gates between two hedges make a walk-through gap.
- **Creek:** a straight strip of water, 4.0 m long (Wild's pieces are 4.2 m, its last one 4.9 m) and 1.6 m wide, flowing along its own length. Pieces are placed end to end (a little overlap) for bends. Water is walkable, but:
  - **Elves** in the water are pushed along the flow at 1.5 m/s (`push_speed`), on top of their own walking: faster with the flow, slower against it, and drifting when they cross it. Carrying makes no difference.
  - **Loose packages** (on the ground or settling, not in the air, in an elf's arms or on the counter) drift along the flow at the same speed, and can be picked up anywhere along the water.
  - **The board thief and the pests** wade across, and are pushed sideways at the same speed, so a getaway over water is slower. They don't steer around the water.
  - Where pieces overlap, a body takes the push of the strongest piece it's in, never the sum of them.
  - **Drain:** a creek piece set to drain (its last piece) takes a loose package that reaches its downstream end. A packed box goes back on the counter (see [The post office](#the-post-office)), or loose in front of it if the counter is full; an unpacked item just vanishes. Without a drain piece, a package stops against the board's edge wall. On Wild the last piece is 4.9 m long and runs into the [pond](#the-pond), which drains what comes down in it.
  - An animated stripe shows the flow.
- **Bridge:** a plank deck across a creek, flush with the ground, 2.4 m long and 1.4 m wide. Elves and the thief on a bridge aren't pushed by the water. Packages under it still drift.

**Layout pieces in the board:** the board's edge walls (see [The greybox board](#the-greybox-board-main-scene)) still keep elves on the square. The layouts add walls and water inside it, never a bigger square.

### The pond

Wild's pond (`world/neighbourhood/pond.tscn`, class `Pond`) is a round patch of still water in the creek's colour, with no flow. On Wild it's centred on (9.2, 3.4) with `radius` 2.4 m.

- **Bank:** a solid ring, 0.9 m high (`BANK_HEIGHT`), that elves walk round, like a hedge. Packages fly over the bank and land on the water. Beetles and the raider don't collide with it, so their routes keep clear.
- **Draining:** a loose package that comes down in the water (touches down within 0.5 m of the ground, `TOUCH_HEIGHT`) is drained, like one at the creek's end. A packed box goes back on the counter (or loose in front of it if the counter is full). An unpacked item, such as a log, vanishes.
- **Fishing:** the fishing spot stands on its bank with its bobber out over the water (see [Fishing spot](#fishing-spot)).

### Ground patches

A ground patch (`world/neighbourhood/ground_patch.tscn`, class `GroundPatch`) is a flat coloured rectangle laid just over the ground to mark a zone. It has no collision, so elves walk across it at full speed. Wild has two: the woods (8.1 by 6.7 m, dirt brown) and the danger zone (7.95 by 6.45 m, pale mauve). The path strips run over the ground between them.

## The run on the board

A run is the week the board plays, one day after another. A new run starts on Monday when the board loads with no run going.

- **Five days:** Monday, Tuesday, Wednesday, Thursday and Friday, each a little busier than the one before. There's no Sunday finale or boss yet.
- **Each day's numbers:** each day plays as described under [The day on the board](#the-day-on-the-board), with its own waves from the table below. They're starting values in each layout's week (`data/run/layouts/<layout>_week.tres`), to tune in play. Every day is 5 minutes long (`day_length`, 300 s). The thief's delays are the first thief's delay after "Go!", then the gap after each thief is gone.

| Day | Customers | Waves: customers out at 5, 90, 150 and 210 s | Thief: first, then every |
|---|---|---|---|
| Monday | 10 | 2, 3, 3, 2 | 30 s, then 30 s |
| Tuesday | 11 | 2, 3, 3, 3 | 25 s, then 25 s |
| Wednesday | 12 | 3, 3, 3, 3 | 23 s, then 23 s |
| Thursday | 13 | 3, 4, 3, 3 | 21 s, then 21 s |
| Friday | 14 | 3, 4, 4, 3 | 20 s, then 19 s |

- **Between days:** when a day ends with the bell (not on Friday, and not when the clock runs out), its results screen shows the day's name and "done", the day's numbers and the run money so far, and a button reading "Start Tuesday" (or the next day's name) starts the next day. That's the only between-day step for now; there are no perk or equipment choices yet.
- **Out of time:** the run is lost at once when a day's clock reaches 0 with any customer still unserved (waiting, held over, or yet to come). The results screen says "Out of time!" in red, with the run money, Days (the days finished by the bell, for example "2 / 5") and Best. "Play again" starts a new run on Monday with $0. Nothing is carried over to the next run yet; long-term progression will soften that later.
- **Week done:** the bell on Friday ends the run as a win: "Week done!", with the same rows, Days "5 / 5" and Best. "Play again" starts a new run on Monday.
- **Run money:** the team's money carries from day to day within a run (see [Money](#money)). The money on screen is the run money, and each day starts from the total so far. The results screen's Money today is what that day added.
- **Best record:** the furthest day reached is kept on the device in `user://board_best.cfg`, as `best_days_wild`, with the run's money as `best_money_wild` for the tiebreak (see [Layouts](#layouts)). The best is the most days finished in one run; a run with the same days and more money beats it, and fewer days never does. It's saved when the run ends (out of time, or "Week done!"). "New best!" shows when the run beats it.
- **Between reloads:** the run is kept in memory, so it survives the reloads between days, but closing the game drops it (there's no menu to quit a run yet). On the web, `?day=N` (1-based, clamped to the week) starts a new run on day N when the board loads with no run going.
- **Debug skip (for playtesting):** F2, or L3 and R3 pressed together on a controller, skips ahead. The current day ends as if the bell rang (its numbers so far count), and the next day starts at once, with no results screen. On Friday it ends the day by the bell instead, so "Week done!" shows. On the results screen it presses the button, once that's armed. On a phone it's a hold button at the top right, under the order tickets (see [Phone controls](#phone-controls-on-the-board)). The skip is on in every build for now (`enabled` on `RunDebugSkip`); turn it off before a public release. The L3 and R3 press together leaves tilt-shift as it was: a stick press while the other stick is held doesn't toggle it.

## The day on the board

A day is one round on the board, and nothing is in play until its countdown ends.

- **Countdown:** the board loads with the elves free to walk, but no customers and no thieves. The day's 5-minute clock starts at "Go!", not before. A big banner counts "3", "2", "1", one number a second, then shows "Go!" for 0.8 s, and the day starts. A smaller line above the count shows the day's name ("Monday"), during the count and "Go!". The morning prep is this plain countdown for now. An untimed prep is an idea for later (see [ideas](../project/ideas.md)).
- **Fresh start:** the day's reset happens when "Go!" starts the day, not at load. Every stored bin goes back to 0, the spore patch and every tree are full again, and each elf's bag is emptied (see [Stored bins](#stored-bins), [Spore patch](#spore-patch), [Choppable trees and logs](#choppable-trees-and-logs) and [The bag](#the-bag)).
- **Waves:** the day has the customers in its row of the [run table](#the-run-on-the-board) (11 on Tuesday, 14 on Friday). They come out in four waves at 5, 90, 150 and 210 s after "Go!", each wave the size its row gives. Before each wave, the NEXT tickets at the top right of the screen (see [Next orders](#items-and-orders)) let the elves start packing for it. When a wave is due, as many of its customers come out at once as there are free cottages. The rest are held over and join the next wave, coming out at its time; those held over from the last wave come out one at a time as cottages free. Customers wait until they're served. There's no patience and no giving up.
- **Thieves:** the first is due the day's first delay after "Go!" (30 s on Monday, 20 s on Friday), and the rest come as described under [Board thief](#board-thief).
- **The bell:** once every wave has come out and every one of the day's customers is served, the day ends at once as a pass, even with time left on the clock. The banner reads "Day done!", and the results screen's title is "Monday done!" (the day's name), or "Week done!" on Friday. A thief that gets away with a box doesn't stop this, since the box isn't a customer (see [Board thief](#board-thief)).
- **Out of time:** when the clock reaches 0 and any customer is still unserved (waiting, held over, or yet to come), the day ends as "Out of time!" in red, and the run is lost (see [The run on the board](#the-run-on-the-board)).
- **The clock bar:** a wide strip across the top of the screen, above the money, fills from left to right with the time gone, so it's empty during the countdown. The time left shows on it as "3:42", rounded up, and reads "5:00" during the countdown. Left of the bar, the day shows as "Monday · 1/5" (the day's name, then its number out of the run's days). The money sits under the day, on the left (see [Money](#money)).
- **Customers left:** centred right under the clock bar, "4 customers left" counts the day's customers who aren't served yet, and reads "All served!" at 0. There are no strikes and no Missed count on the board.
- **The sun:** the board's sun follows the day's progress (the clock bar's share of the 5 minutes), not a clock, and swings steadily across the sky over the day. Sunrise and sunset are short: only the first 16% and the last 16% of the day are warm and low. During the countdown it's 25 degrees up and warm. When the countdown ends, the sun goes straight to where 16% of the day would put it (60 degrees, plain daylight), easing there over a few seconds, and stays there until the day's progress passes 16%; so the sunrise is over as the day starts rather than lasting through the first deliveries. From 84% it sinks back to 25 degrees, warm, at the bell. Between those, most of the day is plain daylight with the sun high (60 degrees). The sun is at full brightness all day, so it never dims, and its colour warms only at the ends. The sky's horizon warms with it at the ends. The sun eases toward the day's progress with a 3 s time constant, so it never snaps across the sky. It never goes dark: there's no night.
- **The day's colour:** the whole picture also takes a warm colour, so the time of day shows even where there are no shadows (the web build). It's a light overlay blended over the picture, not a multiply, so the ends of the day are lit a little rather than darkened. In the countdown and at the end it's sunrise (1.0, 0.62, 0.42) in the morning half or sunset (1.0, 0.5, 0.3) in the afternoon half, at 22% opacity. It fades to nothing in the first few seconds after the countdown and comes back from 84% of the day, so midday is untinted. The overlay sits under the HUD, so the text and popups stay their own colours.
- **Phone controls on the board:** on a phone the board has on-screen controls for player 1's elf (see [Phone controls](#phone-controls-on-the-board)).
- **When the day ends:** no new customers come out, no new thieves come, and the pests walk off the board (see [Pests](#pests)). A thief already out carries on, but nothing it does counts any more. Customers still waiting when the clock runs out stay on their doorsteps until the board reloads. Elves can still walk and deliver.
- **Results:** 2 s after the day ends, a results screen appears over the board. Its title is "Monday done!" (the day's name, at the bell), "Week done!" (the bell on Friday) or "Out of time!" (red). The rows are Money today (for example "$70"), Served (for example "9 / 10"), Thieves stopped and Run money. At the end of the run, Days and Best are added, and "New best!" shows if the run beat the best (see [The run on the board](#the-run-on-the-board)). The button reads "Start Tuesday" between days and "Play again" when the run is over. The panel is centred on the screen and scales down (never up) to fit within 92% of the screen's width and height, so it isn't cut off in a short window (a phone in landscape included).
- **Best record:** kept on the device in `user://board_best.cfg` (keys `best_days_wild` and `best_money_wild`), and saved only when the run ends (see [The run on the board](#the-run-on-the-board)). Between days, no best shows.
- **Start or play again:** pressing the button, Enter, or any elf's action button reloads the board: on to the next day between days, or a new run on Monday after the run ends. A press only counts 0.8 s after the results appear, so one already in flight at the bell doesn't skip the screen. Each elf keeps the controller it had, so no one has to press A to join again. A controller that's no longer connected is forgotten.

## Cottages

The board's homes are cottages, not the homes' default size (see [Homes](#the-greybox-board-main-scene)). They leave room for the post office stand and the town square.

- **Size:** 1.6 m wide, 1.5 m deep, 1.2 m walls and a 1.4 m roof, tall and in its roof colour. The invisible lawn in front of each cottage is 3 m deep (`yard_depth` on each home in `levels/greybox_board/layouts/wild.tscn`).
- **Open cottages:** no fence, no gate and no mailbox (`has_yard = false` and `has_mailbox = false` on each home in `wild.tscn`). The cottages stand open on the board. The town is a safe zone, so beetles never come near them (see [Safe zones](#safe-zones)).
- **Customers:** a customer waits 1 m out from the doorstep, not on it (`customer_distance = 1.0`), facing out. The invisible lawn still covers that spot.
- **Parts:** the door, two windows and the doorstep.

## The post office

The post office is one stand (`entities/post_office/post_office.tscn`). It's the place the packing loop happens: customers order an item, elves fetch it from its bin, pack it at the table and put the box on the counter, ready to deliver. Elves bring their gathered items here too, by walking in with them (see [Deposit](#deposit)).

- **Stand:** an open stand in the middle of the board, facing the front, with no walls and no roof, so elves can walk in from any side. Its safe zone is 7 by 4 m, centred on the stand, and is what walking-in deposits use (see [Deposit](#deposit)).
- **Inside:** along the back, the lamp, spore jar and fishbowl bins, 1.5 m apart, with open ground behind them. All three are [stored bins](#stored-bins) on Wild, so they hold only what elves have deposited. Spores still come from the [spore patch](#spore-patch) in the danger zone, and the bags carry them in. About 1.45 m in front of the bins stands the packing table, in the middle of the stand. About 1.4 m in front of the table is the package counter, with its three slots. The gaps are a little wider than planned, so an elf (0.64 m wide) fits between the bins, the table and the counter.
- **Group:** `post_office`. It's not a home.

### Items and orders

There are three items, each a small greybox model with a colour:

| Item | Colour | Size |
|---|---|---|
| Lamp | yellow | small |
| Spore jar | green | small |
| Fishbowl | blue | big |

- **Orders:** each customer who comes out wants one item, picked at random, each equally likely. While they wait, a flat 2D speech bubble floats over their head (`CustomerIcons`, a screen overlay on the board, so it casts no shadow): a round white bubble, 40 px across at the 1152x648 base size, with a thin dark edge (2 px), a small tail pointing down at the head and a picture of the item inside. Item pictures are rendered once from each item's 3D model (`ItemPicture`); a customer who takes any package gets a box picture. The picture fills 1.09 of the bubble's inside (`picture_share`; the picture has a transparent margin). The tail's tip sits 3 px straight up the screen from the top of the head (`head_gap`; `Character.head_top()`, 1.45 m up by default, `head_top_height`), so the bubble is centred over the head in the camera's view. It pulses smoothly about the tail's tip, 5% bigger and smaller once every 1.4 s (`pulse_amount`, `pulse_period`), each customer out of step with the others. Each bubble draws itself (a Node2D, not a Control, so it isn't snapped to whole pixels). It hides while the head is behind the camera. The order tickets list it too (see below).
- **Order tickets:** a row in the top-right corner of the screen, beside the clock bar (`OrderTickets`, `ui/order_tickets/`), so nothing of it stands on the map. One ticket per waiting customer, oldest on the left, up to five in all (`max_tickets`). A ticket is a 54 by 66 px card at the 1152x648 base size, 4 px from the next, in that customer's roof colour, with the item's flat picture on a paper square (the same `ItemPicture` as the speech bubbles). Five just fit between the clock bar and the screen's edge on a 16:9 screen, so bigger tickets would need a narrower bar, fewer tickets or a second row. The row keeps clear of a phone's notch. A ticket goes when its customer is served, and the row closes up. After the waiting customers' tickets come the next orders (see below).
- **Next orders:** the spawner picks orders ahead of the customers coming out. In a day of waves the row shows the whole next wave's orders (plus any customers held over), so before each wave every one of its orders is up; with no waves it's `order_preview` on `CustomerSpawner` (1 by default). The row shows them after the waiting tickets, in the slots left over (5 tickets in all), each a grey ticket marked NEXT underneath, so an elf can start packing that item before its customer comes out. When the customer comes out, the ticket turns into a normal one in their roof colour. There are no NEXT tickets once the day's last customer has come out.
- **Who takes what:** a customer takes only a packed box of the item they ordered. A box of any other item is refused (see [Wrong item](#wrong-item)). A customer who wants any package (for example, on a spawner with no items) takes any box.

### Bins and unpacked items

- **Bins:** one bin per item, showing that item's model on top (at 1.5 times its size, `model_scale` on `ItemBin`). An empty-handed elf within 1.4 m takes a new unpacked item with the action button. The post office's bins on Wild are [stored](#stored-bins), so they can run out. A bin can be switched off by a layout (hidden, not in reach), and the [spore patch](#spore-patch) is the bin that's gathered by holding instead.
- **Unpacked items:** an unpacked item is just the item's model, at 1.5 times its size (`unpacked_scale` on `Package`), carried in the arms like a package. It can't be thrown, lobbed, handed over or posted, and no customer takes one. An item gathered in the world (a beetle's drop) doesn't go to the arms: it goes into the [bag](#the-bag).
- **Putting it down:** with an unpacked item in hand, the action button puts it on the packing table if the table is within 1.4 m and empty (a log never goes on the table: see [Logs](#logs)). Otherwise the elf sets it down loose 0.6 m ahead, with no throw. An elf doesn't walk straight back up to an item it has just set down, until it has stepped away once.
- **Losing one:** an unpacked item that's lost or drains down the creek just vanishes (see [Lost packages](#lost-packages)).

### Stored bins

On Wild, all three post office bins are stored (`stored` on `ItemBin`). A stored bin holds only what elves have deposited (see [Deposit](#deposit)), so there's no item from nothing:

- **Count:** a big number on the front of the bin's crate (a `Count` label, 96 font size, greyed at 0), so it reads from the couch without covering the item. Other bins hide it.
- **Taking:** an empty-handed press takes one, as with any bin, and the count goes down. At 0 a press does nothing.
- **No regrow:** a stored bin never refills by itself.
- **Day reset:** every stored bin goes back to 0 at the start of each day (`start_stock` is 0), so stock never carries over. Carry-over is a later progression step.

### Spore patch

Wild's spore patch (`world/props/spore_patch/spore_patch.tscn`) is a low, mossy mound in the danger zone, past the creek, with the spore jars shown as three mushroom caps on it. It's gathered by holding, not by a press (see [Harvesting](#harvesting)), and it's the one bin that regrows. The post office's stored bins run out too, but never refill by themselves.

- **Stock:** three, and it starts full. The caps show how many are left.
- **Regrowing:** one comes back every 10 s (`regrow_time`) while it's below three. The clock starts when it drops below full and stops while it's full. At the start of each day it's full again.
- **Empty:** with no caps left it can't be harvested, and it shows no target marker.
- **Look:** no item model on top (`show_model` is off); the caps are the stock.

### Harvesting

Holding the action button at the spore patch harvests it (`harvest` on `ItemBin`, set on the patch):

- **Hold:** an empty-handed elf within 1.4 m (its pickup range) holds the button. A ring over the patch fills over 0.8 s (`harvest_time`), and each full ring puts one spore jar into the elf's bag. Then it starts again while the button stays held.
- **Stops:** when the button is let go, the bag is full, the patch is empty, or the elf walks out of reach. Letting go resets the ring: unlike packing, the progress isn't kept.
- **Two elves:** two elves at one patch share one ring.
- **Presses:** a press at the patch doesn't pick it or swing, and a hazard in whack reach is still whacked first. The target marker shows on the patch when the elf can harvest it.

### Packing table

- **Packing:** an empty-handed elf within 1.4 m holds the action button by the table with an item on it. A ring over the table fills over 1.5 s for one elf. Each extra elf holding at the same time adds the same rate again, so two elves take 0.75 s.
- **Pausing:** letting go pauses the ring and keeps its progress, and pressing again carries on.
- **Finished:** the item becomes a packed box of the same item and goes into the counter's first free slot. If the counter is full, the box is dropped loose 0.9 m in front of the table. The table is then free for the next item. Holding on after finishing doesn't start another; the button has to be let go and pressed again.
- **Nothing to pack:** an empty-handed elf who presses the action button at an empty table does nothing.

### Package counter

- **Slots:** three (`slot_count` on the post office's counter), 1.05 m apart, for packed boxes. Boxes on the counter sit still, touch nothing and don't age.
- **Taking:** an empty-handed elf takes the box that a press picks (see [Deliveries on the board](#deliveries-on-the-board)).
- **Returning:** a box that's lost or drained from the creek goes back into a free slot. With none free, it's dropped loose in front of the counter.
- **Thieves:** a board thief steals from the counter (see [Board thief](#board-thief)).

### Packed boxes

- **Look:** a paper box, 0.6 m wide, 0.42 m tall and 0.48 m deep, with a band in the item's colour and a small copy of the item on the lid, so it reads at a glance.
- **Address:** none. A packed box goes to any customer who ordered its item.
- **Mailbox:** a mailbox post hands the customer a fresh box of the same item.

### Big boxes

The fishbowl packs into a big box, 1.6 times as large (`big_box_scale`). It's slow to carry, short to throw and too big for a mailbox:

- **Carrying:** at half of walk speed (1.5 m/s), against 0.75 (2.25 m/s) for a small box.
- **Lob:** a big box is lobbed 1.0 m ahead (`big_lob_distance`), against 3.5 m straight ahead for a small box (see Throwing under [Deliveries on the board](#deliveries-on-the-board)).
- **Mailbox:** no mailbox hold, and a big box that lands in a mailbox zone counts as a lawn landing.
- **Hand-overs:** at the door, as for a small box.

### Wrong item

- **Thrown:** a box for an item the customer didn't order, landing on their lawn or porch or dropped at their feet, scores 0 and pops up "Wrong item!" in red. The customer shouts "Not mine!", and the box stays where it fell for anyone to pick up.
- **Carried:** an elf holding the wrong box at a customer gets "Not mine!" with no hold, as with the wrong house. The box stays in the elf's hands.
- **Unpacked item:** it's never thrown, handed over or posted, and it never serves a customer (see [Bins and unpacked items](#bins-and-unpacked-items)).
- **Stays in play:** a box that isn't taken stays where it is, for the next customer who wants that item.

## The bag

Each elf has a small bag for gathered items (`ElfBag`, a child of the elf, shown as "Bag" in `entities/elf/elf.tscn`). It's how things gathered in the world get to the post office, so an elf can gather several before walking back.

- **Size:** three slots (`bag_size` on `Elf`), one item each, the fishbowl included.
- **What goes in:** only gathered items. Those are a beetle's dropped lamp (walk over it, see below), a spore jar from the [spore patch](#harvesting), and a caught fish. Items from a post office bin never go into the bag, so an unpacked item can't take a slot it could never be deposited from.
- **Walking over a drop:** an elf that walks over a dropped item within 0.8 m (`walk_pickup_range`), once it has lain loose for 0.4 s (`walk_pickup_delay`), puts it in the bag. This works even while the elf is carrying a box. A gathered item never goes into the elf's hands: a press doesn't take it either.
- **Full bag:** a full bag leaves the drop on the ground, where it fades as any loose item does.
- **Icons:** a row of three slots floats 2.3 m over the elf (`icon_height`), 0.35 m apart (`icon_spacing`), turned to face the camera. A full slot shows a copy of the item's model at 0.4 scale (`icon_scale`). An empty slot is a faint disc (0.1 m radius, `empty_disc_radius`). The row hides when the bag is empty.
- **Lost:** a bag isn't emptied when a box is knocked out of the elf's arms. It empties only on a deposit, or at the start of a day, when every elf's bag is cleared.
- **Beetles:** an elf with only a bag isn't a target. Beetles don't go after bags (see [Pests](#pests)).

### Deposit

- **Where:** walking onto the post office stand (inside its safe zone) empties the bag. No button is needed. Elves deposit every frame while inside, so an item kept in the bag goes in once its bin is stored.
- **Into which bin:** each item goes into the active, stored bin of its item. An item with no such bin (for example a lamp on a layout where the lamp bin isn't stored) stays in the bag.
- **Popups:** one "+N" per item type deposited pops over the elf, in that item's colour. They're 2.7 m up (`deposit_text_height`), 0.4 m apart if there are several (`deposit_text_spacing`), in 64 font size.

## Fishing spot

A jetty plank on the left bank of Wild's pond, at (6.3, 3.4) facing the water, with a red and white bobber out over it (`world/props/fishing_spot/fishing_spot.tscn`). It's where fishbowls come from on Wild: the fishbowl bin is stored, so it only gets what's caught and deposited. One elf can fish at a time. It's played with one button:

- **Cast:** an empty-handed elf within 1.4 m (`reach`) holds the button for 0.5 s (`cast_time`), with a ring over the spot. The bobber then lands 1.8 m out, over the water.
- **Wait:** a random wait of 2 to 5 s (`bite_min`, `bite_max`). The bobber bobs gently while the elf waits. A press during the wait reels in empty: "Too soon!", in grey.
- **Bite:** the bobber dips and a "!" pops over it. The elf has 0.6 s (`bite_window`) to press.
- **Caught:** a press in that window puts one fishbowl in the bag, with "Caught!" in the fishbowl's colour.
- **Got away:** no press in the window gives "Got away!", in grey. A catch with a full bag also shows "Got away!".
- **Cancel:** letting go mid-cast, walking out of reach, picking something up or filling the bag ends the round with no popup.
- **Hands:** while an elf is fishing, every press goes to the fishing: it doesn't whack a beetle in reach, pick anything up or swing.

## Deliveries on the board

Each elf has one action button: A on a controller, or Space for player 1.

- **Getting a package:** empty-handed within 1.4 m (flat) of a counter box, an item bin or a packing table with an item on it, a press takes the one that's in front (see **What a press picks** below). Walking past a counter box doesn't take it. The spore patch is the exception: a press doesn't take from it, and it's harvested by holding (see [Harvesting](#harvesting)). A loose item on the ground isn't taken by a press at all: walking over it picks it up (see the target marker below).
- **What a press picks:** when more than one thing is in reach, the elf takes what's in front of it. A cone 120 degrees wide, 60 degrees either side of the way the elf faces (`facing_cone_degrees` on `Elf`), counts as the front. Anything in the cone beats anything outside it, and the nearest wins within each group. Something behind or to the side is only taken when nothing in front is in reach. Something right under the elf counts as in front. Picking covers counter boxes, bins and packing tables. A beetle or the raider in reach is whacked first (see [Whacking](#whacking)), and a choppable tree is chopped before anything is picked (see [Choppable trees and logs](#choppable-trees-and-logs)), so a press only picks when there's nothing to whack or chop.
- **Target marker:** a small cone in the elf's colour floats over whatever a press would take now: a package, a bin, a beetle or raider it would whack, a choppable tree it would chop, or the empty table in reach when the elf carries an unpacked item it can pack (not a log). It sits 0.6 m above a package, 2.1 m above a packing table, 2.8 m above a tree and 1.4 m above anything else, bobbing 0.06 m. It's hidden when nothing is in reach, or when the elf carries a packed box. An empty-handed elf also picks up a loose package just by walking over it, once it has lain on the ground for 0.4 s, within 0.8 m, unless another elf is carrying it or a pest is eating it. A gathered item (a beetle's drop) goes into the elf's [bag](#the-bag) instead, even while the elf is carrying. An elf carries one package at a time, and walks at 0.75 of its walk speed while carrying (2.25 m/s), or at half its walk speed with a big box (1.5 m/s).
- **Handing over:** walk within 1.3 m of a waiting customer who ordered the box's item (or any customer who wants any package) and hold the button for 2.5 s. The customer turns to face the elf and bobs to greet them while a ring fills over their head. Then the package goes straight into their arms. Letting go, or walking out of reach, cancels. A press near a customer starts this hold rather than a throw, so a quick tap there does nothing.
- **Posting at a mailbox:** within 1.2 m of the mailbox of a waiting customer who ordered the box's item, with no customer in reach, hold the button for 1 s. A big box doesn't fit a mailbox, so there's no mailbox hold for it. The package shrinks into the box and is gone, and the ring fills over the mailbox. A home with no mailbox (the Wild cottages) has no mailbox hold at all, and a box thrown at its customer or at the ground in front of it scores as a lawn delivery. Thrown packages and lobs pass through mailboxes, so the mailbox is only ever a hold. A throw into another home's mailbox passes through it and lies loose.
- **Throwing:** a tap throws the package 3.5 m straight ahead (`free_throw_distance`) on a 50 degree arc (`throw_angle`), and it's graded where it lands. There's no aim help: a throw goes where the elf faces. A package that hits a waiting customer drops at their feet, unbonked, and counts as lawn. A big box (the fishbowl) lobs only 1.0 m ahead (see [Big boxes](#big-boxes)).
- **Landing:** a thrown package that lands loose lies for 4 s, then shrinks away. Boxes from the post office (the counter, the packing table, and any box dropped in front of them) never age on the board: one that lands loose stays until someone picks it up.
- **Thieves:** a thrown package that hits a board thief knocks it over and bounces off, still loose. It never counts as a lawn or wrong-house landing (see [Board thief](#board-thief)). A thrown package that hits a pest knocks it over the same way (see [Pests](#pests)).

### Whacking

Beetles and the raider are knocked over by a deliberate press, not by walking into them.

- **Target:** an empty-handed press whacks the nearest active beetle or raider within 1.5 m (`whack_range`, flat) and inside a 140 degree cone (`whack_cone_degrees`) round the way the elf faces. Walking into one does nothing. A beetle that's down or fleeing isn't active, so it can't be whacked.
- **Priority:** a whack target beats anything to pick up or pack, so a beetle in front wins over a bin in reach. The target marker shows over it. A tree in reach comes after a whack target and before harvesting, fishing and picking up.
- **Knock:** the target is knocked over away from the elf, and the elf leans into it for a quarter of a second (`knock_lean_time`). The money is the same as for a knock-over: none (see [Money](#money)).
- **Swing:** every whack, and every empty-handed press with nothing to whack, chop or pick up, is a swing: the elf leans forward and hops 0.3 m (`whack_hop`) the way it faces, over 0.1 s. A hop stops at walls. A press in reach of a spore patch or fishing spot isn't a swing: it starts harvesting or fishing (see [Harvesting](#harvesting) and [Fishing spot](#fishing-spot)).
- **Cooldown:** for 0.4 s after a swing (`whack_cooldown`), a press can't whack, chop or swing. Picking up or packing still works, even with a beetle or the raider in reach.
- **Carrying:** an elf holding a package never whacks or chops. It throws the box (which bonks what it hits) or sets it down. A beetle's touch or lunge can knock the box loose (see [Pests](#pests)).

### Choppable trees and logs

Wild's woods have five choppable trees (`world/props/tree/choppable_tree.tscn`): a brown trunk with a cone crown, 2.5 m tall, solid for elves to walk round.

- **Chopping:** an empty-handed press chops the nearest tree within the same reach and cone as a beetle's whack (1.5 m, 140 degrees), and it uses the whack's swing, hop and cooldown. A beetle or the raider in reach still comes first. A carrier never chops.
- **Logs:** every third whack (`hits_per_log` 3) drops a log, tossed 1.1 m from the trunk (`log_toss`) on the far side from the elf. Each whack shakes the tree for 0.2 s (`shake_time`), tipping it up to 6 degrees (`shake_degrees`).
- **Stump:** after two logs (`logs_per_tree` 2) it's a stump: short, still solid, not a target and not shown by the target marker. It grows back to a full tree 20 s later (`regrow_time`). Every tree is full again at the start of each day.
- **Target marker:** shows over a tree a press would chop, 2.8 m up, clear of the crown (`target_marker_tree_height`).

### Logs

A log is a loose, unpacked item (`data/items/log.tres`, a short brown cylinder lying on its side). Logs have no use yet: elves chop them and carry them, and that's all. Customers never order them.

- **Carrying:** an elf walks into a log to pick it up, after it has lain on the ground for 0.4 s, within 0.8 m, like any loose package. It goes into the elf's hands, not the bag, since a log isn't gathered. A press doesn't pick a log off the ground.
- **Speed:** carried like a small item, at 0.75 of walk speed.
- **Setting down:** a press sets it down loose 0.6 m ahead. A log is never thrown, and it never goes on the packing table, since logs aren't packable (`DeliveryItem.packable` is off for it).
- **Never ages:** a log stays where it lands until someone picks it up. If it's lost or lands in the pond, it vanishes (see [Lost packages](#lost-packages) and [The pond](#the-pond)).

### Money

The team shares one purse, shown at the top of the screen as "$120". It starts at $0 on Monday and carries from day to day within a run, so on the board it's the run money (see [The run on the board](#the-run-on-the-board)). It never goes below $0. Only deliveries earn money. Each result adds its money:

- Hand-over: +$12.
- Doorstep (a thrown package caught by a customer): +$10. Board customers don't catch throws, so this can't happen on the board yet.
- Mailbox (posted): +$10.
- Lawn (a package landing on the customer's lawn or porch, or a throw that hits them and drops at their feet): +$10.
- Wrong house (a package addressed to another home landing on a waiting customer's lawn or porch, or dropped at their feet): $0. Popup "Not mine!" in grey. No board package is addressed, so this doesn't happen on the board yet.
- Wrong item (a box landing on a waiting customer's lawn or porch, or dropped at their feet, for an item they didn't order): $0. Popup "Wrong item!" in red, and the customer shouts "Not mine!". The box stays where it fell.
- Bonk (any other hit, such as a bystander): $0.
- Thieves and pests are $0 each: Gotcha!, Nice shot!, Stolen!, Shoo!, Bonk! and Eaten! still pop their words, but add no money. Gotcha! and Nice shot! still count as a thief stopped on the results screen (see [Board thief](#board-thief) and [Pests](#pests)). A stolen box costs only the work of packing it again.

Each delivery pops up its word, with its money under it in bigger gold text ("+$12"; red when lost). A result worth $0 pops its word alone. On the board, the money sits under the day, on the left, so the middle of the screen (the post office counter) stays clear. The clock bar, customers left and day are described under [The day on the board](#the-day-on-the-board).

### Addressed packages

On the board, no package is addressed to a home. A packed box goes to any customer who ordered its item (see [The post office](#the-post-office)). The rules below are what the code does for a package with an address (`Package.address`). Nothing in the game sets one now (the package shelf did), so they don't come up on the board. They're kept for when addresses come back.

- **Colours:** a home's roof colour is its address colour. An addressed package takes that colour on its box, which is 0.6 m wide, 0.42 m tall and 0.48 m deep. Boxes on the board take their item's band instead. No roof uses an elf's colour (orange or blue).
- **Right house only:** a carried addressed package starts a hand-over or a mailbox hold only at its own customer (or their mailbox). Pressing at a different waiting customer, or their mailbox, within reach starts nothing: that customer shouts "Not mine!" (at most once a second per customer), and the elf keeps the package.
- **Wrong house, thrown:** a throw of an addressed package that lands on another waiting customer's lawn or porch, or hits them and drops at their feet, scores nothing. The customer shouts "Not mine!" and the package stays where it fell, for anyone to pick up. A throw onto the right home's lawn or porch is a lawn delivery as before.

### Customers and waves

- Customers wait each at their own home, where `customer_spot()` puts them: on the doorstep, or 1 m out in front of it on Wild's cottages. On the board the day's waves bring them out at random free homes (see [The day on the board](#the-day-on-the-board)). Customers wear no cap (`customer_wears_cap` off on `Character`; bystanders keep theirs), so the icon over them stands out. Their cap colour is still set to their home's roof colour, for if caps come back. The item they ordered shows in a speech bubble over their head, and the order tickets list it too (see [The post office](#the-post-office)).
- Customers have no patience: a customer waits until they're served, with no timer and no ring, and nobody gives up. The day's clock is the only clock.
- **Served customers leave on a balloon.** After a hand-over, a mailbox post or a lawn pick-up (where they grumble first), the customer shouts about their new job ("Promoted!", "A new job!", and so on). A Hollow Post balloon pops out of the package, and the customer strains on tiptoe before it lifts them off, drifting towards the Old Clock. Their ragdoll is removed once they're high up.

## Board thief

A hooded thief, the raider, sneaks in at the board's edge, steals a package from the post office counter and runs off with it. It comes in through the town, and it only ever takes from the counter.

- **Coming in:** one thief at a time, from one of two points at the board's edge: on the left at (-12, 1.8), and at the front at (-6, 6.2). Each has a gate into the open board: (-9, 1.8) and (-6, 5), both in the town (see [Layouts](#layouts)). When one is due, it takes the gate farthest from its nearest elf (flat); a tie is broken at random. A big orange-red "!" bobs over that gate for 1.2 s as a warning, then the thief pops out of the trees, shouts "Hehe!" and walks in at 2.2 m/s (an elf walks at 3 m/s). It can be stopped from the moment it appears.
- **How often:** the first is due the day's first delay after "Go!", and the next is due the day's interval after the last one is gone (both per day, in the [run table](#the-run-on-the-board); on Tuesday, 25 s and 25 s). The warning shows when a thief is due, so it comes in 1.2 s after that. If there's nothing to steal when its turn comes, it waits until there is, and no warning shows until then.
- **What it's after:** the package nearest to it (flat) on the post office counter. Only packages inside its steal area count. On Wild that's the post office stand and its approaches: x -4.5 to 4.5 and z -6 to 1 (board space). Its gates are outside that, so it can only reach the counter. It never takes a loose package lying on the ground (those are the pests' target, see [Pests](#pests)), and never one in an elf's arms, one in the air, or one a customer has claimed. It never goes for anything in a bin, on the packing table, or an unpacked item. If its target is taken or vanishes, it picks another at once. With nothing left, it lurks (see below).
- **Lurking:** with nothing to steal, it walks at 2.2 m/s to a spot by the counter: just past the end of its slots, on the end nearer it (0.8 m past the last slot), and 0.7 m out in front, so never in front of a slot. It shouts "Hmm…" on arrival and waits there, facing the counter. The moment a package is stealable it goes for it. It waits up to 15 s, counted from arriving; then it shouts "Drat!" and leaves empty-handed. With no counter on the board, it leaves at once with "Drat!". A thief that's knocked over while lurking runs off as usual.
- **Taking it:** it walks to within 0.5 m of the package (in front of the counter slot) and rummages for 1 s, rocking from side to side. Then the real package goes over its head, in its house colour, and it shouts "Mine!". If that package goes while it's rummaging, it picks another.
- **Getting away:** it runs back the way it came, at 2.8 m/s, so players can see where it's headed. At the edge it's gone with the package. The box just disappears, and the customer it was for is still waiting: its cost is the work of packing it again. Once the day has ended, a thief getting away changes nothing.
- **Guarding doesn't scare it:** it comes whether or not an elf is near the post office. Elves walk through it; it steers round characters within 1 m, hops over yard fences, and hops over hedges and fence runs too (see [Layout pieces](#layout-pieces)). It wades across creeks, which push it (see [Layout pieces](#layout-pieces)).
- **Whack:** an empty-handed elf that faces the raider within 1.5 m (flat) and inside its 140 degree whack cone knocks it over, away from the elf (see [Whacking](#whacking)). Walking into it does nothing. Only an empty-handed elf can: carrying, it has to throw or set down the box first. If a beetle is in reach as well, the nearer one goes down.
- **Throw:** a package that hits the thief knocks it over the same way, and the package bounces off, still loose, so it can be picked up and delivered. This works point blank too.
- **Knocked over:** it tips over in 0.2 s and lies there for 4 s (its `down_time`, set in `thief.tscn`). A package it's carrying drops loose where it stood, and is picked up by walking over it. Then it gets up and runs off the way it came, empty-handed. It can't be hit or steal again.
- **Money:** knocking it over by whacking it is "Gotcha!", and knocking it over with a thrown package is "Nice shot!". Both are $0 and count as a thief stopped on the results screen. Getting away with a package is "Stolen!", $0, in red (see [Money](#money)).

## Pests

Pests are dark beetles that patrol the danger zone and go after packages, never after elves. They have no health and can't die. The worst a pest does is eat a box lying loose on the ground, or knock a carried box out of an elf's hands. Elves fend them off by whacking them (see [Whacking](#whacking)), or by throwing a box at them. Safe zones (see below) are the places a pest never steps.

- **Look:** a dark purple-black beetle about 0.9 m long and 0.7 m tall, with six legs, a head and two glowing eyes. Dark colours are for enemies from now on.
- **Patrol:** it walks a beat of two points at 1.8 m/s, to one, then to the other, and back again. At each point it stands still for 2.5 s (`patrol_pause`), facing the way it walked in, before walking on. Wild has two beats, both in the danger zone round the spore patch: one from (6, -7.8) to (11, -7.8), and one from (11, -4.2) to (6, -4.2) (board space). It moves like the board thief: it steers round characters, hops fences and hedges, and is pushed along by creeks.
- **Sight:** it only spots what's in front of it: within 5 m (flat, `spot_range`) and inside a 100 degree cone (`sight_cone_degrees`) centred on the way it faces. Something behind it, or off to the side, is safe, so an elf can get round the back. A target right under it counts. A faint flat wedge on the ground shows the cone while it's patrolling.
- **Alert:** when it spots a target, a "!" pops over its head and it stands still for 0.5 s (`alert_time`), turning to face the target, then it chases.
- **Targets:** once in its sight (see above), it goes for either:
  - an elf carrying a package; or
  - a loose package, lying on the ground and not in the air, in an elf's arms or claimed by a customer.

  A loose package counts 2 m closer than its real distance, so a box dropped on purpose draws pests over a carrier at the same range. An empty-handed elf is never a target, and a target inside a safe zone doesn't count. It goes for the nearest one.
- **Chasing:** it walks to its target at 2.4 m/s, a little faster than a carrier with a small box (2.25 m/s). It loses track when the target gets more than 8 m away, walks into a safe zone, or stops being a target (the box is delivered, or the elf has put it down). It then walks back to the nearest point of its route at patrol speed.
- **Lunge:** within 2 m of the carrier it's chasing, it stops and winds up for 0.6 s. It shakes side to side and its eyes flash brighter. That's the warning. Then it lunges 2.53 m at 5.95 m/s (up from 2.2 m at 7 m/s), straight at where the carrier is at that moment. If the lunge comes within 0.8 m of the carrier, the box is knocked loose whichever way the elf faces:
  - it lands 1.5 m from the elf, along the lunge and not next to the pest, so the elf doesn't walk straight back over it. The pest then goes for that box.

  Either way it rests for 0.8 s before it picks a target again.
- **Touch:** any other time a pest is within 0.8 m of a carrier (outside a safe zone), the box is knocked loose too, tossed away from the pest to land 1.5 m from the elf.
- **Whack:** an empty-handed elf whacks a pest within 1.5 m (flat) and inside its 140 degree whack cone (see [Whacking](#whacking)), and the pest goes over away from the elf. A carrier can't whack: it has to drop the box (or lose it) first. A knocked-loose box never hits the pest it started inside of. The pest must be active (not already down, and not leaving). If more than one is in reach, the nearest goes down. A pest that touches an empty-handed elf who isn't facing it does nothing.
- **Knocked over:** a whack knocks it over, and so does a thrown package hitting it. A throw can't go over a pest: what packages hit is a column 1.2 m across and 20 m tall, from the ground up, so a lob that would pass over its head still hits it. It tips over in 0.2 s and lies there for 4 s (its `down_time`). Then it gets up and goes back to a target or its route. It always comes back, unless it drops an item (see [Drops](#drops)).
- **Eating:** within 0.6 m of a loose box it's going for, it stops on the spot and eats it. It faces the box and bobs its head five times a second. A health bar, 0.7 m wide, floats over the box and drains over 6 s. It's green above half, yellow above a quarter, and red below. The bar shows only while the box is being eaten.
  - The box stays where it lies. Nobody can pick it up while it's being eaten, by a press or by walking over it, and no second pest goes for it.
  - **Getting it off:** a whack or a thrown package knocks the pest off the box, and so does moving the box more than 0.4 m past its 0.6 m eating range. The box is then whole again: its health is full, the bar hides, and it can be picked up at once. For now the health resets to full rather than being kept.
  - **Eaten:** when the bar empties, the box shrinks away and is gone, and costs only the work of packing it again. The pest stays on the board and goes for another target.
- **When the day ends:** every pest stops what it's doing (a box it was eating is whole again) and walks at patrol speed to its nearest edge, where it's freed. It can't lunge or be knocked over on the way.

### Drops

On Wild, the layout sets a `pest_drop` (a lamp). A beetle knocked over by a whack or a thrown box drops one gathered lamp.

- **The toss:** the item lands loose about 1 m from the beetle, out along the knock (away from the elf). It lies loose for 20 s (`drop_lifetime`), and an elf picks it up by walking over it, into its [bag](#the-bag) (see [Deliveries](#deliveries-on-the-board)). A full bag leaves it on the ground. Then it shrinks away if nobody has.
- **The flee:** the beetle tips over in 0.2 s, lies on its back for 0.5 s, then gets up and flees to its nearest edge at 3.5 m/s (`flee_speed`), and is gone there. It doesn't go back to its route.
- **While fleeing:** it can't be knocked over, bonked or lunge.
- **Replacing it:** a beetle that flees doesn't count as out any more, so a new one comes `spawn_interval` (6 s) after it starts to flee (see [Pest numbers](#pest-numbers)).

### Pest numbers

- **How many:** up to 2, 2, 3, 3 and 4 pests are out at once, Monday to Friday. Pests stay out all day, so there's no replacing one that's gone, except a beetle that flees after a drop (see [Drops](#drops)).
- **When:** none during the countdown. At "Go!" the day's number of pests are already out, each standing on a point of its route and patrolling (two on one route start at opposite ends). After that, one that leaves is replaced every 6 s (`spawn_interval`). They're sent off when the day ends. On a board with no day, the first comes 5 s after the first customer instead.
- **Where:** each new pest takes the route with the fewest pests on it (ties are random), and (except those already out at "Go!") comes out of the trees at the edge nearest that route's first point. On Wild the edges are the danger zone's back edge at (8, -10) and its right edge at (12.5, -6). It pops out of the trees the way the thief does, but with no "!" warning first.
- **Layouts:** switching layouts clears every pest.
- **Money:** whacking a pest and knocking it over is "Shoo!" in green, and a thrown package bonks it for "Bonk!" in green. A pest that finishes a box gives "Eaten!" in red. All three are $0 (see [Money](#money)). Pests knocked over don't count as thieves stopped on the results screen.

## Safe zones

Pests never step into a safe zone. Elves and the raider go in as before.

- **The post office:** the stand, a 7 by 4 m zone centred on it. It takes in the bins, the table and the counter.
- **Yards:** every home with a yard has a safe zone from wall to wall, covering the house and its fenced front yard, back to the yard's front fence. A home with no yard has none, so Wild's open cottages have none.
- **Wild:** `VillageSafeZone` covers x -12.5 to 4, the whole town, woods and stand, on every z. `PondSafeZone` covers x 4 to 12.5 and z -2.5 to 6.5, the pond's side. So beetles stay in the danger zone (x 4 to 12, z -9 to -2.55): they keep 0.3 m clear of these zones' edges and lose any target that goes in. The raider ignores them.
- **What it does:** a pest keeps 0.3 m clear of a zone's edge. If its next step would take it in, it stays put for that frame, or slides along the edge, rather than stalling there. A chasing pest loses track of a target that walks into a zone.

## Lost packages

A safety net for packages no one can reach, so a bad throw costs only time.

- **What counts:** a package lying loose (not flying, not in an elf's hands or a thief's, and not claimed or delivered), whose centre is more than 1.0 m above the ground (on a roof), or outside the board (x from -12 to 12 and z from -9 to 6.2, the board's floor, from `board_area` in `systems/delivery/lost_packages.gd`), for 3 s.
- **What happens:** a box goes back on the package counter: into a free slot, or loose in front of the counter if all three are full. An unpacked item just vanishes. A bin doesn't get it back, so a gathered item that's lost on the ground is gone for good.
- **The timer:** it starts over if the package comes back within reach, or an elf picks it up.

## Phone controls on the board

On a phone, the board shows on-screen controls for player 1's elf only (player 2 has no touch controls yet). They're shown in the web build on iOS or Android, once the screen has been touched, or with `?touch` in the page address (a mouse acts as a finger). They hide while a controller is in use and come back on touch. Held upright, the "turn your phone sideways" prompt shows and pauses the game.

- **Left half: a joystick.** Touch anywhere on the left half and a ring appears under the thumb, with a knob that follows the finger and stops at the ring's edge (110 px radius). Tilting it walks the elf that way. A small tilt (under 15% of the ring) doesn't move it. Lifting the finger stops the elf.
- **Right half: the action button.** Any touch on the right half holds the elf's action button for as long as the finger stays down. A quick tap is a press, and a hold covers hand-overs, mailbox posts and packing at the table. A ring (70 px radius) sits under the finger, gold while held. The debug buttons along the top right (below) take touches on them, so a touch there doesn't act the elf.
- **Debug buttons (for playtesting):** small round buttons (30 px radius) in a row under the order tickets, starting 104 px from the top (`buttons_top`) and 20 px from the right edge and running leftwards 24 px apart. Each shows with the other phone controls only when what it drives is on the board, and the row closes up around a missing one:
  - **Skip (">>")**, whenever the debug skip is on (see [The day on the board](#the-day-on-the-board)). Hold a finger on it for 1 s: a gold ring fills clockwise, and at 1 s the day skips, once, as the debug skip does on a keyboard.
  - **Next map (">")** and **previous map ("<")**: these need more than one layout, so with Wild as the only one they don't show. (In code, holding them restarts the run, as N or B does.)

  Lifting early from a hold button cancels it, and holding on doesn't fire again. A touch where a hidden button would be acts the elf as the rest of the right half does.
- **Both at once:** one finger on each half works, so a thumb can steer while the other holds the action.
- **At rest:** a faint joystick and action ring show in each half, so it's clear where to touch.
- **Play again:** the results screen's Play again button still takes taps, and the action half presses it too.
