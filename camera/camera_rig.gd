class_name CameraRig
extends Node3D
## Chase camera for the cart.
##
## Sits behind and above the cart along the road (not the cart's body yaw, so
## swerving doesn't swing the view), looks ahead down the road, follows
## smoothly, and pulls back with a wider FOV as speed rises. While a throw is
## charging, the view eases toward that side. kick() gives it a short shake.

## The cart to follow. Its chunk supplies the road.
@export var target: CartController

@export_group("Framing")
## Distance behind the cart, measured along the road.
@export_range(0.0, 30.0, 0.1) var follow_distance := 7.0
## Height above the road.
@export_range(0.0, 30.0, 0.1) var height := 4.5
## How far ahead of the cart the camera looks, along the road.
@export_range(0.0, 50.0, 0.1) var look_ahead := 10.0
## Height of the look-at point above the road.
@export_range(-5.0, 10.0, 0.1) var look_height := 0.5
## How much the camera slides sideways with the cart (0 = stays centered, 1 = fully).
@export_range(0.0, 1.0, 0.01) var lateral_follow := 0.5
## Shifts the whole view sideways for an over-the-shoulder look, in metres
## (0 = centered, positive = over the right shoulder). While a throw charges
## it gives way to throw_camera_shift, so the camera swaps to that shoulder.
@export_range(-3.0, 3.0, 0.05) var shoulder_offset := 0.0

@export_group("Speed")
## FOV at the cart's minimum speed.
@export_range(30.0, 120.0, 0.5) var base_fov := 65.0
## FOV at the cart's maximum speed.
@export_range(30.0, 120.0, 0.5) var fast_fov := 78.0
## Extra distance behind the cart at maximum speed.
@export_range(0.0, 20.0, 0.1) var fast_extra_distance := 2.0

@export_group("Smoothing")
## How quickly the camera catches up to where it wants to be (higher is tighter).
@export_range(0.1, 40.0, 0.1) var follow_sharpness := 6.0
## How quickly the look-at point catches up.
@export_range(0.1, 40.0, 0.1) var look_sharpness := 8.0
## How quickly the FOV and pull-back react to speed.
@export_range(0.1, 40.0, 0.1) var speed_sharpness := 3.0
## Jumps larger than this (e.g. the cart looping back) snap instead of sweeping.
@export_range(1.0, 200.0, 1.0) var snap_distance := 25.0

@export_group("Throw")
## Optional: while it charges, the view shifts toward the throw side.
@export var thrower: Thrower
## Sideways shift of the camera toward the throw side, in metres.
@export_range(0.0, 5.0, 0.05) var throw_camera_shift := 0.4
## Sideways shift of the look-at point toward the throw side, in metres.
@export_range(0.0, 10.0, 0.05) var throw_look_shift := 1.25
## How quickly the shift eases in and back out.
@export_range(0.1, 40.0, 0.1) var throw_shift_sharpness := 4.0

@export_group("Kick")
## Largest shake offset from a full-strength kick, in metres.
@export_range(0.0, 2.0, 0.01) var kick_amount := 0.18
## How quickly a kick dies away (higher is shorter).
@export_range(0.1, 40.0, 0.1) var kick_decay := 7.0
## Shakes per second.
@export_range(0.0, 60.0, 0.5) var kick_frequency := 24.0

var _look_point := Vector3.ZERO
## Current shake strength, 0 to 1.
var _kick := 0.0
var _kick_time := 0.0
var _speed_ratio := 0.0
## -1 (fully left) to 1 (fully right), eased toward the charging side.
var _throw_shift := 0.0
var _has_snapped := false

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	# Run after the cart has moved this frame.
	process_priority = 10


func _process(delta: float) -> void:
	if target == null or target.chunk == null:
		return

	var raw_ratio := inverse_lerp(target.min_speed, target.max_speed, target.speed)
	_speed_ratio = lerpf(_speed_ratio, clampf(raw_ratio, 0.0, 1.0), _blend(speed_sharpness, delta))

	var throw_side := float(thrower.charging_side) if thrower else 0.0
	_throw_shift = lerpf(_throw_shift, throw_side, _blend(throw_shift_sharpness, delta))

	var shoulder := shoulder_offset * (1.0 - absf(_throw_shift))
	var lateral := target.lateral_offset * lateral_follow + shoulder
	var distance := follow_distance + fast_extra_distance * _speed_ratio
	var want_position := _road_point(target.progress - distance,
			lateral + _throw_shift * throw_camera_shift, height)
	var want_look := _road_point(target.progress + look_ahead,
			lateral + _throw_shift * throw_look_shift, look_height)

	if not _has_snapped or global_position.distance_to(want_position) > snap_distance:
		global_position = want_position
		_look_point = want_look
		_has_snapped = true
	else:
		global_position = global_position.lerp(want_position, _blend(follow_sharpness, delta))
		_look_point = _look_point.lerp(want_look, _blend(look_sharpness, delta))

	if not global_position.is_equal_approx(_look_point):
		look_at(_look_point, Vector3.UP)
	camera.fov = lerpf(base_fov, fast_fov, _speed_ratio)
	_update_kick(delta)


## Shakes the view briefly. Strength 1 is a full kick; kicks add up to 1.
func kick(strength: float = 1.0) -> void:
	_kick = minf(1.0, _kick + strength)


func _update_kick(delta: float) -> void:
	_kick *= exp(-kick_decay * delta)
	if _kick < 0.01:
		_kick = 0.0
	_kick_time += delta
	var phase := _kick_time * TAU * kick_frequency
	# Offsets slide the image without moving the camera, so smoothing is untouched.
	camera.h_offset = sin(phase) * kick_amount * _kick
	camera.v_offset = cos(phase * 1.3) * kick_amount * _kick * 0.7


## World-space point on the road at `distance`, shifted right by `lateral` and
## up by `up`. Distances past either end continue straight off that end.
func _road_point(distance: float, lateral: float, up: float) -> Vector3:
	var chunk := target.chunk
	var length := chunk.get_length()
	var d := clampf(distance, 0.0, length)
	var frame := chunk.frame_at(d)
	var overshoot := distance - d
	var local := frame.origin \
			+ frame.basis.x * lateral \
			- frame.basis.z * overshoot \
			+ Vector3.UP * up
	return chunk.global_transform * local


## Frame-rate independent smoothing factor.
func _blend(sharpness: float, delta: float) -> float:
	return 1.0 - exp(-sharpness * delta)
