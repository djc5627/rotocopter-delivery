extends GameTest
## TouchControls: a drag on the left half walks player 1's elf (with a
## deadzone), a touch on the right half holds its action button, one finger
## on each half works at once, player 2's elf is untouched, and a controller
## hides the controls and clears the elf's touch input.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"

var elf1: Elf
var elf2: Elf
var touch: TouchControls


func run() -> void:
	_build_scene()
	await wait_frames(3)
	var screen := root.get_visible_rect().size
	var left := Vector2(screen.x * 0.25, screen.y * 0.6)
	var right := Vector2(screen.x * 0.75, screen.y * 0.6)
	var radius := touch.joystick_radius
	check("controls shown when forced on", touch.visible and touch.are_controls_shown())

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

	# A touch on the right half holds the action button until it lifts.
	var presses := elf1.grab_presses
	await _touch(1, right, true)
	check("right touch holds elf 1's action", elf1.grab_held() and elf1.grab_presses == presses + 1,
			"held %s, %d presses" % [elf1.grab_held(), elf1.grab_presses - presses])
	await wait_frames(10)
	check("holding counts one press", elf1.grab_held() and elf1.grab_presses == presses + 1,
			"held %s, %d presses" % [elf1.grab_held(), elf1.grab_presses - presses])
	check("the right touch doesn't move elf 1", elf1.move_input() == Vector2.ZERO, str(elf1.move_input()))
	await _touch(1, right, false)
	check("lifting lets go", not elf1.grab_held(), "still held")
	check("elf 2's button untouched", elf2.grab_presses == 0 and not elf2.grab_held(),
			"%d presses" % elf2.grab_presses)

	# A tap that lifts before the next physics frame still presses once.
	presses = elf1.grab_presses
	var tap := InputEventScreenTouch.new()
	tap.index = 1
	tap.position = root.get_final_transform() * right
	tap.pressed = true
	Input.parse_input_event(tap)
	tap = tap.duplicate()
	tap.pressed = false
	Input.parse_input_event(tap)
	await wait_frames(3)
	check("a quick tap presses once", elf1.grab_presses == presses + 1 and not elf1.grab_held(),
			"%d presses, held %s" % [elf1.grab_presses - presses, elf1.grab_held()])

	# One finger on each half at once.
	presses = elf1.grab_presses
	await _touch(2, left, true)
	await _drag(2, left + Vector2(-radius, 0.0))
	await _touch(3, right, true)
	check("both halves at once: walks and acts",
			elf1.move_input().x < -0.5 and elf1.grab_held() and elf1.grab_presses == presses + 1,
			"move %s, held %s" % [elf1.move_input(), elf1.grab_held()])

	# A controller hides the controls and clears the elf's touch input.
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	Input.parse_input_event(button)
	await wait_frames(3)
	check("a controller hides the controls", not touch.are_controls_shown() and touch.is_using_gamepad())
	check("hiding clears elf 1's touch input",
			elf1.touch_move == Vector2.ZERO and not elf1.touch_grab
			and elf1.move_input() == Vector2.ZERO and not elf1.grab_held(),
			"move %s, act %s" % [elf1.move_input(), elf1.grab_held()])
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	await wait_frames(2)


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


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	# Events arrive in window pixels; the stretch maps them to the viewport.
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	await wait_frames(2)
