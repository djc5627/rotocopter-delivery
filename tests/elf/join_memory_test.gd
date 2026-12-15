extends GameTest
## PlayerJoin remembers who had which controller across a reload (Play
## again): a fresh PlayerJoin with fresh elves gives each elf its remembered
## controller back if it's still connected. Headless has no real joypads, so
## FakeJoin reports a list of connected ids instead. Joins are faked with
## handle_event, disconnects by calling the joy_connection_changed handler.

const ELF_SCENE := "res://entities/elf/elf.tscn"


## A PlayerJoin whose connected controllers are set by the test.
class FakeJoin extends PlayerJoin:
	var connected: Array[int] = []

	func _connected_joypads() -> Array[int]:
		return connected


var world: Node3D
var elf1: Elf
var elf2: Elf
var join: FakeJoin
var joins: Array = []


func run() -> void:
	PlayerJoin.forget_all()

	# First board: controller 0 joins elf 1, controller 4 joins elf 2.
	_build_world([0, 4])
	await wait_frames(3)
	check("nothing restored with an empty memory", elf1.joypad_id == -1 and elf2.joypad_id == -1 and joins.is_empty(),
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])
	join.handle_event(_press(0))
	join.handle_event(_press(4))
	check("controllers 0 and 4 join elves 1 and 2", elf1.joypad_id == 0 and elf2.joypad_id == 4,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])
	await _free_world()

	# Reload: fresh elves get their controllers back, with joined emitted.
	_build_world([0, 4])
	await wait_frames(3)
	check("after a reload elf 1 has controller 0 and elf 2 controller 4", elf1.joypad_id == 0 and elf2.joypad_id == 4,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])
	check("joined emitted for both restored elves", joins.size() == 2 and joins.has([elf1, 0]) and joins.has([elf2, 4]),
			str(joins))

	# Controller 4 disconnects: it's forgotten, even if a later list says
	# it's connected again.
	join._on_joy_connection_changed(4, false)
	await _free_world()
	_build_world([0, 4])
	await wait_frames(3)
	check("a disconnected controller is forgotten", elf1.joypad_id == 0 and elf2.joypad_id == -1,
			"elf 1 %d, elf 2 %d" % [elf1.joypad_id, elf2.joypad_id])
	await _free_world()

	# Controller 0 isn't connected at the reload: it isn't given out.
	_build_world([])
	await wait_frames(3)
	check("a controller not connected now isn't given out", elf1.joypad_id == -1 and elf2.joypad_id == -1 and joins.is_empty(),
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])
	await _free_world()

	# ...and it's forgotten, so plugging it back in doesn't restore it.
	_build_world([0])
	await wait_frames(3)
	check("a controller missing at a reload is forgotten", elf1.joypad_id == -1 and joins.is_empty(),
			"elf 1 %d, %d joins" % [elf1.joypad_id, joins.size()])
	await _free_world()

	# A remembered controller another elf already has isn't given twice.
	PlayerJoin.forget_all()
	_build_world([0])
	await wait_frames(3)
	join.handle_event(_press(0))
	await _free_world()
	_build_world([0], 0)
	await wait_frames(3)
	check("a controller another elf has isn't given to a second", elf1.joypad_id == -1 and elf2.joypad_id == 0 and joins.is_empty(),
			"elf 1 %d, elf 2 %d, %d joins" % [elf1.joypad_id, elf2.joypad_id, joins.size()])
	await _free_world()

	PlayerJoin.forget_all()


## Builds a world with elves 1 and 2 and a FakeJoin reporting
## [param connected]. [param elf2_joypad] is given to elf 2 before it's ready.
func _build_world(connected: Array[int], elf2_joypad := -1) -> void:
	joins.clear()
	world = Node3D.new()
	root.add_child(world)
	var scene := load(ELF_SCENE) as PackedScene
	elf1 = scene.instantiate()
	elf1.player_index = 1
	elf1.position = Vector3(-3, 0, 0)
	world.add_child(elf1)
	elf2 = scene.instantiate()
	elf2.player_index = 2
	elf2.position = Vector3(3, 0, 0)
	elf2.joypad_id = elf2_joypad
	world.add_child(elf2)
	# No floor: keep them from falling.
	for elf: Elf in [elf1, elf2]:
		elf.set_physics_process(false)
	join = FakeJoin.new()
	join.connected = connected
	join.joined.connect(func(elf: Elf, id: int) -> void: joins.append([elf, id]))
	world.add_child(join)


func _free_world() -> void:
	world.queue_free()
	await wait_frames(2)


func _press(device: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	return event
