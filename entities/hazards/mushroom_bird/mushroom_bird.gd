@tool
class_name MushroomBird
extends CharacterBody3D
## A mushroom bird: hovers at head height beside the road and wanders back
## and forth across it between its two beat points, pausing at each end.
## While the cart is coming (ahead of it on the road and within stare_range)
## it stops where it is and stares at the cart; once the cart has passed, it
## goes back to wandering.
##
## Bonked by a package (bonk()) it tumbles out of the air and disappears
## until respawn(). Rammed by the cart (ram()) it squawks and flies up and
## away, then disappears until respawn(). While it isn't active nothing hits
## it (collision layer 0).
##
## It moves itself by setting global_position (no physics collisions). The
## root stays at hover height; bobbing and flapping only move the Visual.
##
## Under a chunk's "Troublemakers" node, the chunk places it at road_distance
## and side, edge_offset metres out from the road edge, and its beat runs
## across the road to the same distance out from the other edge.

## Emitted when road_distance, side or edge_offset change, so the chunk can
## re-place it.
signal placement_changed

enum Side { LEFT = -1, RIGHT = 1 }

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

@export_group("Placement")
## Metres along the road (set by the chunk it's under).
@export_range(0.0, 1000.0, 0.5) var road_distance := 10.0:
	set(value):
		road_distance = value
		placement_changed.emit()
## Which side of the road its beat starts on.
@export var side := Side.RIGHT:
	set(value):
		side = value
		placement_changed.emit()
## Metres out from the road edge at each end of its beat.
@export_range(-10.0, 20.0, 0.25) var edge_offset := 1.0:
	set(value):
		edge_offset = value
		placement_changed.emit()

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

@export_group("Tumbling")
## Flat speed it's knocked along the package's direction when bonked, in m/s.
@export_range(0.0, 20.0, 0.1) var tumble_speed := 4.0
## Upward speed it's knocked with when bonked, in m/s.
@export_range(0.0, 20.0, 0.1) var tumble_lift := 2.5
## Seconds it tumbles before disappearing.
@export_range(0.0, 5.0, 0.05) var tumble_time := 0.7
## How fast it spins while tumbling, in turns per second.
@export_range(0.0, 10.0, 0.1) var tumble_spin := 2.5

@export_group("Fleeing")
## Speed it flies up and away from the cart when rammed, in m/s.
@export_range(0.0, 30.0, 0.1) var flee_speed := 6.0
## Seconds it flies off before disappearing.
@export_range(0.0, 5.0, 0.05) var flee_time := 0.8
## How fast the wings flap while fleeing, as a multiple of flap_rate.
@export_range(1.0, 5.0, 0.1) var flee_flap_scale := 2.5
## Size of the squawk text.
@export_range(8, 512) var shout_font_size := 120

enum State { ACTIVE, TUMBLING, FLEEING, GONE }

const SQUAWK_COLOR := Color(1.0, 0.85, 0.3)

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
var _state := State.ACTIVE
var _velocity := Vector3.ZERO
var _tumble_left := 0.0
var _flee_left := 0.0
var _spin_axis := Vector3.RIGHT
var _gravity := 9.8
## Collision layer from the scene ("characters", so the cart's hitbox and
## packages detect it), restored on respawn.
var _active_layer := 16

@onready var _visual: Node3D = $Visual
@onready var _wing_left: Node3D = $Visual/WingLeft
@onready var _wing_right: Node3D = $Visual/WingRight


## The bird a collider belongs to, or null for anything else.
static func from_collider(collider: Object) -> MushroomBird:
	return collider as MushroomBird if collider is MushroomBird else null


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"mushroom_birds")
		_gravity = ThrowArc.default_gravity()
	_active_layer = collision_layer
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


## Ground point under the start of its beat, world space.
func beat_start() -> Vector3:
	return _start - Vector3.UP * hover_height


## Ground point under the end of its beat, world space.
func beat_end() -> Vector3:
	return _end - Vector3.UP * hover_height


## True while it has stopped to stare at the cart.
func is_staring() -> bool:
	return _staring


