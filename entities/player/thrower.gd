class_name Thrower
extends Node3D
## Charge-and-release package throws to either side of the cart.
##
## Hold throw_left or throw_right to charge; the throw distance grows from
## min_distance to max_distance over charge_time. While charging, the cart
## drifts away from the throw side (see CartController.drift_side). Pressing
## the other throw button mid-charge switches sides, keeping the charge, and
## the drift winds back the other way. Release the current side's button to
## throw.
##
## Two aim modes (aim_mode), for comparing:
## - CART_ANGLE: the throw fires straight out of the cart body's side, so it
##   turns only as the body swings in the drift; the drift is the aim.
## - STICK: the steering input sets the aim directly: centred aims a little
##   forward, away from the throw side toward straight ahead, toward it out to
##   the side. A throw starts at whatever aim the stick is already asking for.
## The package keeps the cart's forward speed, so the player has to lead the
## target. This node's position is the launch point.
##
## Packages are limited (packages, starting at starting_packages): each throw
## uses one. With none left you can still hold a throw to drift, but letting
## go throws nothing (empty_throw). A package that lands loose (not caught,
## not delivered) can be picked back up by riding over it.
##
## While the elf is knocked off the cart (CartController.knock_off()), a
## charge is dropped without throwing and no new one can start.

## Emitted when a charge starts, or switches to the other side mid-charge.
## side is -1 for left, 1 for right.
signal charge_started(side: int)
## Emitted when a package is thrown.
signal thrown(package: Package)
## Emitted when a throw is released with no packages left. side as above.
signal empty_throw(side: int)
## Emitted when the package count changes (a throw, a pickup, a refill).
## change is how much it changed by.
signal packages_changed(count: int, change: int)
## Emitted when the cart rides over a loose package and takes it back, just
## before the package is removed.
signal picked_up(package: Package)
## Emitted when packages are collected (a loose one picked up, a bundle), at
## where they were collected.
signal packages_gained(count: int, at: Vector3)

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

@export_group("Supply")
## Packages at the start of a route.
@export_range(0, 99) var starting_packages := 8
## How close (metres, along the ground) the cart has to pass a loose
## package to pick it back up.
@export_range(0.0, 5.0, 0.05) var pickup_radius := 1.3
## Seconds a package has to have been on the ground before it can be picked
## up, so one that bounces straight back at the cart isn't grabbed mid-bounce.
@export_range(0.0, 3.0, 0.05) var pickup_delay := 0.25

## How the throw is aimed. CART_ANGLE: straight out of the cart body's side,
## turning with the drift. STICK: the steering input sets the aim.
enum AimMode { CART_ANGLE, STICK }

@export_group("Aim")
@export var aim_mode := AimMode.CART_ANGLE

@export_subgroup("Cart angle aim")
## Throw turn per degree of body swing (1 = exactly with the body; 2 turns
## the throw twice as far forward as the body swings).
@export_range(0.0, 4.0, 0.05) var aim_gain := 1.0
## Fixed forward angle of the fire point, in degrees from straight out to the
## side, added before any swing. The aim never goes behind straight out to
## the side (as when the body is still swung the old way after a switch).
@export_range(0.0, 90.0, 1.0) var mount_angle := 0.0

@export_subgroup("Stick aim")
## Aim with the stick centred, in degrees from straight out to the side
## (0 = sideways, 90 = straight ahead).
@export_range(0.0, 90.0, 1.0) var base_forward_angle := 30.0
## Aim with the stick pushed fully away from the throw side.
@export_range(0.0, 90.0, 1.0) var max_forward_angle := 85.0
## Aim with the stick pushed fully toward the throw side.
@export_range(0.0, 90.0, 1.0) var min_forward_angle := 0.0
## How quickly the aim follows the stick once charging (higher is snappier).
## Smooths out stick jitter and the jump of a keyboard key.
@export_range(1.0, 60.0, 0.5) var aim_sharpness := 14.0

