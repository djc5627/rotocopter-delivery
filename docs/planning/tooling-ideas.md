# Tooling Ideas (shelved)

Development-only tools that would make tuning easier. None of these is planned for a version yet; pick one up when tuning starts to feel slow.

## Tuning while the game runs

Today's no-code way to tune:

1. Turn on **Debug → Synchronize Scene Changes** in the editor.
2. Run the game from the editor.
3. Edit **Cart**, **CameraRig** or **TestChunk** in the **Local** scene tree (not the Remote tab).
4. Changes reach the running game live.
5. Save with Ctrl+S to keep them in `levels/test_ride.tscn`.

Edits made in the **Remote** tab only change the running copy and are lost when the game stops.

## In-game tuning panel + `CartTuning` resource

- Move the cart's feel values (speed, steering, look) into a `CartTuning` Resource saved as `data/cart_tuning.tres`. The cart reads its numbers from it.
- An F4 debug panel would show a slider for each value, and a **Save** button would write the file with `ResourceSaver.save()`. `res://` is writable when you run from the editor.
- This also sets up cart upgrades or alternate carts later: each one is just another tuning file.
- Debug builds only, like the F3 overlay (`ui/debug/`).

## MIDI knob controller (M-Wave FM-1)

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

**First step when picking this up**

Run a tiny headless or debug script that prints `OS.get_connected_midi_inputs()` and every `InputEventMIDI` it receives. Turn each knob to learn:

1. Whether the device is detected.
2. The controller number of each knob.
3. Whether the knobs are absolute or relative.
