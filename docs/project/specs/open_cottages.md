# Spec: open cottages
Status: built (2026-12-19). Branch: `feature/open-cottages`.

## Goal

The bag-and-stored-bins playtest is done (2026-12-19). This is the step the roadmap called "Roaming customers", cut down with the user to something smaller. Customers don't roam. The cottages lose their fences, gates and mailboxes and stand open on the board:

- Customers still come out at a cottage, as now. They stand a step out in front of the door and wait there.
- A box is delivered by the hand-over hold (+100), or by a throw. A throw scores **+60** when it hits the customer (who picks it up) or lands on the open ground in front of the cottage (the invisible lawn, as today). The mailbox hold is gone with the mailboxes.
- Nothing fences the cottages, so nothing makes them safe any more. Beetles can walk right up to the two cottages across the creek (Home2, Home4), and a box lying there can be eaten.
- The cottages stay where they are on Wild, so the walks and the day's tuning are unchanged.

Roaming customers is dropped from the roadmap. The next spec after this one is the day flow and money (no patience meter, timed days with a money target; see the 2026-12-19 note in `decisions.md` once logged).

Design refs:
- `docs/project/roadmap.md` "Next: gather and fight";
- the gather-and-fight direction (decisions.md, 2026-12-19: houseless customers, a small post office).

## Rules

Every number is a starting value to tune in play.

### Homes (`Home`, `world/neighbourhood/home.gd`)
- **`@export var has_mailbox := true`** (group Front). Off: no mailbox post is built: no mesh, no collision shape and no mailbox zone. `get_mailbox()` and `get_mailbox_zone()` return null. The lawn zone no longer widens to take in a mailbox.
- **`@export_range(0.0, 5.0, 0.05) var customer_distance := 0.0`** (m, group Front): how far in front of the doorstep's front edge a waiting customer stands. `customer_spot() -> Transform3D` gives that spot in world space, facing out (+Z of the home), on the ground. At 0 it's the doorstep's middle, so every existing home keeps today's spot.
- **Without a yard** (`has_yard = false`), as the code already does: no fence or gate, not in group `yards`, so not a safe zone. The lawn zone still reaches `yard_depth` out from the front wall, so on Wild the invisible lawn stays 3 m deep.
- `DistanceDebug.gate_point()` already falls back to a point in front of the door without a yard. That's unchanged.

### Delivering
- **Hand-over:** unchanged (+100), at the customer wherever they stand.
- **Mailbox hold:** an elf's hold only starts at a mailbox that exists. `ElfHandOver`, `SoftLock`, `ElfThrow` and `Deliveries` must cope with a home whose `get_mailbox()` / `get_mailbox_zone()` is null: no mailbox hold, no aim at a mailbox, and no mailbox landing.
- **Lawn:** the "lawn" result scores **60** (was 30), everywhere. That covers a throw that hits a waiting customer who doesn't catch and drops at their feet, and a box landing loose in a waiting customer's lawn or porch zone. Popups and colours are unchanged.
- **Wrong item, window, bonk** and the rest are unchanged.

### Customers (`CustomerSpawner`)
- A new customer stands at `home.customer_spot()` instead of the doorstep marker's transform. Everything else (phases, patience, giving up, the balloon) is unchanged.
- Patience is unchanged here. The next spec removes it, so don't tune it.

### Wild
- All four cottages: `has_yard = false`, `has_mailbox = false`, `customer_distance = 1.0`. `yard_depth` stays 3.0 (the lawn's depth).
- Nothing else moves. Bystanders stay where they are.
- The village safe zone is unchanged, so Home1 and Home3 (on the village side) are still out of the beetles' reach. Home2 and Home4 are not.

## Where it fits

- `world/neighbourhood/home.gd` (`@tool`): `has_mailbox`, `customer_distance`, `customer_spot()`. Generated nodes stay ownerless, as now.
- `entities/elf/elf_hand_over.gd`, `entities/elf/soft_lock.gd`, `entities/elf/elf_throw.gd`, `systems/delivery/deliveries.gd`: null checks for a home without a mailbox; `deliveries.gd` lawn points 60.
- `systems/delivery/customer_spawner.gd`: `_spawn` places at `customer_spot()`.
- `levels/greybox_board/layouts/wild.tscn`: the four homes' exports.
- Tests that lean on Wild's yards or mailboxes: `tests/board/board_test.gd` (deep yards), `tests/hazards/pest_patrol_test.gd` (`_safe_edge` uses Home1's yard), `tests/hazards/safe_zones_test.gd` (yards on the board), `tests/layouts/layouts_test.gd` and `tests/layouts/wild_test.gd`. Tests that build their own homes (`home_test`, `mailbox_hold_test`, `deliveries_test` and the like) keep yards and mailboxes, since `Home` still supports them.

## Steps

