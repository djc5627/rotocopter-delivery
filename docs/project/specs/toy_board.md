# Spec: the toy look on the rest of the board

Status: built. Branch: `feature/look-test` (worktree `.claude/worktrees/look-test`), after the [look test](look_test.md).

## Goal

The post office, packages, items, water, spore rocks, choppable trees, elves and customers get the handmade toy look the ground and homes already have. Each kind of thing has its own shape, so nothing important is a plain cube, and a package, a bin, a bubble and a ticket all show an item with the same picture. The board stays bright, with an eerie edge that comes from the customers.

What it should look like, rendered in the real board from a mock:
[desktop](toy_board/desktop.jpg), [web](toy_board/web.jpg), [post office](toy_board/post.jpg), [trees](toy_board/trees.jpg), [spore rocks](toy_board/spores.jpg), [packages](toy_board/packages.jpg) (build **C**), [customers](toy_board/customers.jpg).

The mock's code was beside them until the board was built (`mock_models.gd`, `mock_face.gdshader` and `mock_water.gdshader`, in git at a174301). **It was a reference for shapes, sizes and colours, not code to copy as it stands:** it's untyped, uncached and untested.

Design refs: `docs/design/vision.md` (art direction, tone), `docs/design/cast.md` (customers).

### Decided with the user (2026-12-22)
- Package C: a cardboard box with painted flaps. Not a coloured lid (a billboard), tape or string.
- The item's picture as a cream-edged sticker, the same on packages, signs, bubbles and tickets. No dark outline on packages.
- A number on a wooden sign at each bin, with the sticker beside it.
- A crude dark plank shelf and a stump table.
- Three customer looks: sprouting mushrooms, lank hair, a bowler that's too small.
- Choppable trees are slim, yellow-green, and moved left inside their patch.
- Two spore rocks of the same shape, the second turned, scattered off centre, **each holding 3**.
- **Nothing is made for one item.** The items may all be replaced, so the look comes from an item's own model and colour.

## Rules

Every number is a starting value to tune by eye.

### What changes in play
Only these. Everything else (ranges, speeds, timings, zones, box collision, stock rules) stays as it is.
- Two spore rocks instead of one patch: up to 6 spores at once, and twice the regrowth.
- The spore rocks and the five trees move. The first rock is 1.1 m from the upper beetle's beat (the patch is 1.8 m from it today), so gathering there is riskier.
- A tree's trunk collision goes from 0.45 to 0.35 m radius, to suit the slim trunk.
- No bystanders, from `feature/crates`.

### Items
- Colours (`DeliveryItem.color`): lamp (0.93, 0.66, 0.2), spore jar (0.68, 0.84, 0.25), fishbowl (0.25, 0.66, 0.74), log (0.5, 0.33, 0.18). Pests' drops, floating text and anything else that reads the colour follow.
- The four models are rebuilt in the toy look, at about today's sizes, with the origin at the bottom middle.

### Stickers
- `ItemPicture.sticker_for(model)`: the item's picture, cropped to the item, on a cream die-cut edge (0.99, 0.96, 0.88) about 6% of its width.
- A null model gives the plain package's sticker, as `texture_for` does.
- Bubbles: the fill and its tail take the item's colour. Tickets: the paper takes the item's colour; a NEXT ticket's is mixed 60% towards today's grey. "Any package" keeps today's white and paper colour.
- `CustomerIcons.bubble_size = 46`, `picture_share` tuned to match the picture. Box bubbles use stickers and keep their white fill.
- The home colour round a ticket is unchanged: it's the address.

