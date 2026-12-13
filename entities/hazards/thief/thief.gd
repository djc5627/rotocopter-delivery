@tool
class_name Thief
extends CharacterBody3D
## A package thief: hides crouched beside the road at its spot, only its hood
## tip showing (and jiggling). When the cart is still before its spot along
## the road and within ambush_range, it pops up ("Hehe!") and dashes sideways
## across the road towards the cart's sideways position, facing the cart. If
## it gets within grab_range of the cart while dashing, it takes one package
## from the cart's supply, knocks the elf off the cart, shouts "Mine!" (or
## "Bah!" with an empty supply, taking nothing) and holds the package over its
## head as it flees. If the cart passes its spot first, it gives up ("Drat!").
## Either way it flees diagonally ahead along the road, then disappears until
## respawn().
##
## A package that hits it while dashing or fleeing (bonk()) knocks it over:
## it tips away from the hit, lies there for down_time and disappears. A
## stolen package it was holding drops out of its hands as a loose package
## (Thrower.drop_package()) the cart can ride over to get back.
##
## Only hittable (collision layer 16, "characters") while dashing or fleeing;
## layer 0 while hidden, down or gone. It moves itself by setting global_position
## (no physics collisions).
##
## Its spot (set_spot()) is a ground transform in the road frame: basis.x is
## road right and -basis.z road forward. "Along the road" distances use that
## forward axis, not the cart's progress.
##
## Under a chunk's "Troublemakers" node, the chunk places it at road_distance
## and side, edge_offset metres out from the road edge, with a reach across
## the road to the same distance out from the other edge.

## Emitted when road_distance, side or edge_offset change, so the chunk can
## re-place it.
signal placement_changed

enum Side { LEFT = -1, RIGHT = 1 }

## Distance along the road before its spot at which the cart makes it pop
## up, in metres.
@export_range(0.0, 50.0, 0.5) var ambush_range := 14.0
## Top speed it dashes sideways across the road, in m/s.
@export_range(0.0, 20.0, 0.1) var dash_speed := 2.5
## Flat distance to the cart, in metres, at which it grabs a package and
## knocks the elf off.
@export_range(0.0, 5.0, 0.05) var grab_range := 1.3
## How quickly it turns to face the cart or where it's running (higher is
## snappier).
@export_range(0.1, 40.0, 0.1) var turn_rate := 12.0

@export_group("Placement")
## Metres along the road (set by the chunk it's under).
@export_range(0.0, 1000.0, 0.5) var road_distance := 10.0:
	set(value):
		road_distance = value
		placement_changed.emit()
## Which side of the road it hides on.
@export var side := Side.RIGHT:
	set(value):
		side = value
		placement_changed.emit()
## Metres out from the road edge where it hides.
@export_range(-10.0, 20.0, 0.25) var edge_offset := 1.5:
	set(value):
		edge_offset = value
		placement_changed.emit()

@export_group("Fleeing")
## Degrees its flight turns out from straight ahead, towards its side of the
## cart.
@export_range(0.0, 90.0, 1.0) var flee_angle := 25.0
## Speed it runs off at, in m/s.
@export_range(0.0, 20.0, 0.1) var flee_speed := 3.0
## Seconds it runs off before disappearing.
@export_range(0.0, 20.0, 0.1) var flee_time := 5.0

@export_group("Bonked")
## Seconds it lies knocked over after a package hits it, before it
## disappears.
@export_range(0.0, 10.0, 0.05) var down_time := 0.8
## Seconds it takes to tip over (90 degrees, away from the hit).
@export_range(0.01, 2.0, 0.01) var fall_time := 0.2

@export_group("Look")
## How far the Visual sinks into the ground while hidden, in metres.
@export_range(0.0, 2.0, 0.05) var hide_depth := 1.45
## How fast it rises out of hiding, in m/s.
@export_range(0.1, 20.0, 0.1) var pop_speed := 4.0
## How far the hood tip jiggles while hidden, in degrees.
@export_range(0.0, 30.0, 0.5) var jiggle_degrees := 4.0
## Jiggles per second while hidden.
@export_range(0.0, 20.0, 0.1) var jiggle_rate := 7.0
## Size of the shout text.
@export_range(8, 512) var shout_font_size := 110

enum State { HIDDEN, DASHING, FLEEING, DOWN, GONE }

const SHOUT_COLOR := Color(0.85, 0.6, 1.0)
const DEFAULT_REACH := 6.0

