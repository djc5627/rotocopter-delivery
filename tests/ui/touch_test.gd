extends GameTest
## TouchControls: a drag on the left half walks player 1's elf (with a
## deadzone), a touch on the right half holds Use (inner part) or Grab (outer
## part) and never the other, even if it slides across, the joystick and both
## buttons work at once, player 2's elf is untouched, and a controller hides
## the controls and clears the elf's touch input.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"

var elf1: Elf
var elf2: Elf
var touch: TouchControls
## Elf 1's press counts at the last _count_presses().
var _grabs := 0
var _uses := 0


func run() -> void:
	_build_scene()
	await wait_frames(3)
	var screen := root.get_visible_rect().size
	var left := Vector2(screen.x * 0.25, screen.y * 0.6)
	var grab := touch.grab_center()
	var use := touch.use_center()
	var radius := touch.joystick_radius
	check("controls shown when forced on", touch.visible and touch.are_controls_shown())
	check("Use is the inner part, Grab the outer", screen.x * 0.5 < use.x and use.x < touch.split_x()
			and touch.split_x() < grab.x and grab.x < screen.x,
			"use %.0f, split %.0f, grab %.0f of %.0f" % [use.x, touch.split_x(), grab.x, screen.x])

	# Everything at rest is within a thumb's reach of its side.
	var stick := touch.joystick_center()
	var ring := touch.action_ring_radius
	check("the joystick rests by the left edge", stick.x - radius >= 0.0 and stick.x - radius < 40.0, str(stick))
	check("Grab rests by the right edge", grab.x + ring <= screen.x and grab.x + ring > screen.x - 40.0, str(grab))
	check("Use is right beside Grab, not touching it", grab.x - use.x > ring * 2.0 and grab.x - use.x < ring * 2.5,
			"%.0f apart" % (grab.x - use.x))

	# Drag right on the left half: the elf walks right, and lifting stops it.
	var start_x := elf1.global_position.x
	await _touch(0, left, true)
	await _drag(0, left + Vector2(radius * 0.8, 0.0))
	check("left drag right moves elf 1 right", elf1.move_input().x > 0.5 and absf(elf1.move_input().y) < 0.1,
			str(elf1.move_input()))
	await wait_frames(20)
	check("elf 1 walks that way", elf1.global_position.x > start_x + 0.2,
			"%.2f -> %.2f" % [start_x, elf1.global_position.x])
	check("elf 2 doesn't move", elf2.move_input() == Vector2.ZERO, str(elf2.move_input()))
	await _drag(0, left + Vector2(0.0, -radius * 3.0))
	check("dragging up moves elf 1 up (full tilt)", elf1.move_input().y < -0.9 and absf(elf1.move_input().x) < 0.1,
			str(elf1.move_input()))
	await _touch(0, left + Vector2(0.0, -radius * 3.0), false)
	check("lifting stops elf 1", elf1.move_input() == Vector2.ZERO and elf1.touch_move == Vector2.ZERO,
			str(elf1.move_input()))

	# Within the deadzone nothing moves; just past it, it does.
	await _touch(0, left, true)
	await _drag(0, left + Vector2(radius * touch.joystick_deadzone * 0.6, 0.0))
	check("a drag within the deadzone doesn't move elf 1", elf1.move_input() == Vector2.ZERO,
			str(elf1.move_input()))
	await _drag(0, left + Vector2(radius * touch.joystick_deadzone * 1.5, 0.0))
	check("just past the deadzone it moves", elf1.move_input().x > 0.0, str(elf1.move_input()))
	await _touch(0, left, false)

	# A finger in each part holds only its own button until it lifts.
	_count_presses()
	await _touch(1, grab, true)
	_check_buttons("a touch on Grab", true, false, 1, 0)
	await wait_frames(10)
	_check_buttons("holding Grab on", true, false, 1, 0)
	check("a touch on Grab doesn't move elf 1", elf1.move_input() == Vector2.ZERO, str(elf1.move_input()))
	await _touch(1, grab, false)
	_check_buttons("lifting off Grab", false, false, 1, 0)
	_count_presses()
	await _touch(1, use, true)
	_check_buttons("a touch on Use", false, true, 0, 1)
	await wait_frames(10)
	_check_buttons("holding Use on", false, true, 0, 1)
	check("a touch on Use doesn't move elf 1", elf1.move_input() == Vector2.ZERO, str(elf1.move_input()))
	await _touch(1, use, false)
	_check_buttons("lifting off Use", false, false, 0, 1)

	# The parts meet at split_x, right across the screen's height.
	_count_presses()
	await _touch(1, Vector2(touch.split_x() - 5.0, screen.y * 0.9), true)
	_check_buttons("just inside the split", false, true, 0, 1)
	await _touch(1, Vector2(touch.split_x() - 5.0, screen.y * 0.9), false)
	await _touch(1, Vector2(touch.split_x() + 5.0, screen.y * 0.9), true)
	_check_buttons("just outside the split", true, false, 1, 1)
	await _touch(1, Vector2(touch.split_x() + 5.0, screen.y * 0.9), false)

	# A tap that lifts before the next physics frame still presses once.
	_count_presses()
	_tap(1, grab)
	await wait_frames(3)
	_check_buttons("a quick tap on Grab", false, false, 1, 0)
	_tap(1, use)
	await wait_frames(3)
	_check_buttons("a quick tap on Use", false, false, 1, 1)

	# A finger keeps the button it landed on, wherever it slides.
	_count_presses()
	await _touch(1, use, true)
	await _drag(1, grab)
	_check_buttons("sliding from Use onto Grab", false, true, 0, 1)
	await _touch(2, grab, true)
	_check_buttons("a second finger then takes Grab", true, true, 1, 1)
	await _touch(1, grab, false)
	_check_buttons("lifting the slid finger lets go of Use only", true, false, 1, 1)
	await _drag(2, use)
	_check_buttons("sliding from Grab onto Use", true, false, 1, 1)
	await _touch(2, use, false)
	_check_buttons("lifting both", false, false, 1, 1)

	check("elf 2's buttons untouched", elf2.grab_presses == 0 and elf2.use_presses == 0
			and not elf2.grab_held() and not elf2.use_held(),
			"%d grabs, %d uses" % [elf2.grab_presses, elf2.use_presses])

	# The joystick and both buttons at once.
	_count_presses()
	await _touch(2, left, true)
	await _drag(2, left + Vector2(-radius, 0.0))
	await _touch(3, grab, true)
	await _touch(4, use, true)
	check("the joystick still walks with both buttons held", elf1.move_input().x < -0.5,
			str(elf1.move_input()))
	_check_buttons("two fingers and the joystick", true, true, 1, 1)

	# A controller hides the controls and clears the elf's touch input.
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	Input.parse_input_event(button)
	await wait_frames(3)
	check("a controller hides the controls", not touch.are_controls_shown() and touch.is_using_gamepad())
	check("hiding clears elf 1's touch input",
			elf1.touch_move == Vector2.ZERO and not elf1.touch_grab and not elf1.touch_use
			and elf1.move_input() == Vector2.ZERO and not elf1.grab_held() and not elf1.use_held(),
			"move %s, grab %s, use %s" % [elf1.move_input(), elf1.grab_held(), elf1.use_held()])
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	await wait_frames(2)