## -1 while charging left, 1 while charging right, 0 when not charging.
var charging_side := 0
## How full the current charge is, 0 to 1.
var charge := 0.0
## How far the throw is turned from sideways toward straight ahead, in degrees.
var aim_angle := 0.0

## Packages left to throw.
var packages := 0
## False stops all throwing (and drops any charge without throwing), as at
## the end of a route.
var enabled := true

var _cooldown_left := 0.0
## Thrown packages that might still be picked back up. Untyped, since they
## free themselves and a typed array can't hold a freed one.
var _loose: Array = []


func _ready() -> void:
	add_to_group(&"thrower")
	packages = starting_packages
	if cart:
		cart.knocked_off.connect(_on_cart_knocked_off)


func is_charging() -> bool:
	return charging_side != 0


func has_packages() -> bool:
	return packages > 0


## Adds (or, with a negative count, removes) packages.
func add_packages(count: int) -> void:
	var before := packages
	packages = maxi(0, packages + count)
	if packages != before:
		packages_changed.emit(packages, packages - before)


## Collects [param count] packages found at [param at] (a pickup or a
## bundle).
func collect(count: int, at: Vector3) -> void:
	add_packages(count)
	packages_gained.emit(count, at)


## Throw distance for the current charge.
func current_distance() -> float:
	return lerpf(min_distance, max_distance, charge)


## Flat direction the throw goes in: out to the charging side, turned
## aim_angle toward straight ahead.
func throw_direction() -> Vector3:
	var angle := deg_to_rad(aim_angle)
	var out := cart.global_basis.x * charging_side
	var ahead := -cart.global_basis.z
	return out * cos(angle) + ahead * sin(angle)


## Where and how fast a package would leave if released right now, as a
## Dictionary with [code]origin[/code] and [code]velocity[/code]. Empty
## when not charging. The landing marker uses this too.
func launch_state() -> Dictionary:
	if not is_charging() or cart == null:
		return {}
	# The package starts out along the throw, so it clears the cart.
	var origin := global_position + throw_direction() * side_offset
	# Aim so that on level road it lands current_distance() from the cart's
	# centre, allowing for the launch point's height and side offset.
	var height := global_position.y - cart.global_position.y
	# The package keeps the cart's forward speed, so you lead the target, but
	# not its sideways steering speed, which would swing the aim.
	var carried := -cart.global_basis.z * cart.speed
	var velocity := ThrowArc.launch_velocity(throw_direction(), current_distance() - side_offset,
			launch_angle, carried, ThrowArc.default_gravity(), height)
	return {"origin": origin, "velocity": velocity}


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not enabled:
		charging_side = 0
		charge = 0.0
		if cart:
			cart.drift_side = 0
		return
	if is_charging():
		# Pressing the other throw button switches sides, keeping the charge,
		# so a throw (and its drift) never has to be committed to.
		if Input.is_action_just_pressed(_action(-charging_side)):
			_switch_side()
		# Check release before charging or nudging, so the throw uses exactly
		# what the landing marker showed last frame. Only the button for the
		# current side counts.
		if not Input.is_action_pressed(_action(charging_side)):
			_throw()
		else:
			charge = minf(1.0, charge + delta / maxf(charge_time, 0.001))
			if aim_mode == AimMode.CART_ANGLE:
				aim_angle = _cart_aim()
			else:
				var target := _aim_target(_steer_toward(charging_side))
				aim_angle = lerpf(aim_angle, target, 1.0 - exp(-aim_sharpness * delta))
	elif _cooldown_left <= 0.0 and not (cart and cart.is_knocked_off()):
		if Input.is_action_pressed("throw_left"):
			_start_charge(-1)
		elif Input.is_action_pressed("throw_right"):
			_start_charge(1)
	if cart:
		cart.drift_side = -charging_side


func _physics_process(_delta: float) -> void:
	_pick_up_loose()


