class_name Hazard
extends Node3D
## What the board's troublemakers (Pest, Thief) share: they move in straight
## lines by setting global_position (flat, no physics), steering sideways round
## Characters and hopping fences ahead, turn to face where they go, pop out of
## the ground when they arrive, can be pushed along by a Creek (add_push), and
## can be hit (take_hit) by an elf or a thrown package on their BonkZone (a child
## Area3D). One hit knocks it over (knock_down), unless the subclass makes it
## take more (Pest's health).
##
## A subclass calls _move_to() to walk, _apply_push() once a physics frame,
## and _rise_and_hop() from its visual update. It may override the hooks:
## _is_blocked() (points it never steps to; the pest's safe zones), _slide()
## (a way round a blocked step), _stepped() and _unblocked_step().
##
## While freeze_left is above 0 (the Day counts it down) it's frozen: it does nothing by itself,
## isn't pushed by a Creek, and goes on afterwards from just where it was. It can still be hit,
## and what a hit does to it isn't held up. It's ice blue, and shakes for the last thaw_time.
## Each subclass does this in its own _physics_process (is_frozen()).
##
## Its tuning for the hop and the pop-out (hop_height, hop_time, hide_depth,
## pop_speed) stays on each subclass, whose defaults differ.
##
## Extends Node3D, not CharacterBody3D: the pest's root is a plain Node3D, and
## the thief's CharacterBody3D root (no collision) uses none of its physics.

## Emitted when it's knocked over (at its feet). [param by_throw] is true if a
## thrown package did it, false for an elf's whack.
signal knocked_down(position: Vector3, by_throw: bool)
## Emitted just before it's freed at the board's edge.
signal gone

## How quickly it turns to face where it's going (higher is snappier).
@export_range(0.1, 40.0, 0.1) var turn_rate := 12.0

@export_group("Knocked over")
## Seconds it takes to tip over, and to get back up at the end of down_time.
@export_range(0.01, 2.0, 0.01) var fall_time := 0.2
## Seconds it's down for, from the hit until it's up again.
@export_range(0.0, 10.0, 0.05) var down_time := 4.0

@export_group("Getting round things")
## Distance (flat, in m) within which it steers round a Character ahead.
@export_range(0.0, 5.0, 0.05) var avoid_range := 1.0
## How hard it steers sideways, as a share of its forward speed.
@export_range(0.0, 10.0, 0.1) var avoid_strength := 2.0
## How far ahead it looks for a fence to hop, in m.
@export_range(0.0, 3.0, 0.05) var hop_look_ahead := 0.6

@export_group("Frozen")
## The colour laid over it while it's frozen, and how strongly (0 to 1).
@export var ice_color := PatienceColors.ICE
@export_range(0.0, 1.0, 0.01) var ice_strength := 0.75
## For how many seconds before it can move again it shakes, how far to each side at the end (m),
## and how many times a second.
@export_range(0.0, 10.0, 0.1) var thaw_time := 2.0
@export_range(0.0, 0.5, 0.005) var thaw_shake := 0.06
@export_range(0.0, 30.0, 0.5) var thaw_shake_rate := 8.0
@export_group("")

## Physics layer 8, named "fences".
const FENCES_LAYER := 1 << 7
## Height the fence ray is cast at, in m: below a yard fence's top.
const FENCE_RAY_HEIGHT := 0.25

## Seconds it's still frozen for. 0: it isn't.
var freeze_left := 0.0:
	set(value):
		var was := is_frozen()
		freeze_left = maxf(value, 0.0)
		if is_frozen() != was:
			_freeze_changed()

## How far the Visual is still sunk into the ground, in m.
var _sunk := 0.0
## Seconds left of the current hop over a fence (0 when not hopping).
var _hop_left := 0.0
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO


## The hazard a collider belongs to (itself or its BonkZone), or null for
## anything else.
static func from_collider(collider: Object) -> Hazard:
	if collider is Hazard:
		return collider
	if collider is Area3D:
		return (collider as Area3D).get_parent() as Hazard
	return null


## True while it can be knocked over. Overridden by each hazard.
func is_active() -> bool:
	return false


func is_frozen() -> bool:
	return freeze_left > 0.0


## Called as it's frozen, and as it's let go again.
func _freeze_changed() -> void:
	pass


## How far to the side (m) it is as it shakes before a freeze ends.
func _thaw_offset() -> float:
	if not is_frozen() or freeze_left >= thaw_time:
		return 0.0
	return thaw_shake * (1.0 - 0.6 * freeze_left / thaw_time) * sin(TAU * thaw_shake_rate * freeze_left)


