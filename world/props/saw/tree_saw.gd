class_name TreeSaw
extends Node3D
## The team's one saw, that cuts a ChoppableTree down by itself, once they have it.
##
## It's off (active) until it's bought: not to be seen, chopping block and all, with no
## bubble, and never sent to a tree, so a press at one only chops. What follows is how it
## works switched on, which can happen at any time. Switched off again, it's back at rest.
##
## It rests where the scene puts it until an empty-handed elf's press of Use at a tree sends
## it there (send_to(), from Elf._handle_use). There it does rate whacks' worth of work a
## second (ChoppableTree.work), on top of any elf's whacks. Its logs land on the side
## facing the post office. While it cuts, it stays: a press at another tree only
## chops. When its tree is a stump it stops beside it, free for the next press, and
## doesn't start by itself when that grows back.
##
## At "Go!" every tree is filled up again (ChoppableTree.refilled). A saw put on one in the
## countdown is cutting it after that, even if it was a stump by then.
##
## The old tree can't be sawn: the saw is never sent to it, and is back at its resting place
## if its tree becomes it. It has no body, so nothing bumps into it. Its look is all
## in the Model child
## (SawModel), which hops over when this moves.
##
## In group "tree_saws", and "stations" for its bubble (StationBubbles).

## At its resting place, on a tree and cutting, or beside the stump it made.
enum State { RESTING, CUTTING, STOPPED }

## Whether the team has it.
@export var active := false:
	set(value):
		active = value
		# Before that, _ready() does it, once it knows where it rests.
		if is_node_ready():
			_apply_active()
## How much it cuts, in whacks' worth a second.
@export_range(0.0, 20.0, 0.1) var rate := 1.2
## Where it is on a tree, from the foot of the trunk, in m (world axes; +Z is towards the
## camera).
@export var cut_offset := Vector3(0.0, 0.2, 0.42)
## Height of the tip of its bubble over the foot of its tree, and of a stump, in m.
@export_range(0.0, 5.0, 0.05) var bubble_height := 1.7
@export_range(0.0, 5.0, 0.05) var stump_bubble_height := 0.6

var _state := State.RESTING
## The tree it's on, or stopped beside. It may have been freed since.
var _tree: ChoppableTree
## Where the scene put it.
var _rest_at: Transform3D


## Puts a free saw on [param tree], if there is one and it can be sawn.
static func send_to(tree: ChoppableTree) -> void:
	for node in tree.get_tree().get_nodes_in_group(&"tree_saws"):
		if (node as TreeSaw).put_on(tree):
			return


func _ready() -> void:
	add_to_group(&"tree_saws")
	add_to_group(&"stations")
	_rest_at = global_transform
	_apply_active()


func _physics_process(delta: float) -> void:
	if _state == State.RESTING:
		return
	if tree() == null or _tree.old_tree():
		_rest()
		return
	if _state != State.CUTTING:
		return
	if _tree.work(rate * delta, _tree.global_position - _way_to_post_office()):
		Sfx.play(&"saw_log")
	if not _tree.is_choppable():
		_state = State.STOPPED


## Starts it on [param target], from wherever it is. Returns false, and does nothing, while
## it's off or cutting, and for a stump or the old tree.
func put_on(target: ChoppableTree) -> bool:
	if not is_free() or not target.is_choppable() or target.old_tree():
		return false
	_leave_tree()
	_tree = target
	_tree.refilled.connect(_on_tree_refilled)
	_state = State.CUTTING
	global_transform = Transform3D(Basis.IDENTITY, _tree.global_position + cut_offset)
	return true


## The tree it's cutting, or stopped beside. Null at its resting place.
func tree() -> ChoppableTree:
	return _tree if is_instance_valid(_tree) else null


## True while it's cutting: from the press until its tree is a stump, whoever felled it.
func is_cutting() -> bool:
	return _state == State.CUTTING and tree() != null and _tree.is_choppable() and not _tree.old_tree()


## True when a press at a tree would send it there: never while it's off (active).
func is_free() -> bool:
	return active and not is_cutting()


## For its bubble (StationBubbles): the log, how many of its tree's are out and how near the
## next one is. Grey once it has stopped, with all of them out, even when the tree has grown
## back. None at rest or off.
func station_item() -> DeliveryItem:
	return tree().item if tree() else null


func station_count() -> int:
	if tree() == null:
		return 0
	return _tree.logs_out() if is_cutting() else _tree.logs_per_tree


func station_size() -> int:
	return _tree.logs_per_tree if tree() else 0


func station_progress() -> float:
	return _tree.log_progress() if is_cutting() else 0.0


func station_mood() -> StationBubbles.Mood:
	if is_cutting():
		return StationBubbles.Mood.WORKING
	return StationBubbles.Mood.STOPPED if tree() else StationBubbles.Mood.HIDDEN


func station_at() -> Vector3:
	if tree() == null:
		return global_position
	return _tree.global_position + Vector3.UP * (bubble_height if _tree.is_choppable() else stump_bubble_height)


## Shown (with its Model, and the block in it) only while it's on. Off, it leaves its tree.
func _apply_active() -> void:
	visible = active
	if not active and _state != State.RESTING:
		_rest()


## Back where the scene put it.
func _rest() -> void:
	_leave_tree()
	_state = State.RESTING
	global_transform = _rest_at


func _leave_tree() -> void:
	if tree():
		_tree.refilled.disconnect(_on_tree_refilled)
	_tree = null


## "Go!": it cuts on, on the full tree.
func _on_tree_refilled() -> void:
	_state = State.CUTTING


## Which way (world, flat, 1 long) the post office is from its tree. +Z with none.
func _way_to_post_office() -> Vector3:
	var office := get_tree().get_first_node_in_group(&"post_office") as Node3D
	if office == null:
		return Vector3.BACK
	var way := office.global_position - _tree.global_position
	way.y = 0.0
	return way.normalized() if way.length_squared() > 0.0001 else Vector3.BACK