## Takes back any loose package the cart is passing over.
func _pick_up_loose() -> void:
	if cart == null or _loose.is_empty():
		return
	var at := cart.global_position
	for item: Variant in _loose.duplicate():
		if not is_instance_valid(item) or (item as Package).is_spent():
			_loose.erase(item)
			continue
		var package := item as Package
		if package.loose_time() < pickup_delay:
			continue
		var offset := package.global_position - at
		if absf(offset.y) > 2.0 or Vector2(offset.x, offset.z).length() > pickup_radius:
			continue
		_loose.erase(package)
		picked_up.emit(package)
		collect(1, package.global_position)
		package.pick_up(cart)


## The aim the cart body's swing gives, in degrees forward of straight out to
## the charging side. A body turned away from the throw side (as in a drift)
## swings that side toward the front.
func _cart_aim() -> float:
	if cart == null:
		return mount_angle
	var swing := rad_to_deg(cart.body_yaw()) * charging_side
	# Never behind straight out to the side.
	return clampf(mount_angle + swing * aim_gain, 0.0, 90.0)


## Steering input relative to a throw side: > 0 is toward that side, < 0 is
## away from it.
func _steer_toward(side: int) -> float:
	return Input.get_axis("steer_left", "steer_right") * side


## The aim the stick is asking for. [param toward] as from _steer_toward():
## centred aims at base_forward_angle, fully away at max_forward_angle,
## fully toward at min_forward_angle.
func _aim_target(toward: float) -> float:
	if toward < 0.0:
		return lerpf(base_forward_angle, max_forward_angle, -toward)
	if toward > 0.0:
		return lerpf(base_forward_angle, min_forward_angle, toward)
	return base_forward_angle


func _start_charge(side: int) -> void:
	charging_side = side
	charge = 0.0
	# Stick aim starts where the stick already points, so there's no swing
	# to wait for.
	if aim_mode == AimMode.CART_ANGLE:
		aim_angle = _cart_aim()
	else:
		aim_angle = _aim_target(_steer_toward(side))
	charge_started.emit(side)


## Carries the charge over to the other side. The cart's drift winds back
## toward the new side through straight (see CartController.drift).
func _switch_side() -> void:
	charging_side = -charging_side
	if aim_mode == AimMode.CART_ANGLE:
		aim_angle = _cart_aim()
	else:
		aim_angle = _aim_target(_steer_toward(charging_side))
	charge_started.emit(charging_side)


func _throw() -> void:
	var state := launch_state()
	var side := charging_side
	charging_side = 0
	charge = 0.0
	aim_angle = 0.0
	_cooldown_left = cooldown
	if state.is_empty() or package_scene == null:
		return
	if not has_packages():
		empty_throw.emit(side)
		return
	add_packages(-1)
	var package: Package = package_scene.instantiate()
	# Packages live in the level, not on the cart, so they don't ride along.
	var level := get_tree().current_scene
	(level if level else get_tree().root).add_child(package)
	package.launch(state.origin, state.velocity)
	_loose.append(package)
	thrown.emit(package)


## Drops a package (one a thief stole) at [param at]: it hops up and lands at
## [param land_at] (ground height), then lies loose for the cart to ride over
## and pick up, like a missed throw. Doesn't change the supply or emit
## thrown, so it isn't graded. Returns the package, or null without a
## package_scene.
func drop_package(at: Vector3, land_at: Vector3) -> Package:
	if package_scene == null:
		return null
	var package: Package = package_scene.instantiate()
	var level := get_tree().current_scene
	(level if level else get_tree().root).add_child(package)
	const HOP := 3.0
	var gravity := ThrowArc.default_gravity()
	var drop := maxf(0.0, at.y - land_at.y)
	var flight := (HOP + sqrt(HOP * HOP + 2.0 * gravity * drop)) / gravity
	var across := land_at - at
	across.y = 0.0
	var velocity := Vector3.UP * HOP + across / flight
	package.launch(at, velocity)
	_loose.append(package)
	return package


## The elf fell off: drop any charge without throwing.
func _on_cart_knocked_off(_from: Vector3) -> void:
	charging_side = 0
	charge = 0.0
	aim_angle = 0.0
	if cart:
		cart.drift_side = 0


func _action(side: int) -> StringName:
	return &"throw_left" if side < 0 else &"throw_right"
