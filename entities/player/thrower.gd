class_name Thrower
extends Node3D
## Charge-and-release package throws to either side of the cart.
##
## Hold throw_left or throw_right to charge; the throw distance grows from
## min_distance to max_distance over charge_time. Release to throw. The
## package keeps the cart's velocity, so the player has to lead the target.
## This node's position is the launch point.

## Emitted when a charge starts. side is -1 for left, 1 for right.
signal charge_started(side: int)
## Emitted when a package is thrown.
signal thrown(package: Package)

## The cart this thrower rides on (for its velocity and sideways direction).
@export var cart: CartController
@export var package_scene: PackedScene

@export_group("Charge")
## Sideways landing distance (on flat ground) for a quick tap.
@export_range(0.5, 30.0, 0.1) var min_distance := 3.0
## Sideways landing distance at full charge.
@export_range(0.5, 50.0, 0.1) var max_distance := 16.0
## Seconds of holding to reach full charge.
@export_range(0.05, 5.0, 0.05) var charge_time := 0.9
## Throw angle above horizontal, in degrees.
@export_range(5.0, 85.0, 1.0) var launch_angle := 20.0
## Seconds after a throw before the next charge can start.
@export_range(0.0, 2.0, 0.05) var cooldown := 0.25
## How far out to the side the package starts, so it clears the cart.
@export_range(0.0, 2.0, 0.05) var side_offset := 0.6
## Share of the cart's sideways steering speed the package keeps. At 0,
## steering only moves the aim as much as it moves the cart; at 1, the aim
## swings with the steering speed.
@export_range(0.0, 1.0, 0.05) var steer_carry := 0.0

## -1 while charging left, 1 while charging right, 0 when not charging.
var charging_side := 0
## How full the current charge is, 0 to 1.
var charge := 0.0

var _cooldown_left := 0.0


func is_charging() -> bool:
	return charging_side != 0


## Sideways throw distance for the current charge.
func current_distance() -> float:
	return lerpf(min_distance, max_distance, charge)


## Where and how fast a package would leave if released right now, as a
## Dictionary with [code]origin[/code] and [code]velocity[/code]. Empty
## when not charging. The landing marker uses this too.
func launch_state() -> Dictionary:
	if not is_charging() or cart == null:
		return {}
	var side := cart.global_basis.x * charging_side
	var origin := global_position + side * side_offset
	# Aim so that on level road it lands current_distance() from the cart's
	# centre, allowing for the launch point's height and side offset.
	var height := global_position.y - cart.global_position.y
	# The package keeps the cart's forward speed (so you lead the target) but
	# only steer_carry of its sideways steering speed.
	var carried := -cart.global_basis.z * cart.speed \
			+ cart.global_basis.x * cart.lateral_velocity * steer_carry
	var velocity := ThrowArc.launch_velocity(side, current_distance() - side_offset,
			launch_angle, carried, ThrowArc.default_gravity(), height)
	return {"origin": origin, "velocity": velocity}


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if is_charging():
		# Check release before adding charge, so the throw uses exactly the
		# charge the landing marker showed last frame.
		if not Input.is_action_pressed(_action(charging_side)):
			_throw()
		else:
			charge = minf(1.0, charge + delta / maxf(charge_time, 0.001))
	elif _cooldown_left <= 0.0:
		if Input.is_action_pressed("throw_left"):
			_start_charge(-1)
		elif Input.is_action_pressed("throw_right"):
			_start_charge(1)


func _start_charge(side: int) -> void:
	charging_side = side
	charge = 0.0
	charge_started.emit(side)


func _throw() -> void:
	var state := launch_state()
	charging_side = 0
	charge = 0.0
	_cooldown_left = cooldown
	if state.is_empty() or package_scene == null:
		return
	var package: Package = package_scene.instantiate()
	# Packages live in the level, not on the cart, so they don't ride along.
	var level := get_tree().current_scene
	(level if level else get_tree().root).add_child(package)
	package.launch(state.origin, state.velocity)
	thrown.emit(package)


func _action(side: int) -> StringName:
	return &"throw_left" if side < 0 else &"throw_right"
