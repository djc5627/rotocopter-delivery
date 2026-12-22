class_name BoxKeeper
extends Node
## Keeps the board's boxes from one day to the next. Each new day reloads the
## scene, so whoever moves the run on (DayResults, RunDebugSkip) calls
## save_boxes() on the group "box_keepers" just before RunState.advance(), and the next board's BoxKeeper puts them back once
## everything is ready.
##
## Only open boxes stay: those on the ground, and one in an elf's arms, set down
## where the elf stands. They come back empty. What was in them is gone, and so
## are packages and loose items, wherever they were.
##
## None are given out: elves make their first ones at the packing table.
##
## The list itself lives in RunState.boxes; a new run clears it. An entry has
## "position" (the box's underside, global) and "turn".

@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")


func _ready() -> void:
	add_to_group(&"box_keepers")
	# After the whole board is ready: it can take new children.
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


## Puts an empty box at each entry of RunState.boxes.
func restore_boxes() -> void:
	if not is_inside_tree():
		return
	for entry in RunState.boxes:
		_put_down(entry["position"], entry["turn"])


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
