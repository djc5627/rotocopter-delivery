class_name MenuPush
extends RefCounted
## Reads the pushes and presses that work a menu, from any player: W, A, S, D, the
## arrows, and any controller's d-pad or left stick; Enter, Space or any controller's A.
##
## Each menu keeps its own, and gives it every event with read(), also while it's
## hidden, so a stick already held as it opens doesn't count.

## For how many physics frames a press read here, or one held since a pause, can still show
## up as an elf's (Elf.grab_pressed()).
const ECHO_FRAMES := 3

## How far a stick must be pushed to count.
var threshold := 0.5
## How far back it must come before it can count again.
var release := 0.3

## How far each controller's left stick is pushed, and the push it counts as, by device.
var _sticks := {}
var _pushes := {}
## The physics frame up to which an elf's press is an echo.
var _echo_until := -1


func _init(stick_threshold := 0.5, stick_release := 0.3) -> void:
	threshold = stick_threshold
	release = stick_release


## The way [param event] newly pushes (x: -1 left, 1 right; y: -1 up, 1 down), or
## zero. A held key, button or stick is one push.
func read(event: InputEvent) -> Vector2i:
	const WAYS := {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}
	const DPAD := {JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
			JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN}
	if event is InputEventKey:
		for way: String in WAYS:
			if event.is_action_pressed("p1_" + way) or event.is_action_pressed("p2_" + way):
				return WAYS[way]
		return Vector2i.ZERO
	var button := event as InputEventJoypadButton
	if button:
		return DPAD.get(button.button_index, Vector2i.ZERO) if button.pressed else Vector2i.ZERO
	var motion := event as InputEventJoypadMotion
	if motion == null or motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return Vector2i.ZERO
	var stick: Vector2 = _sticks.get(motion.device, Vector2.ZERO)
	stick[0 if motion.axis == JOY_AXIS_LEFT_X else 1] = motion.axis_value
	_sticks[motion.device] = stick
	var before: Vector2i = _pushes.get(motion.device, Vector2i.ZERO)
	var now := before
	# Only the way it leans most, so a sideways push that drifts up is just sideways.
	var most := stick.abs().max_axis_index()
	if absf(stick[most]) >= threshold:
		now = Vector2i.ZERO
		now[most] = int(signf(stick[most]))
	elif absf(stick[most]) < release:
		now = Vector2i.ZERO
	_pushes[motion.device] = now
	return now if now != before else Vector2i.ZERO


## Call it when a press was read from its event, or the game goes on after a pause: an elf's
## press right after that is the same one, or was made in the pause menu.
func expect_echo() -> void:
	_echo_until = Engine.get_physics_frames() + ECHO_FRAMES


## Whether an elf's press now would be such an echo.
func is_echo() -> bool:
	return Engine.get_physics_frames() <= _echo_until


## True when [param event] newly presses Enter, Space or any controller's A. Not
## ui_accept, which only hears the first controller.
static func is_accept(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key:
		return key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var button := event as InputEventJoypadButton
	return button != null and button.pressed and button.button_index == JOY_BUTTON_A
