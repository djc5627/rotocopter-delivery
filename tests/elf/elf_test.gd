extends GameTest
## The elf (Elf) walks with its player's keys or its controller's stick,
## relative to the camera; turns to face its way; stops when released; is
## blocked by static bodies; never goes over walk_speed. Builds its own small
## scene: a floor, a camera looking along -Z, two elves and a wall.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const START_1 := Vector3(-3, 0, 0)
const START_2 := Vector3(3, 0, 0)
## The wall's front face (it's a box from z = -12.5 to -11.5).
const WALL_FACE_Z := -11.5

var camera: Camera3D
var elf1: Elf
var elf2: Elf


func run() -> void:
	_build_scene()
	await wait_frames(5)

	# Holding D moves player 1 toward +X and turns it to face +X.
	await _reset()
	_key(KEY_D, true)
	await wait_seconds(0.6)
	var moved := elf1.global_position - START_1
	check("D moves player 1 toward +X", moved.x > 1.0 and absf(moved.z) < 0.1, "moved %s" % moved)
	var facing := -elf1.global_basis.z
	check("player 1 turns to face +X", facing.dot(Vector3.RIGHT) > 0.95, "facing %s" % facing)
	check("D doesn't move player 2", elf2.global_position.distance_to(START_2) < 0.01,
			"moved %.3f m" % elf2.global_position.distance_to(START_2))

	# After releasing, it stops within walk_speed / acceleration (plus a few
	# frames) and keeps facing the way it walked.
	_key(KEY_D, false)
	await wait_seconds(elf1.walk_speed / elf1.acceleration)
	await wait_frames(3)
	var flat := Vector3(elf1.velocity.x, 0, elf1.velocity.z)
	check("stops after release", flat.length() < 0.01, "%.3f m/s" % flat.length())
	var stopped_at := elf1.global_position
	await wait_frames(5)
	check("doesn't coast on", elf1.global_position.distance_to(stopped_at) < 0.001,
			"moved %.4f m" % elf1.global_position.distance_to(stopped_at))
	facing = -elf1.global_basis.z
	check("keeps facing +X when stopped", facing.dot(Vector3.RIGHT) > 0.95, "facing %s" % facing)

	# Holding W moves player 1 away from the camera (-Z).
	await _reset()
	_key(KEY_W, true)
	await wait_seconds(0.5)
	_key(KEY_W, false)
	moved = elf1.global_position - START_1
	check("W moves player 1 away from the camera (-Z)", moved.z < -1.0 and absf(moved.x) < 0.1,
			"moved %s" % moved)

	# With the camera turned 90 degrees, W moves along the camera's flat
	# forward (-X) instead.
	camera.rotation.y = PI / 2
	await _reset()
	_key(KEY_W, true)
	await wait_seconds(0.5)
	_key(KEY_W, false)
	moved = elf1.global_position - START_1
	var cam_forward := -camera.global_basis.z
	cam_forward = Vector3(cam_forward.x, 0, cam_forward.z).normalized()
	check("W follows the turned camera's forward", moved.normalized().dot(cam_forward) > 0.98 and moved.length() > 1.0,
			"moved %s, camera forward %s" % [moved, cam_forward])
	camera.rotation.y = 0.0

	# The right arrow moves player 2 but not player 1.
	await _reset()
	_key(KEY_RIGHT, true)
	await wait_seconds(0.5)
	_key(KEY_RIGHT, false)
	moved = elf2.global_position - START_2
	check("right arrow moves player 2 toward +X", moved.x > 1.0, "moved %s" % moved)
	check("right arrow doesn't move player 1", elf1.global_position.distance_to(START_1) < 0.01,
			"moved %.3f m" % elf1.global_position.distance_to(START_1))

	# Its controller's stick moves it; another device's stick doesn't.
	elf1.joypad_id = 3
	await _reset()
	_stick(3, 1.0)
	await wait_seconds(0.5)
	_stick(3, 0.0)
	moved = elf1.global_position - START_1
	check("its controller's stick moves it", moved.x > 1.0, "moved %s" % moved)

	await _reset()
	_stick(5, 1.0)
	await wait_seconds(0.5)
	_stick(5, 0.0)
	check("another controller's stick doesn't move it", elf1.global_position.distance_to(START_1) < 0.01,
			"moved %.3f m" % elf1.global_position.distance_to(START_1))

	# Inside the deadzone it doesn't move.
	await _reset()
	_stick(3, elf1.stick_deadzone * 0.75)
	await wait_seconds(0.5)
	_stick(3, 0.0)
	check("a stick inside stick_deadzone doesn't move it", elf1.global_position.distance_to(START_1) < 0.01,
			"moved %.3f m at %.2f tilt" % [elf1.global_position.distance_to(START_1), elf1.stick_deadzone * 0.75])

	# Half tilt walks at half speed (analogue).
	await _reset()
	_stick(3, 0.5)
	await wait_seconds(0.5)
	var half_speed := Vector3(elf1.velocity.x, 0, elf1.velocity.z).length()
	_stick(3, 0.0)
	check("half tilt walks at half speed", absf(half_speed - elf1.walk_speed * 0.5) < 0.05,
			"%.2f m/s (walk_speed %.1f)" % [half_speed, elf1.walk_speed])

	# Keys and stick together never go over walk_speed.
	await _reset()
	_key(KEY_D, true)
	_stick(3, 1.0)
	var top := 0.0
	for i in 60:
		await wait_frames(1)
		top = maxf(top, elf1.velocity.length())
	_key(KEY_D, false)
	_stick(3, 0.0)
	check("speed never goes over walk_speed", top <= elf1.walk_speed + 0.001 and top > elf1.walk_speed * 0.9,
			"top %.3f m/s (walk_speed %.1f)" % [top, elf1.walk_speed])
	elf1.joypad_id = -1

	# Walking into the wall for 2 s leaves it in front of the wall.
	await _reset(Vector3(-3, 0, -8))
	_key(KEY_W, true)
	await wait_seconds(2.0)
	_key(KEY_W, false)
	var radius: float = (elf1.get_node("Shape").shape as CapsuleShape3D).radius
	var z := elf1.global_position.z
	check("reaches the wall but stays in front of it", z < WALL_FACE_Z + radius + 0.2 and z > WALL_FACE_Z + radius * 0.5,
			"z %.2f (wall face %.1f, radius %.2f)" % [z, WALL_FACE_Z, radius])


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60, 1, 60)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)

	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 3, 1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 1.5, WALL_FACE_Z - 0.5)
	world.add_child(wall)

	# Above and behind, pitched down, looking along -Z.
	camera = Camera3D.new()
	camera.position = Vector3(0, 10, 10)
	camera.rotation.x = deg_to_rad(-45.0)
	world.add_child(camera)
	camera.make_current()

	var scene := load(ELF_SCENE) as PackedScene
	elf1 = scene.instantiate()
	elf1.player_index = 1
	elf1.position = START_1
	world.add_child(elf1)
	elf2 = scene.instantiate()
	elf2.player_index = 2
	elf2.color = Color(0.2, 0.45, 1.0)
	elf2.position = START_2
	world.add_child(elf2)


## Puts the elves back at their starts (elf 1 at [param pos] if given),
## still and facing -Z.
func _reset(pos: Vector3 = START_1) -> void:
	for pair: Array in [[elf1, pos], [elf2, START_2]]:
		var elf: Elf = pair[0]
		elf.global_position = pair[1]
		elf.velocity = Vector3.ZERO
		elf.rotation = Vector3.ZERO
	await wait_frames(3)
	# Settling onto the floor can shift it a hair; measure from here.
	elf1.global_position = pos
	elf2.global_position = START_2


## Presses or releases a key (by key, not injected actions; see
## tests/CLAUDE.md).
func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## Sends a left-stick X motion from controller [param device].
func _stick(device: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
