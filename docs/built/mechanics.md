# Mechanics as Built

How the game works today, with the current numbers. The [design docs](../design/gameplay.md) say what the game is meant to be; this says what's actually in it. Update it whenever a mechanic or a default changes.

Numbers are the defaults in the inspector (the scene's values where it overrides them), so check there before relying on one.

## The greybox board (main scene)

The game starts on the greybox board, the first test of the couch co-op game ([design](../design/gameplay.md)). It's a neighbourhood on one screen, in the handmade toy look (see [The toy look](#the-toy-look)). Customers wait at their homes until they're served or their patience runs out, and elves deliver to them for shared team money (see [Deliveries on the board](#deliveries-on-the-board)). The board plays a run: five days, Monday to Friday, one after another (see [The run on the board](#the-run-on-the-board)). Each evening a card picks what the week brings next: a place, a new kind of order, or Friday's trouble (see [The week](#the-week)). Each day is a countdown, then a five-minute clock while the day's customers come out in waves. The day ends when the bell is rung once everyone has been served, or when the clock runs out. Ringing the bell while nobody is waiting calls the next wave early, for money (see [The bell](#the-bell)). A day is passed if enough customers were served by then, its minimum, and a day short of it ends the run (see [Passing a day](#passing-a-day)). A day that can't reach its minimum any more ends at once, when too many customers have gone home (see [Patience and going home](#patience-and-going-home)). Each day has one favourite item (see [The favourite](#the-favourite)) and one or two side jobs, each worth a star (see [Side jobs and stars](#side-jobs-and-stars)). Two crates land beside the copter each day, offering two versions of one part: filling one wins that version for the whole team, and it changes how everyone plays (see [The copter race](#the-copter-race)). Two short timers run beside the day: a net on the jetty fills with fish while someone holds Use at it, and a saw cuts trees. Monday's shop sells the two upgrades that make each one work by itself, the patient net and the busy saw, and the saw isn't on the board until it's bought (see [Fishing spot](#fishing-spot), [The saw](#the-saw) and [The shop](#the-shop)).

- **Two elves:** a big bearded head with a bushy moustache, long ears and wary eyes, under a pointy hat that leans back so the face shows from above, with a flat ring under them. The hat and the ring are the player's colour: player 1 is orange, player 2 blue.
- **Keyboard:** player 1 uses W, A, S and D to walk; player 2 uses the arrow keys. Two people can share one keyboard. Each elf has two buttons (see [Hands: Grab and Use](#hands-grab-and-use)): player 1 has **Space** (Grab) and **F** (Use); player 2 has **Enter** or numpad Enter (Grab) and **/** or numpad 0 (Use).
- **Controller:** the left stick walks. **A** is Grab and **X** is Use. Any face button joins (see below).
- **Pause:** Start on any controller, or Escape on the keyboard, pauses the whole game and shows "Paused" over a dimmed screen, with "Start / Esc to resume" under it. Press it again to carry on. Big text, so it reads from the couch. On a phone, the pause button (see [Phone controls](#phone-controls-on-the-board)) does the same, and the screen says "Tap the play button to resume". Only the board has it (`PauseMenu` in `levels/greybox_board/greybox_board.tscn`), not the copter's flight. Its Sound and Music rows set the volume and the background music (see [Sound](#sound)). On a board with a run, the row above the last gives debug money for now (see [The run on the board](#the-run-on-the-board)), and its last row, Start over, drops the run for a new one (see [The run on the board](#the-run-on-the-board)). While it's up, the copter's parts show left of its rows, and the camera's help label shows top left; in play none of these show (see [The copter race](#the-copter-race) and [The greybox board](#the-greybox-board-main-scene)).
- **Controllers join by pressing a face button** (A, B, X or Y). A controller no elf has gives it to the lowest-numbered elf without one, and its left stick drives that elf (stick deadzone 0.2). Pressing a button on a free controller after one disconnects claims the freed elf again. The press that joins counts as neither Grab nor Use: each button is ignored until it's been let go once, so joining with X or A doesn't act.
- **Walking is relative to the screen:** up is away from the camera. An elf walks at up to 3 m/s, speeding up and slowing down at 30 m/s², and turns to face its way at 12 rad/s. It keeps facing the way it last walked when it stops. A half-tilted stick walks at half speed. What the copter's parts change is in [The versions](#the-versions).
- **Bumping:** elves are blocked by homes, the post office's bins, packing table and shelves, the copter, the crates beside it once they've landed, the board's edge, the walls of the layout (hedges, fence runs and gate posts, the pond's bank, and the trunks of choppable trees and stumps; see [Layouts](#layouts)) and each other, and slide along walls. They don't push characters, and characters block them. Loose items and packages on the ground don't block elves: they walk through them.
- **The board:** a 30 m by 16.5 m rectangle of ground, from x -15 to 15 and z -9.9 at the back to z 6.6 at the front. Around its edge are three loose rows of pine trees, 2.2 m apart, placed by a fixed seed so they look the same every time. The front row starts 2 m further out (`front_gap` on `BoardEdge`), so the trees don't hide the front edge from the camera. Invisible walls 3 m high on the edge keep the elves on the board. The border pines have no collision of their own; the choppable trees do (see [Choppable trees and logs](#choppable-trees-and-logs)).
- **Homes:** three greybox homes on Wild, built from simple shapes (where they stand depends on the [layout](#layouts)): walls, a prism roof, a door with a window either side, a doorstep and a mailbox post (`has_mailbox`, on by default; with it off, no post is built and nothing can be posted there). Its people wait on the doorstep, or `customer_distance` metres out in front of it, side by side as a [household](#households) (`customer_spacing`, 1.1 m apart). A home defaults to 3 m wide, 2.5 m deep, 1.9 m walls and a 1.1 m roof, with a 1.4 m door. On Wild they're [cottages](#cottages) instead. A home with a yard has a fenced front yard: the fence is 0.45 m high with a 1 m gate in the middle, and the mailbox stands on the fence line beside the gate. Without a yard, the mailbox post stands out in front of the wall, at (-1.6, 0, 1.8) from the home's origin (the middle of the front wall). Each home has its own bold roof colour (red, yellow, green, purple and teal); Wild's three are red, yellow and green (`roof_color` in `levels/greybox_board/layouts/wild.tscn`; the purple one is gone). A home's `style` is BLOCK (the boxes above, the default) or MUSHROOM, a round toy house with a spotted cap (see [Cottages](#cottages)). Wild's three are MUSHROOM.
- **Post office:** an open stand at the back of the board, its bins against the forest, with no walls and no roof. Its packing table and shelf are described in [The post office](#the-post-office). It isn't a home, and it has no mailbox.
- **Characters:** the only mushroom folk on the map are customers. They aren't placed by hand; they come from the homes (see below).
- **Shelves:** two dark plank shelves at the front of the post office, one either side of the packing table, with two slots on each, 1.1 m apart (see [The shelf](#the-shelf)). A slot holds one package, or a pile of up to three items (see [Piles](#piles-and-packages)).
- **No corner blocks:** every spot on the ground is reachable, except the pond's water inside its bank, where a package or item that lands drains (see [The pond](#the-pond)). A package or item that still ends up out of reach is returned by the safety net (see [Lost packages](#lost-packages)).
- **Camera:** a fixed three-quarter view looking down at 60 degrees through a very long lens (8 degree field of view, perspective), so the back of the board looks nearly as big as the front. It always looks at a point 2.3 m up the board (`focus`), from the distance that frames a 28 m by 19 m rectangle round the board's centre with 1 m to spare. It reframes if the window's shape changes. The fog, the sun's shadows and the near plane move with the camera.
  - **Zoom to fit** (the default): it sits at that distance (`zoom` 1) while the elves are well inside the picture. When an elf's feet or head come within 10% of the screen's height of any edge (`edge_out`), it eases out to `zoom` 0.8 (`zoom_out`), over most of a second (`zoom_sharpness` 4). It eases back in once every elf is 14% in from the edges (`edge_in`). Both are measured on the zoomed-in picture, so it doesn't go in and out by itself. It never follows the elves.
  - **Whole board** (Select / Back on a controller, or C, switches between the two): it stays at `zoom` 1.
  - **Tilt-shift** (R3 or T): a blur that keeps a band 6 m either side of the look-at point sharp, fading over 4 m. The blur is 0.12 strength.
  - A small, faint label in the top-left shows the camera mode and whether tilt-shift is on, with the keys for each. It shows only while the pause menu is up, so it's never on the screen in play.
- **One screen, always:** the camera never pans, scrolls or splits the screen; it only zooms out a little.
- **Anti-aliasing:** 4x MSAA, for smoother edges (`project.godot`, `msaa_3d`).
- **Removed:** the aim assist (L, or L3 on a controller), the patience toggle (P, or D-pad up) and the F3 walk-distance view (D-pad down, or the phone's "m" button) are gone, so there's no aim help for throws. Customers have a draining bubble and ticket again: each one goes home if its patience runs out (see [Patience and going home](#patience-and-going-home)).

## Layouts

The square, the camera and the screen are the same in every layout. What changes is where the homes, the post office, the walls and the water are, so trips are longer and routes matter. The board has one layout, Wild. Split and Open were deleted, so every test and every playtest runs on Wild.

- **Wild** (the only layout): a board in zones, in board space (x -15 to 15, z -9.9 at the back to 6.6 at the front). Each job has its own place:
  - **Town** (front left): three [cottages](#cottages) round a square: two along the back of the town at (-11.6, -1.7) and (-7.4, -1.7), facing the camera, and the red one at the front at (-10.4, 3.6), facing the camera too. Every customer waits here, and no beetle comes in (see [Safe zones](#safe-zones)). The raider comes in through its left and front edges.
  - **Woods** (front, centre (2.4, 5.2), 5.2 by 3 m): a dirt-brown [ground patch](#ground-patches) round two of the four [choppable trees](#choppable-trees-and-logs), at (1, 5.2) and (3.7, 4.7), and the [saw](#the-saw) on its block at (2.4, 6.1), once the team has bought it, until someone puts it on a tree. The other two trees stand apart: at (-5, 5.2), on a smaller patch of the same dirt, and at (8.2, 0.2) by the pond, on a smaller patch too so they stand out. Any of the four can be the [old tree](#side-jobs-and-stars) on its day.
  - **Copter corner** (back left): the [copter](#the-copter-on-the-board) stands at (-11.45, -8.2), turned 4° and 1.35 times its size. The two [crates](#the-crates) land either side of it, in front, at (-14, -7.25) and (-8.85, -7.25).
  - **Back right, behind the creek** (centre (8.6, -5.8), 10.75 by 8.3 m): the week's [corner](#the-corner-behind-the-creek), one of three, on a ground patch in the corner's colour. On beetle rocks days it has the [spore patch](#spore-patch) (two spore rocks) at (6.6, -7.6) and (11.6, -6), three beetle beats and the guard's beat (see [Pests](#pests) and [The guard](#the-guard)). Overgrown, brambles fill it. The creek runs down its left side and along its front.
  - **Creek:** down x 3.2 from the back edge to z -1.6, then along z -1.6 to x 11.1, then down x 10.6 into the pond. Two bridges (see [Layout pieces](#layout-pieces)) cross it: the side bridge at (3.2, -4.9), from the path that runs from the woods past the front of the post office, and the front bridge at (6, -1.6), from the post office's path.
  - **Pond** (front right): the [pond](#the-pond), centred on (10.6, 3.6), with the [fishing spot](#fishing-spot) on its left bank at (7.7, 3.6).
  - **Post office** at the back, against the forest: the open [stand](#the-post-office) at (-2.3, -6.65), facing the front. Both elves start just in front of its table and shelf, at (-4.1, -5.2) and (-0.5, -5.2).

  The post office has four bins along the forest's edge, with the packing table in the middle and a shelf either side of it, in front of them (see [The post office](#the-post-office)). The old full-width creek, its single bridge and the homes across it are gone. Its homes are cottages, open on the board: no fences, gates or mailboxes, and customers wait a step out from the door (see [Cottages](#cottages)).

Far side, Winding, Split and Open have been retired (see [decisions](../project/decisions.md)).

**Switching:** hold **N** on the keyboard or **D-pad right** on a controller for a second (1 s), or **B** or **D-pad left**, to restart the run on Wild. With one layout there's no other to switch to, and the phone's map buttons don't show (see [Phone controls](#phone-controls-on-the-board)). The restart starts a new run on Monday with $0 and nothing carried over, and reloads the board. Holding for less than a second does nothing, so a stray press on the couch doesn't restart the run. The layout switch stays in the code for when there's more than one layout again. It doesn't count while the evening's cards or shop show, where the D-pad moves the cursor.

**Pacing:** Wild uses the week in `data/run/layouts/wild_week.tres` (see the table in [The run on the board](#the-run-on-the-board)).

**Best record:** Wild keeps its best copter under `best_copter_wild` and `best_copter_money_wild` (see [The run on the board](#the-run-on-the-board)). The older `best_days_wild` and `best_money_wild` keys are no longer read. The old `best_run` key, which Open used, is no longer read either, so an Open best doesn't carry over.

## Layout pieces

Pieces are placed by hand in a layout's scene, and can be resized in the inspector.

- **Hedge:** a green wall, 3.0 m long (`length`), 0.9 m high (`height`), 0.6 m thick (`thickness`). Elves can't walk through it. Packages fly over it, and land past it, so it's for throw-over shortcuts. It's on the fences layer, so the board thief and the pests hop it like a yard fence (its hop is 0.6 m high, lower than a hedge, so it can look like it clips through).
- **Fence run:** the same wall, 0.45 m high and 0.08 m thick, in the yard fence's colour.
- **Path strip:** a flat strip of path, 4.0 m long and 1.4 m wide (`width`), decoration only: no collision, and walkable.
- **Gate:** a gap in a wall, 1.2 m wide, with two posts and a door. The door has no collision: it swings open 90° while an elf is within 1.2 m (`open_range`), and swings shut when no one is near, over 0.25 s (`swing_time`). Gates between two hedges make a walk-through gap.
- **Creek:** a straight strip of water, 4.0 m long (Wild's five pieces are 4.2 to 5 m long, and its last, the drain, is 4.6 m) and 1.6 m wide, flowing along its own length. Pieces are placed end to end (a little overlap) for bends. Water is walkable, but:
  - **Elves** in the water are pushed along the flow at 1.5 m/s (`push_speed`), on top of their own walking: faster with the flow, slower against it, and drifting when they cross it. Carrying makes no difference.
  - **Loose items and packages** (on the ground or settling, not in the air) drift along the flow at the same speed, and can be picked up anywhere along the water. A pile on a slot, or anything in an elf's arms, doesn't move.
  - **The board thief and the pests** wade across, and are pushed sideways at the same speed, so a getaway over water is slower. They don't steer around the water.
  - Where pieces overlap, a body takes the push of the strongest piece it's in, never the sum of them.
  - **Drain:** a creek piece set to drain (its last piece) takes a loose package or item that reaches its downstream end. A sealed package goes back on a shelf (see [Lost packages](#lost-packages)), or loose in front of the first if both are full; an item just vanishes. Without a drain piece, a package stops against the board's edge wall. On Wild the last piece is 4.6 m long and runs into the [pond](#the-pond), which drains what comes down in it.
  - The flow is drawn by [BoardWater](#the-water) instead of a stripe.
- **Bridge:** a rough plank deck across a creek, flush with the ground, 2.4 m long and 1.4 m wide: crooked planks with nails, a log along each side, one newer, paler board, and a stumpy post at each corner, set out past the deck so nothing stands where elves walk. Elves and the thief on a bridge aren't pushed by the water. Packages under it still drift.

**Layout pieces in the board:** the board's edge walls (see [The greybox board](#the-greybox-board-main-scene)) still keep elves on the square. The layouts add walls and water inside it, never a bigger square.

### The pond

Wild's pond (`world/neighbourhood/pond.tscn`, class `Pond`) is a round patch of still water in the creek's colour, with no flow. On Wild it's centred on (10.6, 3.6) with `radius` 2.4 m.

- **Bank:** a solid ring, 0.9 m high (`BANK_HEIGHT`), that elves walk round, like a hedge. Packages fly over the bank and land on the water. Beetles and the raider don't collide with it, so their routes keep clear.
- **Draining:** a loose package or item that comes down in the water (touches down within 0.5 m of the ground, `TOUCH_HEIGHT`) is drained, like one at the creek's end. A sealed package goes back on a shelf (or loose in front of the first if both are full). An item, such as a log, vanishes.
- **Net:** the fishing spot's net is thrown out over the water from the jetty (see [Fishing spot](#fishing-spot)).

### Ground patches

A ground patch (`world/neighbourhood/ground_patch.tscn`, class `GroundPatch`) is a flat coloured rectangle laid just over the ground to mark a zone. It has no collision, so elves walk across it at full speed. Wild has the woods (5.2 by 3 m, dirt brown, at the front) and the back-right corner (10.75 by 8.3 m), whose colour depends on the week's place (see [The corner behind the creek](#the-corner-behind-the-creek)). The path strips run over the ground between them. The ground draws both zones, so their flat meshes are hidden (see [The ground](#the-ground)).

## The toy look

The board's solid things use a handmade toy look, the game's art direction (see [vision](../design/vision.md#art-direction)): chunky rounded shapes with soft bevels, one shared material, no texture and no shine. The homes, trees, forest edge, post office and its bins, items, packages, spore rocks, water, elves, customers, beetles, the raider, the bridges, the jetty and the fishing spot all use it.

- **Colour:** each solid is one colour, a little darker and cooler at its bottom and lighter and warmer at its top, with soft light.
- **Variation:** each object is up to 8% brighter or darker than its colour, depending on where it stands, so a row of trees isn't uniform. A home's roof cap doesn't vary, since its colour is its address.
- **Trees:** the choppable trees are slim and yellow-green, so they stand out as usable: a flared trunk and four rounded, lumpy tiers under a pale axe cut, the tiers starting 0.82 m up (see [Choppable trees and logs](#choppable-trees-and-logs)). The forest edge's pines are a deeper green (its canopy colour): 2.8 m tall, with crowns 1.02 m out on 1 m trunks, each tree scaled 0.75 to 1.35, and three tiers under a soft tip.
- **Homes:** see [Cottages](#cottages).
- **Post office, items and packages:** the post office, its bins and their holders, the shelf and the table, the items and the packages are toy models (see [Bins](#bins), [Packed boxes](#packed-boxes) and [Stickers](#stickers)).
- **Spore rocks:** a mossy rock with three glowing mushrooms (see [Spore patch](#spore-patch)).
- **Elves and customers:** an elf is the big bearded head described under [The greybox board](#the-greybox-board-main-scene). A customer is pale blue, with wide staring eyes, a toothy grin, a frilled collar, long arms and big gold bird feet, and one of three looks on its head (see [Customers and waves](#customers-and-waves)).
- **Water:** see [The water](#the-water).
- **Unchanged:** the UI.

### Making a model

Every fixed model is a scene of `ToyPart` nodes (`common/utils/toy_part.gd`): solid toy shapes (a lathe, a box, a ball, a ring, a tube or a CURVE: a tube with round ends that bends through a list of `path` points, thick at each of `path_radii`), set up and moved in the editor, with a colour and a shade. A part with `takes_color` gets its colour from outside (`ToyPart.tint`), as a holder's rim does from its item. The root of a finished model is a `ToyModel` (`common/utils/toy_model.gd`). In the game, `ToyJoin` draws its parts as one mesh, so a model takes a few draw calls, not one per part; in the editor they stay as parts to change.

Some models are built in code when they load instead, with no owner, so they're never saved: the shelf, the customers, the packages, the beetle (`entities/hazards/pest/beetle_model.gd`), the guard (`entities/hazards/pest/guard_model.gd`), the raider (`entities/hazards/thief/raider_model.gd`), the bridges (`world/neighbourhood/bridge.gd`) and the jetty (`world/props/fishing_spot/jetty_model.gd`). They use `ToyPart.add_limb` (a jointed limb through points) and `ToyPart.add_curve` (a bending tube) for legs, arms, pincers and handles, and `RoughWood` (`common/utils/rough_wood.gd`) for crooked planks, nails and stumpy posts, so the rough wood looks the same on the bridges and the jetty.

- **A new item:** a model scene of ToyParts with a ToyModel root, and the item's colour on its `DeliveryItem`. Its sticker, bubbles, tickets and packages then follow from the model and the colour.
- **A new holder:** a scene with an `ItemHolder` root (`entities/post_office/holders/item_holder.gd`), its rim in `takes_color` ToyParts, and a `Marker3D` for each place. Any holder can hold any item.

Drawing the toy look costs about what it did before: on the dev PC, 0.59 ms a frame in Forward+ and 0.69 ms in Compatibility, with the full board.

### The water

`BoardWater` (`world/neighbourhood/board_water.gd`) draws the creek and the pond as one surface, in place of their own meshes: white foam along the banks, a lighter shallow edge, a deeper middle, and curved strokes that drift the way each creek piece flows, at its `push_speed` (1.5 m/s on Wild). The pond has slow rings and `lily_count` lily pads (4 by default). It reads the layout's pieces and follows a layout swap. It's for looks only: the flow and the collision are as in [Layout pieces](#layout-pieces). The banks are still drawn by [The ground](#the-ground).

## Stickers

An item is shown flat as a sticker (`ItemPicture.sticker_for(model)`, `ui/customer_icons/item_picture.gd`): the item, cropped to its shape, on a cream die-cut edge about 6% of its width. It's the same sticker everywhere an item is shown flat:

- **Packages:** on top of a sealed box, 0.7 m across (`sticker_size`; see [Packed boxes](#packed-boxes)).
- **Bins:** on the wooden sign behind a bin with a holder, 0.7 m across (1.05 m on the post office's bins, which are 1.5 times the size; see [Bins](#bins)).
- **Speech bubbles and order tickets:** see [The post office](#the-post-office).
- **Box bubbles:** 23 px across (`picture_size`), on a white bubble.

A sticker is drawn once per model, 256 px square, and shared. The customer overlay asks for every item's sticker when the board loads, so none hitches when a customer first appears. A null model gives the plain package's sticker. Where nothing can be drawn (no screen, as in the tests), the sticker is empty rather than an error.

## The ground

The board's ground is drawn as one surface (`BoardGround`, `world/neighbourhood/board_ground.gd`), not flat planes. It reads where things are from the layout, so moving a piece in the layout moves what's drawn. It casts no shadow and has no collision: the board's `Ground` body is unchanged.

- **What's drawn:** the grass (the 30 by 16.5 m play area), the darker forest floor round it, the paths, the coloured zones, and the banks of the creek and the pond (0.27 m wide).
- **Soft edges:** the edges wobble a little, by at most 0.25 m for the grass and zones, 0.14 m for paths and 0.07 m for water. A path still looks like a path, and the water is still where it was.
- **Dark patches:** every home and tree has a soft dark patch on the ground round its base, fading out 1 m away, so they look planted even without sun shadows.
- **Limits:** the surface has room for 16 paths, 8 zones, 16 creek pieces, 1 pond and 32 dark patches. More than that logs a warning, and only the first ones are drawn.
- **Turned pieces:** a path strip or ground patch turned by anything other than a quarter turn keeps its own flat mesh and isn't drawn by the ground.

### Ground decoration

`GroundScatter` (`world/neighbourhood/ground_scatter.gd`) scatters small decoration on the ground: 85 grass tufts, 25 flowers (in three colours) and 18 pebbles. They stand in clumps beside homes, trees, paths and the board's edge.

- **Where:** never on a path or water, inside the post office's area (`keep_clear`, on Wild x -7.5 to 2.3 and z -10 to -3.5), or within 0.8 m of an elf's or a customer's spot. The open grass stays open.
- **Look:** a tuft is up to 0.3 m tall, a flower about 0.2 m and a pebble about 0.1 m (each piece is 0.75 to 1.25 times its size). The colours stay close to the grass, and nothing looks like an item.
- **No collision, no shadows.** Elves walk through them.
- **Placement:** it has its own seed (5), so the same layout gives the same decoration every time, and it never changes the level's other random rolls.

## The week

The week grows. Monday is a small, safe map with two things to order. Each evening from Monday to Thursday you pick one of two cards, and it changes the days from the next morning on. No week opens everything, so no two weeks play the same. The same seed and the same picks always give the same cards, and a lost run, "Start over" or a new run forgets every card (`CardDeck`, `ui/evening/card_pick.gd`).

| Evening | The two cards |
|---|---|
| Monday | Beetle rocks, or the firefly glade: the week's place |
| Tuesday | Fragile boxes, and one of three-part order or Surprise me!, by the run's seed |
| Wednesday | The two of fragile boxes, three-part order and Surprise me! that Tuesday didn't take |
| Thursday | Two of Friday's three troubles, by the run's seed |

- **The place**, picked on Monday, is the week's corner behind the creek (see [The corner behind the creek](#the-corner-behind-the-creek)). Its item is open from Tuesday, with its recipe, and the other place's item and recipe stay shut all week. Monday's first card is always beetle rocks, unless the debug skip sets a place.
- **Fragile boxes:** from the day after the card is picked, to the end of the week (see [Fragile boxes and surprise orders](#fragile-boxes-and-surprise-orders)).
- **Three-part order:** from the day after the card is picked, the place's three-part order (the Mushroom Pond or the Moonlit Pond) is one of the week's orders, and the day's recipe on some days (see [Recipes](#recipes)).
- **Surprise me!:** from the day after the card is picked, some of each day's orders for the favourite are "Surprise me!" (see [Fragile boxes and surprise orders](#fragile-boxes-and-surprise-orders)).
- **Friday's trouble** is picked on Thursday evening, changes Friday only, and pays its cash then, to spend in the shop straight after (see [The shop](#the-shop)):

| Trouble | Friday | Cash, paid on Thursday evening |
|---|---|---|
| More enemies | Two more beetles. In the glade, two small moths | $50 |
| Rush hour | Three more customers in the fourth wave, with the same minimum. The seven of them fill all three homes | $40 |
| Short day | The clock is 60 s shorter, so 240 s. The waves come 0.8 times as soon, so the last wave comes at 176 s | $60 |

- **Cash:** only troubles pay cash, and a card's cash is paid once, when it's picked.
- **An evening passed by `?day=N`** (see [The run on the board](#the-run-on-the-board)) takes its first card by itself (`CardDeck.auto_pick()`).

## The corner behind the creek

What stands behind the creek is one of three, set by the week's place (see [The week](#the-week)). It's overgrown until a place is picked, so Monday's is always overgrown. Every week has some combat: beetle rocks has beetles and the guard, and the firefly glade has the big moth.

### Overgrown

- Brambles fill the corner: dark green mounds with fat thorns and a few pale flowers, low enough to see that they fill it. Rough planks are nailed across both bridges.
- Nobody and nothing gets in. A wall 3 m high stands on the creek's far bank and across both bridges, so throws bounce back too.
- No beetles, no guard and no spore rocks.

### Beetle rocks

- The danger zone as it was: the [spore patch](#spore-patch) (two spore rocks), three beetle beats and the guard's beat (see [Pests](#pests) and [The guard](#the-guard)).
- Beetles out at once: two every day, Tuesday to Friday, beside the guard (`pest_counts` in `corners/beetle_rocks.tscn`). Friday's More enemies adds two.
- Its item is the spore jar, its recipe the Mushroom Log, and its three-part order the Mushroom Pond.
- A beaten small beetle drops nothing (see [Drops](#drops)). The guard's star is the reward for fighting (see [Side jobs and stars](#side-jobs-and-stars)).

### The firefly glade

A deep blue-green patch with tall round ferns and glowing mushroom stumps round the edge, open in the middle (`corners/firefly_glade.tscn`). Its item is the lamp, its recipe the Glowing Tank and its three-part order the Moonlit Pond. There are no small enemies, but Friday's More enemies brings two small moths.

- **Fireflies:** six (`FireflyGlade.count`) drift about inside the glade at 0.8 m/s (`drift_speed`), and never leave it. Each is a fat glowing ball with a face and two tiny wings, lamp yellow.
- **Shy:** an elf within 2.4 m (`shy_range`) makes one dart away at 3.4 m/s (`dart_speed`, faster than an elf walks at 3 m/s, so it gets away) for 1.2 s (`dart_time`). Then it rests for 0.8 s (`rest_time`), still and brighter, before it can dart again.
- **Catching:** an empty-handed press of Use catches the nearest one within 1.0 m (`catch_range`), in the whack cone. A moth in whack reach is whacked first. A caught one drops one lamp on the ground, as harvesting does (see [Gathering](#gathering)).
- **Coming back:** a caught one comes back 8 s later (`return_time`) at a random spot in the glade, away from the elves.
- **The big moth** is the glade's guard: the guard's numbers and beat, with its own model (`entities/hazards/moth/big_moth.tscn`). Its beat goes through the middle of the glade. It rears up and glows red before a lunge, as the beetle does. Beating it wins the guard's star.
- **Small moths** are beetles with another model, at beetle size (`entities/hazards/moth/small_moth.tscn`). They come only with Friday's More enemies.

## The run on the board

A run is the week the board plays, one day after another. A new run starts on Monday when the board loads with no run going.

- **Five days:** Monday, Tuesday, Wednesday, Thursday and Friday, each a little busier than the one before. There's no Sunday finale or boss yet.
- **Each day's numbers:** each day plays as described under [The day on the board](#the-day-on-the-board), with its own waves from the table below. They're starting values in each layout's week (`data/run/layouts/<layout>_week.tres`), to tune in play. The recipe orders in each wave are set in the same week (see [Recipes](#recipes)). Every day is 5 minutes long (`day_length`, 300 s). The thief's delays are the first thief's delay after "Go!", then the gap after each thief is gone. The crates by the copter come after the first wave (see [The copter race](#the-copter-race)). The recipe orders are in the same week (see [Recipes](#recipes)).

| Day | Usual customers (waves) | Minimum to pass | Thief: first, then every |
|---|---|---|---|
| Monday | 8 (2, 2, 2, 2) | 4 | 30 s, then 30 s |
| Tuesday | 12 (2, 3, 3, 2, 2) | 7 | 25 s, then 25 s |
| Wednesday | 14 (3, 3, 3, 3, 2) | 8 | 23 s, then 23 s |
| Thursday | 16 (3, 3, 3, 4, 3) | 10 | 21 s, then 21 s |
| Friday | 17 (3, 4, 3, 4, 3) | 11 | 20 s, then 19 s |

Monday's waves come out at 5, 90, 150 and 210 s after "Go!". From Tuesday there are five, at 5, 70, 120, 170 and 220 s. Monday has 8 to serve. Monday is gentle; Tuesday to Friday are busier, since there are only three homes, and up to three people come out of each.

- **Between days:** after a passed day that isn't the last comes the evening (see [The evening](#the-evening)): the results, a pick between two cards, then the shop, whose "Start Tuesday" button starts the next day. There's no evening after Friday or a lost day. Nothing is kept overnight: the board reloads each morning, with the bins at 0 and the packing table empty (see [Packing table](#packing-table)).
- **Passing and losing:** a day is passed if at least its minimum was served by the end (see [Passing a day](#passing-a-day)). A day below its minimum is lost, and that ends the run: the results read "So close!" (one short) or "Day lost", and the button reads "New run". The next board starts a new run on Monday with $0, a junk copter, no stock and a new seed. A lost run saves no Best. A day can also end early, as lost, once too many customers have gone home (see [Patience and going home](#patience-and-going-home)).
- **Week won:** passing Friday ends the run. The results screen reads "Week won!", with the week's stars (for example "Stars 6 / 9") and the copter's picture (see [The copter race](#the-copter-race)). "Take off!" starts the flight (see [The copter's flight](#the-copters-flight)), and the flight's map ends with "New run", which starts a new run on Monday with $0. Nothing is carried over to the next run except the miles flown. Nothing else is carried over yet; long-term progression will soften that later.
- **Run money:** the team's money carries from day to day within a run (see [Money](#money)). The money on screen is the run money, and each day starts from the total so far. The results screen's Money today is what that day added.
- **Best record:** the best copter is kept on the device in `user://board_best.cfg`, as `best_copter_wild`: the most points (2 for a fine part and 1 for a scrap one, out of 8; see [The copter race](#the-copter-race)), then the most stars in the week (`best_copter_stars_wild`), then the most money (`best_copter_money_wild`). It's saved when the run is won, on Friday, and "New best!" shows when the run beats it. A lost run saves none, and a best saved before stars counted reads as 0 stars.
- **Between reloads:** the run is kept in memory, so it survives the reloads between days, but closing the game drops it (there's no menu to quit a run yet). On the web, `?day=N` (1-based, clamped to the week) starts a new run on day N when the board loads with no run going, and `?place=firefly_glade` makes the glade the week's place, as the debug skip does.
- **Start over:** the pause menu's last row (see [The greybox board](#the-greybox-board-main-scene)). Its first press changes it to "Sure? Press again", and the second starts a new run on Monday with $0 and nothing carried. Either press can be a tap, Enter, Space or A, or a left or right on the row. Moving to another row or closing the menu cancels it. Nothing is kept: no items, no stock, no cards and no upgrades.
- **Debug money (for playtesting):** the pause menu's row above Start over, "Debug: +$1000 (now $1012)". Each press (left, right, Enter, Space, A or a tap) gives the run $1000 (`PauseMenu.DEBUG_MONEY`), in the day or over the evening's screens, where the shop shows it as the game resumes. It isn't part of what the day made, and a run that's had some saves no Best. The row is there only while the debug skip is on, and the "Paused" title is smaller to make room for it.
- **Debug skip (for playtesting):** F2, or L3 and R3 pressed together on a controller, skips ahead. The current day ends at once and counts as passed, whatever was served, and its results, cards and shop come up as after a played day ("Week won!" on Friday). On the results screen it presses the button, once that's armed. In a won week's takeoff or flight it goes straight to the map, and on the map it starts the new run (see [The copter's flight](#the-copters-flight)). A week with a day it skipped saves no miles. On a phone it's a hold button at the top right, under the order tickets (see [Phone controls](#phone-controls-on-the-board)). The skip is on in every build for now (`enabled` on `RunDebugSkip`, which the debug money goes by too); turn it off before a public release. The L3 and R3 press together leaves tilt-shift as it was: a stick press while the other stick is held doesn't toggle it. A stick let go during a pause doesn't count towards the skip. On an evening screen it goes on to the next one, taking the card under the cursor. `?day=N` picks the first card of each evening it passes. `RunDebugSkip.debug_place` (or `?place=`) makes a place Monday's first card.

## Passing a day

Each day has a minimum: how many customers must be served by the end of its clock (`DayPlan.min_served`, in the table under [The run on the board](#the-run-on-the-board)). The minimum is never more than the day has.

- **Passed:** when the day ends, by the bell or the clock, a day with at least its minimum served is passed. A customer counts however the package reached them: handed over, thrown, posted or set down. Ringing the bell once everyone is served passes it too (see [The bell](#the-bell)).
- **Lost:** a day below its minimum is lost, by one or by more. The banner says "Not enough!", the results title is "So close!" (one short) or "Day lost", and the run ends (see [The run on the board](#the-run-on-the-board)). A lost run pays no stars and saves no Best.
- **Lost early:** when so many customers have gone home that the minimum can't be reached, the day ends at once and is lost, with the banner "Too many went home!" (see [Patience and going home](#patience-and-going-home)).
- **The debug skip** always passes the day (see [The run on the board](#the-run-on-the-board)).

### Stars

- **Stars** come from side jobs, one a job, and serving more earns none (see [Side jobs and stars](#side-jobs-and-stars)). A day has one or two jobs, so one or two stars.
- **Bonus:** each star pays $20 (`Run.star_bonus`) into the run's money as the day ends, if the day is passed, as its own row on the results (see [Money](#money)). A lost day pays none.
- **The week:** nine stars, one on Monday and two a day after, so Friday's results read "Stars 6 / 9", for example.

## The favourite

- **One favourite a day:** the single item most customers want (`DayDemand.favourite()`). Monday's is the fishbowl. Tuesday's and Friday's are the place's item (a spore jar or a lamp). Wednesday's and Thursday's are firewood and the fishbowl, in an order the run's seed picks, so they're never the same two days running. Tomorrow's shows on the shop ("Tomorrow: lots of spore jars!"), and every countdown shows today's (see [The evening](#the-evening) and [The day on the board](#the-day-on-the-board)).
- **The recipe:** one a day. Monday's is the Fish Stump (fishbowl + log), but Monday's customers order no recipe, so nobody wants it that day. Tuesday's is the place's recipe. Wednesday's and Thursday's are the Fish Stump, unless the three-part order was picked the evening before, when that's the recipe. Friday's is the three-part order if the run has it, else the place's (see [Recipes](#recipes)).
- **The open items:** the fishbowl and firewood are open all week, and the place brings its item, so a day has at most three single items. About 60% (`DayDemand.FAVOURITE_SHARE`, rounded up) of each day's single orders are the favourite, and the rest are split evenly between the other open items, the run's seed deciding who gets the odd one. Each of them gets at least one.
- **The bag:** the usual customers who don't want a recipe are dealt from a bag, shuffled by the day's seed, with at least one favourite in the first wave. From the day after the Surprise me! card, 2 of the favourite orders become "Surprise me!", never in the first wave (see [Fragile boxes and surprise orders](#fragile-boxes-and-surprise-orders)).

## The day on the board

A day is one round on the board, and nothing is in play until its countdown ends.

- **Countdown:** the board loads with the elves free to walk, but no customers and no thieves. The day's 5-minute clock starts at "Go!", not before. A big banner counts "3", "2", "1", one number a second, then shows "Go!" for 0.8 s, and the day starts. Monday's countdown is 6 s (`countdown_time`, in the week). On Monday it opens with "Fix up the copter by Friday!" and the copter's four parts, then shows the favourite. Every countdown shows the favourite's sticker big, with "Lots of lamps today!", and only its last 3 s tick. A smaller line above the count shows the day's name ("Monday"), during the count and "Go!". The morning prep is this plain countdown for now. An untimed prep is an idea for later (see [ideas](../project/ideas.md)).
- **Fresh start:** the day's reset happens when "Go!" starts the day, not at load. The spore rocks and every tree are full again (see [Spore patch](#spore-patch) and [Choppable trees and logs](#choppable-trees-and-logs)). Nothing from the day before is left on the board, since it reloads (see [Packing table](#packing-table)).
- **Waves:** the day has the customers in its row of the [run table](#the-run-on-the-board) (12 on Tuesday, 17 on Friday). They come out in the day's waves (four on Monday, at 5, 90, 150 and 210 s after "Go!"; five from Tuesday, at 5, 70, 120, 170 and 220 s), each wave the size its row gives. Before each wave, the NEXT tickets at the top right of the screen (see [Next orders](#items-and-orders)) let the elves start packing for it. When a wave is due, as many of its households come out at once as there are free homes (a household is one to three people from one home, see [Households](#households)). The rest are held over: each waits whole, and comes out as soon as a home frees, ahead of the next wave. They hop out of their own doors (see [Coming out](#coming-out)). The bell can bring a wave out early, for money (see [The bell](#the-bell)). Customers wait until they're served, or until their patience runs out and they go home (see [Patience and going home](#patience-and-going-home)).
- **Thieves:** the first is due the day's first delay after "Go!" (30 s on Monday, 20 s on Friday), and the rest come as described under [Board thief](#board-thief).
- **Everyone served:** once every wave has come out, and every one of the day's customers has been served or gone home, the day doesn't end by itself: the bell ends it (see [The bell](#the-bell)), so it can go on with time left on the clock. The banner reads "Day done!", and the results screen's title is "Monday done!" (the day's name), or "Week won!" on Friday. A thief that gets away with a package doesn't stop this, since the package isn't a customer (see [Board thief](#board-thief)).
- **The clock:** when it reaches 0 the day ends, whoever is still waiting, held over or yet to come. The banner reads "Day done!" if the minimum was served, or "Not enough!" if not (see [Passing a day](#passing-a-day)). The next day starts, or the run ends if the day was lost (see [The run on the board](#the-run-on-the-board)).
- **The clock:** one dark strip across the top of the screen, centred, with a round yellow clock in its middle, 62 px across (`DayDial`). The disc empties clockwise from the top as the day goes: full during the countdown, empty when the day ends. Its middle shows the day's name in three letters ("Mon", "Wed"), with no day number and no exact time. For the last 30 s (`low_time`) the disc is red. During a freeze (see [The versions](#the-versions)) it's ice blue instead, with the seconds the freeze has left on it in place of the day's name. Left of the clock is the team's money (see [Money](#money)).
- **The count:** right of the clock, the star row (one star per side job the day has, see [Stars](#stars)), then a small customer's head (a pale face under a red mushroom cap, drawn in code) and the count: "3 / 5" is the day's served and the minimum, until the minimum is met; after that it's the customers still to serve ("4 left"). With nobody left the head goes and it reads "Ring the bell!" in gold, and "All done!" once the day is over. On a day with no minimum it's "4 customers left". There are no strikes on the board. The row of heads under the count shows who has gone home (see [Patience and going home](#patience-and-going-home)).
- **The sun:** the board's sun follows the day's progress (the clock's share of the 5 minutes), not a clock, and swings steadily across the sky over the day. Sunrise and sunset are short: only the first 16% and the last 16% of the day are warm and low. During the countdown it's 25 degrees up and warm. When the countdown ends, the sun goes straight to where 16% of the day would put it (60 degrees, plain daylight), easing there over a few seconds, and stays there until the day's progress passes 16%; so the sunrise is over as the day starts rather than lasting through the first deliveries. From 84% it sinks back to 25 degrees, warm, by the end of the day. Between those, most of the day is plain daylight with the sun high (60 degrees). The sun is at full brightness all day, so it never dims, and its colour warms only at the ends. The sky's horizon warms with it at the ends. The sun eases toward the day's progress with a 3 s time constant, so it never snaps across the sky. It never goes dark: there's no night.
- **The day's colour:** the whole picture also takes a warm colour, so the time of day shows even without strong shadows (the web build). It's a light overlay blended over the picture, not a multiply, so the ends of the day are lit a little rather than darkened. In the countdown and at the end it's sunrise (1.0, 0.62, 0.42) in the morning half or sunset (1.0, 0.5, 0.3) in the afternoon half, at 22% opacity. It fades to nothing in the first few seconds after the countdown and comes back from 84% of the day, so midday is untinted. The overlay sits under the HUD, so the text and popups stay their own colours.
- **Shadows on the web:** the web build (Compatibility) casts sun shadows too. A shadowed sun is drawn far too bright there, so while it casts shadows the sun's energy is multiplied by `compatibility_energy`, 0.04 (`Sun`, `world/environment/sun.gd`). 0.15 looked right at the start of the day but washed out at midday. The day's sun (`DaySky`) multiplies by the same scale every frame, so the dimming holds all day. The desktop is unchanged. When the graphics preset turns the shadows off, the scale is `flat_energy`, 0.3, which keeps the board about as bright (see [Graphics presets](#graphics-presets-web-build)).
- **One shadow pass:** on every platform the sun draws its shadows once, out to 33 m past the camera's look-at point (the distance moves with the camera), instead of in four distance bands. The board looks the same with about 30% fewer draw calls.
- **Phone controls on the board:** on a phone the board has on-screen controls for player 1's elf (see [Phone controls](#phone-controls-on-the-board)).
- **When the day ends:** no new customers come out, no new thieves come, and the pests walk off the board (see [Pests](#pests)). A thief already out carries on, but nothing it does counts any more. A package that lands after the end still reaches its customer, but pays nothing. Customers still waiting when the clock runs out stay on their doorsteps until the board reloads, and one still outside isn't served. Nobody's patience runs out after the day ends, so nobody goes home. Elves can still walk and deliver.
- **Results:** 2 s after the day ends, a results screen appears over the board. Its title is "Monday done!" (the day's name), "Week won!" on Friday, "So close!" (one customer short of the minimum) or "Day lost" on a lost day. A passed day's rows are Money today (for example "$70"), Served (for example "9 / 9"), Star bonus ("$20", when the day won a star) and Run money. Under them, a picture for each of the day's side jobs, in colour if its star was won, or a pale flat shape with a hollow star if not (see [Side jobs and stars](#side-jobs-and-stars)). The copter is shown beside the rows every evening, big, and on a day that won a part its version is named under it (see [The copter race](#the-copter-race)). On a lost day only Served shows, against the minimum ("4 / 5"). On Friday, Stars (for example "6 / 9"), Copter, as good parts out of 4 (for example "3 / 4"), and Best are added, and "New best!" shows if the run beat the best. The button reads "Next" between days, "New run" after a lost day and "Take off!" when the week is won. The panel is centred on the screen and scales down (never up) to fit within 92% of the screen's width and height, so it isn't cut off in a short window (a phone in landscape included).
- **Best record:** see [The run on the board](#the-run-on-the-board). It's saved only when the run is won, on Friday, and shown only on Friday's results.
- **Start or play again:** pressing the button, Enter, or any elf's Grab or Use button goes on: "Next" opens the evening (see [The evening](#the-evening)), "Take off!" starts a won week's flight (see [The copter's flight](#the-copters-flight)), and "New run" starts a new run on Monday. A press only counts 0.8 s after the results appear, so one already in flight at the bell doesn't skip the screen. After a pause, a press waits 0.05 s more (`UNPAUSE_DELAY` in `ui/day_results/day_results.gd`), so a button still held from the pause menu doesn't count. Each elf keeps the controller it had, so no one has to press A to join again. A controller that's no longer connected is forgotten.

## The bell

A bell on a crooked post stands at the right-hand end of the post office, brass-coloured, with a rope. It has two jobs. With nobody left to serve, it ends the day. With a wave still to come and room for it at the homes, it calls that wave out early, for money.

- **Holding:** an elf holds Use at the bell for 2.0 s (`DayBell.ring_time`), whatever it's carrying, and a progress ring fills over the bell. Two elves holding it take half as long. The bell swings harder and harder meanwhile. Letting go, or a frame with nobody at it, loses the progress, and so does a change of job during the hold.
- **Full hands:** an elf carrying items or packages can ring it too, when the bell is in front of it, within reach and can be rung. Use then rings it, and nothing is thrown. Otherwise Use with full hands throws, as before (see [Holding something](#holding-something)).
- **Swaying:** while it can be rung, the bell sways gently from side to side, 6 degrees each way (`idle_swing`), 0.8 times a second (`idle_swings_per_second`), so people notice it.
- **When it can be rung:**
  - to end the day: once nobody is left, every customer of the day having been served or gone home (see [The clock](#the-day-on-the-board));
  - to call the next wave: there's a free home for each of the wave's households, even with people waiting at the others, or nobody is waiting at all. Also nobody is held over, the first wave is out, a wave is still to come, and every customer from an earlier call has come out. The first wave can't be called: it comes 5 s after "Go!" by itself.
- **Calling:** the whole next wave comes out at once, each through a free home. A called household with no free home (one still going back in, or floating off) comes out as soon as a home frees. The other waves keep their own times, so a call never squeezes the rest of the day, and the next lull can be called too.- **Pay:** $5 (`Deliveries.call_bonus`) for each customer called, paid at once and popped up over the bell ("+$10" for two). It's the team's money, and nobody counts as served.
- **A wave that comes by itself** during a hold ends the hold, and that hold pays nothing.
- **Sound:** the hand bell, as for "Go!", rings when a hold finishes, for either job. The counter bell stays quiet for a called wave, so the two don't play over each other. A wave that comes by itself still rings the counter bell.
- **When it can't be rung,** an empty-handed press of Use shakes it and pops up how many customers are left: "3 to go!" (see [Hands: Grab and Use](#hands-grab-and-use)). With full hands, Use throws instead.
- **Ending the day:** with nobody left, the count reads "Ring the bell!" (see [The clock](#the-day-on-the-board)). Ringing to end the day pays nothing extra. A day that's short of its minimum has already ended (see [Patience and going home](#patience-and-going-home)), so the bell can't end one lost.
- **The day never ends by itself:** it's the bell or the clock.

## The evening

After a passed day that isn't the last, the evening has three quick screens, in this order (`ui/evening/`). Any player moves one shared cursor, with the stick, the keys or a tap. Each screen ignores presses for its first 0.8 s, so nobody skips one by accident. One press counts once: after a card or the shop takes a press, and after a pause, an elf's Grab is ignored for three physics frames (`ECHO_FRAMES` in `common/utils/menu_push.gd`), so the same press doesn't count again, and a button held from the pause menu doesn't count.

1. **Results,** as on the day, with the button "Next" (see [The day on the board](#the-day-on-the-board)).
2. **Pick a card:** two big paper cards side by side, each with a picture, a name and one short line. Grab, Enter or A takes the card the cursor is on, or a tap takes the one it lands on. It pops, the other drops away, and the shop follows 0.8 s later. A trouble's card is edged in red and shows its cash.
3. **The shop** (see [The shop](#the-shop)): the upgrades on offer, the line "Tomorrow: lots of spore jars!" for the card just picked, and the Start button ("Start Tuesday"). Only that button starts the day, so nobody skips the shop.

There's no evening after Friday or a lost day: the results' own button goes on (see [The run on the board](#the-run-on-the-board)).

- **Elves stand still:** from when the results appear until the next morning loads, no elf walks, Grabs or Uses anything, whatever screen is up, and one that joins in the evening stands still too. What an elf holds stays in its hands. Their presses still work the screens, so an elf's Grab picks a card.

## The shop

The shop sells upgrades for the run's money, which is shared. It's the evening's third screen, Monday to Thursday, after the card (see [The evening](#the-evening)). There's none on Friday or after a lost day.

- **Monday's pair:** Monday's evening always offers exactly the patient net and the busy saw, at $80, and nothing else. Those two make the net and the saw work by themselves. Without either, the net is hauled by hand and the saw isn't on the board (see [Fishing spot](#fishing-spot) and [The saw](#the-saw)).
- **Two a day from Tuesday,** by the run's seed and the day, from the upgrades the run doesn't own and that do something in this week's place. The patient net and the busy saw are among them. What last evening's shop offered and the run didn't buy is left out, and comes back only if nothing else is left (`Shop.close()`, `RunState.passed_over`), so an upgrade that's passed over doesn't keep turning up. With one left it shows that one, and with none it reads "Sold out!".
- **Price:** one price for the evening, the same for both upgrades on offer: $80 on Monday's evening, $150 on Tuesday's, $220 on Wednesday's and $280 on Thursday's (`Shop.PRICES`, by the day). The week earns more as it goes, so the price climbs with it, and a team can afford about one upgrade an evening. Each can be bought once a run, and starts the next morning. A bought one shows a tick, and one you can't afford is greyed out and shakes when picked.

| Upgrade | Changes |
|---|---|
| Patient net | The net fills by itself: `FishingSpot.fills_itself` on (see [Fishing spot](#fishing-spot)). Card: "Fills by itself." |
| Busy saw | The saw is on the board and cuts trees by itself: `TreeSaw.active` on (see [The saw](#the-saw)). Card: "Cuts trees by itself." |
| Extra heart | Every elf has one more heart: 4, not 3 (`ElfHearts.max_hearts`) |
| Sharp axe | A tree gives a log every 3 hits, not 4 (`ChoppableTree.hits_per_log`, 4 times 0.667 rounded), so the saw's logs come quicker too. The old tree takes 16 hits, not 24 |
| Good bait | The net fills in half the time: `FishingSpot.fish_time` 6 s to 3 s, and `haul_time` 3 s to 1.5 s, so it's quicker by hand too |
| Tape gun | Boxes seal faster: `ItemSlots.seal_time` (1.0 s) on the packing table is halved, to 0.5 s |
| Scarecrow | The raider comes less often: his first delay and his interval double (30 s to 60 s on Monday) |
| Rich soil (beetle rocks only) | The spore rocks grow back in 5 s, not 10 s (`ItemBin.regrow_time`) |
| Soft slippers (glade only) | Fireflies dart for 0.6 s, not 1.2 s (`Firefly.dart_time`, halved) |

Friday's trouble pays its cash on Thursday evening, so it can be spent here straight after.

## The copter race

The race is the [race spec](../project/specs/race.md), with [round 2](../project/specs/race_round_2.md), [round 3](../project/specs/race_round_3.md) and [round 4](../project/specs/race_round_4.md), which was played on 2026-12-28. A won week then flies the copter, as a watched flight (see [The copter's flight](#the-copters-flight)).

The [copter part upgrades spec](../project/specs/copter_part_upgrades.md) made the copter the customer. It's built on `feature/copter-part-upgrades` in two halves with a playtest between. **Both halves are built, the first on 2026-12-31 and the second on 2027-01-01, and they wait for the user's playtest:** the crates, the engine, the propeller, the wheels and the horn, with their versions, the moment a part goes on, and the honk. The crates replaced the gold customer, the gold ticket, the part customer's patience and the scrap parts a passed day used to earn, and the parts' old boosts went with them.

All four parts have two versions each, so a week can win all four. Monday to Thursday each offer one part, and Friday offers a part that was missed, if any (see [The crates](#the-crates)).

### The crates

- **When:** once the first wave is over, on every day, Monday included. That's when every one of its customers is served or has gone home, or when the second wave comes out (by itself or by the bell), whichever is first. Nothing stands there before that.
- **Where:** two crates come down beside the copter, one on each side and in front of it (`PartCrates.first_offset` and `second_offset`: 2.55 m to the left, 2.6 m to the right, 0.95 m in front). On Wild the copter is in the back left corner, so they land at (-14, -7.25) and (-8.85, -7.25). They arrive hanging from a balloon and land with a bump. Once landed they're solid, and as one comes down it gently pushes any elf or loose box out from under it.
- **What they offer:** both versions of one part. Each day takes the next part in the run's shuffled order (`RunState.part_order`, all four parts), so Monday to Thursday offer the four in that order, one a day. Friday is the second chance: once the order has run out, a day offers the first part in it that isn't good yet, so a part missed earlier comes back. With none left, no crates come.
- **The orders:** each crate wants boxes of one single item: `DayPlan.crate_boxes` of them, 2 on Monday and 3 on the other days. The two want different items, picked from the day's open ones (`DayDemand.open_items()`), the same for the same run and day.
- **Putting boxes in by hand:**
  - Grab, facing a crate within `hand_over_range` (2.0 m), puts in every box from your arms that it still needs, the top ones first, at once. The others stay in the arms, in order. A waiting customer in reach comes before a crate.
  - A crate that needs none of the boxes in your arms is a wrong one: Grab at it does nothing, and its sign shakes. Turning away lets you stack or set down as usual.
  - Loose items are never put in. Grab sets them down as it always does.
- **Putting boxes in without hands:** a loose sealed box it needs that comes to rest, lands or is set down within `take_range` (1.4 m) of it hops in. That covers a throw, a lob and setting one down. A fragile one thrown there goes in instead of breaking. A box it doesn't need is left alone.
- **Counted, not kept:** a box that's in is counted, not kept as a package, so nothing can reach it again. The crate remembers whether each was fragile. Boxes in a crate pay no money and don't count as customers served. Each one makes the crate hop and rattle, harder the fuller it is, and the junk part on the copter rattles with it.
- **Both can be part filled.** Nothing is final until one is full.
- **When one is full,** its part is won for the team at once, so a day that ends during the show still keeps it. The boxes in the other crate pop out onto the ground beside it as sealed boxes, as fragile as they were, and that crate floats off under a red balloon.
- **If the day ends with neither full,** both are gone in the morning, with what was in them.
- **The bell doesn't care about crates.** It can call a wave or end the day with a crate half full.

### The moment a part goes on

The show plays on while the game goes on. Times are from the last box going in, and the show lasts `show_time` (3 s) in all:

| At | What happens |
|---|---|
| 0.28 s | The last box has hopped in, and the full crate bursts into planks and straw. The part rises out of it, glowing gold |
| 0.55 s | It hangs over the copter, turning |
| 1.17 s | The junk part is knocked off and bounces away |
| 1.35 s | The part slams on: dust, a squash, a hop of the copter, and a nudge of the camera (10 px, fading over 0.35 s). **The version works from here.** Its title pops up in gold |
| 1.35 s on | A gold ring sweeps over the board at 11 m/s. Each elf it passes glows and hops, with the version's title over it, and customers hop |
| 1.85 s to 3 s | The other crate floats off under a red balloon |

### The signs

Over each crate that's open (landed, not full, not leaving) is a white bubble with one sticker for each box it wants, and a green tick for each box it has. With an elf within 2.2 m of either crate, both bubbles open into cream cards that give the version's title and line ("Hold to lob", "Throw a box anywhere"), so the two can be compared. A sign shakes when its crate is offered only boxes it doesn't need. The cards stay clear of the post office's lamp bin and its sign. Nothing shows once a crate is full.

### The versions

A good part comes in two versions, and a run keeps which it won. Each changes how the whole team plays, and the two of a part pull in opposite directions. The effect is for every elf from the moment the version is won to the end of the week, and elves who join later get it too. `RunBoosts` sets each elf's own values from the versions, so nothing stacks.

**Carry six** (the engine, version 1). Elves carry up to six boxes or loose items in their arms, not three (`Elf.stack_size` goes from 3 to 6). A load of more than three stands in two piles side by side (`Elf.max_pile_height`). Speed with a load stays at 0.75 of walking.

**Travel light** (the engine, version 2). With one thing in your arms or nothing, an elf walks at 1.4 times its walking speed, 4.2 m/s (`light_speed_scale`). With two or more it walks as before, at 2.25 m/s.

**Hold to lob** (the propeller, version 1). A quick press throws as it did, but with this part it throws when the button comes up, not when it goes down, because the game has to see whether you're holding Use.
- Holding Use for 0.15 s (`aim_after`) starts an aim. The elf stands still, and a marker appears where a normal throw would land. The stick moves the marker at 11 m/s (`aim_speed`), anywhere on the board inside its edge.
- Within 1.4 m (`aim_stick`) of a waiting customer that something in your arms is for, or of a crate that needs it, the marker sticks to them and turns green. Otherwise it's orange. From a stack it throws the box for whoever the marker is stuck to, or else the top one. Loose items can be lobbed too, so a fish can go home over the creek, but they never stick.
- Letting go throws. The box is in the air for 1.6 s (`air_time`), wherever it goes.
- It flies over homes and trees. Until it's coming down below 1.2 m (`lob_hits_below`) it touches nothing. Below that it lands, is caught or bonks, as any throw does. The marker can't be put inside a home.
- It's graded and paid as a throw. In a fragile week it breaks if nobody it's for catches it.
- Grab stops the aim and does nothing else. Being hit, being knocked out or the day ending stops it too. The box stays in your arms, unless a hit knocks it out.

**Wind up** (the propeller, version 2). A hand-over by hand winds up the elf who did it, for 8 s (`wound_time`). That covers a box given to a customer, a post in a mailbox, and boxes put in a crate by hand. Another hand-over starts the 8 s again, and never adds to it. Throws and lobs don't wind anyone up, and nor does a box that hops into a crate off the ground.
- Wound up, an elf walks 1.6 times as fast whatever it carries (`wound_speed_scale`). Hauling, harvesting and packing go 2 times as fast (`wound_work_scale`), and each hit on a tree counts double. The chop dial keeps its beat.
- Nothing makes an elf faster than 5.4 m/s (`fastest_speed`), so it doesn't run away with Travel light.
- A gold key turns on the elf's back, slower and slower as the time runs out, and wobbles for the last 1.5 s. Being knocked out ends the winding.

**Pack anywhere** (the wheels, version 1, `ElfPack.start_load()`). Holding Use with only loose items in your arms boxes them all up where you stand, instead of throwing or aiming. The elf stands still, with a ring over the load, for as long as a packing table takes to seal a pile (1.0 s, 0.5 s with the tape gun, `ItemSlots.seal_time`), and wound up it goes 2 times as fast. Then the whole armful changes at once: into one recipe box if together they make a recipe, else each item into a box of its own. If one of them makes nothing, the load shakes at once and nothing is boxed. Letting go, a hit, Grab, or the day ending loses the progress. A quick press still throws, as the button comes up. Each box plays the packing sound. With any sealed box in the arms, Use doesn't pack: it aims or throws as before.

**Finds roll home** (the wheels, version 2, `RollHome` in `systems/copter/roll_home.gd`). Any loose item outside the post office that has lain still for 1.0 s (`roll_after`) rolls to its own bin in a straight line at 1.6 m/s (`roll_speed`), which is slower than walking. It hops over the creek, homes, trees, the copter, crates, other things lying about and people, at a height that clears them. Several for one bin set off one after another, 0.75 m apart. Elves can still pick it up on the way. Beetles and the raider don't go for a rolling item: they only go for sealed boxes. A rolling item makes no sound. Boxes, anything carried and anything flying don't roll. One with no open bin stays where it is.

**Freeze the town** (the horn, version 1). A honk (see [The horn](#the-horn)) stops the day for 10 s (`Day.freeze_time`). Everything stands still except the elves: the day's clock, the customers' patience, nagging and the waves still to come, the pests' and the raider's timers, and the beetles and the raider themselves. Customers already on their way home go on. While frozen a beetle or the raider can still be hit: a hit takes health off a beetle as usual, and a raider is knocked over and stays down until the thaw. Customers can still be served, and the bell can still call a wave or end the day. Frozen ones are ice blue, and shake for the last 2 s (`Hazard.thaw_time`) before they move again. A beetle caught mid-lunge stops there.

**Everything's ready** (the horn, version 2). A honk fills every place things are gathered, at once, and freezes nothing. Each place it fills bursts a ring (`ReadyBurst`, `common/components/ready_burst.gd`):
- A standing tree drops the logs it has left, round it, and is a stump. A stump is a full tree again at once. The tree shakes for 0.45 s (`ready_shake_time`), with a ring round it.
- The fishing net is out and full, wherever it was, and keeps full for its 14 s (`full_time`) from then.
- Each spore rock is full, and its mushrooms pop up.
- Every firefly that's caught is back at once, and every one sits still and bright for 10 s (`still_time`), including any caught and back while that lasts.

### The horn

The horn is the cowbell until the copter has a good one. Once it's won, it's the honk. It's `CopterHorn` (`entities/copter/copter_horn.gd`, group `copter_horns`), and the Day acts on each honk (`Day._on_honked()`).

- **Honking:** hold Use for 0.5 s (`honk_time`) with an elf within 1.3 m (`horn_range`) of the copter's body, whichever side. A ring fills over the horn. Two elves holding it take half as long. Letting go loses the progress.
- **Only while the day runs.** It's ready from the moment the part is won, and each day starts with it ready.
- **Recharge:** after a honk it needs 60 s (`recharge_time`), counted from the honk. A freeze is part of that 60 s. While it recharges, an empty-handed press shakes it and pops up the seconds left, like "42 s". Nothing else happens.
- **Sound:** `horn_freeze` for Freeze the town and `horn_ready` for Everything's ready (see [Sound](#sound)).
- **Look:** it sways a little while it's ready, trembles as it's held, and kicks up and blows out rings and puffs on a honk. Then it hangs, dulled, while it recharges, and perks up with a bounce when it's ready.

### The parts and what they do

The copter has four parts. A run starts with all four as junk: barrel-lid wheels, a kettle for the engine, an umbrella for the propeller and a cowbell for the horn. Junk does nothing for you.

| Part | Junk | Good | What the good ones do |
|---|---|---|---|
| Engine | Kettle | Carry six or Travel light | See [The versions](#the-versions) |
| Propeller | Umbrella | Hold to lob or Wind up | See [The versions](#the-versions) |
| Wheels | Barrel lids | Pack anywhere or Finds roll home | See [The versions](#the-versions) |
| Horn | Cowbell | Freeze the town or Everything's ready | See [The versions](#the-versions) and [The horn](#the-horn) |

- **Passing a day earns no part.** A part nobody bought stays junk.
- **No boosts.** Junk does nothing, and a good part with no version does nothing either. The old boosts are gone: walking speed, carrying speed, throwing distance and the horn's extra 30 s.
- **The flight keeps its rules:** 10 miles for each junk part and 25 for each good one, whichever version it is (see [The copter's flight](#the-copters-flight)).

### The copter strip

- **What:** the four parts in the pause menu, two by two, left of the menu's rows (`CopterStrip`, `ui/copter_strip/`). A good part shows its version's title under it, and a part still junk is faded. The strip shows only while the pause menu is up.

### The copter on the board

- **Where:** in the back left corner on Wild, at (-11.45, -8.2), turned 4° and at 1.35 times its size (`Copter.size`, set in `levels/greybox_board/layouts/wild.tscn`). Elves walk round it.
- **Horn:** elves honk it from within 1.3 m of the copter's body, and the honk works only while the day runs (see [The horn](#the-horn)).
- **Look:** it has a tall mast, so what's on it can be seen, and its propeller sits 2.5 m up. Each part is junk until it's won, then shows its version. On the board only, the umbrella is tipped 14° towards the camera (`Copter.umbrella_tip`).

### The copter on the results

- **Every evening,** the results show the copter big, beside the rows, with each part in its place. On the evening of a day that won a part, that part's version is named under it, for example "Hold to lob! Throw a box anywhere.".
- **The Copter row** (on Friday) and **Best** show good parts out of 4, for example "2 / 4". These are worked out from the points, which are still what's saved and compared (see [The run on the board](#the-run-on-the-board)).
- **The flight** shows the versions the run won, on the same copter.


## The copter's flight

A won week's copter flies as a watched flight, not a played one: the four parts alone decide how far it gets. See the [spec](../project/specs/copter_flight.md).

- **Order:** on a won Friday the results' button reads "Take off!". Then comes the takeoff on the board, the flight, the landing, the map, and "New run", which starts a new run on Monday. A lost week has no flight.
- **Takeoff:** the camera drops to a low view beside the copter, about 10 degrees down. The week's crew jump on, the copter shakes and lifts off into white clouds, which open on the flight. It lasts 4 s (`Takeoff.takeoff_time`). The HUD, elves, beetles and raider are hidden for it. Homes and crates near the copter are hidden too, and the copter shrinks from its board size to full size as the camera comes down.
- **The flight:** a side-on view, 10 degrees down, of the copter flying right over pines and a pink sunset, with the miles counting up across the top. It starts with 2.5 s of plain flying (`Flight.opening_time`), then each part has a moment of 4 s (`moment_time`), with a caption at the bottom. Fine and scrap parts each have their own:

| Part | Fine | Scrap |
|---|---|---|
| Wheels | "The wheels skip off the treetops": two easy dips | "The barrel lids clatter over the treetops": five bounces, leaves flying |
| Engine | "The engine hums along": a gentle climb | "The kettle boils over and cuts out": it drops twice, trailing steam |
| Propeller | "A loop, just because it can" | "The umbrella flips inside out": a long sinking wobble, then it flips back |
| Horn | "One honk and the birds scatter": "HONK!" | "The cowbell attracts pesky birds": five land on the copter, weigh it down and peck at it so it shakes |

- **Landing:** by the fine parts. With all four, it floats down: "Perfect landing!", the crew hop off and it falls to bits. With two or three, it bounces ("BOING"), losing a part at each of its three bounces, scrap ones first, then falls to bits. With none or one, it crashes: "AAAAAA!", "BOOM", smoke and parts everywhere, and the crew pop out sooty but fine.
- **Sign:** the landing stands a wooden sign with the flight's miles ("55 miles"), or "The marsh!" when this flight reaches the marsh, with pools behind it. Once the marsh is reached, later flights land by the pools too.
- **Map:** a wooden clock face, looked down on: the woods at 12, the marsh at 3, the root caves at 6, the frost wood at 9 and the Old Clock in the middle. The last three are dark shapes, the two outer ones marked "?". The copter flies round the rim from where the last week left it to where it is now (`map_time`, 3 s), with a dark line behind. At the left, "+55" and "miles this week". At the right, the miles still to go, or "Reached!", "The marsh is found" and "Opens in a later update". Then the verdict, by fine parts: 4 "Flew like a dream!", 3 "Flew beautifully. Mostly.", 2 "It flew! In places.", 1 "More of a long fall.", 0 "A kettle, an umbrella and a lot of hope." "New run" appears once the copter has stopped and 0.8 s have passed (`arm_delay`).
- **Miles:** 10 for each scrap part and 25 for each fine one, so 40 to 100 a flight, whichever version each fine part is. The marsh is 80 miles from the woods (`MilesFlown.MARSH`). They're saved once, when the week is won, before the results show, in `user://progress.cfg` (section `flight`, key `miles`), and they carry over to every later run. Nothing else does. A week that's debug (debug money, the debug skip used to end a day, or `?day=N`) saves no miles, but its flight still plays.
- **Crew:** each elf that walked, grabbed or used anything that week is aboard, with its hat colour. Player 1 sits in the front seat and player 2 astride the tail. If nobody played, player 1 flies alone.
- **Buttons in the flight:** Grab has your elf hop, and Use has it wave and sound the horn (HONK! with the fine horn, CLONK with the cowbell). The elf waves for 0.5 s and the word shows for 0.6 s (`Flight.wave_time`, `honk_time`). A sound can't repeat within 0.25 s, so mashing doesn't pile it up. Neither changes the flight or the miles. They work through the takeoff and the flight, not the landing.
- **Skipping:** Start or Escape goes straight to the map at any time, without asking. On a phone, a small ">>" at the top right does the same, and a tap on the right half of the screen is Grab, the left half Use. There's no pause menu in the flight. The debug skip (F2, or L3 and R3) goes to the map too, and on the map starts the new run.
- **Music:** "Jumping Jamboree" by tcarisland (CC BY 4.0) plays from "Take off!" till the copter lands, and is cut there. It replaces the board's track. The pause menu always credits it, as "Copter flight: Music by tcarisland (CC BY 4.0)". The map then plays "Recorder Jam" by Of Far Different Nature (CC0) from its first frame till the new board. With music off, neither plays.

## Patience and going home

Customers have patience again, now that gathering is quick. A household waits at its door on one shared timer, and then goes home unless they're served first. How much time they have left shows on their bubble. These are starting values: `patience` is set per day in `data/run/layouts/wild_week.tres`, and the rest on `CustomerSpawner`.

### Patience

- **The time:** a household's shared timer starts when the last of them has landed outside, and is the day's `patience` (the table below). It's set as they come out. If any of them ordered a recipe it adds 20 s once (`recipe_patience`). Serving one while others still wait gives the rest 15 s back (`served_time_back`), never past full; serving the last one gives none. Firewood is ordered like a single item, so it gets no extra.

| Day | Patience | Customers | Minimum | You can lose |
|---|---|---|---|---|
| Monday | 90 s | 8 | 4 | 4 |
| Tuesday | 75 s | 12 | 7 | 5 |
| Wednesday | 70 s | 14 | 8 | 6 |
| Thursday | 65 s | 16 | 10 | 6 |
| Friday | 60 s | 17 | 11 | 6 |

- **Draining:** the bar that a home's bubbles hang from empties towards the left as the household's time goes. It's drawn evenly at first and slower towards the end (`DrainCurve`), so the last tenth of the bar takes about 22% of the time; the time itself is the same. The colours go by the real time left, so a bar turns red with about an eighth of it showing. It's green, then yellow under a half, then red under a quarter (`PatienceColors`). Waiting customers have no ticket, and a customer with no patience has no bar.
- **Cross:** in the last quarter the bubble shakes, and the customer nags every 3 s (`interval_cross`), so one about to leave is easy to spot from across the board (see [Nagging](#nagging)).
- **Going home:** at zero everyone still waiting at a home turns to the door and stomps back in together: three heavy hops over 0.9 s (`go_home_time`), with the door open for them. The door slams once behind them, and the cottage squashes a little. Nothing hits, serves or blocks them from the first stomp. The home is free for its next customers once all of them are gone inside.
- **Missed:** each one who goes home pays nothing and counts as missed, and only them: a home of three with one served loses two.
- **A package on its way holds them:** for up to 5 s (`door_hold_max`) past their time, if a package that would go to any of them is in the air, or in the arms of an elf within 3 m (`door_hold_range`) of them. A package for someone else doesn't count.
- **Not on their feet:** one who's knocked down, or still hopping out when its time runs out, goes once it's on its feet.
- **After the day ends,** nobody's patience runs out, so nobody goes home.
- **Frozen:** during Freeze the town (see [The versions](#the-versions)) nobody's time runs down: no patience drains, nobody nags and nobody goes home. A customer already on the way home goes on.
- **No patience:** a patience of 0 (the spawner's default, and a spawner on its own) means they wait until they're served.

### How many can go home

- The day can lose its customers less the minimum (`Day.can_lose()`, the last column above). Each customer who goes home uses one up. The HUD shows one head under the count for each one the day can lose, just below the clock strip. Each time somebody goes home, one turns grey with a red cross and pops. The row goes once the minimum is met.
- **The early end:** the moment more have gone home than the day can lose, the day ends at once, as lost, with "Too many went home!" on the banner. On Monday the fifth customer to go home ends it. Running out of clock still says "Not enough!". A day with no minimum never ends this way.

## Households

People come out of a home together, in households of one to three, and share its waiting. Each has their own order, look and pay, and counts as one customer everywhere: the day's count, the minimum, those lost and the bell's $5 for each one called.

- **Splitting a wave:** a wave's people are split into households, picked evenly from every way to share them among at most two homes, each with at most `household_max` people (`DayPlan.household_max`: 2 on Monday and Tuesday, 3 from Wednesday). The bigger households come out first. The splits have a generator of their own, so which orders come stays as the seed gives it.

| Wave | Max 2 | Max 3 |
|---|---|---|
| 2 | 2, or 1+1 | 2, or 1+1 |
| 3 | 2+1 | 3, or 2+1 |
| 4 | 2+2 | 3+1, or 2+2 |
| 7 (rush hour) | - | 3+3+1, or 3+2+2 |

- **Held over:** a household with no free home waits whole, and comes out as soon as one frees, ahead of the later waves. The bell can't call a wave while anyone is held over.
- **Where they stand:** side by side, 1.1 m apart (`Home.customer_spacing`), all facing out. When one leaves, the others stay where they are. The home is free when all of them are gone, served or in through the door.
- **One timer:** it starts when the last of them has landed, and everyone not yet served goes home together when it ends (see [Patience and going home](#patience-and-going-home)). Serving one gives the rest 15 s back.
- **Giving:** one press of Grab at any of them gives everyone there what's for them (see [Deliveries on the board](#deliveries-on-the-board)).
- **Shown:** a speech bubble for each person, hanging from one timer bar for the household, and the next wave's orders on the tickets (see [Cottages](#cottages) and [Items and orders](#items-and-orders)).
- **No waves:** a spawner on its own (as in the tests) makes households of one, as before.

## Cottages

The board's homes are cottages, not the homes' default size (see [Homes](#the-greybox-board-main-scene)). They leave room for the post office stand and the town square.

- **Size:** 1.6 m wide, 1.5 m deep, 1.32 m walls and a 1.4 m roof, tall and in its roof colour.
- **Open cottages:** no fence, no gate and no mailbox (`has_yard = false` and `has_mailbox = false` on each home in `wild.tscn`). The cottages stand open on the board. The town is a safe zone, so beetles never come near them (see [Safe zones](#safe-zones)).
- **Look:** mushroom houses (`style` MUSHROOM on each home in `wild.tscn`), not boxes. A fat cream stem in the wall colour, 0.88 m out at its widest, holds up a small round cap in the roof colour, leaning back 11° so the door and windows show: about 1.04 m out at its rim, and about 2.3 m to its top. A wall corner can stick out from under the rim by up to 0.1 m (the limit the tests check). It has six small cream spots, a stubby chimney, a framed door, two framed windows and a round stone doorstep. The cap is one bold colour, since its colour is the home's address. Apart from the look it plays the same as a block home: the walls' collision box, the doorstep and the windows (see [Homes](#the-greybox-board-main-scene)).
- **Customers:** a home's people wait 1 m out from the doorstep, not on it (`customer_distance = 1.0`), side by side 1.1 m apart (`customer_spacing`), all facing out. When one is served or leaves, the rest stay where they are. A package thrown or set down within 2 m of a customer is theirs (see [Deliveries on the board](#deliveries-on-the-board)).
- **Parts:** the door, two windows and the doorstep.

## The post office

The post office is one stand (`entities/post_office/post_office.tscn`). It's where orders are built: an elf piles what an order needs on a shelf slot or the packing table, and holds Use at the table to box it up. The package stays on the table until someone takes it, ready to deliver. Only the packing table boxes things up (see [Piles and packages](#piles-and-packages) and [Sealing](#sealing)). It has four bins along the back (lamp, spore jar, fishbowl and wood), the packing table and the shelves. Items come from the [spore patch](#spore-patch), the [fishing spot](#fishing-spot), the [choppable trees](#choppable-trees-and-logs) and [fireflies](#the-firefly-glade), and elves gather them onto the ground (see [Gathering](#gathering)). What elves carry in from the ground goes into the bins by walking in (see [Auto-deposit](#auto-deposit)).

- **Stand:** an open stand at the back of the board, facing the front, with no walls and no roof, so elves can walk in from the front and both sides. Its safe zone is 9.6 by 5.5 m, from the forest behind the bins to just past the counter, so beetles stay out of it (see [Safe zones](#safe-zones)).
- **Inside:** the four bins stand in a row against the forest, 2.5 m apart (see [Bins](#bins)), too close to the edge for an elf to get behind. The packing table stands in the middle, 2.4 m in front of the bins, with a two-slot shelf either side, each 2.6 m from the table's middle. The bell stands past the right-hand shelf (see [The bell](#the-bell)). An elf (0.64 m wide) can walk between the bins and the table and shelves, and on either side of the table.
- **Group:** `post_office`. It's not a home.

### Items and orders

There are four items to order, each a small toy model in its own colour (the wood, a log, is never ordered on its own). Firewood is made from one log, and the recipes from these items (see [Recipes](#recipes)):

| Item | Colour |
|---|---|
| Lamp | amber |
| Spore jar | yellow-green |
| Fishbowl | teal |
| Firewood | brown |

- **Orders:** each customer who comes out wants one item, dealt from the day's bag: most are the day's favourite, and the rest the day's other open items (see [The favourite](#the-favourite)). While they wait, a flat 2D speech bubble floats over each person (`CustomerIcons`, a screen overlay on the board, so it casts no shadow). It's round, in the item's colour, 0.95 m across in the world without its edge (`world_size`; about 33 px at the 1152x648 base size), with a thin dark edge, a small tail pointing down and the item's sticker inside (see [Stickers](#stickers)). People at one home each have their own, and the bubbles hang from one bar, the time they share, so two who want a lamp each don't look like one order made of two lamps. A customer who takes any package has a bubble with a package's sticker, and a "Surprise me!" one has a big "?" on it. A recipe of two or more ingredients has them side by side on a small paper tag on top of the bar, with a + between them. Firewood has no tag. Tags that would be too small side by side stand every other one higher, on a stem. Each tail's tip sits just over its own person, all of a home's at the height of the highest head (`Character.head_top()`), so each bubble is over its person in the camera's view. A home's pulse gently together (5% bigger and smaller once every 1.4 s, `pulse_amount`, `pulse_period`). When one is served their bubble goes, the others stay over their people, and the bar closes up over 0.2 s. They hide while the heads are behind the camera. The bar drains as the household's time runs out (see [Patience and going home](#patience-and-going-home)), and a head shake swings all of a home's bubbles (see [Wrong package](#customers-and-waves)).
- **What's next:** a row in the top-right corner of the screen (`OrderTickets`, `ui/order_tickets/`), so nothing of it stands on the map. It shows only the next wave's orders, plus any households held over, one card for each order in its item's colour mixed towards grey, with the item's sticker. A household's cards stand close together, joined by a short dark bar, with more room before the next household's. The next to come are on the left, with NEXT to the left of them all. A recipe of two or more ingredients has a paper tab hanging under its card, with the stickers side by side, a third under the first two, and a + between them. Households held over come first. If they're too wide together, the whole row shrinks to fit, and it keeps clear of the clock and a phone's notch. With nothing to come, it's empty. Waiting customers have no ticket: their order is in their bubble.
- **Next orders:** the spawner picks orders ahead of the customers coming out, so before each wave every one of its orders is on the row (see [What's next](#items-and-orders)). With no waves it's `order_preview` on `CustomerSpawner` (1 by default). There are no NEXT cards once the day's last customer has come out.
- **Who takes what:** a customer takes only a sealed package of the item (or recipe) they ordered. A package of any other item is refused (see [Wrong item](#wrong-item)). A pile is never taken: it has to be sealed first. A customer who wants any package (for example, on a spawner with no items) takes any sealed package. A "Surprise me!" customer takes any sealed package too, by hand or by throw, and a package near two customers goes to the one who ordered exactly that first (see [Fragile boxes and surprise orders](#fragile-boxes-and-surprise-orders)).

### Recipes

A recipe is two or three items in one package. Each is a `DeliveryItem` with its ingredients (`data/items/glowing_tank.tres` and `mushroom_log.tres`), listed in `data/items/recipe_book.tres`. The Fish Stump and the two three-part orders are `fish_stump.tres`, `mushroom_pond.tres` and `moonlit_pond.tres`. A pile of exactly a recipe's ingredients, in either order, seals into that recipe's package. Nothing else makes one: a fishbowl with two logs, two fishbowls or an empty pile make nothing, so they don't seal. A lone log makes firewood, a recipe of its own (see [Items and orders](#items-and-orders)).

| Recipe | Made of | Colour | Pays handed over | Pays thrown or posted |
|---|---|---|---|---|
| Glowing Tank | fishbowl + lamp | navy | $20 | $18 |
| Mushroom Log | spore jar + log | pink | $20 | $18 |
| Fish Stump | fishbowl + log | dark green | $20 | $18 |
| Mushroom Pond | fishbowl + log + spore jar | plum | $32 | $30 |
| Moonlit Pond | fishbowl + log + lamp | dark blue | $32 | $30 |

- **Look:** the Glowing Tank is a chunky rectangular tank with a rough wooden rim, an orange fish inside and a lit lamp in the middle, so it's never taken for the round fishbowl. The Mushroom Log is a short fat log lying down with three spotted mushrooms of different sizes on top. Each has its own model as its sticker.
- **New models:** firewood is a bundle of logs tied with rope. The Fish Stump is a fishbowl on a stump. The Mushroom Pond and the Moonlit Pond are the same with a mushroom or a little lamp beside it.
- **Pay:** a two-part recipe pays `DeliveryItem.pay_bonus` ($8) more than a single item, a three-part order $20 more, and lamps $4 more, on each delivery that pays (see [Money](#money)). Firewood is one log and pays like a single item.
- **Sealing:** a recipe's name pops over its package when it's sealed, in its colour ("Glowing Tank!"). A single item pops nothing.
- **Orders:** each day has one recipe (see [The favourite](#the-favourite)). Some customers in each wave want it (`DayPlan.recipe_counts`, and `CustomerSpawner.recipe_counts`). A customer who ordered a recipe has the recipe's picture alone in their speech bubble, and its ticket has the tab (see [Items and orders](#items-and-orders)).
- **Recipe counts:** the number of recipe orders per wave, out of the day's customers, is set in each week (`data/run/layouts/wild_week.tres`, the week Wild plays, and `data/run/greybox_week.tres`, with the same numbers):

| Day | Usual customers per wave | Recipe orders per wave | Recipe orders that day |
|---|---|---|---|
| Monday | 2, 2, 2, 2 | 0, 0, 0, 0 | 0 of 8 |
| Tuesday | 2, 3, 3, 2, 2 | 0, 0, 1, 0, 0 | 1 of 12 |
| Wednesday | 3, 3, 3, 3, 2 | 0, 1, 0, 1, 0 | 2 of 14 |
| Thursday | 3, 3, 3, 4, 3 | 0, 1, 1, 0, 1 | 3 of 16 |
| Friday | 3, 4, 3, 4, 3 | 0, 1, 1, 1, 0 | 3 of 17 |


- **No recipe board:** the recipes are no longer listed on a board at the post office; the orders show them (see [Items and orders](#items-and-orders)).

### Bins

Four stored bins stand in a row against the forest, behind the packing table and the shelves, in this order: lamp, spore jar, fishbowl and wood (`ItemBin`, `stored`, on the post office's scene). Each stands in a holder (`ItemBin.holder`): a crate for the lamp, a basket for the spore jar, a barrel for the fishbowl and a rack for the wood. Its rim is the item's colour, and it fills with copies of its item's model as the stock grows, one per place (8 in the crate, basket and barrel, 6 in the rack), then stays full. Any holder can hold any item. A wooden sign on a post behind it shows the item's sticker and the count (see [Stickers](#stickers)).

- **Size:** the four post office bins are 1.5 times their old size (`size_scale` 1.5 on each in `post_office.tscn`; the default is 1). Their holder, sign, picture, count and collision box all scale together, so the sticker on the sign is 1.05 m across (0.7 m at 1), and an elf can walk between two bins about 1.15 m apart. The spore rocks stay at 1.
- **Only what's put in:** a bin holds any number of its item, with no cap and no regrowing. On the sign the count is white, faded at 0, and hidden on a bottomless bin.
- **Shut bins:** a bin for an item the week doesn't have sits under a lid (`ItemBin.shut`): it takes nothing and gives nothing, and what's in it stays. On Monday the lamp and spore jar bins are shut. From Tuesday the place's bin opens, and the other place's stays shut (see [The week](#the-week)). Firewood has no bin of its own: one log makes it, and the log comes from the wood bin.
- **Start of each day:** every bin starts at 0 (`start_stock`). What's put in before "Go!" stays, so the countdown doesn't wipe it.
- **Taking:** an empty-handed Grab at a bin takes one item, on the press, the wood bin too: Grab takes a log out of it, one at a time.

### Auto-deposit

Inside the post office's own rectangle (its safe zone, 9.6 by 5.5 m, `DepositZone`), an item goes into the bin of its kind by itself. Anything with no bin of its kind stays as it is.

- **Loose items on the ground** go into their bins as they lie, so one set down, thrown or spilled out of a broken package goes back in. Packages, anything flying or being eaten, and anything on a slot or the table are left alone.
- **Gathered items in the arms bank on their own.** An elf standing in the zone has the items it gathered (lifted off the ground, or pulled out of the net) taken from its arms into their bins, one after another, `hop_stagger` (0.06 s) apart, with no press. An item it took out of a bin, or off a slot, stays in its arms, even if it steps out and back in. An item with no open bin (a shut one, say) stays in the arms, and the rest still go.
- **Put back:** a pile an elf lifted off a slot goes back in the bins, each item in its own, with one Grab at any bin (see [Holding something](#holding-something)).
- **The bin counts it at once.** A copy of each item arcs over to the bin for show: 0.3 s each (`hop_time`), 0.06 s apart (`hop_stagger`).

### Packing table

The packing table is one slot, like a shelf slot, in the middle of the post office (`PackingTable`, `entities/post_office/packing_table.tscn`). It holds one package, or one pile of up to three items (see [Piles and packages](#piles-and-packages)). It's the only slot where a pile is boxed up. It makes no boxes: nothing pops up on it, and there's no free box.

- **Look:** a wide sawn stump with rings, with a hammer and a saw beside what's on it.
- **Start of each day:** the board reloads between days, so the table is empty when "Go!" starts the day, and nothing is kept overnight.
- **Piles:** Grab puts an item on the table, or the top item onto a pile on it, and takes the whole pile off. Holding Use boxes it up (see [Sealing](#sealing)).
- **Nothing else to do:** a package on the table gives Use nothing to do, so Use swings. A pile that makes nothing shakes when Use is pressed (see [Hands: Grab and Use](#hands-grab-and-use)).
- **Grab** puts a package or an item on the table, and takes it off, as with any slot.

### Sealing

Hold **Use** at a pile on the packing table that makes a product, and it becomes a package of that product where it stands. Sealing takes no wood. A pile on a shelf is never boxed up, and there's no sealing on the ground: an item lying loose can't be boxed up.

- **Times:** `ItemSlots.seal_time` (1.0 s) on the packing table, or 0.5 s with the tape gun (see [The shop](#the-shop)).
- **Several elves:** each extra elf holding Use adds the same rate again, so two elves take half as long.
- **Letting go** pauses the ring and keeps its progress. Adding an item to the pile, or lifting the pile, loses the progress.
- **A finished job needs a new press** from every elf, as with the table. Being hit stops the hold.
- **A pile that makes nothing, or one on a shelf,** doesn't seal (two fishbowls, say). Use shakes it instead (see [Hands: Grab and Use](#hands-grab-and-use)).
- The package pops up where the pile was (0.2 s, `Package.pop_time`), and a recipe's name pops over it in its colour ("Fish Stump!"). It stays on the table until someone takes it.

### The shelf

The shelf is the package counter in the code (`PackageCounter`, a kind of `ItemSlots`).

- **Slots:** two on each shelf (`slot_count` 2 on `PackageCounter` and `PackageCounterLeft`, in `post_office.tscn`), 1.1 m apart (`slot_spacing`), centred on the shelf. Each slot holds one package, or a pile of up to three different items (see [Piles and packages](#piles-and-packages)). A slot with a package on it takes no item, and a pile takes no package.
- **Look:** three rough planks nailed to stumps, in dark, cool wood so the cream boxes stand out on it, with nail heads. Only the free slot Grab would use is outlined, as one box-sized place, not the whole shelf.
- **What goes on:** whatever an elf puts on a free slot with Grab: a package, or an item, which starts a pile. Also a package returned by the safety net or a drain. Nothing is boxed up on a shelf: a pile there shakes when Use is pressed at it.
- **Taking:** a tap of Grab takes whatever is on a slot, whole, on the press: a package, or the whole pile, whose items come off in the order they were put down.
- **Returning:** a sealed package that's lost or drained goes back into a free slot on the first shelf with one. With both full, it's dropped loose in front of the first shelf.
- **Full shelf:** a package or item an elf wants to put on it, with no free slot and no pile with room for it in front, is set down on the ground instead.
- **Nothing moves there by itself:** a sealed package stays on the shelf until someone takes it, and nothing is pulled onto it. Finished boxes stay on the packing table in the same way, so moving one is part of the work.
- **Thieves:** the raider steals sealed packages from the shelf, never a pile (see [Board thief](#board-thief)).

### Packed boxes

- **Look:** a cream cardboard box, 0.84 m wide, 0.59 m tall and 0.67 m deep (1.4 times the old 0.6 by 0.42 by 0.48 m, and its collision too), with two closed flaps in the item's colour and a band of the item's colour, a shade darker, round its sides: about a third of its height, a little below the middle. The item's sticker (0.7 m) lies flat on top, so it reads at a glance. The sticker stays the right way up while the box is upright, and turns with the box in flight and while it tumbles. A box that lands on another side shows the sticker on the side that's up. A plain package (no item) keeps its strings and cardboard colour.
- **Address:** none. A packed box goes to any customer who ordered its item.
- **Recipes:** a recipe's package is drawn as the recipe: its colour, and its model as the sticker (see [Recipes](#recipes)).
- **Mailbox:** a mailbox post hands the customer a fresh box of the same item.

### Big boxes

No item uses a big box now: the fishbowl had one until 2026-12-22, and packs into a normal box like the others since. The rules are still in the code for any item with `big` ticked (`DeliveryItem`). Its sealed package is 1.25 times as large (`big_box_scale`), slow to carry, short to throw and too big for a mailbox.

- **Carrying:** at half of walk speed (1.5 m/s), against 0.75 (2.25 m/s) for a small box.
- **Lob:** a big box is lobbed 1.0 m ahead (`big_lob_distance`), against 3.5 m straight ahead for a small box (see Throwing under [Deliveries on the board](#deliveries-on-the-board)).
- **Mailbox:** no mailbox hold, and a big box that lands in a mailbox zone isn't posted: it counts only if it's within 2 m of its customer (see [Deliveries on the board](#deliveries-on-the-board)).
- **Hand-overs:** at the door, as for a small box.

### Wrong item

- **Thrown:** a sealed package for an item the customer didn't order, landing within 2 m of them (see [Deliveries on the board](#deliveries-on-the-board)), scores 0 and pops nothing. The customer drops its hands and shakes its head (see [Customers and waves](#customers-and-waves)), and the package stays where it fell for anyone to pick up. Set down with Grab, it does nothing and the customer doesn't react.
- **Carried:** an elf pressing Grab at a customer with the wrong package makes them shake their head, with no hand-over. The package stays in the elf's hands.
- **Stays in play:** a package that isn't taken stays where it is, for the next customer who wants that item.

## Piles and packages

Everything an elf carries or leaves lying is one of three things, and the game tells them apart by what it holds. There are no open boxes: items aren't put into a box in the field. They're stood on a shelf slot or the packing table. Only the table boxes them up together (see [Sealing](#sealing)).

- **Item:** one loose thing with no box: a log, a spore jar, a lamp or a fishbowl. It's the item's model at 1.5 times its size (`unpacked_scale` on `Package`). No customer takes one, it's never handed over or posted, and it's never graded as a delivery when thrown.
- **Pile:** one to three different items (`Package.pile_size`, 3), standing together on a shelf slot or the packing table. Only the packing table boxes one up. What's in it decides what it makes: one packable item makes itself, and exactly a recipe's ingredients make the recipe (see [Recipes](#recipes)). Anything else makes nothing, and won't seal.
- **Package:** a sealed box holding what its pile made (one item, or a recipe), ready to deliver. A plain package with no item is sealed too. A package can also stand on a slot by itself.

### Loose items

- **Look:** an item lies loose on the ground at its model's size, or is carried in the arms like a package. Its collision is the old small box's, 0.6 by 0.42 by 0.48 m (`Package.ITEM_SIZE`), so the bigger boxes don't change it.
- **Lifetime:** an item lasts until someone picks it up. The only exception is a beetle's lamp dropped on the ground, which lasts 20 s (see [Drops](#drops)). Picking up any loose item makes it last.
- **Losing one:** an item that's lost, lands in the pond or drains down the creek just vanishes (see [Lost packages](#lost-packages)).
- **Setting down:** an item put down on the ground is loose from then on, and can be picked up again. An item put on a slot is part of a pile.

### Piles

- **Look:** one model per item, side by side: one in the middle, two in a row, and three as a triangle with one in front. A long one (a log) points to the front and always goes in the row. They shrink together only as much as it takes to stay within `pile_room` (0.8 m by 0.8 m), so each one still reads at a glance from the game's camera (see [The toy look](#the-toy-look)).
- **Putting on:** Grab with items in hand puts all of them on a shelf or the packing table at once (see [Holding something](#holding-something)): the ones that can share the aimed slot make a pile there, up to three, and the rest spread over the nearest free slots. A pile is never given an item it already has, so no pile holds two of the same item.
- **Lifting:** Grab, empty-handed, lifts the whole pile at once, its items in the order they were put down, the first one at the bottom of the arms. Carried off, they're a stack of items (see [Stacks](#stacks)).
- **Full:** a pile of three takes no more. A fourth item goes somewhere else, or is set down.
- **Sealing:** see [Sealing](#sealing). A pile keeps its boxing-up progress until what's in it changes, so adding or lifting an item loses it.

### Contents bubbles

- **What:** a white speech bubble, like the customers' but without the pulse, shows what's on a pile: one sticker per item, up to 3 (`max_pictures`). Once the items make a recipe, it shows the recipe's picture instead. A sealed package shows its item (or recipe) the same way. A loose item, a stack of items in the arms and a plain package have none.
- **While it's being sealed** the bubble sits higher (`sealing_box_height` 1.4 m), clear of the ring round the pile.
- **Tick:** if a waiting customer, or a NEXT order, wants what's in the pile (or what a package holds), the bubble turns green with a white tick in a badge at its top right. Packages get the tick too. It goes once that customer is served or goes home. A box that an open crate by the copter needs gets the tick too, until the crate is full or gone (see [The crates](#the-crates)). A "Surprise me!" order doesn't count.
- **When:** over the pile or package an elf is holding (a stack of packages: over the top one), and over the pile or package its Grab is for. Walking up to a pile shows what's on it, and walking away hides it. One bubble per pile, even with two elves at it. A carried package's bubble is hidden while its elf works at the bell or a pile, since it would cover the ring.
- **Look:** the tail points at the pile or package (`BoxBubbles`, `ui/box_bubbles/`). Over a carried package it sits above that package, or level with the elf's hat if that's higher on screen.

## Station bubbles

Over the net while it's out, and over the saw's tree, a white bubble shows what that station holds (`StationBubbles`, `ui/station_bubbles/`, a screen overlay like the customers' bubbles). It has the item's sticker, a pip for each one it can hold, filled as they come in, and a ring for the next one.

- **Net:** hidden while the net is on the jetty. While it's out, the ring runs for the next fish. When the net is full the ring drains instead, to show how long it has left, slower towards the end like the customers' bars. While it thrashes the bubble is red and shakes. No bubble while the big fish is on, as its "!" is there.
- **Saw:** the pips are the logs one tree gives (three), and the ring is for the next log. Once the saw has finished a tree the bubble is grey, until the saw is put on another.

## Hands: Grab and Use

Each elf has two buttons. **Grab** is for hands: taking, putting down, putting on a slot, and handing over. **Use** is for work and for what the elf holds: whacking, chopping, harvesting, fishing, boxing up a pile, ringing the bell, and throwing what it holds. An elf holds one kind of thing at a time: up to three items, or up to three packages (six of either with Carry six; see [Stacks](#stacks)). Each press does one whole thing: Grab moves everything in the arms at once, or takes a whole item, package or pile, and Use works or throws.

| | Grab | Use |
|---|---|---|
| Controller | A | X |
| Player 1 keyboard | Space | F |
| Player 2 keyboard | Enter or numpad Enter | `/` or numpad 0 |
| Phone | right half, outer part | right half, inner part |

- **Empty-handed**, what each button does at a target:

| Target | Grab | Use |
|---|---|---|
| Beetle or raider in whack reach | - | Whack (see [Whacking](#whacking)) |
| Choppable tree in chop reach (1.5 m) | - | Chop: the first press hits and starts the beat; a press in its slice is a strong hit, and holding Use keeps it going (see [Choppable trees and logs](#choppable-trees-and-logs)) |
| Spore patch | - | Hold to harvest (see [Gathering](#gathering)) |
| Net on the jetty | - | Throw it in (see [Fishing spot](#fishing-spot)) |
| Net out with fish in it | Pull the fish in: into the arms, as many as fit (see [Fishing spot](#fishing-spot)) | Hold to haul, while it's filling (not once it's full) |
| Item on the ground | Pick it up, on the press, with every other loose item in reach that fits (any kind), up to the arms' limit (three, or six with Carry six) | - |
| Pile on the packing table | Lift the whole pile, on the press | Hold: seal it, if it makes something (1.0 s, or 0.5 s with the tape gun). Press: a pile that makes nothing shakes (0.3 s) |
| Pile on a shelf | Lift the whole pile, on the press | Press: it shakes (0.3 s). A shelf never boxes a pile up |
| Package on the ground | Pick it up, on the press, with every other loose package in reach that fits, up to the arms' limit | - |
| Package on a slot | Pick it up, on the press | - |
| Any bin, the wood bin too | Take one item out, on the press | - |
| The bell, in use | - | Hold 2.0 s to ring it when it can be rung: it calls the next wave, or ends the day once nobody is left. Otherwise a press shakes it and says how many are left (see [The bell](#the-bell)) |
| The copter's horn, in reach (within 1.3 m of the copter) | - | Hold 0.5 s to honk it, when it's ready and the day is running. While it recharges, a press shakes it and says the seconds left (see [The horn](#the-horn)) |
| Nothing | - | Swing (see [Whacking](#whacking)) |

- **A tap:** a press of Use counts even when it's shorter than a physics frame, for every use of Use, so a quick tap at a tree, a beetle or the bell isn't missed.
- **Use, empty-handed,** in this order: a whack on a beetle or the raider in reach (see [Whacking](#whacking)). Then the best of what's in reach, in front first, then nearest: a tree to chop, a firefly to catch, something to harvest or the net to haul, or a pile on the packing table that makes something to seal. Then the bell in front, if it's in use, and then the copter's horn, if it's in use and within 1.3 m. If none of those is in reach, a pile in reach that makes nothing, or one on a shelf, shakes. Otherwise it swings.
- **Grab** takes the best (in front first, then nearest) of what it could take, in reach.
- **Empty hands pick nothing up by walking over it.** That takes a Grab.
- **Picking up is the same with empty or full hands:** anything within `pickup_range` (1.4 m, flat) all round, in front first, then nearest. One Grab on the ground takes every loose item in reach (any kind), or every loose package in reach, as far as the arms hold (`stack_size`, 3, or 6 with Carry six). Items and packages are never taken together. Only putting things on a slot or back in a bin needs facing.
- **A pile is always lifted whole,** on the press. A bin gives one item at a time.
- **Outlines:** what each button is for is outlined (see [Outlines](#outlines)).

### Holding something

Taking things counts all round, as with empty hands. Only putting things on a slot or back in a bin needs the elf's facing cone (`facing_cone_degrees`, 120 degrees, 60 either side of the way it faces). So an elf can always turn away from a shelf and set its load on the floor, unless something it could take is in reach.

| Holding | Grab | Use |
|---|---|---|
| Item (one, or a stack of items) | The best of these in reach, in front first, then nearest: a net with fish in it (its fish go on top); loose items on the ground (all that fit go on top, nearest first); a bin with stock, with room in the arms (one more goes on top, from that bin); a free slot, or a pile with room that hasn't that item yet, in front (everything in the arms goes there, see [Piles](#piles)). With none, everything in the arms is set down. But with any item in the arms that was lifted off a slot, a bin in front takes them all back, each to its own bin, instead of giving one out; the slots and the rest still count | Throw the top one |
| Package, or a stack of them | 1. A customer who ordered one in the stack, in reach and in front: press to hand over (the one they ordered, wherever it is in the stack). 2. A crate in front that needs some of them (see [The crates](#the-crates)) takes every one it needs, the top ones first, and the rest stay in the arms. One in front that needs none of them shakes and does nothing else. 3. Another customer in front who wants none of them: they shake their head. 4. The best of these in reach, in front first, then nearest: a package on the ground or on a slot, which goes on top of the stack (loose ones that fit come up together, up to three); or a free slot in front, where the packages of the stack go one to a slot, the aimed slot first, then the nearest free ones, and what finds no slot stays in the arms. 5. Otherwise, everything in the arms is set down | Throw one: the one for a customer in front, else the top one (see [Stacks](#stacks)) |

- **Use with things in the arms:** in front of a pile on the packing table that makes something, Use boxes it up, with packages in the arms as well as items. In front of a bell that can be rung, or the copter's horn when it's ready, Use rings or honks it. Either way nothing is thrown and the load stays in the arms. With only loose items in the arms and the part Pack anywhere, holding Use boxes the whole armful up where you stand (see [The versions](#the-versions)). Anywhere else it throws, or aims with Hold to lob, as in the table.
- **Slots:** a package needs a free slot of its own. An item goes on a free slot, or on a pile with room that hasn't that item yet, since no recipe has two of the same item. A slot that's taken by a package is no use to an item. Grab puts everything in the arms down at once (see [Piles](#piles)).
- **Items stack** in the arms up to three (six with Carry six), never with packages (see [Stacks](#stacks)).
- **Double tap:** for `double_tap_time` (0.25 s) after Grab took something, a press puts nothing down, so a second tap meant for more doesn't drop what the first one took.
- **Setting down,** with nothing to take or put on, puts everything in the arms on the ground, one after another: each `set_down_distance` (0.6 m) ahead, upright, or at the nearest free spot (a box goes about 0.7 m ahead, so it's as clear of the elf as an item is). If another package or item already lies there, it goes to the nearest free spot far enough from every other, so nothing overlaps: 0.7 m (`set_down_spacing`) between two items, 1.0 m (`box_set_down_spacing`) between two boxes, and 0.85 m between a box and an item. A spot the elf can reach to pick it up again is preferred. The search reaches 2.5 m. Elves walk through set-down things.
- **Setting a package down** within 2 m of the customer it's for is a lawn delivery, the same as a throw that lands there (see [Deliveries on the board](#deliveries-on-the-board)). Set down near a customer it isn't for, it does nothing, and that customer doesn't react.
- **Throwing** (Use with an item or a package in hand) sends it `free_throw_distance` (3.5 m) ahead on a 50 degree arc (`throw_angle`). With Hold to lob, a hold aims instead (see [The versions](#the-versions)). An item lands loose and never ages. Only a sealed package is graded where it lands. A big box lobs only 1.0 m (see [Big boxes](#big-boxes)). A throw hits a beetle in the way the same way a whack does, so it takes a hit, and the raider in the way is knocked over (see [Combat](#combat), [Pests](#pests) and [Board thief](#board-thief)). Right up against a wall, the throw starts 5 cm short of it on the elf's side, so it bounces off instead of going through (`_clear_of_walls` in `entities/elf/elf_throw.gd`).
- **Inside the post office's zone** a thrown item goes to its bin, since it lands loose there (see [Auto-deposit](#auto-deposit)).
- **Items from a bin** follow the same rules as any other item.

### Stacks

- **Carrying:** an elf carries up to three (`stack_size`, 3, or six with Carry six) of one kind: sealed packages, or loose items, one on another, at the same speed as one. A stack sits a little lower, each one a little crooked, and sways as the elf walks. Items and packages never stack together, and big boxes don't stack. With Carry six, a load of more than three stands in two piles side by side (`Elf.max_pile_height`).
- **Grab,** holding packages, does what the [table](#holding-something) says: a customer who ordered one of them gets it, wherever it is in the stack, and the rest stay in order; a customer in front who wants none of them shakes its head; the best package in reach on the ground or a slot goes on top of the stack (loose ones that fit come up together), or the packages go on the free slots, one each; otherwise everything in the arms is set down.
- **Grab,** holding items: as in [Holding something](#holding-something). Items on the ground in reach that fit go on top, and so does one from a bin, up to the arms' limit.
- **Use,** holding items, throws the top one, unless it's in front of the packing table's pile or a bell that can be rung (see [Holding something](#holding-something)). Holding packages, throws the package for the nearest customer who ordered one of them, if they're in front (in the 120 degree cone) and within `free_throw_distance` plus 2 m (`customer_extra_distance`). Otherwise it throws the top one, straight ahead as before.
- **Scattering:** a hit that leaves the elf standing knocks a stack of two or more out of its arms, all of it: each lands loose about 1.5 m off (`drop_distance`), fanned out `scatter_degrees` (40) from its neighbour, so none is lost. A single package or item stays in the arms. A knock-out drops everything, as before (see [Knocked out](#knocked-out)).
- **One memory for Grab:** a slot the elf has just taken a package off is passed over while there's another package in front to stack on, until the elf has been out of its reach or its facing cone once, or has put something down. Nothing else is remembered: a thing just put down can be taken back up by the next Grab.
- **Bubble:** a stack of packages has one bubble, over the top package, with each package's sticker, bottom one first, in two rows past three. It's green if a waiting customer wants any of them (see [Contents bubbles](#contents-bubbles)). A stack of items has none.

### Outlines

What Grab is for and what Use is for each get the same outline in the elf's colour, with a dark edge (`ElfOutline`, drawn round the thing's own shape). The band is 3 px thick and the edge 1 px, at a 1080-high screen (`width` and `edge_width`). A press of Grab outlines each person of a household it would give something to, not just the one faced. It shows through anything standing in front of it. The outline is what a press would act on:

- **Grab:** what it would take, or the pile, item or free slot it would put its load in or on. A crate it would put boxes in is outlined round its tray and its part (see [The crates](#the-crates)). A package held in front of its customer also outlines that customer, the one it would be handed to.
- **Use:** what it would chop, harvest, seal, or the net to throw in or haul. With things in the arms, it's the packing table's pile, the bell or the copter's horn it would box up, ring or honk. A beetle or the raider is never outlined, even when a whack would hit it. While one is in whack reach, nothing else is outlined for Use, since the whack is what Use would do (see [Whacking](#whacking)).
- **Both on one thing:** one outline, since each thing is drawn once. In practice Grab and Use usually have different targets. Nothing is outlined with no target.
- **Two elves at one thing:** both colours show, one round the other (the higher player number's goes round the other's).

There are no labels, and no cones or diamonds: the outline alone says what a press will do.

## Gathering

Everything gathered goes through one rule (`Gathered`): it lands loose on the ground, beside what it came from (1 m out, on the elf's side), at least 0.7 m from anything else lying there, and never inside something solid. It's never put in a bin or onto a slot by walking over it: the net's fish are the exception, pulled into the arms by Grab (see [Fishing spot](#fishing-spot)). It stays there until someone picks it up or its lifetime is over. Items go onto a pile by Grab (see [Holding something](#holding-something)).

- **Harvesting and fishing** need empty hands: an elf carrying anything can't hold Use at the spore patch or the net.
- **Sources:** a harvested spore jar, a caught fish, a chopped log, and a firefly's lamp, caught (see [The firefly glade](#the-firefly-glade)).

### Spore patch

On beetle rocks days the spore patch is two spore rocks in the corner behind the creek (`world/props/spore_patch/spore_patch.tscn`), at (6.6, -7.6) and (11.6, -6), the second turned 48° so no mushroom hides another. Each is a mossy grey-violet rock with three glowing spotted mushrooms, and each mushroom is one spore jar. They're gathered by holding Use, not by a press (see [Harvesting](#harvesting)). The first is 1.3 m from the beetle beat that runs along z -8.9 (see [Pests](#pests)).

- **Stock:** three on each rock, so six at most, and both start full. The mushrooms show how many are left: a picked one leaves its cut stem behind, so the count reads at a glance.
- **Regrowing:** each rock grows one back every 10 s (`regrow_time`, 5 s with [rich soil](#the-shop)) while it's below three. The clock starts when it drops below full and stops while it's full. At the start of each day it's full again. Everything's ready (see [The horn](#the-horn)) fills each rock at once, and its mushrooms pop up.
- **Empty:** a rock with no mushrooms left can't be harvested, and it isn't outlined.
- **Cover:** each rock is solid to beetles and the guard, which go round it, and a lunge into one stops there (see [Cover](#cover)).
- **Look:** no item model on top (`show_model` is off); the mushrooms are the stock.

### Harvesting

Holding Use at the spore patch harvests it (`harvest` on `ItemBin`, set on the patch):

- **Hold:** an empty-handed elf within 1.4 m (its pickup range) holds Use. A ring over the patch fills over 0.8 s (`harvest_time`), and each full ring gathers one spore jar onto the ground (see [Gathering](#gathering)). Then it starts again while Use stays held.
- **Stops:** when Use is let go, the patch is empty, or the elf walks out of reach. Letting go resets the ring: unlike packing, the progress isn't kept.
- **Two elves:** two elves at one patch share one ring.
- **Presses:** a press at the patch doesn't pick it or swing, and a beetle in whack reach is still whacked first. The patch is outlined when the elf can harvest it.

### Fishing spot

A rough jetty on the left bank of Wild's pond, at (7.7, 3.6) facing the water (`world/props/fishing_spot/fishing_spot.tscn`). It's seven crooked planks on four posts, with a bucket of water on it, and a net bundled over a crooked frame of two posts and a beam. It's where fishbowls come from on Wild. There's one net for the whole team. An elf throws it in and hauls it by hand. It fills by itself only once the team has bought the patient net (see [The shop](#the-shop)).

- **Throwing it in:** an empty-handed press of Use within `reach` (1.4 m) throws the net out over the water, where it floats 2.4 m from the jetty. The elf can walk off at once.
- **By hand:** while an elf holds Use at the net, a fish swims in every `haul_time` (3 s), up to `net_size` (3). So three take 9 s alone. Each elf holding Use adds the same rate again, so two take half as long. Letting go keeps the fish and the progress. With nobody holding Use, nothing swims in.
- **Patient net** (upgrade, `fills_itself` on): a fish also swims in every `fish_time` (6 s) with nobody there. Hauling adds to that, so one elf hauling brings one every 2 s.
- **Fish:** they go round inside a ring of eight floats, about 1.4 m across, with their backs out (see [Station bubbles](#station-bubbles) for how full it is).
- **Full:** it keeps for `full_time` (14 s). Everything's ready (see [The horn](#the-horn)) puts the net out full, wherever it was, and it keeps for the full 14 s from then. For the last `thrash_time` (6 s) it thrashes: the fish leap and the ring bounces. Then the fish get away ("Got away!") and the empty net is back on the jetty. A full net can't be hauled with Use: Grab pulls it in.
- **Pulling it in:** Grab, with at least one fish in it. The fish go into the elf's arms, as many as fit: empty-handed, up to three, or on top of the items already carried, as far as the stack has room. Any that don't fit stay in the net, which stays out and fills again from there. Once it's empty it's back on the jetty, and it needs throwing in again.
- **Big fish:** on its side job's day it can bite the net while an empty-handed elf is in reach (see [Side jobs and stars](#side-jobs-and-stars)). With nobody there, or only an elf carrying something, it doesn't bite. Holding Use through the fight isn't a press at the fish, so each "!" still needs a press. But Use still held once the fight is over, caught or got away, goes on hauling the net.
- **Carrying:** an elf carrying a package leaves the net alone: Grab and Use do nothing to it. An elf carrying items can still pull the fish in with Grab, but Use does nothing to the net.
- **Good bait** halves both `haul_time` and `fish_time`: "The net fills faster." (see [The shop](#the-shop)).
- **Each day** starts with the net on the jetty, because the board reloads between days. It can be thrown in during the countdown.

## Fragile boxes and surprise orders

Two of the week's cards (see [The week](#the-week)).

- **Fragile boxes:** from the day after the card is picked, every sealed package has red tape round it, with a white cracked-glass mark. A thrown one breaks where it first hits anything but a customer it's for: the ground, a tree, a home's roof, the raider (who still goes down), a beetle, or someone it isn't for. A package that lands on the ground breaks even 1.5 m from its customer. Breaking bursts the package: each thing inside lands loose on the ground, and the package is gone.
- **Catching:** a waiting customer it's for catches a thrown fragile package if it passes within `Package.catch_reach` (1.0 m, flat) of them, no higher than `Package.catch_height` (2.0 m). Customers reach for a throw in a fragile week (`CustomerSpawner.catches_throws`). Only a throw breaks it or is caught: set down, knocked loose or dropped by the raider, it's whole.
- **Pay:** every delivery pays `Deliveries.fragile_bonus` ($4) more, however it's made.
- **Surprise me!:** from the day after the card is picked, `DayDemand.SURPRISES` (2) of each day's orders for the favourite become "Surprise me!", never in the first wave. The other items keep all of their orders. Their bubble and ticket show a big "?". They take any sealed package, by hand or by throw. They pay for what's in it as usual, plus `Deliveries.surprise_bonus` ($4) for each thing inside: $4 for a single item, $8 for a two-part recipe and $12 for a three-part order.
- **Two customers:** a package lying or thrown near two customers goes to the one who ordered exactly that item first, and to a surprise customer only if there's nobody else. A package that flies past a surprise customer goes on to an exact one further along. By hand, a package goes to the nearest customer you're facing. The tick over a pile or package ignores surprise orders.

## Deliveries on the board

Handing over, posting and throwing are how a package reaches its customer. Only a sealed package counts. Grab takes a hand-over or a post, and Use throws.

- **Handing over:** walk within 2.0 m (`hand_over_range`) of a waiting customer who ordered one of the packages in your arms (or any customer who wants any package) and face them, then press **Grab** once. One press gives everyone at that home what's for them: each gets the topmost package in the arms that's for them, and those who ordered it come before a "Surprise me!" one. The rest of the stack stays in the arms, in order, and each hand-over pays and pops its money over its own person. The one faced needn't be the one a package is for, and the others needn't be in reach; anyone knocked down or getting up is passed over. If two at a home want the same and there's one, the person faced gets it. If the one who ordered it is knocked down, a "Surprise me!" housemate can take it. The packages go straight into their arms: no hold, no ring and no greeting. Walking out of reach or turning away first means the press does nothing to them.
- **Posting at a mailbox:** within 1.2 m of the mailbox of a waiting customer who ordered the package's item, with no customer in reach, hold **Grab** for 1 s. A big box doesn't fit a mailbox, so there's no mailbox hold for it. The package shrinks into the box and is gone, and the ring fills over the mailbox. A home with no mailbox (the Wild cottages) has no mailbox hold at all: a package thrown or set down near its customer is a lawn delivery instead (see [Deliveries on the board](#deliveries-on-the-board)). Thrown packages and lobs pass through mailboxes, so the mailbox is only ever a hold. A throw into another home's mailbox passes through it and lies loose. A big box landing in a mailbox's zone isn't posted; it counts only if it's within 2 m of its customer.
- **Throwing:** **Use** throws the package 3.5 m straight ahead (`free_throw_distance`) on a 50 degree arc (`throw_angle`), and it's graded where it lands. There's no aim help: a throw goes where the elf faces. A package that hits a waiting customer drops at their feet, unbonked, and counts as lawn, as long as it's theirs (a wrong one makes them shake their head). A big box lobs only 1.0 m ahead (no item is big now, see [Big boxes](#big-boxes)).
- **Drop range:** a thrown or set-down package that lands within `drop_range` (2.0 m, flat, on `Deliveries`) of a waiting customer counts for them: they walk over and pick it up (a lawn delivery). It's the same circle round every customer, whichever way their cottage faces. If two customers are in range, it goes to the one it's for. A thrown package for someone else landing in range makes that customer shake its head, and it stays where it fell, for $0. Outside every range, nothing happens.
- **A household:** a thrown or set-down package that lands near a household goes to the one of them it's for. A throw that hits the wrong one of a household goes to the one there it's for, and counts as reaching them; a fragile one doesn't break then. Only if nobody there wants it does the one it hit shake their head, as now.
- **Landing:** a thrown package that lands loose lies for 4 s, then shrinks away. Packages from the post office (the shelf, the packing table, and any package dropped in front of them) never age on the board: one that lands loose stays until someone picks it up.
- **Thieves:** a thrown item or package that hits a board thief knocks it over and bounces off, still loose. It never counts as a lawn or wrong-house landing (see [Board thief](#board-thief)). A thrown item or package that hits a pest is a hit on it, as a whack is (see [Combat](#combat)).

## Whacking

Beetles and the raider are hit by a deliberate **Use** press, not by walking into them. A beetle takes three hits to beat (see [Combat](#combat)); the raider goes over in one.

- **Target:** an empty-handed Use press whacks the nearest active beetle or raider within 2 m (`whack_range`, flat) and inside a 140 degree cone (`whack_cone_degrees`) round the way the elf faces. Walking into one does nothing. A beetle that's down or leaving isn't active, so it can't be whacked. Grab's reach is 1.4 m (`pickup_range`), so the whack reaches further.
- **Priority:** a whack target beats anything Grab would take, so a beetle in front wins over a pile or package in reach. It isn't outlined (see [Outlines](#outlines)). A tree in reach comes after a whack target and before harvesting, the net and sealing.
- **Knock:** the target takes the hit away from the elf, and the elf leans into it for a quarter of a second (`knock_lean_time`). A thief is knocked over. A beetle takes a hit and is knocked over only by the hit that beats it (see [Combat](#combat)). The money is the same as for a knock-over: none (see [Money](#money)).
- **Swing:** every whack, and every empty-handed Use press with nothing to whack, chop, gather or seal, and no pile to shake, is a swing, over 0.1 s. A whack leans the elf into its target and hops it up to 0.7 m (`whack_step`) towards it, stopping 1 m short. A swing at nothing, or a press at a tree, leans and hops 0.3 m (`whack_hop`) the way the elf faces. A hop stops at walls. A press in reach of a spore patch or the net isn't a swing: it starts harvesting or hauling (see [Harvesting](#harvesting) and [Fishing spot](#fishing-spot)). A press in reach of a pile that makes something isn't a swing either: it seals the pile.
- **Cooldown:** for 0.4 s after a swing (`whack_cooldown`), a Use press can't whack, chop or swing. Grab still works. With a beetle or the raider in reach, a Use press during the cooldown does nothing at all: it doesn't fall through to a tree, a harvest or the table.
- **Recharge:** a whack that hurts a beetle or stops the raider starts that elf's recharge (see [Recharge](#recharge)). Until it's full, a press with a beetle or the raider in reach is only a swing, and the ring at the elf's feet pulses to show why: the enemy takes nothing, and a blocked-punch sound plays (see [Sound](#sound)). Misses, trees, gathering and throws neither start the recharge nor wait for it.
- **Carrying:** an elf holding anything never whacks or chops. Use throws what it holds, and Grab sets it down or stands it on a slot. A beetle's lunge takes a heart and scatters a stack of two or more, unless the elf is knocked out (see [Combat](#combat)).

## Choppable trees and logs

Wild has four choppable trees (`world/props/tree/choppable_tree.tscn`): two in the front woods at (1, 5.2) and (3.7, 4.7), one at the front at (-5, 5.2), and one by the pond at (8.2, 0.2). Each is a slim, yellow-green pine (see [The toy look](#the-toy-look)), with a flared brown trunk, leaning 3°, and a rounded, lumpy crown of four tiers starting 0.82 m up, with a pale axe cut low on the trunk. It's 2.57 m tall and 1.12 m across at its widest (the crown's radius is 0.56 m), and solid for elves to walk round; the trunk's collision is 0.35 m in radius.

- **Chopping:** an empty-handed Use press chops the nearest tree within 1.5 m (`chop_range`) and the same 140 degree cone as a whack, and it uses the whack's swing, hop and cooldown. A tree can be chopped while a recharge is filling. A beetle or the raider in reach still comes first. A carrier never chops.
- **The beat:** the first press at a tree is a normal hit at once, with the hop, and starts a dial over the tree. The dial goes round once in 1.225 s. Its slice is the last 0.25 s (`ElfChop.beat_window`), with the slice's middle 1.10 s after the hit (`beat_time`), so the slice opens at 0.975 s. A new press in the slice is a strong hit at once, worth three whacks (`strong_hits`), and starts the dial again. A new press before the slice spoils the dial: it goes grey, further presses do nothing, and when it ends a normal hit lands and the dial starts again. So mashing is exactly as fast as holding.
- **Holding and neither:** holding Use lands a normal hit each time the dial ends, and the dial starts again. With neither a press nor Use held, the dial ends, and so does the chopping; the next press is a first press again.
- **Ending:** chopping ends early when the tree is a stump or out of chop range, the elf has something in its arms, is hit or knocked out, or a beetle, moth or the raider is in whack reach. While a dial is up, every press of Use is for it, unless there's an enemy in reach. A hold that starts on nothing doesn't start chopping when the elf walks up to a tree. Two elves at one tree each have their own dial, and their hits add up.
- **Speed:** holding gives a log every 4.9 s, and a whole tree in 13.5 s. On the beat it's a log about every 1.5 s, and a whole tree in 4.4 s. Hits carry over to the next log, as sawing does, and no hit gives more than one log.
- **The dial:** a cream clock face over the tree's top (`ChopDials`): a dark hand goes round once, clockwise from the top, and the slice, in the elf's own colour, is where a press is a strong hit. While the hand is in the slice, the slice lights up yellow and the dial swells 15%. Spoiled, the slice and the hand are grey. It's 1.0 m across in the world (`ChopDials.world_size`). With the saw's bubble on the same tree, it stands beside it.
- **A strong hit:** the tree shakes 15 degrees for 0.32 s (`strong_shake_degrees`, `strong_shake_time`), about a dozen wood chips fly, the `whack_strong` sound plays (see [Sound](#sound)), and a pale ring bursts from the dial. A whack at an enemy is as before.
- **Logs:** every four hits (`hits_per_log` 4, or 3 with the [sharp axe](#the-shop)) gives a log, so by hand a log takes about 4.9 s of holding. It lands on the ground 1.1 m from the trunk (`log_toss`) on the far side from the elf (see [Gathering](#gathering)). Each whack shakes the tree for 0.2 s (`shake_time`), tipping it up to 6 degrees (`shake_degrees`).
- **Stump:** after three logs (`logs_per_tree` 3) it's a stump: short, still solid, not a target and not outlined. It grows back to a full tree 90 s later (`regrow_time`). Every tree is full again at the start of each day. Everything's ready (see [The horn](#the-horn)) drops the logs it has left and makes it a stump, and a stump is a full tree at once.
- **Outline:** a tree a press would chop is outlined (see [Outlines](#outlines)).

### Logs

A log is an item (`data/items/log.tres`, a short brown cylinder lying on its side), and it's the post office's wood, the stock for firewood and the Mushroom Log. Logs are used for nothing else: customers never order them on their own. A lone log makes firewood, so it seals by itself, and it's one of a Mushroom Log's two ingredients.

- **Carrying:** Grab picks up a loose log like any other item. It's carried at 0.75 of walk speed, in the arms.
- **Setting down:** Grab puts it on the other loose items in front (as a stack), puts it on a free slot or a pile with room in front, or sets it down 0.6 m ahead (see [Holding something](#holding-something)).
- **Throwing:** Use throws it 3.5 m, where it lands loose and never ages.
- **Wood bin:** a log lying loose in the post office goes into the wood bin (see [Auto-deposit](#auto-deposit)), and Grab takes one back out. The bin starts each day at 0. Sealing takes no wood, and a Mushroom Log's pile takes one log along with its spore jar.
- **Gathering:** a chopped log lands on the ground (see [Gathering](#gathering)).
- **Never ages:** a log stays where it lands until someone picks it up. If it's lost or lands in the pond, it vanishes (see [Lost packages](#lost-packages) and [The pond](#the-pond)).

### The saw

One saw for the whole team (`TreeSaw`, `world/props/saw/tree_saw.tscn`). It's off until the team buys the busy saw (see [The shop](#the-shop)). Once bought, it's leaning on a block in the woods, and waits there until someone puts it on a tree. Until then there's no saw, block or bubble on the board, and a press at a tree only chops.

- **Start:** an empty-handed press of Use at a tree, with the saw bought and free, puts the saw on that tree from wherever it is. The press still whacks, as usual.
- **Cutting:** it saws by itself at `rate` 0.8 whacks' worth a second (`TreeSaw.rate`), so a log every 5 s and a whole tree (three logs) in 15 s. It stops when the tree is a stump, and is free again. It stays by the stump, and doesn't start again when the tree grows back: that takes a press.
- **With hands:** whacks and sawing count towards the same log. While the saw is cutting, Use at another tree only chops by hand.
- **Countdown:** a saw put on a tree in the countdown is still there, cutting, after "Go!", when the trees are filled up again.
- **Old tree:** the saw can't cut the [old tree](#side-jobs-and-stars), which takes 24 hits (16 with the sharp axe). If its tree turns into the old tree, the saw goes back to its resting place.
- **Logs** land beside the tree, on the side facing the post office (a chopped log lands on the far side from the elf instead). Each one makes the quiet `saw_log` sound (see [Sound](#sound)).
- **Look:** a chunky bow saw, a bent red frame with yellow handles and a pale blade with big teeth. On a tree it slides to and fro across the trunk, on the side facing the camera, with puffs of sawdust, and it hops between trees.
- **Bubble:** see [Station bubbles](#station-bubbles).

## Side jobs and stars

Each day has one or two side jobs, hidden things to do. Each is worth a star: a gold star pops up where it was won, and one on the HUD's star row lights up (the row has one star per job). A passed day pays $20 for each star it won (see [Money](#money)). Serving more earns no stars. Nothing says what to do: the odd things on the board (a big fish's shadow, an old tree with a grumpy face, a raider with a gold sack) are only there on their own day.

| Day | Jobs |
|---|---|
| Monday | One of the big fish, the old tree and the raider |
| Tuesday to Friday | The guard, and the next of those three |

The three come in an order shuffled by the run's seed, then start again, so no day repeats the day before's (`RunState.job_order()`). A week has nine stars.

| Job | How | Also |
|---|---|---|
| Guard | Beat the guard (or the big moth) | Nothing else: the corner's small enemies stay out, and beaten ones are still replaced |
| Big fish | Catch it (see below) | Three fishbowls land on the bank |
| Old tree | 24 hits by any elves (about 29 s of holding for one elf, or about 9 s on the beat, a strong hit counting three), or 16 with the [sharp axe](#the-shop) | Six logs. It's a stump until its tree's regrow time has passed, then an ordinary tree again |
| Raider | Knock him over, by a throw or a whack, whatever he's holding | A package he's holding drops, as now |

- **The big fish** lives in the pond. Its shadow circles it once every 12 s (`round_time`), starting and ending on the far side. If it passes within 1.1 m (`bite_range`) of the net while an empty-handed elf is in reach, it bites, and a "!" pops up. No fish swim in during the fight, and those already caught stay. The elf then presses Use on each of four "!" (`big_presses`), each open for 0.7 s (`press_window`), half a second apart (`press_gap`). Miss one, press between two, or have nobody left in reach, and it gets away and comes back 10 s later (`away_time`). The star comes on the fourth press, not as the fish lands.
- **The old tree** is one of the four trees, with a grumpy face. It gives no logs until it falls. Its star comes with the last hit, and its logs land round the stump as it hits the ground. Then it's a stump until its tree's regrow time (90 s) has passed, and grows back as an ordinary tree.
- **The raider** has a gold sack while his job is today's and until its star is won. Any knockdown wins it, empty-handed or not, and the sack turns ordinary as the star pops out (see [Board thief](#board-thief)).
- **The guard** is beaten, not just gone: that wins its star. The corner's small beetles carry on as before (see [The guard](#the-guard)).
- **Seeing it:** the HUD's star row has one star per job, and the count beside it reads "3 / 5" until the minimum (see [The day on the board](#the-day-on-the-board)). On the results, each job has a picture: in colour if its star was won, or a pale flat shape with a hollow star if not, since a dark one was lost on the dark panel.

## Money

The team shares one purse, shown at the top of the screen as "$120". It starts at $0 on Monday and carries from day to day within a run, so on the board it's the run money (see [The run on the board](#the-run-on-the-board)). It never goes below $0. Deliveries earn money, and so does calling a wave early (see [The bell](#the-bell)). Each result adds its money:

- Hand-over: +$12, or +$20 for a recipe.
- Doorstep (a thrown package caught by a customer): +$10, or +$18 for a recipe. Board customers don't catch throws, so this can't happen on the board yet.
- Mailbox (posted): +$10, or +$18 for a recipe.
- Lawn (a package thrown or set down within 2 m of a waiting customer it's for, or a throw that hits them and drops at their feet): +$10, or +$18 for a recipe.
- **Star bonus:** $20 (`Run.star_bonus`) for each star won that day, added to the run's money as the day ends, if the day is passed (see [Side jobs and stars](#side-jobs-and-stars)). It's its own row on the results.
- Bonuses on top of the points (`DeliveryItem.pay_bonus`, and `systems/delivery/deliveries.gd`): a two-part recipe $8 more, a three-part order $20 more, and lamps $4 more (firewood pays like a single item). A fragile box pays $4 more, and a surprise customer $4 for each thing inside.
- Wrong house (a package addressed to another home landing within 2 m of a waiting customer): $0, and nothing pops. The customer shakes its head. No board package is addressed, so this doesn't happen on the board yet.
- Wrong item (a sealed package for an item the customer didn't order, thrown within 2 m of them, or hitting them): $0, and nothing pops. The customer shakes its head. The package stays where it fell.
- Bonk (any other hit): $0.
- Copter crates (a box put in one, see [The crates](#the-crates)): $0, and it isn't a served customer.
- **Called early** (the bell, see [The bell](#the-bell)): $5 for each customer it calls, paid at once and popped over the bell. It isn't a delivery, so nobody counts as served.
- Thieves and pests are $0 each, and pop nothing. Whacking a beetle to death pops nothing either. Gotcha!, Nice shot! and Bonk! are gone, and so is Stolen!: a thief stopped by a whack or a throw still counts as stopped (see [Board thief](#board-thief) and [Pests](#pests)). A stolen package costs only the work of packing it again. Eaten! is gone too; beetles don't eat boxes now (see [Pests](#pests)).

A delivery pops up its money in gold ("+$12"; red when lost), large, over where it landed. A result worth $0 pops nothing: there are no words on the board. On the board, the money sits on the top strip, left of the clock, so the middle of the screen (the post office shelf) stays clear. The clock, stars and count are described under [The day on the board](#the-day-on-the-board).

### Addressed packages

On the board, no package is addressed to a home. A packed box goes to any customer who ordered its item (see [The post office](#the-post-office)). The rules below are what the code does for a package with an address (`Package.address`). Nothing in the game sets one now (the package shelf did), so they don't come up on the board. They're kept for when addresses come back.

- **Colours:** a home's roof colour is its address colour. An addressed package takes that colour as its cardboard, which is 0.84 m wide, 0.59 m tall and 0.67 m deep. One with no address keeps plain cardboard. The flaps are the item's colour either way. No roof uses an elf's colour (orange or blue).
- **Right house only:** a carried addressed package starts a hand-over or a mailbox hold only at its own customer (or their mailbox). Pressing Grab at a different waiting customer, or their mailbox, within reach starts nothing: that customer shakes its head, and the elf keeps the package.
- **Wrong house, thrown:** a throw of an addressed package that lands within 2 m of another waiting customer, or hits them and drops at their feet, scores nothing. The customer shakes its head and the package stays where it fell, for anyone to pick up. A throw or set-down within 2 m of the right customer is a lawn delivery as before.

### Customers and waves

- Customers come out of their homes in households of one to three, who wait side by side where `customer_spot()` puts them: on the doorstep, or 1 m out in front of it on Wild's cottages. On the board the day's waves bring them out at random free homes, a household at a time (see [The day on the board](#the-day-on-the-board)). Customers wear no cap (`customer_wears_cap` is off on `Character`), but each wears headgear from its look (see [The toy look](#the-toy-look)): little mushrooms growing out of its head, lank hair, or a bowler too small for it. The spawner gives the three looks out in turn, so neighbours differ. The headgear is in muted colours, and the bubble still stands out: it's in the item's colour, bigger than the box bubbles, and sits over the head. Their cap colour is still set to their home's roof colour, for if caps come back. The item or recipe they ordered shows in a speech bubble over their head, and the order tickets list it too (see [The post office](#the-post-office)).
- Customers have patience: a timer shared by their household, that starts when the last of them lands, and at its end they go home (see [Patience and going home](#patience-and-going-home)). The day's clock is the only other timer.
- **Served customers leave on a balloon.** After a hand-over, a mailbox post or a lawn pick-up, a Hollow Post balloon pops out of the package, and the customer strains on tiptoe before it lifts them off, drifting towards the Old Clock. They say nothing, either when served or when they pick up a package off the ground. Their ragdoll is removed once they're high up.
- **Wrong package:** a waiting customer offered a package that isn't for it (in hand, or thrown within 2 m) drops its hands and shakes its head side to side for 0.8 s (`Character.head_shake_time`), turning up to 38 degrees each way (`head_shake_degrees`) with about two and a half swings (`head_shakes`). Its order bubble swings with it, at 0.8 of how far it turns (`CustomerIcons.shake_share`). It keeps waiting, and a second offer during a shake does nothing. It doesn't say anything.

### Coming out

- **Hop:** the customer's body stands at its waiting spot from the first frame, as before, so handing over, throwing and scoring don't change. Only its picture starts at its home's door: it grows from 0.3 times its size to full in the first 0.2 s, hops twice (0.5 m high) to its spot, and squashes a little as it lands. The hop takes 0.7 s (`come_out_time`, `come_out_hop`, `come_out_scale`, `come_out_grow_time`), then the squash takes 0.18 s. Its speech bubble shows when it lands. A package handed over or thrown mid-hop still counts, and being knocked down cancels the hop.
- **Households:** a household comes out together: each of them hops out of the one door at once, side by side, and the door opens once.
- **Door:** on a mushroom home the front door swings out 100 degrees (`door_swing`) in 0.15 s, stays open for 0.8 s and shuts again in 0.25 s, with a dark brown doorway behind it. A block home's door doesn't open. The door opens as its customer comes out.

### Nagging

- **What:** a waiting customer jumps, squashes as it lands and flings its arms up, and calls out (the `customer_nag` sound, see [Sound](#sound)). Only customers do this. Like the hop out, it's added on top of the customer's other movement, and being knocked down cancels a jump.
- **When it starts:** the first nag comes 8 s (`first_wait`) after the customer has landed, plus 0.7 s (`stagger`) for each customer already waiting, so neighbours don't jump together. No random numbers are used, so the level's rolls don't change.
- **How often and how high:** every 20 s (`interval`) at first, down to every 8 s (`interval_min`) at full urgency. The jump is 0.6 m high (`jump`) at first and 1.0 m (`jump_max`) at full urgency.
- **Urgency:** the share of its patience that's gone, so it nags more often as the bubble drains, and every 3 s (`interval_cross`) in the last quarter. A customer with no patience (patience 0) counts from 0 to 1 over 90 s of waiting (`full_after`), and in the day's last 60 s (`frantic_time` on `Day`) counts as 1, so a customer who comes out then nags as often as it can. Frantic does nothing to a customer with patience, so a fresh one isn't frantic in the last minute. Their next nags are spread out again, so a crowd doesn't jump together.
- **One of a household:** only the first of a household still waiting nags. When they leave, the next one takes over.
- **Pauses and stops:** it holds still while the customer is coming out or shaking its head, and a knock-down cancels a jump. It stops for good when the customer is served, goes home or the day ends. Nagging is only a reminder: the patience timer runs whether or not they nag.

## Board thief

A hooded thief, the raider, sneaks in at the board's edge, steals a sealed package from the post office's shelf and runs off with it. It comes in through the town, and it only ever takes from the shelf.

- **Look:** a twisted customer in a dark cloak with a floppy hood, a stubby ochre beak, a big evil grin and big claws on its feet. Its arms reach ahead when empty and hold a stolen package up over its head, and a sack of loot sits on its back.
- **Coming in:** one thief at a time, from one of two points at the board's edge: on the left at (-15, 1.4), and at the front at (-7.6, 6.6). Each has a gate into the open board: (-5.5, 1.4) and (-6.6, 4.4), both in the town (see [Layouts](#layouts)). When one is due, it takes the gate farthest from its nearest elf (flat); a tie is broken at random. A big orange-red "!" bobs over that gate for 1.2 s as a warning, then the thief pops out of the trees and walks in at 2.2 m/s (an elf walks at 3 m/s). It can be stopped from the moment it appears.
- **How often:** the first is due the day's first delay after "Go!", and the next is due the day's interval after the last one is gone (both per day, in the [run table](#the-run-on-the-board); on Tuesday, 25 s and 25 s). The warning shows when a thief is due, so it comes in 1.2 s after that. If there's nothing to steal when its turn comes, it waits until there is, and no warning shows until then.
- **What it's after:** the sealed package nearest to it (flat) on the post office's shelf. Only packages inside its steal area count. A sealed package on the packing table is safe, since the raider only takes from the shelf. On Wild that's the post office stand and its approaches: x -7.5 to 2.1 and z -9.6 to -2.6 (board space). Its gates are outside that, so it can only reach the counter. **A pile is safe**, and so is anything on the ground, on the packing table or in an elf's arms. A package in the air, or one a customer has claimed, is safe too. If its target is taken or vanishes, it picks another at once. With nothing left, it lurks (see below).
- **Lurking:** with nothing to steal, it walks at 2.2 m/s to a spot by the nearer shelf: just past the end of its slots, on the end nearer it (0.8 m past the last slot), and 0.7 m out in front, so never in front of a slot. It waits there, facing the counter. The moment a package is stealable it goes for it. It waits up to 15 s, counted from arriving; then it leaves empty-handed. With no counter on the board, it leaves at once. A thief that's knocked over while lurking runs off as usual.
- **Taking it:** it walks to within 0.5 m of the package (in front of the counter slot) and rummages for 1 s, rocking from side to side. Then the real package goes over its head, in its house colour. If that package goes while it's rummaging, it picks another.
- **Getting away:** it runs back the way it came, at 2.8 m/s, so players can see where it's headed. At the edge it's gone with the package. The package just disappears, and the customer it was for is still waiting: its cost is the work of packing it again. Once the day has ended, a thief getting away changes nothing. If the day is left while it's still running off with one, that package is gone too.
- **Guarding doesn't scare it:** it comes whether or not an elf is near the post office. Elves walk through it; it steers round characters within 1 m, hops over yard fences, and hops over hedges and fence runs too (see [Layout pieces](#layout-pieces)). It wades across creeks, which push it (see [Layout pieces](#layout-pieces)).
- **Whack:** an elf with empty hands that faces the raider within 2 m (flat) and inside its 140 degree whack cone knocks it over, away from the elf, when it presses Use (see [Whacking](#whacking)). Walking into it does nothing. Carrying, the elf has to throw or set down its load first. If a beetle is in reach as well, the nearer one goes down.
- **Throw:** an item or a package that hits the thief knocks it over the same way, and a package bounces off, still loose, so it can be picked up and delivered. This works point blank too.
- **Gold sack:** on a day with the raider's job, his sack is gold until that day's star is won (see [Side jobs and stars](#side-jobs-and-stars)).
- **Knocked over:** it tips over in 0.2 s and lies there for 4 s (its `down_time`, set in `thief.tscn`). As it tips it's lifted up to 0.42 m (`down_lift`), so it lies on the ground, not half in it. A package it's carrying drops loose where it stood, and is picked up with Grab. Then it gets up and runs off the way it came, empty-handed. It can't be hit or steal again.
- **Frozen:** during Freeze the town (see [The versions](#the-versions)) the raider stops where it is and can still be knocked over. One knocked over in the ice stays down until the thaw.
- **Money:** knocking it over, by a whack or a thrown package, is $0 and counts as a thief stopped. While his job is open, it's also the raider's star, whatever he's holding (see [Side jobs and stars](#side-jobs-and-stars)). Getting away with a package is $0 too, and pops nothing (see [Money](#money)).

## Combat

Built on `feature/combat`: the [combat spec](../project/specs/combat.md), then [round 2](../project/specs/combat_round_2.md), which changed most of the numbers below. Round 1 was played on 2026-12-22; round 2 was played the same day, and beetles lunge faster and rest less since. Beetles fight the elves now: any elf they see can be lunged at, and the lunge takes hearts. Elves have three hearts each for the day, and a beetle takes three hits to beat. The numbers are starting values, as in the sections below.

### Elf hearts

- **Three hearts** (`max_hearts` 3, on the `Hearts` node in `entities/elf/elf.tscn`), full when the board loads. Nothing heals during a day, except that a knocked-out elf comes back with all of them (see [Knocked out](#knocked-out)). The board reloads between days, which brings them back.
- **Only a lunge hurts.** A beetle's touch is harmless, and so are teammates' whacks and throws. The raider hurts nobody. A lunge takes 1 heart (the guard's takes 2).
- **After a hit that leaves hearts:** the elf is pushed 1.2 m (`knockback_distance`) along the hit, over 0.15 s, through its normal walking, so a wall stops it. It can't be hurt again for 1 s (`invulnerable_time`), and it blinks meanwhile. Its gathering, chopping and packing stop, and need a new press. A stack of two or more is knocked out of the arms (see [Stacks](#stacks)), and a single one stays in them. It can still walk, whack and throw.
- **Showing:** a row of red hearts, 18 px across with a thin dark edge, sits over the elf's hat, or over the speech bubble of what it holds, if it has one. Lost hearts are dark and hollow. The row shows while the elf is outside every safe zone, and for 3 s after a hit or after coming back, so inside a safe zone it only shows after a hit (see [Safe zones](#safe-zones)).

### Recharge

A whack on an enemy has to wait for the elf's recharge, so mashing Use doesn't beat a beetle (`ElfWhack`, the "Whack" node on each elf).

- **After a hit that counts** on a beetle or the raider, a ring at that elf's feet starts to refill: 1.2 s (`recharge_time`). It's in the elf's colour, lies flat on the ground about 0.7 m out (just outside the elf's own ring), empties on the hit and fills as it goes. It's gone once full, so it shows only while the elf is waiting.
- **Until it's full**, that elf's presses at an enemy only swing (see [Whacking](#whacking)). Pressing early doesn't restart it.
- **Each elf has its own**, so two elves can take turns on one beetle.
- **No stunlock:** a beetle that's staggered by a hit goes straight for the elf that hit it, with no alert. It's rearing up before that elf's ring is full, so the elf has to sidestep the lunge or be hit by it. Any upgrade that cuts `recharge_time` has to keep it above the 0.6 s stagger, with room to spare.
- **Knocked out** clears the ring.

### Knocked out

- **At 0 hearts** the elf drops what it carries about 1.5 m (`drop_distance`) away, along the hit.
- **It falls over** and three small yellow stars circle its head for 1.5 s (`lie_time`). The fall is a plain tip-over for now, not a ragdoll: a placeholder. Then it vanishes, and its hidden body waits at its spawn, so gates, the creek and the camera don't react to it.
- **Coming back:** a ring in its colour fills over its spawn spot on the post office stand, and 8 s (`respawn_time`) after the hit it stands up there with **all its hearts** (`max_hearts`, 3). If another elf is on that spot, it comes back 0.8 m (`beside_distance`) to one side.
- **While it's out** it can't move, act, be hit or be targeted, and it has no collision. Any hand-over, gathering, chopping or packing is cancelled. Its buttons still update, so that player can press through the results screen.
- **Never out for the day:** knocked out again, it comes back with all its hearts again. A knock-out never ends the run: a day can't be lost (see [The run on the board](#the-run-on-the-board)).

### Beetle health

- **Three hits** (`max_health` 3): a whack, or a thrown box, package or item, takes 1 health. Each hit does the same, whatever it is.
- **A hit that doesn't beat it** (`staggers` on, the default for a beetle) stops whatever it was doing, except a wind-up or a lunge: a hit then takes its health and the lunge still comes. Otherwise it holds still for 0.07 s, is shoved 2.0 m (`stagger_distance`) along the hit in about 0.15 s, never into a safe zone, and stands dazed for 0.6 s (`stagger_time`) in all. It can be hit again meanwhile.
- **Then it reacts:** it chases at once, with no alert, the elf that whacked it if that elf is still a target within 8 m. After a throw it chases the nearest elf that is. Otherwise it goes back to its route.
- **The hit that beats it** is the knock-over in [Pests](#pests): it drops its lamp and goes up in smoke.
- **Feedback:** every hit turns its whole body white for 0.12 s, holds it squashed for a moment, and knocks up a few round puffs of pale dust where it stood. No hit pops a word: a whack or a throw that beats it bursts into smoke, and that says it.
- **Its health doesn't come back** when it loses track of an elf.
- **Showing:** small violet hearts, 14 px across, sit over a beetle that's been hurt, and none show once it's beaten.

### The guard

A big slow beetle (`entities/hazards/pest/guard.tscn`), about half as big again as a normal one, with a broad humped shell, a ridge of pale spikes, one thick horn between short pincers, and heavy brows over the same yellow eyes. It guards the far spore rock, and it's there from Tuesday, since Monday's corner is overgrown.

- **Sent once a day:** on beetle rocks, `start_day()` puts one guard out on its own beat, on top of the day's beetles. On the firefly glade the guard is the big moth (see [The firefly glade](#the-firefly-glade)). It isn't counted in the beetles' numbers, and it's never replaced.
- **Beat:** on Wild, down the right of the far rock, from (13, -7.7) to (13, -5.1) (board space). It pauses 2.5 s at each end, facing the way it walked in. The rotations of the layout's `GuardRoute` markers don't matter.
- **Health 6.** Every hit takes 1. There's no shell or "Clunk!" any more: the recharge (see [Recharge](#recharge)) is what stops mashing.
- **Not staggered:** a hit doesn't stop it, so it carries on with what it was doing: its wind-up, its lunge or its chase. Hit while it's only looking or patrolling, it's alerted at once to the elf that hit it (after a throw, the nearest elf), if that elf is within its `lose_range` (6 m), past its leash or not. It flashes, squashes and puffs as a beetle does, but stays put.
- **Lunge:** it winds up for 1 s, turning to face the elf until the last 0.35 s, then lunges 2.6 m at 8 m/s. It hits anyone within 0.9 m (`hit_range`, flat) of it, and takes **2 hearts**. It rests 1 s after, then keeps after the elf as a beetle does. It rears up 20 degrees over 0.4 s (`guard_rear_degrees`, `guard_rear_time`) as its warning, slower than a beetle's, with its jaws opening the same way.
- **Sight and chase:** it sees 2.9 m (`spot_range`) all round, whichever way it faces. It walks at 1.0 m/s on its beat and 1.6 m/s chasing, and gives up at 6 m (`lose_range`), after a lunge too, where a beetle has to see the elf still (`keeps_after`).
- **Leash:** an elf more than 3.6 m (`leash_range`) from its post (the middle of its beat) isn't noticed, so the near rock can be harvested in peace. Once it's after an elf, or one has hit it, the leash doesn't count (`keeps_after`): it chases until the elf is 6 m from it, in a safe zone or knocked out, then walks back to its beat.
- **Beaten:** it goes up in smoke, as a beetle does, and drops nothing. Its star is won (see [Side jobs and stars](#side-jobs-and-stars)). The corner's small beetles stay out as they were, and beaten ones are still replaced (see [Pest numbers](#pest-numbers)). The guard doesn't come back until the next day.

### Hearts on screen

All the hearts are drawn over the elves and beetles, not in the HUD (`HeartRows`, `ui/hearts/heart_rows.gd`). A row sits just over the highest thing on screen of an elf's hat and what it holds, and a beetle's row sits over its model.

## Pests

Pests are dark beetles that patrol the beetle rocks corner and go after any elf they see, carrying or not. A beetle has 3 health (see [Beetle health](#beetle-health)): a whack or a thrown item takes 1, and the hit that beats it knocks it over. The one thing a beetle does to an elf is a lunge, which takes hearts (see [Elf hearts](#elf-hearts)). Its touch is harmless. Elves can see the lunge coming, and fend beetles off by whacking them (see [Whacking](#whacking)) or throwing something at them. Safe zones and spore rocks (see [Cover](#cover) and [Safe zones](#safe-zones)) are the places a pest never steps.

- **Look:** a dark purple stag beetle with a split, spotted shell, six legs, big pale pincers with a tooth on the inside, and a jagged toothy grin. Its two eyes glow yellow. Dark colours are for enemies from now on.
- **Patrol:** it walks a beat of two points at 1.8 m/s, to one, then to the other, and back again. At each point it stands still for 2.5 s (`patrol_pause`), facing the way it walked in, before walking on. Wild has three beats for these, all in the beetle rocks corner round the spore patch: one from (5.6, -8.9) to (11, -8.9) along its back edge, one from (9.8, -3.9) to (5.6, -4.6) between the rocks, and one from (5.3, -5.6) to (9.3, -5.6) (board space). The guard has its own beat (see [The guard](#the-guard)). It moves like the board thief: it steers round characters, hops fences and hedges, and is pushed along by creeks.
- **Leaves packages alone:** a beetle walks past loose items and packages on the ground and ignores them. It doesn't eat them: `eats_boxes` on `Pest` is off, and no scene turns it on. The only things it goes for are elves.
- **Sight:** it sees all round, in a circle: anything within 3.5 m (flat, `spot_range`), whichever way it faces. So nothing behind it is safe. The guard sees 2.9 m (see [The guard](#the-guard)). A faint flat circle on the ground would show how far it sees, while it's patrolling or walking in, but it's hidden in play: it's a debug view, switched on by `show_sight_circle` on `Pest` (off by default).
- **Alert:** when it spots a target, a "!" pops over its head and it stands still for 0.5 s (`alert_time`), turning to face the target, then it chases.
- **Targets:** any elf within its sight (see above) that isn't knocked out, carrying or not. An elf inside a safe zone doesn't count. It goes for the nearest one. The guard only notices elves within its leash (see [The guard](#the-guard)).
- **Chasing:** it walks to its target at 2.4 m/s, a little faster than a carrier with a small box (2.25 m/s). It loses track when the target gets more than 8 m away (`lose_range`), walks into a safe zone, or is knocked out. It then walks back to the nearest point of its route at patrol speed.
- **Lunge:** within 2.4 m (`lunge_range`) of the elf it's chasing, with no spore rock in the way (see [Cover](#cover)), it stops and winds up for 0.8 s (`windup_time`). That's the warning, in three parts. It rears up on its back legs over the first 0.25 s, 30 degrees, and its jaws swing wide open; it holds that, shaking, with a red glow pulsing over its whole body. Its eyes flash red (`windup_eye_color`) against their yellow. It turns to face the elf until the last 0.2 s (`aim_lock_time`), then lunges 2.53 m at 9 m/s the way it faces, so an elf that keeps stepping aside is missed. It slams down flat, jaws snapping shut, as the lunge starts. The lunge hits the first elf within 0.8 m (`hit_range`, flat) of it, its target or not, and takes 1 heart (see [Elf hearts](#elf-hearts)). It passes an elf that can't be hurt right now, and never hits one inside a safe zone or with a spore rock between it and the elf (see [Cover](#cover)). Hit or miss, it rests for 0.65 s (`lunge_recover_time`), turning to face its elf. If that elf is still within its sight (`spot_range`, 3.5 m) when the rest ends, it goes straight for it again, with no "!" and no pause. If not, it has lost it, and has to spot an elf again. A stack of two or more scatters; a single package stays in the arms.
- **Committed:** once it's winding up, a hit takes its health but doesn't stop the lunge, and nor does its target going past 8 m. Only a safe zone or a knock-out calls the wind-up off (see [Beetle health](#beetle-health)).
- **Lunge strip:** while it winds up, a red strip on the ground shows where the lunge will go: from the beetle, `lunge_distance` plus `hit_range` long, and twice `hit_range` wide, with a rounded end. It's faint at first and fills from the beetle outwards until the aim locks, then goes solid. It turns with the beetle, stops at a safe zone's or a spore rock's edge, and goes when the lunge ends.
- **Touch:** harmless. Walking into a beetle hurts nothing and knocks nothing loose.
- **Frozen:** during Freeze the town (see [The versions](#the-versions)) a beetle stops where it is, mid-lunge or mid-patrol, and can't hurt anyone. A hit still counts: a beaten one falls and bursts. One that's been staggered is shoved, and only gets up from its daze after the freeze.
- **Whack:** an empty-handed elf presses Use with a pest within 2 m (flat) and inside its 140 degree whack cone (see [Whacking](#whacking)), and the pest takes a hit, shoved away from the elf (see [Beetle health](#beetle-health)). A carrier can't whack: it has to drop or throw its load first. The pest must be active (not already down, and not leaving). If more than one is in reach, the nearest is hit.
- **Knocked over:** the hit that beats it knocks it over, whether that's a whack or a thrown item, box or package. A throw can't go over a pest: what things hit is a column 1.2 m across and 20 m tall, from the ground up, so a lob that would pass over its head still hits it. A package in the air is hit too when a pest walks into it, not only when it's thrown at one. It tips over in 0.2 s. As it tips it's lifted up to 0.3 m (`down_lift`), so it lies on the ground, not half in it. With no drop, it lies there for 4 s (its `down_time`), then gets up and goes back to a target or its route. One with a drop (every beetle on Wild, whose drop is a lamp) doesn't get up: it bursts into smoke (see [Drops](#drops)).
- **Eating (built, off):** the code for a beetle eating a loose box is still there, switched off by `eats_boxes`. If it's switched on, a beetle within 0.6 m of a loose box it's chasing stops and eats it over 6 s (`eat_time`), with a health bar draining over the box, and the box is gone when the bar is empty. Moving the box off, or knocking the beetle over, stops it, and the box is whole again. Nobody can pick up a box while it's being eaten. The combat step left it off: beetles go for elves, not boxes.
- **When the day ends:** every pest stops what it's doing and walks at patrol speed to its nearest edge, where it's freed. It can't lunge or be knocked over on the way.

### Cover

Spore rocks are cover (`HazardCover`, on the `Cover` node of `world/props/spore_patch/spore_patch.tscn`): a solid circle 0.6 m (`radius`) out from the middle of each rock, so 1.2 m across. Beetles and the guard can't step into it.

- **Going round:** a beetle keeps its middle 0.55 m (`cover_margin`) clear of the rock's edge, and the guard 0.7 m (`guard.tscn`), and walks round the rock on the side nearer its way. It can still see and chase an elf behind a rock.
- **A lunge into one stops there:** the lunge ends at the rock's edge with a thud and a puff of dust. The beetle, or the guard, is dazed for `cover_daze_time` (0.9 s) before its usual rest (`lunge_recover_time`).
- **Behind one is safe:** an elf with a rock between it and the lunge isn't hit, and the red strip ends at the rock.
- **No wind-up into one:** within lunge range, a beetle or the guard doesn't rear up while a rock is in the way of its lunge, or would hide the elf from it. It walks on round the rock until the lunge is clear, then winds up as usual. A rock still stops a lunge that's already under way, as above, so an elf that ducks behind one after the wind-up is safe.

### Drops

A beaten beetle drops nothing, the guard included: lamps come from fireflies instead (see [The firefly glade](#the-firefly-glade)).

- **The burst:** the beetle tips over in 0.2 s, lies there for another 0.15 s, then bursts into a pile of round pale smoke puffs (`SmokeBurst`) and is gone. The puffs swell, spread and shrink away in 0.65 s (`smoke_time`). It's bigger and taller than the dust of a hit. If the day ends just as it's beaten, it still bursts.
- **Replacing it:** a new one comes `spawn_interval` (40 s) after it bursts (see [Pest numbers](#pest-numbers)).

### Pest numbers

- **How many:** on beetle rocks, two beetles are out at once every day, Tuesday to Friday (none on Monday's overgrown corner or on the glade, where Friday's More enemies brings two small moths), plus the guard from Tuesday (see [The guard](#the-guard)); the guard isn't counted. Beetles stay out all day, so there's no replacing one that's gone, except a beaten beetle (see [Drops](#drops)). Beating the guard doesn't change that.
- **When:** none during the countdown. At "Go!" the day's number of beetles are already out, each standing on a point of its route and patrolling (two on one route start at opposite ends), and the guard on its beat. After that, one that leaves is replaced 40 s after it went (`spawn_interval`), on the glade too for its moths. They're sent off when the day ends. On a board with no day, the first comes 5 s after the first customer instead.
- **Where:** each new pest takes the route with the fewest pests on it (ties are random), and (except those already out at "Go!") comes out of the trees at the edge nearest that route's first point. On Wild the edges are (9, -10.9), at the back of the corner, and (15.5, -6), on its right. It pops out of the trees the way the thief does, but with no "!" warning first.
- **Layouts:** switching layouts clears every pest.
- **Money:** beating a pest pops nothing, by a whack or a thrown package. A hit that doesn't beat it pops nothing either. All are $0 (see [Money](#money)). Pests knocked over don't count as thieves stopped.

## Safe zones

Pests never step into a safe zone. Elves and the raider go in as before.

- **The post office:** the stand, a 9.6 by 5.5 m zone from the forest behind its bins to just past the counter.
- **Yards:** every home with a yard has a safe zone from wall to wall, covering the house and its fenced front yard, back to the yard's front fence. A home with no yard has none, so Wild's open cottages have none.
- **Wild:** `VillageSafeZone` covers x -15.3 to 3.2, the whole town, the woods at the front and the stand, the board's full depth. `PondSafeZone` covers x 3.2 to 15.3 and z -1.6 to the front, the pond's side. So beetles stay in the corner behind the creek (x 3.2 to 14, z -9.9 to -1.6): they keep 0.3 m clear of these zones' edges and lose any target that goes in. The raider ignores them.
- **What it does:** a pest keeps 0.3 m clear of a zone's edge. If its next step would take it in, it stays put for that frame, or slides along the edge, rather than stalling there. A chasing pest loses track of a target that walks into a zone.

## Lost packages

A safety net for packages and items no one can reach, so a bad throw costs only time.

- **What counts:** a package or item lying loose (not flying, not in an elf's hands or a thief's, not rolling home (see [The versions](#the-versions)), and not claimed or delivered), whose centre is more than 1.0 m above the ground (on a roof), or outside the board (x from -15 to 15 and z from -9.9 to 6.6, the board's floor, from `board_area` in `systems/delivery/lost_packages.gd`), for 3 s.
- **What happens:** a sealed package goes back on a shelf: into a free slot on the first shelf with one, or loose in front of the first shelf if all four slots are full. An item just vanishes. So a gathered item that's lost on the ground is gone for good.
- **The timer:** it starts over if the package comes back within reach, or an elf picks it up.

## Graphics presets (web build)

The web build has a small "Graphics" button in the bottom-left corner, or the top-left on a phone held sideways, clear of the thumbs (`QualityMenu`, `ui/quality/`, autoloaded as `GraphicsMenu`). It opens a panel with the FPS and three presets. The game carries on while it's open, so it can be left open to watch the FPS. A choice applies straight away and is remembered in that browser. Until one is made it's Medium.

| Preset | Edge smoothing (MSAA) | 3D picture drawn at | Sun shadows |
|---|---|---|---|
| High | 4x | full size | 4096 px map |
| Medium | 2x | 85% | 2048 px map |
| Low | off | 70% | none |

- **Tuning:** the presets are one table, `PRESETS` in `ui/quality/graphics_quality.gd`. None goes above the project settings.
- **Unchanged by all three:** text and menus are always full size, and the soft dark patches under homes and trees stay.
- **Colours:** Medium and Low are very slightly duller than High, because the web renderer mixes colours differently whenever the 3D picture isn't full size.
- **Off the web** there's no button and nothing changes: the desktop always looks like High.

## Phone controls on the board

On a phone, the board shows on-screen controls for player 1's elf only (player 2 has no touch controls yet). They're shown in the web build on iOS or Android, once the screen has been touched, or with `?touch` in the page address (a mouse acts as a finger). They hide while a controller is in use and come back on touch. Held upright, the "turn your phone sideways" prompt shows and pauses the game.

- **Left half: a joystick.** Touch anywhere on the left half and a ring appears under the thumb, with a knob that follows the finger and stops at the ring's edge (110 px radius). Tilting it walks the elf that way. A small tilt (under 15% of the ring) doesn't move it. Lifting the finger stops the elf.
- **Right half: two buttons, side by side.** The outer part, the 174 px by the screen's edge, is **Grab**; the rest, up to the middle, is **Use**. Each holds its button for as long as its finger stays down, so a quick tap is a press, and a hold covers mailbox posts, harvesting and sealing a pile. A hand-over is a single press. A finger that lands in a part stays on that button even if it slides out. Each button has its own ring (70 px radius) under the finger, gold while held, and a faint ring marked "Grab" or "Use" when idle, side by side near the right edge, within a thumb's reach. The debug buttons along the top right (below) take touches on them, so a touch there doesn't act the elf.
- **Debug buttons (for playtesting):** small round buttons (30 px radius) in a row under the order tickets, starting 126 px from the top (`buttons_top`, moved down from 104 for the recipe tickets' tabs) and 20 px from the right edge and running leftwards 24 px apart. Each shows with the other phone controls only when what it drives is on the board, and the row closes up around a missing one:
  - **Skip (">>")**, whenever the debug skip is on (see [The day on the board](#the-day-on-the-board)). Hold a finger on it for 1 s: a gold ring fills clockwise, and at 1 s the day skips, once, as the debug skip does on a keyboard.
  - **Pause (two bars)**, left of skip, on a board with a pause screen. A tap pauses the game, and the button turns into a play sign; another tap resumes.
  - **Next map (">")** and **previous map ("<")**: these need more than one layout, so with Wild as the only one they don't show. (In code, holding them restarts the run, as N or B does.)

  Lifting early from a hold button cancels it, and holding on doesn't fire again. Skip and pause also work over the evening's cards and shop, which take every other tap. A touch where a hidden button would be acts the elf as the rest of the right half does.
- **Both at once:** one finger on each half works, and each button can be held with its own finger, so a thumb can steer while the other holds an action.
- **At rest:** a faint joystick shows 24 px from the left edge and the two action rings the same from the right (`side_margin`), so it's clear where to touch. A phone doesn't show the camera's key hints in the top-left corner.
- **Play again:** the results screen's Play again button still takes taps, and either Grab or Use presses it too.

## Sound

The game's feedback sounds: 47 short sounds in play, one for each key event (the nag picks one of two clips, see the table), so someone across the room can tell what happened. Nothing plays for atmosphere, and the sounds aren't positional: everyone shares one TV, so each is as loud wherever it happens. A wrong item is silent on purpose, and so are a box a crate refuses, a crate floating off, aiming a lob, putting things down, footsteps and menus.

| Event | Sound (`common/audio/sounds/`) |
|---|---|
| The countdown's 3, 2 and 1, then "Go!" | `count_tick` (wooden stick), then `go` (hand bell) |
| The bell calls the next wave early, or ends the day | `bell_rung`, the same hand bell as "Go!" |
| Customers come out, once per wave (a wave the bell called early is quiet, as its hand bell was the sound) | `new_customers` (counter bell) |
| A waiting customer nags, or goes home when its patience runs out | `customer_nag`: a surprised cartoon voice or a finger whistle, at random (leaving uses it as a placeholder, see the roadmap) |
| An elf takes anything up with Grab (one pop for everything one press takes), puts items on a shelf slot or the packing table (one pop for them all), or an item lands in a bin (one per item) | `item_moved` (soft, low mouth pop) |
| A pile is sealed into a package, on the packing table, or an armful is by Pack anywhere (once for the lot) | `box_packed` (tape and box drop) |
| A delivery is worth more than $0 | `delivery_paid` (gold coins) and `day_won` (woohoo) together |
| The net is thrown in, or a fish bites | `fish_cast` (splash), `fish_bite` (droplet) |
| The saw cuts a log | `saw_log`: the whack, quieter (a placeholder until the playtest) |
| The raider's "!", or it grabs a package | `thief_warning` (cheeky creature), `thief_grab` (whir and grab) |
| A beetle or the guard spots an elf, rears up, or is beaten | `beetle_alert` (screech), `beetle_windup` (building screech), `beetle_dies` (lower, slower screech) |
| A hit connects: a whack or a throw that counts on a beetle, the guard or the raider, a whack on a tree, a lunge that stops at a spore rock, or a thrown package or item knocking into someone | `whack` (body punch). A strong hit on a tree (from the beat, or a press in the dial's slice) plays `whack_strong` instead: the same sound, pitched lower (a placeholder for `/pick-sounds`) |
| Use is pressed with an enemy in reach before the recharge ring is full | `whack_early` (blocked punch) |
| A swing hits nothing: Use with nothing to hit, gather, work on or throw | `whack_miss` (tiny, soft stick swish) |
| An elf loses a heart, or its last one | `elf_hurt` (fighter bump), or `knocked_out` (fighter falls, dizzy wobble) |
| The day ends passed: everyone served, or the clock at 0 with the minimum met | `day_won` (woohoo) |
| The day ends short of its minimum | `day_lost` |
| The copter's flight: the propeller starts; the engine (a loop, in `common/audio/loops/`) or the kettle (a loop, cut out in its moment) runs; the wheels, umbrella, loop, horn and birds play their own moment's sound; the bounces, the crash, the soft touchdown and the fall to bits. The lid clatter sounds four times | `flight_start`, `engine_loop`, `kettle_loop`, `tree_skip` or `lid_clatter`, `umbrella_flip`, `loop_the_loop`, `birds_scatter`, `birds_land`, `copter_bounce` (with `_2` and `_3`), `copter_crash`, `soft_landing`, `copter_falls_apart` |
| Use on the copter: the horn ("HONK!") or the cowbell ("CLONK"), at most one each 0.25 s | `flight_honk` or `flight_clonk` |
| A honk at the board's copter, once the horn is ready: Freeze the town, or Everything's ready | `horn_freeze` or `horn_ready`. Claude's first guesses, for the user to pick from |
| A box lands in a crate (one for everything one press puts in). The last one has no sound of its own: the burst is | `crate_box_in` (cardboard and three quick rising notes) |
| A full crate bursts into planks and straw | `crate_burst` (a hard smash, flying planks and rising toy notes) |
| A part slams onto the copter, and the ring sets off | `copter_part_slam` (an anvil, a big drum and a blast of air) |
| An elf is wound up by a hand-over | `elf_wound_up` (a fast ratchet, a pop, then a sparkle) |
| A crate lands; its boxes spill out of it; the junk part is knocked off the copter | `copter_bounce`; `item_moved`; `lid_clatter` |
| The map: a new place is reached | `place_reached` |

`day_lost` plays when a day is lost. The pop, the missed swing and the two fishing sounds play quieter than the rest (8 dB down, the bite 6 and the nag 4), so they don't cut through. Each sound has its own shortest gap between plays (from 0.04 s to 1 s, so a crowd of plays doesn't pile up), and some have a small random pitch shift (up to 6%, and 8% for the nag). The table is `SOUNDS` in `common/audio/sfx.gd`, and game code only calls `Sfx.play(id)`. Where each recording comes from, and its licence, is in `common/audio/SOURCES.md`.

Sounds pause with the game. One that's playing carries on across a board reload, such as between days.

On the web build, the page asks iPhones for a playback session, so sound plays even with the phone on silent. iOS stops web audio after a call or a switch to another app, so the page starts it again on the next tap or key press.

**Music:** one track loops quietly under the whole game, through pauses and between days. The copter's flight and the map after it have tunes of their own, which take its place while they play, and the board's track comes back on Monday (see [The copter's flight](#the-copters-flight)). The pause menu's Music row goes round Off and every track in `common/audio/music/` (Forest, Forest Whisper and Woods), which can be added to by dropping in a file: see the README there. It starts on the first one. The choice is saved (`user://music.cfg`, or the browser's storage on the web), and the menu shows who made the track, as its licence asks. Every track plays at 80% of its own set volume (`BASE_SHARE`), and the Music volume row turns that down: High (the default), Medium or Low, saved on the device (one setting for every track). The Sound row's volume covers the music too. Code: `common/audio/music.gd`.

**Choosing a row:** up and down pick Sound, Music or Music volume, and left and right change it. A tap or click works on any of them.

**Volume:** the pause menu's Sound row steps through Off, Low, Medium and High, at 0, 0.3, 0.6 and 1.0 of full volume (`LEVELS` in `common/audio/sound_volume.gd`). It starts at High. Left and right step through the levels, stopping at the ends; a tap or click goes to the next level, and from High back to Off. Tapping its left arrow turns it down one. Each change plays the pop at the new level, so you hear what you chose, and the choice is saved (`user://sound.cfg`, or the browser's storage on the web).
