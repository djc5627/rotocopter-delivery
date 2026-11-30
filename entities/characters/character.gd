@tool
class_name Character
extends CharacterBody3D
## A placeholder townsperson (a mushroom folk) who walks a short beat.
##
## Put it under a Chunk's "Characters" node and the chunk stands it beside
## the road at road_distance and side, edge_offset metres out from the road
## edge (negative is on the road). From there it paces back and forth along
## the road or across it, pausing at each end.
##
## Sits on the "characters" physics layer (5) so thrown packages can hit it.

## Emitted when a package hits this character.
signal bonked(package: Package, point: Vector3, velocity: Vector3)
## Emitted when a placement setting changes, so the chunk can re-place it.
signal placement_changed

enum Side { LEFT = -1, RIGHT = 1 }
enum Routine {
	STAND,        ## Stays put, turning to look around now and then.
	PACE_ALONG,   ## Walks back and forth beside the road.
	PACE_ACROSS,  ## Walks out across the road and back.
}

const CHARACTER_LAYER := 1 << 4  # physics layer 5, named "characters"

@export_group("Placement")
## Metres along the chunk's path.
@export_range(0.0, 1000.0, 0.5) var road_distance := 10.0:
	set(value):
		road_distance = value
		placement_changed.emit()
@export var side := Side.RIGHT:
	set(value):
		side = value
		placement_changed.emit()
## Metres out from the road edge where the beat starts. Negative is on the road.
@export_range(-10.0, 20.0, 0.25) var edge_offset := 1.0:
	set(value):
		edge_offset = value
		placement_changed.emit()

@export_group("Walking")
@export var routine := Routine.PACE_ALONG
## Length of the beat, in metres.
@export_range(0.0, 30.0, 0.25) var walk_range := 4.0
@export_range(0.0, 10.0, 0.1) var walk_speed := 1.4
## Seconds spent standing at each end of the beat.
@export_range(0.0, 10.0, 0.1) var pause_time := 1.2
## How quickly it turns to face where it's walking (higher is snappier).
@export_range(0.5, 30.0, 0.5) var turn_rate := 8.0
## Height of each little hop while walking.
@export_range(0.0, 0.5, 0.01) var bob_height := 0.08
## Hops per second while walking.
@export_range(0.0, 10.0, 0.1) var bob_rate := 4.0

@export_group("Bonk reaction")
## How far it tips over when hit, in degrees (until the ragdoll exists).
@export_range(0.0, 90.0, 1.0) var stagger_degrees := 35.0
## Seconds the stagger lasts.
@export_range(0.05, 3.0, 0.05) var stagger_time := 0.6

## Where the beat starts and ends, in world space (set by the chunk).
var beat_start := Vector3.ZERO
var beat_end := Vector3.ZERO

var _heading_to_end := true
var _pause_left := 0.0
var _bob_phase := 0.0
var _stagger_left := 0.0
var _stagger_axis := Vector3.RIGHT

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	collision_layer = CHARACTER_LAYER
	collision_mask = 1
	if beat_start == Vector3.ZERO and beat_end == Vector3.ZERO:
		set_beat(global_transform, Vector3.ZERO)
	_pause_left = randf() * pause_time


## Sets the beat from a starting transform and the direction it walks (world
## space). The chunk calls this when placing the character.
func set_beat(start: Transform3D, direction: Vector3) -> void:
	beat_start = start.origin
	var step := direction.normalized() * walk_range if routine != Routine.STAND else Vector3.ZERO
	beat_end = beat_start + step
	global_transform = start
	_heading_to_end = true


## Called by a package that hit this character.
func bonk(package: Package, point: Vector3, hit_velocity: Vector3) -> void:
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	if flat.length_squared() < 0.0001:
		flat = -global_basis.z
	# Tip away from the hit: rotate around the axis across the hit direction.
	_stagger_axis = Vector3.UP.cross(flat.normalized())
	_stagger_left = stagger_time
	_pause_left = maxf(_pause_left, stagger_time)
	bonked.emit(package, point, hit_velocity)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var move := Vector3.ZERO
	if _stagger_left > 0.0:
		_stagger_left -= delta
	elif _pause_left > 0.0:
		_pause_left -= delta
	elif routine != Routine.STAND:
		move = _walk_step(delta)
	velocity.x = move.x
	velocity.z = move.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= ThrowArc.default_gravity() * delta
	move_and_slide()
	_animate(delta, move)


## Velocity towards the current end of the beat; turns around at the end.
func _walk_step(delta: float) -> Vector3:
	var target := beat_end if _heading_to_end else beat_start
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var distance := to_target.length()
	if distance < walk_speed * delta + 0.05:
		_heading_to_end = not _heading_to_end
		_pause_left = pause_time
		return Vector3.ZERO
	var direction := to_target / distance
	_face(direction, delta)
	return direction * walk_speed


func _face(direction: Vector3, delta: float) -> void:
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


func _animate(delta: float, move: Vector3) -> void:
	var walking := move.length_squared() > 0.01
	if walking:
		_bob_phase = fmod(_bob_phase + TAU * bob_rate * delta, TAU)
	else:
		_bob_phase = move_toward(_bob_phase, 0.0 if _bob_phase < PI else TAU, TAU * bob_rate * delta)
	var hop := absf(sin(_bob_phase)) * bob_height
	var sway := sin(_bob_phase) * deg_to_rad(6.0) if walking else 0.0
	var tip := 0.0
	if _stagger_left > 0.0:
		# Quick tip over, slower wobble back up.
		var t := 1.0 - _stagger_left / stagger_time
		tip = deg_to_rad(stagger_degrees) * sin(PI * pow(t, 0.6)) * (1.0 - t * 0.3)
	var local_axis := global_basis.inverse() * _stagger_axis if _stagger_left > 0.0 else Vector3.RIGHT
	_visual.transform = Transform3D(
			Basis(local_axis.normalized(), tip) * Basis(Vector3.FORWARD, sway),
			Vector3.UP * hop)
