class_name Firefly
extends Node3D
## One firefly of a FireflyGlade: it drifts about inside its area, and darts away from an
## elf that comes near. An empty-handed press of Use catches it (ElfReach.catch_target).
##
## While it drifts, a standing elf within shy_range (flat) makes it dart away from the
## nearest one, straight on at dart_speed for dart_time. It turns off that line only where
## the area's edge is in the way, and slides along an edge it meets. Then it rests for
## rest_time, still and brighter, and doesn't mind elves. It can be caught at any time.
## The glade can have it rest for longer (rest_for()), which the copter's horn does.
##
## It never leaves the area start() gave it (in its parent's space, x by z). It touches
## nothing: packages fly through it, and it flies over whatever stands there. Its origin
## stays on the ground, and its Model hovers over that.
##
## In group "fireflies", caught or not. A caught one is hidden until come_back(), so it
## stays the same node all day. What it rolls comes from the generator start() gave it.

enum State {
	## Flying slowly from one random spot to the next.
	DRIFTING,
	## Getting away from an elf.
	DARTING,
	## Still and bright, after a dart or for rest_for().
	RESTING,
	## Caught, or not started yet: hidden.
	AWAY,
}

## The directions a dart may take, in degrees off straight away from the elf: the first
## with room for the whole dart, or else the one with the most.
const DART_TURNS: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0]
## How near (m) the spot it drifts to counts as there.
const ARRIVED := 0.1

## [param elf] caught it. It's hidden already.
signal caught(elf: Elf)

## How fast it drifts about, in m/s.
@export_range(0.0, 10.0, 0.05) var drift_speed := 0.8
## A standing elf this near (flat, in m) makes it dart away.
@export_range(0.0, 10.0, 0.05) var shy_range := 2.4
## How fast it darts, in m/s. Faster than an elf walks (Elf.walk_speed), so it gets away.
@export_range(0.0, 10.0, 0.05) var dart_speed := 3.4
## Seconds a dart takes.
@export_range(0.0, 10.0, 0.05) var dart_time := 1.2
## Seconds it rests after a dart before it can dart again.
@export_range(0.0, 10.0, 0.05) var rest_time := 0.8
## How near (flat, in m) an elf must be to catch it.
@export_range(0.0, 5.0, 0.05) var catch_range := 1.0

@export_group("Look")
## How high over the ground its middle hovers, in m.
@export_range(0.0, 3.0, 0.05) var hover_height := 0.75
## How far up and down it bobs (m), and how many times a second.
@export_range(0.0, 0.5, 0.01) var bob_height := 0.08
@export_range(0.0, 5.0, 0.05) var bob_rate := 0.8
## How quickly it turns to where it's flying, in rad/s.
@export_range(0.1, 50.0, 0.1) var turn_speed := 8.0
## How far its wings swing either way (degrees), and how many times a second.
@export_range(0.0, 90.0, 1.0) var flap_degrees := 28.0
@export_range(0.0, 30.0, 0.5) var flap_rate := 7.0
## The light over its colours, and how strong it is flying and resting.
@export var glow_color := Color(1.0, 0.72, 0.2)
@export_range(0.0, 1.0, 0.01) var glow := 0.12
@export_range(0.0, 1.0, 0.01) var rest_glow := 0.4

var _state := State.AWAY
## Where it may be, in its parent's space (x by z).
var _area := Rect2()
var _rng: RandomNumberGenerator
## Where it's drifting to, in its parent's space.
var _goal := Vector3.ZERO
## The way it's darting (flat, unit), in its parent's space.
var _dart := Vector3.ZERO
## Seconds left of the dart or the rest.
var _left := 0.0
var _bob := 0.0
var _flap := 0.0
## Its own, as each one glows by itself.
var _light := StandardMaterial3D.new()

@onready var _model: Node3D = $Model
@onready var _wings: Array[Node3D] = [$Model/WingL, $Model/WingR]


func _init() -> void:
	visible = false


func _ready() -> void:
	add_to_group(&"fireflies")
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	($Model/Body as MeshInstance3D).material_overlay = _light
	_pose(0.0)


func _physics_process(delta: float) -> void:
	match _state:
		State.DRIFTING:
			var elf := _nearest_elf()
			if elf and flat_distance(elf) <= shy_range:
				_start_dart(elf)
				_fly(_dart * dart_speed, delta)
			else:
				_drift(delta)
		State.DARTING:
			_fly(_dart * dart_speed, delta)
			_left -= delta
			if _left <= 0.0:
				_state = State.RESTING
				_left = rest_time
		State.RESTING:
			_left -= delta
			if _left <= 0.0:
				_state = State.DRIFTING
				_pick_goal()