### 1. Homes without a mailbox, and the customer spot (implementer) [after: -]
- Files: `world/neighbourhood/home.gd`, `tests/neighbourhood/home_test.gd` (or a new `tests/neighbourhood/open_home_test.gd`).
- Done when: a Home with `has_mailbox = false` builds no mailbox (mesh, shape or zone), its getters return null, and its lawn zone keeps the width of the house; `customer_spot()` sits `customer_distance` in front of the doorstep's front edge, facing out; homes with the defaults are unchanged.
- Tests:
  - A home with `has_mailbox = false`: no node named "Mailbox" under it, `get_mailbox()` and `get_mailbox_zone()` are null, and no collision shape named "Mailbox". Fails if the flag is ignored.
  - The same home with `has_yard = false`: not in group `yards`, no fence (`get_fence()` empty or null), and its lawn zone reaches `yard_depth` out from the front wall.
  - `customer_spot()` with `customer_distance = 1.0`: 1.0 m (±0.01) in front of the doorstep's front edge, in the home's +Z, with its basis facing +Z of the home. Fails if the distance is measured from the wrong place.
  - A default home: the mailbox is there, and `customer_spot()` is the doorstep marker's position.

### 2. Delivering without mailboxes (implementer) [after: 1]
- Files: `entities/elf/elf_hand_over.gd`, `entities/elf/soft_lock.gd`, `entities/elf/elf_throw.gd`, `systems/delivery/deliveries.gd`, `systems/delivery/customer_spawner.gd`, plus any test whose lawn value is hard-coded (read it from `Deliveries` instead). New `tests/delivery/open_home_test.gd`.
- Done when: on a home with no mailbox and no yard, an elf can hand over and throw, nothing errors, no mailbox hold starts, a throw hitting the customer scores lawn (60), a box landing in the lawn zone scores lawn, and spawned customers stand at `customer_spot()`.
- Tests (`open_home_test`, a world built in the test with one open home and a CustomerSpawner):
  - The spawned customer stands at the home's `customer_spot()` (flat distance < 0.05 m). Fails if the spawner still uses the doorstep.
  - An elf carrying the right box, standing where the mailbox would have been, holds the button: no hold starts and no error. Fails if the hold code reads a null mailbox.
  - A throw that hits the customer: result "lawn", +60. Fails if the lawn value wasn't changed.
  - A box landing loose 2 m in front of the door, beside the customer: result "lawn".
  - With the aim assist on (`SoftLock`), facing the open home: it locks the customer, never a mailbox, with no error.
  - The hand-over hold still scores +100.

### 3. Wild: open cottages (main session) [after: 2]
- Files: `levels/greybox_board/layouts/wild.tscn` (the four homes: `has_yard = false`, `has_mailbox = false`, `customer_distance = 1.0`), and the board tests that leaned on Wild's yards: `board_test` (the deep-yard checks become: no home has a yard or mailbox, and each lawn zone is about 3 m deep), `pest_patrol_test` (`_safe_edge` builds its own home with a yard instead of using Home1), `safe_zones_test` (yard checks on a home it builds itself; on the board, check that no home is in `yards`), `layouts_test` (homes reachable at `gate_point`, no yard counts), `wild_test` (the four cottages are open: no yard, no mailbox, `customer_distance` 1.0). Reload Wild in the editor afterwards and check the overrides survived an editor save.
- Done when: on Wild the cottages have no fence, gate or mailbox; customers wait a step in front of the door; and the full suite passes.
- **Playtest.**

### 4. Docs (docs-keeper) [after: 3]
- Roadmap: replace "Roaming customers" with this step, ticked, and say roaming was dropped (user's call, 2026-12-19). Add the day flow and money change as next (from memory: no patience meter, timed days, a money target counting that day's earnings, money kept between days, a cap on waiting customers once patience goes).
- Decisions: open cottages; lawn 60; roaming dropped; no safe area at the cottages.

## Out of scope / open questions
- Roaming customers: dropped.
- Moving the cottages or shrinking the board.
- Patience, money, timed days: the next spec.
- Showing the invisible lawn on the ground. Try it if throws feel random.
- A safe area at the cottages, if the far-side cottages turn out too hard.

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
|---|---|---|---|
| 1 | godot-implementer | 44k / 17 | None. Kept its spot formula: the doorstep middle at 0, the front edge plus the distance above 0 (no home uses a value in between). |
| 2 | godot-implementer | 106k / 42 | None. It also moved SoftLock.home_of's fallback onto customer_spot() (otherwise a customer standing much past 1.1 m would fall outside DOORSTEP_REACH). |
| 3 | main session | - | Board tests that used Wild's yards now build a fenced home themselves (pest_patrol_test swaps Home1 for one; safe_zones_test checks the yard on a turned home it builds). layouts_test needed no change. |