### Packages
- A sealed package with an item is a cardboard box (0.82, 0.62, 0.4) with two closed flaps and two low front corners in the item's colour, and the sticker (0.5 m) flat on top.
- **Its collision and `box_size()` stay 0.6 × 0.42 × 0.48** (× `big_box_scale` for a big one). Shape the visible box to those, not the mock's 0.46 height.
- The sticker stays the right way up on screen while the box is upright (on the shelf, on the ground, in an elf's arms whichever way they face). It turns with the box in flight and while it tumbles.
- An addressed package's cardboard takes the home's colour, as today. A plain package (no item) keeps its strings and paper colour.
- An open box keeps its shape and stamps; the stamps show the sticker.

### Bins
- **`ItemBin.holder: PackedScene`**: what the bin looks like. Empty: today's crate, so other bins don't change. Four holders, any of which can hold any item: `crate`, `basket`, `barrel`, `rack`. The rim takes the item's colour.
- It fills up with the item's own model as the stock grows: one model per item up to the holder's number of places (8, or 6 for the rack), then it stays full.
- A sign on a post behind it shows the sticker (0.7 m, overlapping the board) and the count. At 0 the number is faded. A bottomless bin's sign shows no number.
- The number lies on the sign, tilted to the camera, and is no longer drawn over everything.

### Shelf and table
- The shelf: three rough, uneven dark planks on two stumps, with nail heads and a worn patch under each slot. It scales with `slot_count`, `slot_spacing`, `counter_height` and `counter_depth`.
- The table: a wide sawn stump with rings, a hammer and a saw. Same collision as now.

### Spore rocks
- A mossy grey-violet rock with three glowing spotted mushrooms. A picked one leaves its cut stem, so the count reads at a glance. The floating motes show only while there's something to pick.
- `SporePatch` at (6.9, 0, −6.7) and `SporePatch2` at (10.0, 0, −5.5), turned −48° so no mushroom hides another.

### Trees
- `PineModel` gets `crown_base`, `tiers` and `notch` (a pale axe cut). The choppable tree: a crown 1.75 m tall and 0.56 m in radius with 4 tiers, starting 0.82 m up, colour (0.56, 0.68, 0.27). The forest edge doesn't change.
- The stump gets slimmer to match. Shaking, chopping and regrowing are unchanged.
- Positions (x, z): (−10.7, −7.3), (−8.2, −7.9), (−5.9, −7.1), (−9.5, −4.9), (−6.9, −4.7).

### Homes
- MUSHROOM caps are smaller (× 0.85 wide, × 0.9 tall) and tilted back 11°, and Wild's `wall_height` goes from 1.2 to 1.32, so the door and windows show.
- **This loosens a look test rule.** The cap used to cover the invisible walls' corners; now a corner may stick out by up to 0.1 m (about 0.05 m on Wild's homes). Nothing there can be seen, and a package would have to land exactly on it.

### Water
- One surface draws the creek and the pond: white foam along the banks, a lighter shallow edge, a deeper middle, and curved strokes that drift the way the creek pushes, at its `push_speed`. The pond has slow rings and a few lily pads.
- It reads the layout like `BoardGround` does and follows a layout swap. A creek or pond with no board water keeps its own mesh.

### Elves
- A big head with a white beard, bushy moustache, long ears and wary eyes, under a hat that leans back so the face shows from above. The hat and the ring on the ground are the player's colour.
- Hands at the sides, or forward round what they carry.

### Customers
- Pale blue, with wide staring eyes, a toothy grin, a frilled collar, long arms and big gold bird feet.
- **`Character.look := Look.AUTO`** (`enum Look { AUTO, SPROUTS, HAIR, BOWLER }`), each with its own body shape. `CustomerSpawner` hands them out in turn with a counter, **never `randf()`**. AUTO picks from the node's name.
- What they wear on their heads is small and in neutral colours, so the bubble and the address colours still stand out. `customer_wears_cap` stays off.
- `head_top()` is above the headgear: 1.8 m, plus or minus the shape's height.
- Non-customers (only in tests now) keep today's look.
- Waving, greeting, hugging a package, tumbling, getting up and floating off all work as now.

## Where it fits

New:

| File | What it is |
|---|---|
| `common/utils/toy_part.gd` | `@tool class_name ToyPart extends MeshInstance3D`: one solid toy shape, set in the inspector |
| `common/shaders/toy_face.gdshader` | A toy head with eyes and a mouth drawn on |
| `ui/customer_icons/sticker.gdshader` | The die-cut edge |
| `entities/post_office/holders/item_holder.gd`, `crate.tscn`, `basket.tscn`, `barrel.tscn`, `rack.tscn` | `class_name ItemHolder` and the four holders |
| `entities/post_office/bin_sign.gd`, `bin_sign.tscn` | `class_name BinSign` |
| `entities/post_office/shelf_model.gd` | `class_name ShelfModel`: builds the shelf from the counter's exports |
| `entities/package/package_look.gd` | `class_name PackageLook`: the sealed box's parts |
| `entities/characters/customer_look.gd` | `class_name CustomerLook`: builds the three looks |
| `world/neighbourhood/board_water.gd` and `.gdshader` | `@tool class_name BoardWater extends MeshInstance3D` |

**`ToyPart`** is what makes this easy to change later: every fixed model is a scene of `ToyPart` nodes that can be moved, resized and recoloured in the editor. Exports: `shape` (LATHE, BOX, BALL, RING), `profile`, `size`, `radius`, `segments`, `lump`, `lobes`, `color`, `shade`, and `takes_color` (its colour is set from outside). `static func tint(root, color)` colours every part under `root` that has `takes_color`. Only the shelf, customers and packages, whose shape follows numbers, are built in code.

