class_name BoxKeeper
extends Node
## Keeps the board's boxes from one day to the next, and gives every elf one to
## start with. Each new day reloads the scene, so whoever moves the run on
## (DayResults, RunDebugSkip) calls save_boxes() on the group "box_keepers" just
## before RunState.advance(), and the next board's BoxKeeper puts them back once
## everything is ready.
##
## Only open boxes stay: those on the ground, and one in an elf's arms, set down
## where the elf stands. They come back empty. What was in them is gone, and so
## are packages and loose items, wherever they were.
##
## Then new empty boxes are added until there are as many as elves (group
## "players"), also on the first day: at the first of starting_spots with nothing
## near, by the post office (group "post_office").
##
## The list itself lives in RunState.boxes; a new run clears it. An entry has
## "position" (the box's underside, global) and "turn".

@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## Where new boxes stand, on the ground, in the post office's own space (+Z is its
## front), in the order they're used: on either side of the counter, then in front
## of that.
@export var starting_spots := PackedVector3Array([
	Vector3(-2.6, 0, 1.5), Vector3(2.6, 0, 1.5),
	Vector3(-2.6, 0, 2.4), Vector3(2.6, 0, 2.4),
	Vector3(-1.6, 0, 2.9), Vector3(1.6, 0, 2.9),
])
## How far (flat, in m) a new box stands from other boxes and from the elves.
@export_range(0.0, 3.0, 0.05) var starting_clearance := 0.7


func _ready() -> void:
	add_to_group(&"box_keepers")
	# After the whole board is ready: the elves are where they start, and it can
	# take new children.
	restore_boxes.call_deferred()


## Records every open box on the board in RunState.boxes, replacing what was
## there.
func save_boxes() -> void:
	RunState.boxes.clear()
	var in_arms: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			in_arms.append(elf.carried_package())
			if elf.carried_package().is_open_box():
				_save(elf.global_position, elf.global_rotation.y)
	for node in get_tree().get_nodes_in_group(&"packages"):
		var box := node as Package
		if box and box.is_open_box() and not in_arms.has(box) and not box.is_queued_for_deletion():
			_save(box.global_position + Vector3.DOWN * box.box_size().y * 0.5, box.global_rotation.y)


## Puts an empty box at each entry of RunState.boxes, then new ones by the post
## office until there's one for every elf.
func restore_boxes() -> void:
	if not is_inside_tree():
		return
	# What new boxes keep clear of.
	var taken: Array[Vector3] = []
	for entry in RunState.boxes:
		_put_down(entry["position"], entry["turn"])
		taken.append(entry["position"])
	var post_office := get_tree().get_first_node_in_group(&"post_office") as Node3D
	if post_office == null or starting_spots.is_empty():
		return
	var elves := get_tree().get_nodes_in_group(&"players")
	for elf: Node3D in elves:
		taken.append(elf.global_position)
	for i in elves.size() - RunState.boxes.size():
		var at := _starting_spot(post_office, taken)
		_put_down(at, post_office.global_rotation.y)
		taken.append(at)


## The first of starting_spots (global) with nothing in [param taken] near, or
## the last one if there's none.
func _starting_spot(post_office: Node3D, taken: Array[Vector3]) -> Vector3:
	var at := Vector3.ZERO
	for spot in starting_spots:
		at = post_office.to_global(spot)
		if taken.all(func(other: Vector3) -> bool:
				return Vector2(other.x - at.x, other.z - at.z).length() >= starting_clearance):
			break
	return at


func _save(at: Vector3, turn: float) -> void:
	RunState.boxes.append({"position": at, "turn": turn})


## A new empty box, lying loose with its underside at [param at].
func _put_down(at: Vector3, turn: float) -> void:
	var box := package_scene.instantiate() as Package
	box.open = true
	box.lifetime = 0.0
	get_parent().add_child(box)
	box.global_transform = Transform3D(Basis(Vector3.UP, turn),
			at + Vector3.UP * (box.box_size().y * 0.5 + 0.02))
	# Loose, with its own collisions (release() sets others).
	var layer := box.collision_layer
	var mask := box.collision_mask
	box.release()
	box.collision_layer = layer
	box.collision_mask = mask
