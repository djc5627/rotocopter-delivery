class_name MushroomBird
extends CharacterBody3D
## A mushroom bird: hovers at head height beside the road and wanders back
## and forth across it between its two beat points, pausing at each end.
## While the cart is coming (ahead of it on the road and within stare_range)
## it stops where it is and stares at the cart; once the cart has passed, it
## goes back to wandering.
##
## It moves itself by setting global_position (no physics collisions). The
## root stays at hover height; bobbing and flapping only move the Visual.

## Height it hovers above its beat points, in metres.
@export_range(0.0, 5.0, 0.05) var hover_height := 1.4
## How far it bobs up and down, in metres.
@export_range(0.0, 1.0, 0.01) var bob_height := 0.12
## Bobs per second.
@export_range(0.0, 10.0, 0.1) var bob_rate := 2.5
## Wing flaps per second.
@export_range(0.0, 20.0, 0.1) var flap_rate := 6.0
## How far the wings swing each flap, in degrees.
@export_range(0.0, 90.0, 1.0) var flap_degrees := 35.0

@export_group("Wandering")
## Speed it drifts between its beat points, in m/s.
@export_range(0.0, 10.0, 0.1) var wander_speed := 1.2
## Seconds it waits at each end of its beat.
@export_range(0.0, 10.0, 0.1) var pause_time := 1.5
## How quickly it turns to face where it's going (higher is snappier).
@export_range(0.1, 40.0, 0.1) var turn_rate := 12.0

@export_group("Staring")
## Flat distance at which an oncoming cart makes it stop and stare, in metres.
@export_range(0.0, 50.0, 0.5) var stare_range := 10.0

## Hover point (hover_height above the beat start), world space.
var _start := Vector3.ZERO
## Hover point above the beat end, world space.
var _end := Vector3.ZERO
var _beat_set := false
var _heading_to_end := true
var _pause_left := 0.0
var _staring := false
var _bob_phase := 0.0
var _flap_phase := 0.0
var _cart: Node3D

@onready var _visual: Node3D = $Visual
@onready var _wing_left: Node3D = $Visual/WingLeft
@onready var _wing_right: Node3D = $Visual/WingRight


## The bird a collider belongs to, or null for anything else.
static func from_collider(collider: Object) -> MushroomBird:
	return collider as MushroomBird if collider is MushroomBird else null


func _ready() -> void:
	add_to_group(&"mushroom_birds")
	if not _beat_set:
		var ground := global_position
		_start = ground + Vector3.UP * hover_height
		_end = _start
	global_position = _start
	_bob_phase = randf() * TAU
	_flap_phase = randf() * TAU


## Sets the two world-space ground points it wanders between; it hovers
## hover_height above them. Moves it to the start.
func set_beat(start: Vector3, end: Vector3) -> void:
	_beat_set = true
	_start = start + Vector3.UP * hover_height
	_end = end + Vector3.UP * hover_height
	_heading_to_end = true
	_pause_left = 0.0
	if is_inside_tree():
		global_position = _start


## True while it has stopped to stare at the cart.
func is_staring() -> bool:
	return _staring


func _physics_process(delta: float) -> void:
	var cart := _find_cart()
	_staring = cart != null and _sees(cart)
	if _staring:
		_face(cart.global_position - global_position, delta)
	else:
		_wander(delta)
	_animate(delta)


func _find_cart() -> Node3D:
	if not is_instance_valid(_cart):
		_cart = get_tree().get_first_node_in_group(&"cart") as Node3D
	return _cart


## The cart is coming towards it (it's ahead of the cart) and close enough.
func _sees(cart: Node3D) -> bool:
	var gap := global_position - cart.global_position
	gap.y = 0.0
	if gap.length() > stare_range:
		return false
	var forward := -cart.global_basis.z
	forward.y = 0.0
	return gap.dot(forward) > 0.0


func _wander(delta: float) -> void:
	if _pause_left > 0.0:
		_pause_left -= delta
		return
	var target := _end if _heading_to_end else _start
	var to_target := target - global_position
	var distance := to_target.length()
	var step := wander_speed * delta
	if distance <= step:
		global_position = target
		if _start.distance_to(_end) > 0.01:
			_heading_to_end = not _heading_to_end
			_pause_left = pause_time
		return
	global_position += to_target / distance * step
	_face(to_target, delta)


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


## Bobs the body and flaps the wings (the root itself stays put).
func _animate(delta: float) -> void:
	_bob_phase = fmod(_bob_phase + TAU * bob_rate * delta, TAU)
	_flap_phase = fmod(_flap_phase + TAU * flap_rate * delta, TAU)
	_visual.position.y = sin(_bob_phase) * bob_height
	var flap := deg_to_rad(flap_degrees) * sin(_flap_phase)
	_wing_left.rotation.z = -flap
	_wing_right.rotation.z = flap