### Traps
- **`ItemPicture._render` and `Package._standing_model` measure a model before it enters the tree.** A `ToyPart` that builds in `_ready` would have no size. Build its mesh the first time anything needs it, and have `_bounds` ask for it. The mesh and material are never saved into the scene.
- **`ToyMesh.lathe` and `rounded_box` aren't cached** (checked: same arguments, different meshes). Packages and customers appear during play, so cache meshes by their arguments.
- **Stickers can't be made the way the mock does it.** Return one `ImageTexture` per model at once, always the same object; fill it in, with mipmaps, after its picture has rendered. Draw the edge in a shader. Headless renders nothing: a null or empty image must not cause a script error. Ask for every item's sticker when the board loads.
- **Outlines** (`ElfOutline`) take ordinary children and skip internal ones. Solid parts are ordinary children. Sticker quads, motes and sign numbers are internal or excluded, or they'd get a square outline.
- **Outline meshes are welded in script on first use**, so keep each part small and share it.
- **`spore_patch.tscn` inherits `item_bin.tscn`** and overrides `Crate` and `Body/Shape` by name. Keep `Crate`, `Model`, `Count`, `Stock` and `top_position()`. `Count` moves onto the sign for a bin with a holder; tests find it by that path today.
- **Item bins place models at their holder's places;** `counter_bin_test` reads the copy under `Model`. A holder replaces that copy.
- **Package tests** read `Mesh`, `Mesh/Band`, `Mesh/Lid`, `Mesh/StringA` and the box's `StandardMaterial3D.albedo_color`. Keep `Mesh` as the box. Where a part's meaning moves (band to flaps, lid model to sticker), change the test to the new part; don't keep dead nodes for it.
- **The ragdoll** moves `Body`, `EyeL`, `EyeR`, `Grin`, `Fist`, `FistL`, `LegL`, `LegR` and `Cap` by name, sizes its torso from `Body`'s `CapsuleMesh`, and puts each hip 0.3 m above its leg's origin. New meshes go under those same nodes. The torso's size must come from numbers once the body isn't a capsule mesh.
- **Fists are moved every frame** by waving, carrying and hugging. The mock's arms are fixed: stretch each arm from its shoulder to wherever its fist is.
- **`elf.gd` `_apply_color`** gives `Hat` and `Ring` a new `StandardMaterial3D`. It must set the toy material's colour instead.
- **Compatibility does shader colour maths in sRGB.** Convert like `toy.gdshader` (`OUTPUT_IS_SRGB`), and compare both renderers.
- **Never the global `randf()`** in anything placed in a level. `@tool` scenes placed by the layout need `@tool` children. New `class_name`s need a headless `--import`.

## Steps

### 1. Merge crates (main session) [after: -]
- Merge `feature/crates` (48f1be9, no bystanders) into this branch, so Wild is edited once. Local only: nothing is pushed.
- Done when: the full suite passes.

### 2. ToyPart (implementer) [after: 1]
- Files: `common/utils/toy_part.gd`, `common/utils/toy_mesh.gd` (cache `lathe` and `rounded_box`; add `ball` and `ring`), `tests/common/toy_part_test.gd`, `tests/common/toy_mesh_test.gd`.
- Done when: a part shows in the editor, changes as its exports change, and saves no mesh.
- Tests:
  - A part that never entered the tree has the bounds its exports say. Fails if it builds in `_ready`.
  - Two parts with the same exports share one mesh; changing one's `size` leaves the other's alone.
  - `tint()` recolours a `takes_color` part and not its neighbour.
  - A packed copy of a scene of parts holds no `ArrayMesh`.

### 3. Items (implementer) [after: 2]
- Files: `entities/items/models/*.tscn`, `data/items/*.tres`, `ui/customer_icons/item_picture.gd` (`_bounds`), `tests/packing/items_test.gd`.
- Done when: loose, carried, in an open box and in a bubble, each item reads as its mock.
- Tests:
  - Each model's bounds, measured outside the tree, start at y = 0 (±0.01) and are 0.2 to 0.6 m tall.
  - The four items' colours are at least 0.25 apart in RGB. Fails if two are made alike.

### 4. Stickers (implementer) [after: 3]
- Files: `ui/customer_icons/item_picture.gd`, `sticker.gdshader`, `customer_icons.gd`, `ui/order_tickets/order_tickets.gd`, `ui/box_bubbles/box_bubbles.gd`, and their tests.
- Done when: bubbles, tickets and box bubbles match the desktop mock on both renderers, with no hitch when a customer first appears.
- Tests:
  - `sticker_for` gives the same object twice for one model, and different ones for two.
  - A bubble's fill is its customer's item's colour, two customers' bubbles differ, and one wanting any package is white.
  - A ticket's paper is its item's colour, changes when its order does, and its border is still the home's.