## Ground transform where it hides, in the road frame (world space).
var _spot := Transform3D.IDENTITY
var _spot_set := false
## How far across the road (either way along the spot's right axis) it may
## dash, in metres.
var _reach := DEFAULT_REACH
## Its sideways position along the spot's right axis while hiding/dashing.
var _lateral := 0.0
var _state := State.HIDDEN
var _flee_velocity := Vector3.ZERO
var _flee_left := 0.0
var _jiggle_phase := 0.0
## True once it has grabbed at the cart (it grabs at most once per respawn).
var _grabbed := false
## True while holding a stolen package.
var _carrying := false
## While down: the axis (in the thief's own space) it tips over about, and
## seconds since the hit.
var _fall_axis := Vector3.RIGHT
var _down_elapsed := 0.0
var _cart: Node3D
var _thrower: Thrower
## Collision layer from the scene ("characters", so packages detect it),
## used while it's hittable.
var _active_layer := 16

@onready var _visual: Node3D = $Visual
@onready var _held: Node3D = $Visual/HeldPackage


## The thief a collider belongs to, or null for anything else.
static func from_collider(collider: Object) -> Thief:
	return collider as Thief if collider is Thief else null


func _ready() -> void:
	_active_layer = collision_layer
	if not _spot_set:
		_spot = global_transform
	if Engine.is_editor_hint():
		return
	add_to_group(&"thieves")
	respawn()


## Sets where it hides: [param spot] is a world ground transform in the road
## frame (basis.x road right, -basis.z road forward), and [param reach] how
## far across the road from the spot it may dash, in metres. Puts it back in
## hiding there.
func set_spot(spot: Transform3D, reach: float) -> void:
	_spot_set = true
	_spot = spot.orthonormalized()
	_reach = reach
	if not is_inside_tree():
		return
	if Engine.is_editor_hint():
		global_position = _spot.origin
		_face_spot()
	else:
		respawn()


## Its spot (world space), as set by set_spot().
func spot() -> Transform3D:
	return _spot


## How far across the road it may dash from its spot, in metres.
func reach() -> float:
	return _reach


## True while it's dashing or fleeing (hittable).
func is_active() -> bool:
	return _state == State.DASHING or _state == State.FLEEING


## True while it's crouched in hiding, waiting for the cart.
func is_hiding() -> bool:
	return _state == State.HIDDEN


## True while it's running off (after a grab or giving up).
func is_fleeing() -> bool:
	return _state == State.FLEEING


## True while it's holding a stolen package.
func is_carrying() -> bool:
	return _carrying


## Back in hiding at its spot, holding nothing.
func respawn() -> void:
	_state = State.HIDDEN
	_lateral = 0.0
	_flee_velocity = Vector3.ZERO
	_flee_left = 0.0
	_grabbed = false
	_carrying = false
	_down_elapsed = 0.0
	collision_layer = 0
	visible = true
	global_position = _spot.origin
	_face_spot()
	if _visual:
		_visual.basis = Basis.IDENTITY
		_visual.position = Vector3.DOWN * hide_depth
	_show_held(false)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match _state:
		State.HIDDEN:
			_hide(delta)
		State.DASHING:
			_dash(delta)
		State.FLEEING:
			_flee(delta)
		State.DOWN:
			_lie_down(delta)


## Hit by a package at [param point], flying at [param hit_velocity]: tips
## over away from the hit, can't be hit again, and disappears after
## down_time. A stolen package it was holding pops out of its hands as a
## loose package the cart can pick up. Returns true the first time, false if
## it's not dashing or fleeing (hidden, already down or gone).
func bonk(_package: Package, _point: Vector3, hit_velocity: Vector3) -> bool:
	if not is_active():
		return false
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else global_basis.z
	# Tip over about the horizontal axis across the hit, in its own space so
	# the Visual's rotation carries the top towards where the hit was going.
	var local_away := (global_basis.inverse() * flat)
	local_away.y = 0.0
	local_away = local_away.normalized() if local_away.length_squared() > 0.0001 else Vector3.BACK
	_fall_axis = Vector3.UP.cross(local_away).normalized()
	_down_elapsed = 0.0
	_state = State.DOWN
	collision_layer = 0
	if _carrying:
		var thrower := _find_thrower()
		if thrower:
			# Lands in the cart's lane at this distance along the road, so a
			# thief bonked out past the verge still drops it where the cart
			# can ride over it.
			var land_at := Vector3(global_position.x, _spot.origin.y, global_position.z)
			var cart := _find_cart()
			if cart:
				var right := _spot.basis.x
				land_at += right * (cart.global_position - land_at).dot(right)
			thrower.drop_package(_held.global_position, land_at)
		_carrying = false
		_show_held(false)
	return true


## Knocked over: tips 90 degrees over fall_time, lies there, and disappears
## after down_time.
func _lie_down(delta: float) -> void:
	_down_elapsed += delta
	_visual.position.y = move_toward(_visual.position.y, 0.0, pop_speed * delta)
	var t := clampf(_down_elapsed / maxf(fall_time, 0.001), 0.0, 1.0)
	var eased := 1.0 - (1.0 - t) * (1.0 - t)
	_visual.basis = Basis(_fall_axis, PI * 0.5 * eased)
	if _down_elapsed >= down_time:
		_state = State.GONE
		visible = false


