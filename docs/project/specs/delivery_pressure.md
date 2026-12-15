# Spec: delivery pressure
Status: built. Branch: `feature/soft-lock-delivery` (continues it; merged together later).

## Goal
On the greybox board, the delivery options become real choices. Every delivery scores points for the team, shown at the top of the screen, and a hand-over is worth the most. Each waiting customer has a patience ring over their head that runs green → yellow → red. When it runs out, they stomp inside and the "missed" count goes up. Handing over takes longer and feels warmer: the customer turns to the elf and bounces happily during the hold. The yards get deeper, with the mailbox at the street and the door further back, so a throw over the fence from the path is clearly the quick option.

The test: with several customers waiting and patience running down, do players start choosing between "hand it over for the big points" and "throw it in the yard and move on"?

Design refs: `docs/archive/couch-coop-redesign.md` ("Delivery tiers", "What makes handing over slow", "A customer's life"), `docs/project/specs/soft_lock_delivery.md`, playtest notes in `docs/project/playtests.md`.

## Rules

### Score
- One shared team score, starting at 0. It changes on each `BoardDeliveries.delivered` result:
  `@export var points := {"handed_over": 100, "doorstep": 100, "mailbox": 60, "lawn": 30, "window": -20, "bonk": 0}` (starting values).
- The score never goes below 0.
- Each popup shows its points after the word, for example "Handed over! +100" or "Window! −20". A result worth 0 shows no number.

### Patience
- Each spawned customer gets a patience timer: `@export var patience_time := 40.0` (s, starting value) on `CustomerSpawner`.
- It counts down only while the customer still wants a package. It pauses while an elf's hand-over hold on that customer is in progress.
- A ring over the customer's head shows the share of patience left, filled clockwise like the hand-over ring. Colour: green at `patience_yellow` (0.5) or above, yellow at `patience_red` (0.25) or above, red below. It's hidden while the hand-over ring shows over that customer (same spot).
- At zero the customer gives up (`Character.give_up()`: they complain). The spawner adds 1 to `missed` and emits `customer_gave_up(customer, home)`. After `@export var give_up_linger := 1.5` (s), the customer shrinks away over 0.4 s ("goes inside") and is freed. The slot frees and a new customer comes after `respawn_delay`, as for a served one.
- A missed customer costs no points for now.

### HUD
- Top centre, big and outlined (readable from the couch): `Score 340` with `Missed 1` smaller under it. Missed is hidden while 0.

### Slower, warmer hand-over
- `Elf.hand_over_time` goes from 1.5 to 2.5 s (starting value).
- While a hold on a customer is in progress, the customer greets: they turn to face the elf, and bob happily (a quick squash-and-stretch on their visual, `@export var greet_bob := 0.08` amplitude, about 3 bobs/s). Letting go or leaving range stops it and they settle back.
- On completion, the existing catch happens (balloon and so on).
- `Elf.hand_over_target()` returns the customer of a hold in progress, or null; the spawner uses it to pause patience.

### Deeper yards
- On the board, homes get `yard_depth` about 4.0 m (starting value; `GreyboxHome` default stays 2.2), with the mailbox at the gate by the street as now.
- The board is re-laid out so every lot, path and the post office still fit the one screen (`BoardCamera.board_size` 24 × 18). Dropping a home is fine if they don't fit; keep at least 4 customer homes.

## Where it fits
- `systems/delivery/board_deliveries.gd` (`BoardDeliveries`): gains `points`, `score`, `signal score_changed(score: int)`, points in the popup text.
- `common/components/progress_ring.gd` (`ProgressRing`): the current `entities/elf/hand_over_ring.gd` (`HandOverRing`) moved and renamed, now shared by the elf and the patience ring. Move its `.uid` with it. `Elf` uses `ProgressRing`. Add `set_color(color)`.
- `systems/delivery/customer_spawner.gd` (`CustomerSpawner`): patience per waiting customer, a `ProgressRing` child per customer, `missed`, `signal customer_gave_up(customer, home)`, the linger-and-shrink.
- `entities/elf/elf.gd`: `hand_over_time` 2.5, `hand_over_target()`, calls the customer's greeting each frame of a hold.
- `entities/characters/character.gd`: `greet(toward: Vector3)` (call each frame of a hold; faces and bobs) and `stop_greeting()`. Editor-safe like the rest (`@tool`): no effect in the editor.
- `ui/board_score/board_score.gd` (`BoardScore`, extends `CanvasLayer`, built in code): `@export var deliveries: BoardDeliveries`, `@export var spawner: CustomerSpawner`; shows score and missed.
- `levels/greybox_board/greybox_board.tscn`: adds `BoardScore` (with `node_paths` for both exports), deeper yards, re-laid out homes and paths.