### 5. Packages (implementer) [after: 2, 4]
- Files: `entities/package/package_look.gd`, `package.gd`, `package.tscn`, `tests/packing/items_test.gd`, `big_box_test.gd`, `open_box_test.gd`.
- Done when: C from the mock, small and big, on the shelf, in arms, thrown and landed.
- Tests:
  - The flaps are the item's colour, and follow when the item changes; no item shows strings and no flaps.
  - `box_size()` and the collision shape are the same as before, small and big, and the visible box stays within 0.05 m of them.
  - Turned 90° on the ground, the sticker still faces up the screen; in flight it turns with the box.
  - An addressed package's cardboard is the home's colour and its flaps the item's.

### 6. Bins (implementer) [after: 2, 4]
- Files: `entities/post_office/item_bin.gd`, `holders/*`, `bin_sign.*`, `tests/packing/stored_bin_test.gd`, `counter_bin_test.gd`, `tests/packing/holder_test.gd`.
- Done when: all four holders work with any of the four items.
- Tests:
  - Every holder with every item: `deposit(3)` shows 3 models, `take()` leaves 2, and 20 shows the number of places without an error.
  - Every shown model is within the holder's footprint (±0.1 m).
  - The sign's number follows the stock, is faded at 0 and hidden on a bottomless bin.
  - The rim is the item's colour.
  - A bin with no holder looks as it does today.

### 7. Shelf and table (implementer) [after: 2]
- Files: `entities/post_office/shelf_model.gd`, `package_counter.gd`, `packing_table.tscn`, `tests/packing/table_test.gd`, `tests/packing/counter_point_test.gd`.
- Tests:
  - With 3 and with 5 slots, the planks reach past the outer slots and the top is at `counter_height` (±0.02 m), so boxes neither float nor sink.
  - Both collision shapes are the same as before.

### 8. Spore rock (implementer) [after: 2]
- Files: `world/props/spore_patch/spore_patch.tscn`, `tests/packing/bin_stock_test.gd`.
- Tests: with 3, 1 and 0 in stock, that many mushrooms show and all three stems do; motes hide at 0. The collision is the same as before.

### 9. Slim trees (implementer) [after: 2]
- Files: `world/props/tree/pine_model.gd`, `choppable_tree.tscn`, `tests/props/tree_test.gd`.
- Tests:
  - The crown starts at `crown_base` and is no wider than `radius` (× the lump).
  - With default exports, the pine is the same mesh as before, so the forest edge can't change.
  - An elf can still chop it from every side, and the outline still shows.

