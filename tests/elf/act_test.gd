extends GameTest
## Each elf's Grab button: Space for player 1, Enter for player 2, or A
## on its own controller only. The press that joins a controller doesn't act.
## Counts presses with Elf.grab_presses (one per press, not per frame held).

const ELF_SCENE := "res://entities/elf/elf.tscn"

var elf1: Elf
var elf2: Elf
var join: PlayerJoin


func run() -> void:
	_build_scene()
	await wait_frames(3)

	# Keyboard: Space is player 1's, Enter player 2's.
	await _key(KEY_SPACE, true)
	check("Space presses player 1's button", elf1.grab_presses == 1 and elf1.grab_held(),
			"%d presses, held %s" % [elf1.grab_presses, elf1.grab_held()])
	check("Space doesn't press player 2's", elf2.grab_presses == 0, "%d presses" % elf2.grab_presses)
	await wait_frames(5)
	check("holding Space counts once", elf1.grab_presses == 1, "%d presses" % elf1.grab_presses)
	await _key(KEY_SPACE, false)
	check("releasing Space lets go", not elf1.grab_held(), "still held")
	await _key(KEY_ENTER, true)
	check("Enter presses player 2's button", elf2.grab_presses == 1 and elf1.grab_presses == 1,
			"elf 1 %d, elf 2 %d" % [elf1.grab_presses, elf2.grab_presses])
	await _key(KEY_ENTER, false)
	await _key(KEY_KP_ENTER, true)
	check("keypad Enter presses player 2's button too", elf2.grab_presses == 2, "%d presses" % elf2.grab_presses)
	await _key(KEY_KP_ENTER, false)

	# Joining with A doesn't act.
	await _button(0, JOY_BUTTON_A, true)
	check("A on controller 0 joins elf 1", elf1.joypad_id == 0, "joypad %d" % elf1.joypad_id)
	await wait_frames(5)
	check("the join press doesn't act", elf1.grab_presses == 1 and not elf1.grab_held(),
			"%d presses, held %s" % [elf1.grab_presses, elf1.grab_held()])
	await _button(0, JOY_BUTTON_A, false)
	await _button(0, JOY_BUTTON_A, true)
	check("pressing A again after releasing acts", elf1.grab_presses == 2, "%d presses" % elf1.grab_presses)
	await _button(0, JOY_BUTTON_A, false)

	# Controller 1 joins elf 2; its A only acts for elf 2.
	await _button(1, JOY_BUTTON_A, true)
	await _button(1, JOY_BUTTON_A, false)
	check("controller 1 joins elf 2", elf2.joypad_id == 1, "joypad %d" % elf2.joypad_id)
	var before1 := elf1.grab_presses
	var before2 := elf2.grab_presses
	await _button(1, JOY_BUTTON_A, true)
	check("A on controller 1 acts only for elf 2", elf2.grab_presses == before2 + 1 and elf1.grab_presses == before1,
			"elf 1 %d→%d, elf 2 %d→%d" % [before1, elf1.grab_presses, before2, elf2.grab_presses])
	await _button(1, JOY_BUTTON_A, false)
	await _button(1, JOY_BUTTON_B, true)
	check("other buttons don't act", elf2.grab_presses == before2 + 1, "%d presses" % elf2.grab_presses)
	await _button(1, JOY_BUTTON_B, false)

	check("the elf collides with fences (layer 8)", elf1.collision_mask & Elf.FENCES_LAYER != 0,
			"mask %d" % elf1.collision_mask)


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
	join = PlayerJoin.new()
	world.add_child(join)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)


func _button(device: int, button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