## Steps

### 1. Score in BoardDeliveries (implementer) [after: -]
- Files: `systems/delivery/board_deliveries.gd`, `tests/delivery/board_score_test.gd`.
- Done when: each result adds its points to `score` (never below 0), `score_changed` is emitted on each change, and popups read "Word +N" / "Word −N" (no number for 0).
- Tests: `board_score_test.gd` builds a BoardDeliveries alone and calls the private `_result(name, null, Vector3.ZERO)` for each result (or drives a hand-over if simpler): score after handed_over is `points.handed_over`; a window from 0 stays 0; after handed_over then window it's 80 (read values from `points`); `score_changed` fired with the new value; `last_popup_text` contains "+100" and the word; a bonk popup has no "+". Each fails if points aren't added or the popup text is unchanged.

### 2. Shared progress ring and patience (implementer) [after: -]
- Files: move `entities/elf/hand_over_ring.gd` (+ `.uid`) to `common/components/progress_ring.gd`, class `ProgressRing`; `entities/elf/elf.gd` (type references, `hand_over_target()`); `systems/delivery/customer_spawner.gd`; `tests/delivery/patience_test.gd`; update `tests/elf/hand_over_test.gd` if it names the class.
- Done when: spawned customers have a patience ring counting down and coloured by share left; at zero they give up, `missed` goes up, `customer_gave_up` fires, and after the linger they shrink away and are freed, then a new customer spawns; patience pauses during a hand-over hold on that customer, with the patience ring hidden.
- Tests: `patience_test.gd` with a small `patience_time` (e.g. 2 s), small `respawn_delay`, on its own scene (floor, two GreyboxHomes, spawner): the ring is visible and green at the start; yellow and then red as time passes (read thresholds from the spawner); after `patience_time` the customer has `gave_up`, `missed == 1`, signal fired once; after linger + shrink the customer is freed and a new one waits. Pause: an elf holding a hand-over on a customer (press and hold its act key in range) for longer than the patience time doesn't make them give up, and their patience ring is hidden. Each check fails if the timer doesn't run, doesn't pause, or the cleanup doesn't happen. Run the headless `--import` after the class rename.

### 3. Warmer hand-over (implementer) [after: 2]
- Files: `entities/characters/character.gd` (`greet`, `stop_greeting`, `greet_bob`), `entities/elf/elf.gd` (`hand_over_time` 2.5, greet calls), `tests/elf/hand_over_test.gd`.
- Done when: during a hold the customer faces the elf and bobs; on cancel they stop (visual back to identity scale); on completion they catch as before. The hold takes 2.5 s.
- Tests: in `hand_over_test.gd`: mid-hold, the customer's forward points at the elf (within 20°) when they started facing away; their visual's scale changes between two frames mid-hold; after letting go, the visual scale is back to 1 within a few frames; the hold still completes at `hand_over_time` (read from the elf). Fail if greeting isn't called or never stops.

### 4. Score HUD and board wiring (main session) [after: 1, 2]
- Files: `ui/board_score/board_score.gd`, `levels/greybox_board/greybox_board.tscn`, `tests/board/board_test.gd`.
- Done when: the board shows the score top centre and updates on deliveries; Missed shows once someone gives up.
- Tests: in `board_test.gd`: the BoardScore exists with both exports non-null (catches the `node_paths` gotcha); after the scripted hand-over its label shows the new score.

### 5. Deeper yards and layout (main session) [after: 4]
- Files: `levels/greybox_board/greybox_board.tscn`, `tests/board/board_test.gd` (only if a layout check needs new numbers).
- Done when: board homes have yards about 4 m deep, everything fits on screen, paths reach each gate, and the existing board checks (yards inside the board, pile near the door, scripted hand-over) pass.
- Tests: the existing `board_test.gd` checks, plus: every customer home's `yard_depth` is at least 3.5.

## Out of scope / open questions
- A day timer, strikes and losing (next, once patience feels right).
- Whether a broken window or a lawn delivery should also cost patience or anger.
- Patience bonus points, perks, the knock-and-wait version of handing over.
- The numbers: points, patience, hold time and yard depth are starting values for playtesting.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1. Score | godot-implementer | 43k / 13 | board_deliveries_test compared popups word for word; now uses popup_text() |
| 2. Ring and patience | godot-implementer | 75k / 30 | none; added exports for ring colours and shrink time |
| 3. Warmer hand-over | godot-implementer | 73k / 14 | none; added greet_rate export |
| 4. HUD and wiring | main session | - | removed stale `= null` export lines the editor had saved on the bystanders |
| 5. Deeper yards | main session | - | also from the playtest: smaller settings label, popups and shouts; points as their own bigger line; no package icon over board customers |
