class_name BoxKeeper
extends Node
## Keeps the board's boxes from one day to the next. Each new day reloads the
## scene, so whoever moves the run on (Evening, RunDebugSkip) calls
## save_boxes() on the group "box_keepers" just before RunState.advance(), and the next board's BoxKeeper puts them back once
## everything is ready.
##
## Only open boxes stay: those on the ground, those on a slot of the shelf or the
## packing table (ItemSlots), which come back on that slot, and one in an elf's
## arms, set down where the elf stands. They come back empty. What was in them is
## gone, and so are packages and loose items, wherever they were.
##
## They're back before the packing table makes a new one, so it makes none where one was kept.
##
## The list itself lives in RunState.boxes; a new run clears it. An entry has
## "position" (the box's underside, global) and "turn". One on a slot also has
## "slots" (the path from the board to the ItemSlots, the same after a reload) and
## "slot" (which one); its position is the ground in front of that slot, where it
## goes if the slot isn't there or is taken.

@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## How far in front of a slot (m, along its ItemSlots' +Z) a box goes on the
## ground when it can't go back on it.
@export_range(0.0, 3.0, 0.05) var slot_front := 0.9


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
	# Those on a slot aren't in group "packages".
	for node in get_tree().get_nodes_in_group(&"item_slots"):
		var slots := node as ItemSlots
		if slots:
			_save_slots(slots)


## Puts an empty box at each entry of RunState.boxes.
func restore_boxes() -> void:
	if not is_inside_tree():
		return
	for entry in RunState.boxes:
		var box := package_scene.instantiate() as Package
		box.open = true
		if not _put_on_slot(box, entry):
			_put_down(box, entry["position"], entry["turn"])


func _save(at: Vector3, turn: float) -> void:
	RunState.boxes.append({"position": at, "turn": turn})


## Records the open boxes standing on [param slots].
func _save_slots(slots: ItemSlots) -> void:
	var standing := slots.things()
	for i in standing.size():
		var box := standing[i]
		if box == null or not box.is_open_box() or box.is_queued_for_deletion():
			continue
		var front := slots.to_local(slots.slot_position(i))
		front.y = 0.0
		front.z += slot_front
		_save(slots.to_global(front), slots.global_rotation.y)
		RunState.boxes[-1].merge({"slots": get_parent().get_path_to(slots), "slot": i})


## Stands [param box] on the slot [param entry] was saved from. False, and
## nothing happens, if it wasn't on one, or that one is gone or taken.
func _put_on_slot(box: Package, entry: Dictionary) -> bool:
	if not entry.has("slots"):
		return false
	var slots := get_parent().get_node_or_null(entry["slots"] as NodePath) as ItemSlots
	return slots != null and slots.place(box, entry["slot"])


## Lays [param box] (not in the tree) loose with its underside at [param at].
func _put_down(box: Package, at: Vector3, turn: float) -> void:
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