func _find_cart() -> Node3D:
	if not is_instance_valid(_cart):
		_cart = get_tree().get_first_node_in_group(&"cart") as Node3D
	return _cart


func _find_thrower() -> Thrower:
	if not is_instance_valid(_thrower):
		_thrower = get_tree().get_first_node_in_group(&"thrower") as Thrower
	return _thrower


## Metres the cart still has to go along the road to reach its spot
## (negative once it has passed).
func _cart_before(cart: Node3D) -> float:
	return (_spot.origin - cart.global_position).dot(-_spot.basis.z)


## Crouched with only the hood tip showing, jiggling, until the cart comes.
func _hide(delta: float) -> void:
	_jiggle_phase = fmod(_jiggle_phase + TAU * jiggle_rate * delta, TAU)
	_visual.rotation = Vector3(0.0, 0.0, deg_to_rad(jiggle_degrees) * sin(_jiggle_phase))
	var cart := _find_cart()
	if cart == null:
		return
	var before := _cart_before(cart)
	if before > 0.0 and before <= ambush_range:
		_ambush()


func _ambush() -> void:
	_state = State.DASHING
	collision_layer = _active_layer
	_visual.rotation = Vector3.ZERO
	_shout("Hehe!")


## Rises out of hiding and runs sideways across the road towards the cart's
## sideways position, facing the cart. Grabs once it's close enough; gives up
## once the cart has passed.
func _dash(delta: float) -> void:
	_visual.position.y = move_toward(_visual.position.y, 0.0, pop_speed * delta)
	var cart := _find_cart()
	if cart == null:
		return
	if _try_grab(cart):
		return
	if _cart_before(cart) <= 0.0:
		_start_flee(cart, "Drat!")
		return
	var target := clampf((cart.global_position - _spot.origin).dot(_spot.basis.x), -_reach, _reach)
	_lateral = move_toward(_lateral, target, dash_speed * delta)
	global_position = _spot.origin + _spot.basis.x * _lateral
	_face(cart.global_position - global_position, delta)
	_try_grab(cart)


## If the cart is within grab_range: takes a package from the supply (if
## there's one), knocks the elf off and flees. Returns true if it grabbed.
func _try_grab(cart: Node3D) -> bool:
	if _grabbed or _state != State.DASHING:
		return false
	var gap := cart.global_position - global_position
	if Vector2(gap.x, gap.z).length() >= grab_range:
		return false
	_grabbed = true
	var thrower := _find_thrower()
	_carrying = thrower != null and thrower.has_packages()
	if _carrying:
		thrower.add_packages(-1)
	var controller := cart as CartController
	if controller:
		controller.knock_off(global_position)
	_show_held(_carrying)
	_start_flee(cart, "Mine!" if _carrying else "Bah!")
	return true


## Runs off diagonally ahead along the road, out towards the side of the cart
## it's on, shouting [param text]. After a grab or giving up.
func _start_flee(cart: Node3D, text: String) -> void:
	var right := _spot.basis.x
	var side := signf((global_position - cart.global_position).dot(right))
	if side == 0.0:
		side = 1.0
	var angle := deg_to_rad(flee_angle)
	var direction := -_spot.basis.z * cos(angle) + right * side * sin(angle)
	direction.y = 0.0
	_flee_velocity = direction.normalized() * flee_speed
	_flee_left = flee_time
	_state = State.FLEEING
	_shout(text)


func _flee(delta: float) -> void:
	_visual.position.y = move_toward(_visual.position.y, 0.0, pop_speed * delta)
	global_position += _flee_velocity * delta
	_face(_flee_velocity, delta)
	_flee_left -= delta
	if _flee_left <= 0.0:
		_state = State.GONE
		collision_layer = 0
		visible = false
		_carrying = false


## Pops [param text] up above it. The label goes on the thief's parent so it
## outlives the thief disappearing.
func _shout(text: String) -> void:
	var holder := get_parent()
	if holder == null:
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = shout_font_size
	label.outline_size = 28
	label.modulate = SHOUT_COLOR
	label.outline_modulate = Color(0.15, 0.12, 0.18)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.top_level = true
	holder.add_child(label)
	label.global_position = global_position + Vector3.UP * 2.4
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * 0.6, 1.0) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


## Shows or hides the package held over its head. While holding it, the hands
## at its sides are hidden (HeldPackage has its own pair holding the box).
func _show_held(on: bool) -> void:
	if _held == null:
		return
	_held.visible = on
	_visual.get_node(^"HandLeft").visible = not on
	_visual.get_node(^"HandRight").visible = not on


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	global_rotation.y = lerp_angle(global_rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


## Faces up the road from its spot.
func _face_spot() -> void:
	var forward := -_spot.basis.z
	global_rotation = Vector3(0.0, atan2(-forward.x, -forward.z), 0.0)