## Knocks it over, tipping towards [param direction] (world; flattened).
## [param by_throw] is true when a thrown package hit it (passed on by
## knocked_down). False, and nothing happens, if it isn't active. Overridden
## by each hazard.
func knock_down(_direction: Vector3, _by_throw := false) -> bool:
	return false


## An elf's whack or a thrown package hits it, along [param direction] (world;
## flattened). [param by_throw] is true for a throw, and [param by] is the elf
## that whacked it (null for a throw). True if the hit counted. Here one hit
## knocks it over (knock_down).
func take_hit(direction: Vector3, by_throw := false, _by: Elf = null) -> bool:
	return knock_down(direction, by_throw)


## Pushes it by [param push] (world, flat, m/s) on top of its own moving, for
## this physics frame only (a Creek calls it each frame it's wading). Of
## several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


## Moves it by this frame's push (add_push), unless that would put it on a
## blocked point (_is_blocked), and clears the push.
func _apply_push(delta: float) -> void:
	if _push != Vector3.ZERO:
		var pushed := global_position + _push * delta
		if not _is_blocked(pushed):
			global_position = pushed
	_push = Vector3.ZERO


## Steps towards [param goal] (flat) at [param speed], steering round
## Characters and hopping fences, but never onto a blocked point
## (_is_blocked): there it takes _slide()'s way instead, or stays put that
## frame. True once it's there.
func _move_to(goal: Vector3, speed: float, delta: float) -> bool:
	var offset := _flat(goal - global_position)
	var step := speed * delta
	if offset.length() <= step:
		if _is_blocked(global_position + offset):
			return false
		global_position += offset
		_stepped()
		return true
	var direction := offset.normalized()
	direction = (direction + _steer(direction) * avoid_strength).normalized()
	if _is_blocked(global_position + direction * step):
		direction = _slide(direction)
		if direction == Vector3.ZERO:
			return false
	else:
		_unblocked_step(delta)
	_hop_if_fenced(direction)
	global_position += direction * step
	_stepped()
	_face(direction, delta)
	return false


## True if it must never step onto [param point] (world). None in the base.
func _is_blocked(_point: Vector3) -> bool:
	return false


## With a step along [param direction] blocked, the way (flat, unit) to go
## instead, or zero to stay put. Zero in the base.
func _slide(_direction: Vector3) -> Vector3:
	return Vector3.ZERO


## Called each time _move_to() moves it.
func _stepped() -> void:
	pass


## Called when _move_to() takes a step on its way that nothing blocked (not
## the last step onto the goal), before it moves.
func _unblocked_step(_delta: float) -> void:
	pass


## Seconds a hop over a fence takes (the subclass's hop_time). 0 in the base.
func _hop_duration() -> float:
	return 0.0


## Which way to sidestep (a flat unit vector, or zero) for the Characters
## within avoid_range ahead. It's always square to [param direction], so
## steering never stops it getting closer to where it's going.
func _steer(direction: Vector3) -> Vector3:
	var right := direction.cross(Vector3.UP)
	var push := 0.0
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		# No collision layer: served and floating off, or down.
		if character == null or character.collision_layer == 0:
			continue
		var offset := _flat(character.global_position - global_position)
		if offset.length() >= avoid_range or offset.dot(direction) <= 0.0:
			continue
		push += -1.0 if offset.dot(right) > 0.0 else 1.0
	return right * signf(push)


## Starts a hop if a fence is just ahead, unless the point past it is blocked
## (_is_blocked), where it won't go anyway.
func _hop_if_fenced(direction: Vector3) -> void:
	if _hop_left > 0.0:
		return
	var from := global_position + Vector3.UP * FENCE_RAY_HEIGHT
	var to := from + direction * hop_look_ahead
	if _is_blocked(to):
		return
	var query := PhysicsRayQueryParameters3D.create(from, to, FENCES_LAYER)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_hop_left = _hop_duration()


## Rises out of the ground at [param pop_speed] (m/s) and counts down the hop;
## returns the Visual's height for both: [param hop_height] up at the top of
## the hop, less what's still sunk.
func _rise_and_hop(delta: float, pop_speed: float, hop_height: float) -> float:
	_sunk = move_toward(_sunk, 0.0, pop_speed * delta)
	_hop_left = maxf(_hop_left - delta, 0.0)
	return hop_height * sin(PI * _hop_left / _hop_duration()) - _sunk


## How far over it is [param elapsed] seconds after being knocked down, 0
## (upright) to 1 (flat): tips over in fall_time, and is back up as down_time
## ends.
func _tipped(elapsed: float) -> float:
	var t := clampf(minf(elapsed, down_time - elapsed) / maxf(fall_time, 0.001), 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if _flat(direction).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	global_rotation.y = lerp_angle(global_rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