## True while it's hovering, wandering or staring (hittable).
func is_active() -> bool:
	return _state == State.ACTIVE


## True while it's tumbling out of the air after a bonk.
func is_tumbling() -> bool:
	return _state == State.TUMBLING


## Hit by [param package] at [param point], moving at [param hit_velocity]:
## tumbles out of the air along the package's flat direction, then
## disappears. Returns true the first time, false if it's already down.
func bonk(_package: Package, _point: Vector3, hit_velocity: Vector3) -> bool:
	if _state != State.ACTIVE:
		return false
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	_velocity = flat * tumble_speed + Vector3.UP * tumble_lift
	_spin_axis = Vector3.UP.cross(flat).normalized()
	_tumble_left = tumble_time
	_staring = false
	_state = State.TUMBLING
	collision_layer = 0
	return true


## True while it's flying off after the cart ran into it.
func is_fleeing() -> bool:
	return _state == State.FLEEING


## Run into by the cart: squawks and flies up and away from the cart, then
## disappears. Returns true the first time, false if it's already down or
## flying off.
func ram() -> bool:
	if _state != State.ACTIVE:
		return false
	var away := -global_basis.z
	var cart := _find_cart()
	if cart:
		var gap := global_position - cart.global_position
		gap.y = 0.0
		away = gap if gap.length_squared() > 0.0001 else -cart.global_basis.z
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.FORWARD
	_velocity = (away + Vector3.UP).normalized() * flee_speed
	_flee_left = flee_time
	_staring = false
	_state = State.FLEEING
	collision_layer = 0
	_shout("SQUAWK!")
	return true


## Back at its beat start, wandering, visible and hittable.
func respawn() -> void:
	_state = State.ACTIVE
	_staring = false
	_heading_to_end = true
	_pause_left = 0.0
	_velocity = Vector3.ZERO
	collision_layer = _active_layer
	visible = true
	global_position = _start
	rotation = Vector3(0.0, rotation.y, 0.0)
	_visual.basis = Basis.IDENTITY
	_visual.position = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match _state:
		State.TUMBLING:
			_tumble(delta)
			return
		State.FLEEING:
			_flee(delta)
			return
		State.GONE:
			return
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


## Falls under gravity, spinning, then disappears.
func _tumble(delta: float) -> void:
	_velocity.y -= _gravity * delta
	global_position += _velocity * delta
	if _spin_axis.length_squared() > 0.0:
		_visual.global_rotate(_spin_axis, TAU * tumble_spin * delta)
	_tumble_left -= delta
	if _tumble_left <= 0.0:
		_state = State.GONE
		visible = false


## Flies off in a straight line, flapping hard, then disappears.
func _flee(delta: float) -> void:
	global_position += _velocity * delta
	_face(_velocity, delta)
	_animate(delta, flee_flap_scale)
	_flee_left -= delta
	if _flee_left <= 0.0:
		_state = State.GONE
		visible = false


## Pops [param text] up above it. The label goes on the bird's parent so it
## outlives the bird disappearing.
func _shout(text: String) -> void:
	var holder := get_parent()
	if holder == null:
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = shout_font_size
	label.outline_size = 28
	label.modulate = SQUAWK_COLOR
	label.outline_modulate = Color(0.15, 0.12, 0.18)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.top_level = true
	holder.add_child(label)
	label.global_position = global_position + Vector3.UP * 0.8
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * 0.6, 1.0) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


## Bobs the body and flaps the wings (the root itself stays put), flapping
## [param flap_scale] times as fast as usual.
func _animate(delta: float, flap_scale: float = 1.0) -> void:
	_bob_phase = fmod(_bob_phase + TAU * bob_rate * delta, TAU)
	_flap_phase = fmod(_flap_phase + TAU * flap_rate * flap_scale * delta, TAU)
	_visual.position.y = sin(_bob_phase) * bob_height
	var flap := deg_to_rad(flap_degrees) * sin(_flap_phase)
	_wing_left.rotation.z = -flap
	_wing_right.rotation.z = flap
