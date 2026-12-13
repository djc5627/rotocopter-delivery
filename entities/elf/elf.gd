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
## One action button: the "p<player_index>_act" key, or A on its own
## controller. act_pressed() is true on the physics frame it goes down,
## act_held() while it's down. The press that joins a controller doesn't
## count: the button is ignored until it's been released once.
##
## The button does one thing a frame, picked by _handle_act(): empty-handed
## within pickup_range of a PackagePile, it picks up a package; carrying, it
## lobs the package lob_distance ahead, where it lands loose. While carrying,
## the package sits frozen in its arms (CarryPoint), touching nothing, and the
## elf walks at carry_speed_scale of walk_speed.
##
## Sits on the "players" physics layer (7) and collides with the world,
## fences (layer 8), characters and other elves. Characters don't collide with it, so they block
## it without being pushed.

## Physics layer 7, named "players".
const PLAYERS_LAYER := 1 << 6
## Physics layer 1, the world (ground, homes, walls).
const WORLD_LAYER := 1
## Physics layer 8, named "fences": yard fences block walkers, not packages.
const FENCES_LAYER := 1 << 7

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

@export_group("Carrying")
## How close (flat, in m) an empty-handed elf must be to a package pile to pick up.
@export_range(0.0, 5.0, 0.05) var pickup_range := 1.4
## Share of walk_speed it walks at while carrying a package.
@export_range(0.1, 1.0, 0.01) var carry_speed_scale := 0.85
## How far ahead (flat, in m, from the elf) a lob lands on flat ground.
@export_range(0.1, 10.0, 0.1) var lob_distance := 2.0
## Launch angle above horizontal for throws and lobs, in degrees.
@export_range(5.0, 85.0, 1.0) var throw_angle := 50.0
@export_group("")

## The controller driving this elf, or -1 for none. Setting it ignores that
## controller's action button until it's released, so the join press doesn't act.
var joypad_id := -1:
	set(value):
		joypad_id = value
		_joy_swallowed = value >= 0
## How many times the action button has gone down (tests count presses).
var act_presses := 0

var _act_held := false
var _act_pressed := false
var _joy_swallowed := false
var _carried: Package
## The carried package's own collision layers, put back when it's let go.
var _carried_layer := 0
var _carried_mask := 0

@onready var _hat: MeshInstance3D = $Visual/Hat
@onready var _ring: MeshInstance3D = $Visual/Ring
@onready var _carry_point: Marker3D = $CarryPoint


func _ready() -> void:
	add_to_group("players")
	collision_layer = PLAYERS_LAYER
	collision_mask = WORLD_LAYER | FENCES_LAYER | Character.CHARACTER_LAYER | PLAYERS_LAYER
	_apply_color()


func _physics_process(delta: float) -> void:
	_update_act()
	if _act_pressed:
		_handle_act()
	var dir := move_direction()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(dir * top_speed(), acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= get_gravity().length() * delta
	if dir.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), turn_speed * delta)
	move_and_slide()


## The current top walking speed: slower while carrying.
func top_speed() -> float:
	return walk_speed * (carry_speed_scale if is_carrying() else 1.0)


## True while the elf has a package in its arms.
func is_carrying() -> bool:
	return is_instance_valid(_carried)


## The package in the elf's arms, or null.
func carried_package() -> Package:
	return _carried if is_instance_valid(_carried) else null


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


## True on the physics frame the action button went down.
func act_pressed() -> bool:
	return _act_pressed


## True while the action button is held.
func act_held() -> bool:
	return _act_held


func _update_act() -> void:
	var held := Input.is_action_pressed("p%d_act" % player_index)
	if joypad_id >= 0:
		var joy := Input.is_joy_button_pressed(joypad_id, JOY_BUTTON_A)
		if not joy:
			_joy_swallowed = false
		held = held or (joy and not _joy_swallowed)
	_act_pressed = held and not _act_held
	_act_held = held
	if _act_pressed:
		act_presses += 1


## What the action button does this press, checked in order. Each check
## that acts returns, so later ones (hand-over, then a soft-lock throw) slot
## in ahead of the lob.
func _handle_act() -> void:
	if not is_carrying():
		var pile := _pile_in_reach()
		if pile:
			_pick_up(pile.take())
		return
	# Later: hand over to a waiting customer in reach, then throw at the soft-lock target.
	_lob()


## The nearest package pile within pickup_range (flat), or null.
func _pile_in_reach() -> PackagePile:
	var best: PackagePile = null
	var best_distance := pickup_range
	for node in get_tree().get_nodes_in_group("package_piles"):
		var pile := node as PackagePile
		if pile == null:
			continue
		var offset := pile.global_position - global_position
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = pile
			best_distance = distance
	return best


## Takes [param package] into the elf's arms: frozen, touching nothing and not
## ageing away (its own physics is paused until it's let go).
func _pick_up(package: Package) -> void:
	if package == null:
		return
	_carried = package
	_carry_point.add_child(package)
	package.transform = Transform3D.IDENTITY
	package.freeze = true
	_carried_layer = package.collision_layer
	_carried_mask = package.collision_mask
	package.collision_layer = 0
	package.collision_mask = 0
	package.set_physics_process(false)


## Lets go of the carried package into the world, ready to fly, and returns it.
func _let_go() -> Package:
	var package := _carried
	_carried = null
	package.reparent(get_parent())
	package.collision_layer = _carried_layer
	package.collision_mask = _carried_mask
	package.set_physics_process(true)
	return package


## Lobs the carried package so it lands lob_distance ahead of the elf on flat
## ground, with no carried velocity, where it lies loose.
func _lob() -> void:
	var origin := _carry_point.global_position
	var forward := -global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var offset := origin - global_position
	var ahead := Vector3(offset.x, 0.0, offset.z).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, lob_distance - ahead, throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := _let_go()
	package.launch(origin, velocity)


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
