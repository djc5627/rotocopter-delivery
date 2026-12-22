class_name BoxKeeper
extends Node
## Keeps the board's boxes from one day to the next. Each new day reloads the
## scene, so whoever moves the run on (DayResults, RunDebugSkip) calls
## save_boxes() on the group "box_keepers" just before RunState.advance(), and
## the next board's BoxKeeper puts them back once everything is ready.
##
## Every box comes back empty and open: open boxes, packages nobody was given,
## and those on a counter (same slot) or a packing table. One in an elf's arms
## is set down where the elf stands. A box a raider was running off with comes
## back to the counter. What was in them is gone, and so are loose items, a log
## on the table, and packages a customer has.
##
## A counter slot or table that's gone or taken falls back to the counter
## (PackageCounter.return_package: a free slot, else the ground in front).
## The list itself lives in RunState.boxes; a new run clears it.

## Where a saved box was (an entry's "place"). An entry also has "slot" (on a
## counter), or "position" (its underside, global) and "turn" (on the ground).
enum Place { GROUND, COUNTER, TABLE }

@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")


func _ready() -> void:
	add_to_group(&"box_keepers")
	# After the whole board is ready: its counters and tables are there, and it
	# can take new children.
	restore_boxes.call_deferred()


## Records every box on the board in RunState.boxes, replacing what was there.
func save_boxes() -> void:
	RunState.boxes.clear()
	var tree := get_tree()
	var done: Array[Package] = []
	for node in tree.get_nodes_in_group(&"package_counters"):
		var on_it := (node as PackageCounter).packages()
		for i in on_it.size():
			if on_it[i]:
				done.append(on_it[i])
				RunState.boxes.append({"place": Place.COUNTER, "slot": i})
	for node in tree.get_nodes_in_group(&"packing_tables"):
		var on_it := (node as PackingTable).current()
		if on_it:
			done.append(on_it)
			if not on_it.is_item():
				RunState.boxes.append({"place": Place.TABLE})
	for node in tree.get_nodes_in_group(&"thieves"):
		var stolen := (node as Thief).carried_package()
		if stolen:
			done.append(stolen)
			RunState.boxes.append({"place": Place.COUNTER, "slot": -1})
	for node in tree.get_nodes_in_group(&"players"):
		var elf := node as Elf
		var carried := elf.carried_package() if elf else null
		if carried:
			done.append(carried)
			if not carried.is_item():
				_save_on_ground(elf.global_position, elf.global_rotation.y)
	for node in tree.get_nodes_in_group(&"packages"):
		var box := node as Package
		if box == null or done.has(box) or box.is_item() or box.is_held() or box.is_spent() \
				or box.is_queued_for_deletion():
			continue
		_save_on_ground(box.global_position + Vector3.DOWN * box.box_size().y * 0.5, box.global_rotation.y)


## Puts an empty box at each entry of RunState.boxes.
func restore_boxes() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	var counter := tree.get_first_node_in_group(&"package_counters") as PackageCounter
	var table := tree.get_first_node_in_group(&"packing_tables") as PackingTable
	# Placed last, so they don't take a slot another box was on.
	var homeless: Array[Package] = []
	for entry in RunState.boxes:
		var box := package_scene.instantiate() as Package
		box.open = true
		box.lifetime = 0.0
		match int(entry["place"]):
			Place.GROUND:
				_put_on_ground(box, entry["position"], entry["turn"])
			Place.COUNTER:
				if counter == null or not counter.add_package_at(box, entry["slot"]):
					homeless.append(box)
			Place.TABLE:
				if table == null or not table.place(box):
					homeless.append(box)
	for box in homeless:
		if counter:
			counter.return_package(box)
		else:
			box.free()


func _save_on_ground(at: Vector3, turn: float) -> void:
	RunState.boxes.append({"place": Place.GROUND, "position": at, "turn": turn})


func _put_on_ground(box: Package, at: Vector3, turn: float) -> void:
	get_parent().add_child(box)
	box.global_transform = Transform3D(Basis(Vector3.UP, turn),
			at + Vector3.UP * (box.box_size().y * 0.5 + 0.02))
	# Loose, with its own collisions (release() sets others).
	var layer := box.collision_layer
	var mask := box.collision_mask
	box.release()
	box.collision_layer = layer
	box.collision_mask = mask
