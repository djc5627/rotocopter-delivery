class_name Elf
extends CharacterBody3D
## A player's elf on the greybox board (placeholder body: a capsule with a
## pointy hat and a flat ring on the ground, both in the player's colour).
##
## It walks where its keys or its controller's left stick point, relative to
## the screen: up is away from the active camera (its flat forward). With no
## current Camera3D it falls back to world axes (up is -Z). It speeds up and
## slows down at acceleration, and turns to face the way it's walking (its
## front is -Z), keeping that facing when it stops.
##
## Keyboard: the "p<player_index>_left/right/up/down" actions. Controller:
## joypad_id (-1 for none, given out by PlayerJoin), read directly so no
## device number is baked into the input map.
##
## Sits on the "players" physics layer (7) and collides with the world,
## characters and other elves. Characters don't collide with it, so they block
## it without being pushed.

## Physics layer 7, named "players".
const PLAYERS_LAYER := 1 << 6
## Physics layer 1, the world (ground, homes, walls).
const WORLD_LAYER := 1

## Which player this is (1 or 2): picks the keyboard actions.
@export_range(1, 2) var player_index := 1
## The player's colour, for the hat and the ring.
@export var color := Color(1.0, 0.55, 0.1)
## Top walking speed, in m/s.
@export_range(0.0, 20.0, 0.1) var walk_speed := 4.0
## How quickly it reaches walk_speed and stops again, in m/s².
@export_range(0.1, 200.0, 0.5) var acceleration := 30.0
## How quickly it turns to face the way it's walking, in rad/s.
@export_range(0.1, 50.0, 0.1) var turn_speed := 12.0
## Stick tilt (0 to 1) below which the controller's stick is ignored.
@export_range(0.0, 0.9, 0.01) var stick_deadzone := 0.2

## The controller driving this elf, or -1 for none.
var joypad_id := -1

@onready var _hat: MeshInstance3D = $Visual/Hat
@onready var _ring: MeshInstance3D = $Visual/Ring


func _ready() -> void:
	add_to_group("players")
	collision_layer = PLAYERS_LAYER
	collision_mask = WORLD_LAYER | Character.CHARACTER_LAYER | PLAYERS_LAYER
	_apply_color()


func _physics_process(delta: float) -> void:
	var dir := move_direction()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(dir * walk_speed, acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= get_gravity().length() * delta
	if dir.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), turn_speed * delta)
	move_and_slide()


## The move input: the keyboard vector plus the controller's stick (if it has
## one), clamped to length 1. Up is negative y.
func move_input() -> Vector2:
	var p := "p%d_" % player_index
	var input := Input.get_vector(p + "left", p + "right", p + "up", p + "down")
	if joypad_id >= 0:
		var stick := _read_stick()
		if stick.length() >= stick_deadzone:
			input += stick
	return input.limit_length(1.0)


## The move input turned into a flat world direction (length 0 to 1) using the
## active camera's yaw, so up is away from the camera.
func move_direction() -> Vector3:
	var input := move_input()
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	var camera := get_viewport().get_camera_3d()
	if camera:
		var basis := camera.global_basis
		forward = Vector3(-basis.z.x, 0.0, -basis.z.z)
		if forward.length_squared() < 0.0001:
			# Looking straight down: the camera's up is the screen's up.
			forward = Vector3(basis.y.x, 0.0, basis.y.z)
		forward = forward.normalized()
		right = forward.cross(Vector3.UP)
	return right * input.x - forward * input.y


## The controller's left stick, raw (up is negative y).
func _read_stick() -> Vector2:
	return Vector2(Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_Y))


func _apply_color() -> void:
	for mesh: MeshInstance3D in [_hat, _ring]:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		mesh.material_override = material
