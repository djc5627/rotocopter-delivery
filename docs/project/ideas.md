# Ideas for Later

Good ideas that aren't planned for a version yet. When one is picked up, move it to the [roadmap](roadmap.md) or just build it.

## Game ideas

- **For the race** (see [the race](../design/vision.md#the-race)), after its prototype. The first three are suggestions, not agreed:
  - **Copter parts as slots:** the copter needs a rotor, an engine, wheels and so on, and each can be filled by different versions. A hard order gets a fine rotor; an umbrella or a scrap rotor is easier to get and flies oddly. Missing the fine one isn't missing a rotor, and which versions turn up makes each run's copter different
  - **A missed part comes round again:** another customer offers it a day or two later, or the raider turns out to have it
  - **Events in the evening paper:** tomorrow's chances are announced the night before, so luck is something you plan around
  - **Saving between days:** closing the game loses the run today. It matters once runs are longer than one sitting
- Full copter flight and the vertical layer
- The Old Clock and the true ending
- Corruption zones and corrupted chunks
- Odd packages (story packages with twists)
- Full Drifter roster (8–10) and all copter parts (4–5)
- The doorless house mystery
- More carts / vehicles as sidegrades
- Full newspaper sections, final edition wall
- Expanded hub town
- Daily challenge seeds
- Scaling difficulty mode for replay ("Overtime" modifiers)
- Customer win-backs and damage warnings
- Story packages, trick throws, bank shots
- A perk or skill that lets you throw into the mailbox (on the board, a mailbox is only a walk-up hold for now)
- Proper character skeletons with physical-bone ragdolls
- **More pest types** (snatchers, nibblers, blockers), one at a time later. Pests are the first troublemaker after the raider (see [mechanics](../built/mechanics.md#pests))
- **Pests that go after customers** (pests only go after packages for now)
- **Tips for bonks, and upgrades** (broom, stun bell, decoy boxes, sturdier boxes), which come with between-day choices
- **Pests going round walls:** pests move in straight lines with fence hops, as the thief does. If routes or chases get stuck on a layout's walls, revisit
- **Late-day pests:** whether pests should thin out late in the day, or come in waves. Tune after the first playtest
- **Keep a box's health when a pest is knocked off:** for now a box's health resets to full (see [mechanics](../built/mechanics.md#pests))
- **Customers come out for their package** (board, to try after the slower-movement playtest): they wait indoors, not on the doorstep, and come out to collect a delivered package. How it was delivered sets how safe it is from the thief while they do: on the lawn they're slow to come out, so the thief has a chance at it; in the mailbox, a thief is less likely to go for it; knocking to hand it over, or leaving it on the doorstep, brings them out faster. Delivering then also means protecting the package until it's collected.
- **A packing chain at the post office:** **built** on `feature/packing` (see [mechanics](../built/mechanics.md#the-post-office)): customers order a lamp, a spore jar or a fishbowl, the elf fetches the item from its bin, packs it at a table with a hold, and the box goes to a counter. The big fishbowl box carried slowly and threw short, until 2026-12-22, when it became a normal box. Fragile packages are now on the [roadmap](roadmap.md#4-recipes-and-box-types) as a fancy box the player chooses, and carrying a stack is step 5.
- **Upgrades for carrying:** walking faster with a package, which matters now that carrying slows an elf (see [mechanics](../built/mechanics.md#deliveries-on-the-board)).
- **Patience by distance** (*dropped 2026-12-21*): patience that grew with a home's walk from the counter. Dropped because patience itself is gone: customers wait until served, and the day is a clock with waves (see [decisions](decisions.md), day flow and money).
- **A reason to prep and plan:** the playtest liked the idea of preparing and planning a route, so that's still wanted, but stocking up has to cost something for it to matter. For example, the post office is far away or only open at times, and routes are planned before setting out. The handcart was deleted after the playtest (its [spec](specs/handcart.md) is kept), but it was the thing you loaded up and pushed, so it could be a starting point.

## Small follow-ups (parked)

Smaller things set aside while building, to pick up any time:

- **Combo HUD:** show the current combo on screen.
- **Custom app icon** for the desktop and web builds.
- **Reward for sneaking up behind a pest:** a longer stun, or more points, when an elf knocks over a pest it came up on from behind (see [mechanics](../built/mechanics.md#pests)). Pests see all round now (round 2 of combat), so this idea no longer has a way to get behind one; it would need a reason to reach one from the side.
- **Losing a pest by breaking line of sight:** a pest that loses sight of its target (sight is a circle now, so this would mean stepping out of its range, not its cone) gives up and goes back to its beat, rather than only losing track by distance. Would need a line-of-sight memory time.
- **itch.io uploads:** publish builds to itch.io as well (needs an itch.io API key).
- **Several builds on GitHub Pages:** keep main's build at the root and put each branch's latest build under `branch/<name>/`, via a `gh-pages` branch. Needs a Pages source setting change, a root service worker that skips `branch/`, a different app name per build, and pruning of old branches.

## Tooling ideas

Development-only tools that would make tuning easier. Pick one up when tuning starts to feel slow.

### In-game tuning panel + `CartTuning` resource

_The cart these tune was deleted with the street prototype, so they'd need a board target (such as an elf) to come back._

- Move the cart's feel values (speed, steering, look) into a `CartTuning` Resource saved as `data/cart_tuning.tres`. The cart reads its numbers from it.
- An F4 debug panel would show a slider for each value, and a **Save** button would write the file with `ResourceSaver.save()`. `res://` is writable when you run from the editor.
- This also sets up cart upgrades or alternate carts later: each one is just another tuning file.
- Debug builds only, like the F3 overlay (`ui/debug/`).

### MIDI knob controller (M-Wave FM-1)

The idea is to turn physical knobs to change tuning values while driving.

**How it would work**

- Godot reads MIDI natively, with no plugin. Call `OS.open_midi_inputs()`, then handle `InputEventMIDI` in `_input`.
- A knob sends a Control Change message: `message == MIDI_MESSAGE_CONTROL_CHANGE`, with `controller_number` as the knob ID and `controller_value` from 0–127.
- A debug-only script maps each knob to a setting and a range. For example, knob 1 → `cart.cruise_speed` over 4–20 m/s, and knob 2 → `steer_speed`. It applies the value to the running cart straight away and shows it on the F3 overlay.
- **Saving:** changes made in the running game don't flow back into the editor. The values have to be saved to `cart_tuning.tres` on a key press, so this depends on the `CartTuning` resource above.

**Open questions and risks**

- **Not checked yet:** whether the FM-1 shows up as a standard USB MIDI device.
- **Only one program at a time:** on Windows, usually only one program can open a MIDI device. Close any music software (DAW) using it before playing.
- **Endless knobs:** if the knobs are endless encoders, they send relative values ("up a bit / down a bit", often around 64 or as 1/127) instead of a position. The script would need to add these up rather than map them straight to a value.
- **Editor sliders:** driving the editor's own Inspector from the knobs, with the game stopped, would need an EditorPlugin. That's more work, and live game tuning gives the same thing.

#### Editor plugin: assign any Inspector field to a knob

Goal: bind any editor field to a knob without writing code, and see at a glance what each knob does.

**Assigning a knob**

1. **Right-click → "Assign to knob"** (preferred). Right-click a field in the Inspector and pick a knob. This needs checking: Godot's `EditorContextMenuPlugin` covers the scene tree, FileSystem and script editor, but it may not offer a slot for Inspector fields.
2. **Learn mode** (reliable fallback). Click **Learn** in the dock, change a value in the Inspector, then turn a knob. The plugin listens to the Inspector's `property_edited` signal and uses `EditorInterface.get_inspector().get_edited_object()` to see which field changed. It then binds that node and property to the knob it hears next.
3. **Small knob button** (alternative). An `EditorInspectorPlugin` adds a little knob button next to every number field. Clicking it opens the assign menu.

**Knob dock**

A panel on the side of the editor would show one row per knob:

- The knob number, the node and the property, for example `Cart.cruise_speed`.
- The current value and the knob's min/max range, which you can edit.
- A live bar that moves as you turn the knob.
- An unassign button.

**Where things are stored**

- The assignments live in a `MidiKnobMap` Resource, for example `addons/knob_tuner/knob_map.tres`. The nodes are stored as paths relative to the edited scene.
- The plugin should be its own addon, `addons/knob_tuner/`, so it stays out of the game's code.

**How values reach the game and get saved**

- The editor plugin owns the MIDI device. The game doesn't open it, because only one program can use the device at a time.
- A knob turn sets the property through `EditorUndoRedoManager`, so it can be undone and marks the scene as changed.
- With **Debug → Synchronize Scene Changes** on, the edit should reach the running game live. Ctrl+S then saves it into the scene file.
- That removes the need for a separate save step (and for the `CartTuning` file) just for knob tuning.

**Still to check**

- Whether an EditorPlugin receives `InputEventMIDI` while the game window has focus.
- Whether property changes made through `EditorUndoRedoManager` are picked up by Synchronize Scene Changes.

If either fails, the fallback is game-side MIDI with a save key, as above.

**First step when picking this up**

Run a tiny headless or debug script that prints `OS.get_connected_midi_inputs()` and every `InputEventMIDI` it receives. Turn each knob to learn:

1. Whether the device is detected.
2. The controller number of each knob.
3. Whether the knobs are absolute or relative.
