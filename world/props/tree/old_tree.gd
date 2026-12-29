class_name OldTree
extends Node3D
## The grumpy old tree, a side job (SideJob.OLD_TREE). On its day one of the board's
## ChoppableTrees is it, by the day's seed (pick()), and has this as a child: its whacks
## come here (whack()), and this model, stump and body stand in for its own.
##
## Whacks by any elves add up, each shaking it and tipping it further from whoever
## whacked it last. After [member hits] of them it topples away from the last one. Then
## its logs land round the stump, loose (Gathered.drop). The last whack wins the star. It gives
## nothing before that. The ChoppableTree grows back later, as an ordinary tree without this.
##
## In group "old_trees", so the sharp axe can change its hits (RunBoosts). Its face is on
## its +Z side.

const SCENE_PATH := "res://world/props/tree/old_tree.tscn"

## Whacks to fell it.
@export_range(1, 200) var hits := 24

@export_group("Logs")
## How many it gives as it falls.
@export_range(0, 20) var logs := 6
## How far from the trunk (flat, in m) they land, or the nearest free spot to that.
@export_range(0.3, 5.0, 0.05) var log_toss := 1.4

@export_group("Whacked")
## Seconds the shake from a whack lasts.
@export_range(0.0, 2.0, 0.01) var shake_time := 0.25
## How far a whack shakes it, in degrees: the first one, and the last.
@export_range(0.0, 45.0, 0.5) var first_shake_degrees := 3.0
@export_range(0.0, 45.0, 0.5) var last_shake_degrees := 7.0
## How many times further a strong whack (worth more than one) shakes it.
@export_range(1.0, 5.0, 0.1) var strong_shake := 2.0
## How far it leans just before it falls, in degrees. It leans further with every whack.
@export_range(0.0, 45.0, 0.5) var lean_degrees := 13.0
## How fast it gets to each new lean, in degrees a second.
@export_range(1.0, 360.0, 1.0) var lean_speed := 60.0
## How high its top is, in m: where the ChopDials' dial stands.
@export_range(0.0, 10.0, 0.05) var top_height := 3.0

@export_group("Falling")
## Seconds it takes to topple.
@export_range(0.05, 3.0, 0.05) var fall_time := 0.6
## How far over it goes, in degrees.
@export_range(10.0, 90.0, 1.0) var fall_degrees := 82.0
## The smoke it goes up in: how big (m) and for how long (s).
@export_range(0.1, 3.0, 0.05) var smoke_radius := 0.9
@export_range(0.05, 3.0, 0.05) var smoke_time := 0.6
@export var smoke_color := Color(0.93, 0.91, 0.84)
@export_group("")

## Whacks so far.
var _taken := 0
## Seconds since the last whack, and into the fall.
var _shake_age := INF
## Whether that one was strong.
var _strong := false
var _fall_age := 0.0
## The way it was last whacked, as the axis (local) it tips round.
var _axis := Vector3.RIGHT
## How it leans, and leant as it began to fall: an axis (local) times an angle.
var _lean := Vector3.ZERO
var _fell_from := Vector3.ZERO
var _falling := false
var _felled := false

@onready var _model: Node3D = $Model
@onready var _stump: Node3D = $Stump
@onready var _trunk_shape: CollisionShape3D = $Body/TrunkShape


## Which of the board's trees is the old one today, by the day's seed. It has a generator of
## its own, so no other roll changes. Null with no trees.
static func pick(tree: SceneTree) -> ChoppableTree:
	var trees := tree.get_nodes_in_group(&"choppable_trees")
	if trees.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.day_seed(), "old_tree"])
	return trees[rng.randi_range(0, trees.size() - 1)] as ChoppableTree


func _ready() -> void:
	add_to_group(&"old_trees")
	reset()


func _physics_process(delta: float) -> void:
	if _felled:
		return
	if _falling:
		_fall_age += delta
		if _fall_age >= fall_time:
			_land()
			return
	else:
		_shake_age += delta
		_lean = _lean.move_toward(_axis * deg_to_rad(lean_degrees) * progress(), deg_to_rad(lean_speed) * delta)
	_pose()


## True until the last whack: false as it falls and as a stump.
func is_standing() -> bool:
	return not _falling and not _felled


## True once it's down: only the stump is left.
func is_felled() -> bool:
	return _felled


## Whacks so far.
func taken() -> int:
	return _taken


## How much of the work is done, 0 to 1.
func progress() -> float:
	return clampf(float(_taken) / hits, 0.0, 1.0)


## One hit, that counts as [param strength] whacks and pushes it [param away] (world, flat,
## 1 long). Nothing once it falls.
func whack(away: Vector3, strength := 1) -> void:
	if not is_standing():
		return
	_taken = mini(_taken + strength, hits)
	_strong = strength > 1
	_axis = (global_basis.inverse() * Vector3.UP.cross(away)).normalized()
	_shake_age = 0.0
	if _taken >= hits:
		_falling = true
		_fall_age = 0.0
		_fell_from = _lean
		_show_state()
		# Now, not as it lands: the day may be over by then.
		get_tree().call_group(SideJob.GROUP, &"win", SideJob.OLD_TREE, global_position)


## Standing upright again, with no whacks.
func reset() -> void:
	_taken = 0
	_shake_age = INF
	_lean = Vector3.ZERO
	_falling = false
	_felled = false
	_pose()
	_show_state()


## It hits the ground: smoke where its crown is, and the logs.
func _land() -> void:
	_falling = false
	_felled = true
	_show_state()
	var away := (global_basis * _axis).cross(Vector3.UP).normalized()
	SmokeBurst.spawn(get_parent(), global_position + away * smoke_radius * 1.5, smoke_radius, smoke_time, smoke_color)
	var tree := get_parent() as ChoppableTree
	for i in logs:
		# Evenly round it, with none right where it fell.
		var way := away.rotated(Vector3.UP, TAU * (i + 0.5) / logs)
		Gathered.drop(tree.get_parent(), tree.item, global_position + Vector3.UP * ChoppableTree.LOG_HEIGHT,
				global_position + way * log_toss)


## Shows the tree or the stump. The stump is there as it falls too, and always solid.
func _show_state() -> void:
	_model.visible = not _felled
	_stump.visible = not is_standing()
	_trunk_shape.set_deferred(&"disabled", not is_standing())


## Tips the model for its lean and its shake, or for how far it has fallen.
func _pose() -> void:
	var tip := _lean
	var lift := 0.0
	if _falling:
		var share := pow(clampf(_fall_age / fall_time, 0.0, 1.0), 2.0)
		tip = _fell_from.lerp(_axis * deg_to_rad(fall_degrees), share)
		# Off the stump, so it doesn't sink into the ground as it lies down.
		lift = ChoppableTree.LOG_HEIGHT * share
	elif _shake_age < shake_time:
		var t := _shake_age / shake_time
		var degrees := lerpf(first_shake_degrees, last_shake_degrees, progress()) * (strong_shake if _strong else 1.0)
		tip += _axis * deg_to_rad(degrees) * (1.0 - t) * sin(t * TAU * ChoppableTree.SHAKE_SWINGS)
	var angle := tip.length()
	_model.transform = Transform3D(Basis(tip / angle, angle) if angle > 0.0001 else Basis.IDENTITY,
			Vector3.UP * lift)
