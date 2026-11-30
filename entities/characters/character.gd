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
## A package hit knocks it into a ragdoll (CharacterRagdoll). Once the
## ragdoll settles it gets back up where it landed.
##
## Sits on the "characters" physics layer (5) so thrown packages can hit it.

## Emitted when a package hits this character (standing or down).
signal bonked(package: Package, point: Vector3, velocity: Vector3)
## Emitted when a placement setting changes, so the chunk can re-place it.
signal placement_changed

enum Side { LEFT = -1, RIGHT = 1 }
enum Routine {
	STAND,        ## Stays put.
	PACE_ALONG,   ## Walks back and forth beside the road.
	PACE_ACROSS,  ## Walks out across the road and back.
}
enum State { WALKING, DOWN }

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

@export_group("Ragdoll")
## Speed a hit sends the character flying, in m/s along the throw.
@export_range(0.0, 30.0, 0.1) var knock_speed := 5.0
## Upward speed a hit adds, in m/s.
@export_range(0.0, 20.0, 0.1) var knock_lift := 3.5
## How fast a hit spins the character head over heels, in radians per second.
@export_range(0.0, 40.0, 0.5) var knock_spin := 9.0
## How much faster the cap flies than the body.
@export_range(0.0, 3.0, 0.05) var hat_fling := 1.3
## Extra upward speed for the cap, in m/s.
@export_range(0.0, 20.0, 0.1) var hat_pop := 2.5
## Share of the knock a character already down gets from another hit.
@export_range(0.0, 2.0, 0.05) var rebonk_share := 0.7
## Shortest time spent down, in seconds.
@export_range(0.0, 10.0, 0.1) var min_down_time := 1.0
## Longest time spent down, even if the ragdoll is still rolling.
@export_range(0.5, 20.0, 0.1) var max_down_time := 3.5
## The ragdoll counts as settled below this speed (m/s) ...
@export_range(0.0, 5.0, 0.05) var settle_speed := 0.4
## ... and this spin (radians per second).
@export_range(0.0, 10.0, 0.1) var settle_spin := 1.5

## Where the beat starts and ends, in world space (set by the chunk).
var beat_start := Vector3.ZERO
var beat_end := Vector3.ZERO
var state := State.WALKING

var _heading_to_end := true
var _pause_left := 0.0
var _bob_phase := 0.0
var _down_time := 0.0
## Horizontal direction of the last hit.
var _hit_direction := Vector3.FORWARD
var _ragdoll: CharacterRagdoll

@onready var _visual: Node3D = $Visual


## The character a collider belongs to: the character itself, or one of its
## ragdoll bodies. Null for anything else.
static func from_collider(collider: Object) -> Character:
	if collider is Character:
		return collider
	if collider is Node and (collider as Node).has_meta("character"):
		return (collider as Node).get_meta("character") as Character
	return null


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


## Called by a package that hit this character or one of its ragdoll bodies.
func bonk(package: Package, point: Vector3, hit_velocity: Vector3, collider: Object = null) -> void:
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	_hit_direction = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	var velocity_change := _hit_direction * knock_speed + Vector3.UP * knock_lift
	if state == State.DOWN:
		_ragdoll.shove(collider, velocity_change * rebonk_share)
		_down_time = 0.0
	else:
		_knock_down(velocity_change)
	bonked.emit(package, point, hit_velocity)


func _knock_down(velocity_change: Vector3) -> void:
	state = State.DOWN
	_down_time = 0.0
	velocity = Vector3.ZERO
	# Hand the body over to the ragdoll; packages hit the ragdoll from now on.
	collision_layer = 0
	if _ragdoll == null:
		_ragdoll = CharacterRagdoll.new(self)
		add_child(_ragdoll)
	# Head over heels: spin around the axis across the hit.
	var spin := Vector3.UP.cross(_hit_direction).normalized() * knock_spin
	spin += Vector3.UP * randf_range(-3.0, 3.0)
	var hat_velocity := velocity_change * hat_fling + Vector3.UP * hat_pop
	var hat_spin := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0
	_ragdoll.knock_down(_visual, velocity_change, spin, hat_velocity, hat_spin)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match state:
		State.DOWN:
			_update_down(delta)
		State.WALKING:
			_update_walking(delta)


func _update_down(delta: float) -> void:
	_down_time += delta
	var settled := _ragdoll.is_settled(settle_speed, settle_spin)
	if (_down_time >= min_down_time and settled) or _down_time >= max_down_time:
		_get_up()


## Stands back up where the ragdoll's torso ended up.
func _get_up() -> void:
	var landed_at := _ragdoll.torso.global_position
	var query := PhysicsRayQueryParameters3D.create(landed_at + Vector3.UP * 2.0, landed_at + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var ground: Vector3 = hit.position if hit else Vector3(landed_at.x, global_position.y, landed_at.z)
	_ragdoll.stand_up()
	_ragdoll.pick_up_hat()
	global_position = ground
	# Face back the way the package came from.
	rotation.y = atan2(_hit_direction.x, _hit_direction.z)
	collision_layer = CHARACTER_LAYER
	state = State.WALKING
	_pause_left = pause_time
	_visual.transform = Transform3D.IDENTITY


func _update_walking(delta: float) -> void:
	var move := Vector3.ZERO
	if _pause_left > 0.0:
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
	_visual.transform = Transform3D(Basis(Vector3.FORWARD, sway), Vector3.UP * hop)