## Starts counting elf 1's presses from here.
func _count_presses() -> void:
	_grabs = elf1.grab_presses
	_uses = elf1.use_presses


## Checks what elf 1 holds, and its presses since _count_presses().
func _check_buttons(label: String, grab_held: bool, use_held: bool, grabs: int, uses: int) -> void:
	var got := [elf1.grab_held(), elf1.use_held(), elf1.grab_presses - _grabs, elf1.use_presses - _uses]
	check("%s: grab %s, use %s" % [label, "held" if grab_held else "up", "held" if use_held else "up"],
			got == [grab_held, use_held, grabs, uses],
			"grab held %s, use held %s, %d grabs, %d uses" % got)


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	var scene := load(ELF_SCENE) as PackedScene
	elf1 = scene.instantiate()
	elf1.position = Vector3(-3, 0, 0)
	world.add_child(elf1)
	elf2 = scene.instantiate()
	elf2.player_index = 2
	elf2.position = Vector3(3, 0, 0)
	world.add_child(elf2)
	touch = (load(CONTROLS_SCENE) as PackedScene).instantiate()
	touch.always_show = true
	world.add_child(touch)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	# Events arrive in window pixels; the stretch maps them to the viewport.
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)


## Touches and lifts within one frame.
func _tap(index: int, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = root.get_final_transform() * at
		event.pressed = pressed
		Input.parse_input_event(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	# Events arrive in window pixels; the stretch maps them to the viewport.
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	await wait_frames(2)