### 10. Water (implementer) [after: 1]
- Files: `world/neighbourhood/board_water.gd`, `board_water.gdshader`, `ground_plan.gd` (each creek's flow), `tests/neighbourhood/board_water_test.gd`.
- Lily pads are placed round the pond from its radius with a fixed seed, off the creek's mouth, the jetty and the fishing spot's bobber.
- Tests:
  - A creek turned a quarter turn gives a flow along X at its `push_speed`.
  - The creek's and pond's own meshes hide while drawn, and show again when the board water is freed.
  - Swapping the layout updates it without being asked.
  - `creek_test` and `pond_test` pass unchanged.

### 11. Elves (implementer) [after: 2]
- Files: `common/shaders/toy_face.gdshader`, `entities/elf/elf.tscn`, `elf.gd`, `tests/elf/elf_test.gd`.
- Tests:
  - Hat and ring take `color`, change with it, and two elves differ.
  - The hands go forward on picking up and back on putting down.
  - The outline and collision tests pass unchanged.

### 12. Customers (main session: ragdoll) [after: 11]
- Files: `entities/characters/customer_look.gd`, `character.gd`, `character_ragdoll.gd`, `character.tscn`, `systems/delivery/customer_spawner.gd`, `tests/characters/customer_look_test.gd`, and the character tests that read parts.
- Tests:
  - Three customers in a row from the spawner get three different looks, and the global generator is untouched.
  - For each look: `head_top()` is above every mesh, knocked down and back up leaves every part where it was, and the hugged package is held.
  - Arms reach their fists (±0.05 m) while waving, resting and hugging.
  - A non-customer is unchanged.

### 13. House caps (implementer) [after: 1]
- Files: `world/neighbourhood/mushroom_house.gd`, `tests/neighbourhood/mushroom_home_test.gd`.
- Tests:
  - No wall corner is more than 0.1 m outside the cap (the new rule).
  - The cap leans back: its front rim is higher than its back rim.
  - The stem still reaches into the cap, and the chimney and spots stay on it.

### 14. On the board (main session) [after: all]
- Files: `levels/greybox_board/greybox_board.tscn` (`BoardWater`), `layouts/wild.tscn` (rocks, trees, `wall_height`), `entities/post_office/post_office.tscn` (holders), `tests/layouts/wild_test.gd` (two patches of 3, each between the beetles' beats).
- Check, on both renderers, at the start of the day, midday and sunset:
  - The board against the mock.
  - A beetle walking its whole beat doesn't pass through a rock. If it does, move the beat.
  - An elf walking behind every tree can still be seen.
  - Stickers and numbers read at full-board size.
  - Customers waving, hugging, tumbling, getting up and floating off.
  - Draw calls and GPU time before and after, at 1080p with a full board. If it costs more than 1.5 ms on this PC, join each model's fixed parts into one mesh.
- The full suite passes, watching `walk_distances_test`, `pest_board_test`, `ground_scatter_test` and `board_edge_test`.
- Screenshots to the user.

### 15. Docs (docs-keeper) [after: 14]
- `mechanics.md`, `roadmap.md` (the toy look item), `cast.md` (what customers look like), and `decisions.md`: the decisions above, two rocks, the cap rule, and headgear on customers after "Customers wear no cap" (2026-12-21), with why the bubble still stands out.
- Delete the mock's code from `toy_board/`; keep the pictures.

## Out of scope / open questions

- Beetles, the thief, bridges, the jetty, the fishing spot and the open boxes' shape keep today's look.
- Blender, sounds and new animations.
- **For the playtest:** is 6 spores too many? Is the first rock too close to the beetle? Can people tell packages apart from across the room? Are the customers eerie without being off-putting?

## Log

| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Merge crates | main session | - | None; 114 passed |
| 13. House caps | implementer | 68k / 10 | None. Corners stick out 0.08 m at the front on Wild's homes. A mushroom on a home's default 3 × 2.5 m footprint would stick out 0.13 m; no board has one |
| 2. ToyPart | implementer | 101k / 11 | None. Added `tube()`, `tint_shift` and `tube_radius`. No glow export: the mock's spore caps are only a bright colour |
| 2b. ToyJoin and ToyModel | main session | - | Not in the plan as a step: draws a model's parts as one mesh. Pixel for pixel the same on both renderers; the four items went from 16 draws to 6 |
| 3. Items | implementer | 95k / 15 | ToyModel on each root |
| 10. Water | implementer | 151k / 30 | None. The surface is at the creek's own height (0.02 m), so an elf's ring shows in it |
| 9. Slim trees | implementer | 91k / 13 | A stale comment. The lean and the wider foot are new `PineModel` exports; the notch only shows from low down, as in the mock |
| 11. Elves | implementer | 135k / 26 | Joined the still parts (17 meshes to 7). The bubble over a carried box has to go higher to clear the hat: done with step 4 |
| 12. Customers | main session | - | A hugged package sits lower and further out, so the face shows over it. All joined: 9 meshes each |
| 8. Spore rock | implementer | 96k / 17 | Turned the cap spots from raw MultiMesh numbers into ToyParts, joined per mushroom. Cut stems are 0.12 m tall, not 0.07, or the moss hides them |
| 7. Shelf and table | implementer | 113k / 23 | Joined the table. The hammer is 0.04 m further out than the mock, where it cut into a fishbowl |
| 4. Stickers | implementer | 156k / 39 | The hat check measures the real highest point of the hat. New `hat_tip` export, so a bubble clears a hat that leans back |
| 6. Bins | implementer | 151k / 28 | None. A model is sized to fit its place, so any item suits any holder; a two-digit number is drawn smaller |
| 5. Packages | implementer | 165k / 34 | Two in three thrown boxes come to rest on another side, which hid the sticker: it now moves to the side that's up (looks only, boxes tumble as before) |
| 14. On the board | main session | - | Slim trees shade less ground. Wide stickers and two-digit numbers moved apart on the signs |
| 15. Docs | docs-keeper | 208k / 61 | One sentence on box colours. `cast.md` was edited by the main session |
| Follow-up: beetle, raider, bridges, jetty and fishing spot | main session | - | Beetle eyes flash red, not brighter, as the wind-up: a brighter yellow didn't show. Knocked-over beetles and raiders are lifted to lie on the ground |