func _process(delta: float) -> void:
	if _state != State.AWAY:
		_pose(delta)


## Puts it at [param at] in [param area] (both in its parent's space, the area x by z),
## drifting. It rolls with [param rng] from now on.
func start(at: Vector3, area: Rect2, rng: RandomNumberGenerator) -> void:
	_area = area
	_rng = rng
	_bob = _rng.randf()
	come_back(at)


## Out again after it was caught, drifting, at [param at] (in its parent's space).
func come_back(at: Vector3) -> void:
	position = _inside(at)
	rotation.y = _rng.randf_range(-PI, PI)
	_state = State.DRIFTING
	_pick_goal()
	visible = true


## Has it rest here for [param seconds] from now, whatever it was doing, and then drift on. A
## longer rest it's having goes on. Nothing while it's away.
func rest_for(seconds: float) -> void:
	if not is_catchable():
		return
	_left = maxf(seconds, _left) if _state == State.RESTING else seconds
	_state = State.RESTING


## [param elf] catches it: it's gone until come_back(). False if it already is.
func catch_by(elf: Elf) -> bool:
	if not is_catchable():
		return false
	_state = State.AWAY
	visible = false
	caught.emit(elf)
	return true


## Whether it's out, so an elf in reach could catch it.
func is_catchable() -> bool:
	return _state != State.AWAY


func state() -> State:
	return _state


## Where its middle hovers now (world), which is where what it drops comes from.
func middle() -> Vector3:
	return _model.global_position


## Flat distance (m) from it to [param node].
func flat_distance(node: Node3D) -> float:
	var offset := node.global_position - global_position
	return Vector2(offset.x, offset.z).length()


## Every elf in [param tree] that's on its feet: one that's knocked out scares nothing.
static func standing_elves(tree: SceneTree) -> Array[Elf]:
	var found: Array[Elf] = []
	for node in tree.get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and not elf.hearts().is_knocked_out():
			found.append(elf)
	return found


func _nearest_elf() -> Elf:
	var nearest: Elf = null
	for elf in standing_elves(get_tree()):
		if nearest == null or flat_distance(elf) < flat_distance(nearest):
			nearest = elf
	return nearest


func _drift(delta: float) -> void:
	var offset := _goal - position
	if offset.length() <= ARRIVED:
		_pick_goal()
		offset = _goal - position
	_fly(offset.normalized() * drift_speed, delta)


func _pick_goal() -> void:
	_goal = Vector3(_rng.randf_range(_area.position.x, _area.end.x), position.y,
			_rng.randf_range(_area.position.y, _area.end.y))


func _start_dart(elf: Elf) -> void:
	_state = State.DARTING
	_left = dart_time
	var from: Vector3 = (get_parent() as Node3D).to_local(elf.global_position)
	var away := Vector3(position.x - from.x, 0.0, position.z - from.z).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	var length := dart_speed * dart_time
	var most := -1.0
	for turn in DART_TURNS:
		var way := away.rotated(Vector3.UP, deg_to_rad(turn))
		# How much of the dart the edges would leave.
		var room := position.distance_to(_inside(position + way * length))
		if room > most + 0.01:
			most = room
			_dart = way
		if room > length - 0.01:
			return


## Moves it at [param velocity] (flat, in its parent's space), never out of the area.
func _fly(velocity: Vector3, delta: float) -> void:
	position = _inside(position + velocity * delta)
	if velocity.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-velocity.x, -velocity.z), turn_speed * delta)


## [param point] (in its parent's space), or the nearest one to it inside the area.
func _inside(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x, _area.position.x, _area.end.x), point.y,
			clampf(point.z, _area.position.y, _area.end.y))


## Bobs and flaps, but for a rest: then it hangs still, and shines.
func _pose(delta: float) -> void:
	var resting := _state == State.RESTING
	if not resting:
		_bob += bob_rate * delta
		_flap += flap_rate * delta
	_model.position.y = hover_height + bob_height * sin(TAU * _bob)
	var swing := deg_to_rad(flap_degrees) * sin(TAU * _flap)
	_wings[0].rotation.z = -swing
	_wings[1].rotation.z = swing
	_light.albedo_color = Color(glow_color, rest_glow if resting else glow)
