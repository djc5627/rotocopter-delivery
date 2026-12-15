class_name ThiefSpawner
extends Node3D
## Sends board thieves (BoardThief) onto the board, one at a time.
##
## The first comes first_delay seconds after it's ready, then each next one
## interval seconds after the last is gone (sent gone, or freed some other
## way). When one is due but there's nothing to steal in steal_area
## (BoardThief.stealable(), with the thief scene's loose_delay), it waits until
## there is. Each comes in by one of the ways in, picked with the spawner's
## own RandomNumberGenerator (seeded from spawn_seed, 0 = random): edges[i]
## in the trees and gates[i] inside, paired by index.
##
## The thief is added as a child of the spawner, so what it drops and the
## words it shouts end up under the spawner too.
##
## edges, gates and steal_area are local to the spawner. Edges and gates
## follow its whole transform; steal_area (x by z) only moves with its
## position, so don't rotate or scale the spawner.
##
## With enabled off, no thief comes and the countdown stays where it is; a
## thief already out carries on.

## Emitted when a thief comes in, after start().
signal thief_came(thief: BoardThief)

## Off: no thieves come (the countdown pauses).
@export var enabled := true
## The thief sent in each time.
@export var thief_scene: PackedScene = preload("res://entities/hazards/board_thief/board_thief.tscn")
## Seconds after it's ready before the first thief comes.
@export_range(0.0, 600.0, 0.1) var first_delay := 20.0
## Seconds after a thief is gone before the next one comes.
@export_range(0.0, 600.0, 0.1) var interval := 20.0
## Seed for picking ways in; 0 picks a random one.
@export var spawn_seed := 0
## Where each way in starts, in the trees (local). Paired with gates by index.
@export var edges := PackedVector3Array([
	Vector3(-12, 0, 0), Vector3(12, 0, 0), Vector3(-5.5, 0, 9), Vector3(5.5, 0, 9),
])
## Where each way in reaches the open board (local), in a clear line from its edge.
@export var gates := PackedVector3Array([
	Vector3(-9, 0, 0), Vector3(9, 0, 0), Vector3(-5.5, 0, 6.2), Vector3(5.5, 0, 6.2),
])
## Where thieves may steal from (local; x by z).
@export var steal_area := Rect2(-9, -5, 18, 11.2)

var _rng := RandomNumberGenerator.new()
## The thief out now (may have been freed: use current_thief()).
var _thief: BoardThief
## True from sending a thief until it's gone or freed (a freed _thief may
## not read as null, so this says whether one is out).
var _out := false
## Seconds left before the next thief is due.
var _wait := 0.0
## The thief scene's loose_delay, read once (negative until then).
var _loose_delay := -1.0


func _ready() -> void:
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()
	_wait = first_delay


## The thief out now, or null.
func current_thief() -> BoardThief:
	if _thief_out():
		return _thief
	return null


## steal_area in world space (moved by the spawner's position only).
func world_steal_area() -> Rect2:
	return Rect2(steal_area.position + Vector2(global_position.x, global_position.z), steal_area.size)


func _physics_process(delta: float) -> void:
	if _out and not _thief_out():
		_on_thief_gone()
	if _out or not enabled:
		return
	_wait = maxf(_wait - delta, 0.0)
	if _wait > 0.0:
		return
	if BoardThief.stealable(get_tree(), world_steal_area(), _thief_loose_delay()).is_empty():
		return
	_send_thief()


func _thief_out() -> bool:
	return _out and is_instance_valid(_thief) and not _thief.is_queued_for_deletion()


func _send_thief() -> void:
	var ways := mini(edges.size(), gates.size())
	if ways == 0 or thief_scene == null:
		return
	var way := _rng.randi_range(0, ways - 1)
	var node := thief_scene.instantiate()
	var thief := node as BoardThief
	if thief == null:
		node.free()
		return
	_thief = thief
	_out = true
	add_child(thief)
	thief.gone.connect(_on_thief_gone)
	thief.start(to_global(edges[way]), to_global(gates[way]), world_steal_area())
	thief_came.emit(thief)


## The thief is gone (or freed): the next is due interval from now.
func _on_thief_gone() -> void:
	if not _out:
		return
	_out = false
	_thief = null
	_wait = interval


## How long a package must lie loose before the thief scene's thieves take it.
func _thief_loose_delay() -> float:
	if _loose_delay < 0.0:
		_loose_delay = 0.0
		if thief_scene:
			var node := thief_scene.instantiate()
			if node is BoardThief:
				_loose_delay = (node as BoardThief).loose_delay
			node.free()
	return _loose_delay
