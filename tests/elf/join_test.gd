extends GameTest
## Controllers join by button (PlayerJoin): a face-button press from a free
## controller gives it to the lowest-numbered elf without one; a disconnect
## frees that elf. Button presses go through Input.parse_input_event; a
## disconnect is faked by calling the handler connected to
## Input.joy_connection_changed (a real one can't happen headless).

const ELF_SCENE := "res://entities/elf/elf.tscn"

var elf1: Elf
var elf2: Elf
var join: PlayerJoin
var joins: Array = []
var leaves: Array = []


func run() -> void:
	_build_scene()
	await wait_frames(3)
	check("both elves start without a controller", elf1.joypad_id == -1 and elf2.joypad_id == -1,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])

	# A non-face button or a release doesn't claim.
	await _button(3, JOY_BUTTON_BACK, true)
	await _button(3, JOY_BUTTON_START, true)
	await _button(3, JOY_BUTTON_A, false)
	check("Back, Start or a release doesn't claim", elf1.joypad_id == -1 and elf2.joypad_id == -1 and joins.is_empty(),
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])

	# A on device 3 goes to elf 1 (lowest player_index, though elf 2 is first
	# in the tree); A on device 5 then goes to elf 2.
	await _button(3, JOY_BUTTON_A, true)
	check("A on device 3 gives elf 1 controller 3", elf1.joypad_id == 3 and elf2.joypad_id == -1,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])
	check("joined emitted for elf 1 and device 3", joins.size() == 1 and joins[0] == [elf1, 3], str(joins))
	await _button(5, JOY_BUTTON_A, true)
	check("A on device 5 then gives elf 2 controller 5", elf1.joypad_id == 3 and elf2.joypad_id == 5,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])

	# Pressing again on device 3 changes nothing.
	await _button(3, JOY_BUTTON_Y, true)
	check("pressing again on device 3 changes nothing", elf1.joypad_id == 3 and elf2.joypad_id == 5 and joins.size() == 2,
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])

	# A third controller with both elves taken changes nothing.
	await _button(9, JOY_BUTTON_B, true)
	check("a third controller doesn't claim", elf1.joypad_id == 3 and elf2.joypad_id == 5 and joins.size() == 2,
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])

	# A disconnect of an unused controller changes nothing.
	join._on_joy_connection_changed(9, false)
	check("an unused controller disconnecting changes nothing", elf1.joypad_id == 3 and elf2.joypad_id == 5 and leaves.is_empty(),
			"elf 1 %d, elf 2 %d, %d leaves" % [elf1.joypad_id, elf2.joypad_id, leaves.size()])

	# Device 3 disconnects: elf 1 is free again, and device 7 claims it.
	join._on_joy_connection_changed(3, false)
	check("disconnecting device 3 frees elf 1", elf1.joypad_id == -1 and elf2.joypad_id == 5,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])
	check("left emitted for elf 1", leaves == [elf1], str(leaves))
	await _button(7, JOY_BUTTON_X, true)
	check("device 7 then claims elf 1", elf1.joypad_id == 7 and elf2.joypad_id == 5,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var scene := load(ELF_SCENE) as PackedScene
	# Elf 2 first, so tree order and player_index disagree.
	elf2 = scene.instantiate()
	elf2.player_index = 2
	elf2.position = Vector3(3, 0, 0)
	world.add_child(elf2)
	elf1 = scene.instantiate()
	elf1.player_index = 1
	elf1.position = Vector3(-3, 0, 0)
	world.add_child(elf1)
	# No floor: keep them from falling.
	for elf: Elf in [elf1, elf2]:
		elf.set_physics_process(false)

	join = PlayerJoin.new()
	world.add_child(join)
	join.joined.connect(func(elf: Elf, id: int) -> void: joins.append([elf, id]))
	join.left.connect(func(elf: Elf) -> void: leaves.append(elf))


## Presses (or releases) [param button] on controller [param device] and waits
## for the event to be delivered.
func _button(device: int, button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
