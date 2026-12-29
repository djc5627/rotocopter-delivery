class_name PackageCounter
extends ItemSlots
## The post office's counter at its open front: a rough shelf (ShelfModel) where
## things stand (ItemSlots).
##
## slot_count slots in a row along its local X axis, slot_spacing apart and
## centred on the counter, with things resting on top at counter_height. The
## shelf and its body (a StaticBody3D on the world layer) are sized from the slots
## in _ready.
## Nothing is boxed up here (packs()): packages come from an elf
## putting one on a slot with Grab (place)
## and from lost or drained ones coming back (return_package). packages() is only about
## sealed packages. Piles of items (put_item()) are in things().
##
## In group "package_counters", so elves can find it: an empty-handed elf takes a
## package in reach with its Grab button (ElfGrab), through take().

## How many things the counter holds at once.
@export_range(1, 20) var slot_count := 4
## Distance between neighbouring slots, in m (a big box is about 0.96 m wide).
@export_range(0.3, 3.0, 0.05) var slot_spacing := 1.05
## Height of the counter top (where things rest), in m.
@export_range(0.1, 3.0, 0.05) var counter_height := 0.8
## Depth of the shelf, in m.
@export_range(0.2, 2.0, 0.05) var counter_depth := 0.6
## Where (local, +Z is the front) a package that comes back drops when every slot is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## How far (flat, in m) that is from anything else lying there: it drops as many
## times this far to one side as it takes.
@export_range(0.1, 3.0, 0.05) var drop_spacing := 0.7

var _shelf: ShelfModel

@onready var _body_shape: CollisionShape3D = $Body/Shape
@onready var _table: MeshInstance3D = $Table


func _ready() -> void:
	super()
	add_to_group(&"package_counters")
	_size_table()


## A shelf only holds things: they're boxed up on the PackingTable.
func packs() -> bool:
	return false


## Where (global) a thing on slot [param i] stands: the middle of the slot, on
## top of the counter.
func slot_position(i: int) -> Vector3:
	var x := (i - (slot_count - 1) * 0.5) * slot_spacing
	return to_global(Vector3(x, counter_height, 0.0))


## The worn patch where slot [param i] is.
func slot_node(i: int) -> Node3D:
	return _shelf.slot_place(i)


## Where (global) what comes back drops, if nothing lies there (drop_offset).
func drop_position() -> Vector3:
	return to_global(drop_offset)


## The sealed packages on the counter, by slot (null for a slot that's empty or has
## something else on it: things() has those too).
func packages() -> Array[Package]:
	var result := things()
	for i in result.size():
		if result[i] and not result[i].is_sealed():
			result[i] = null
	return result


## The package on the counter nearest [param from] (flat), within [param reach], or null.
func nearest_in_reach(from: Vector3, reach: float) -> Package:
	var best: Package = null
	var best_distance := reach
	for package in packages():
		if package == null:
			continue
		var offset := package.global_position - from
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = package
			best_distance = distance
	return best


## Puts [param package] (in the tree or not) in the first free slot. Returns
## false (and leaves it alone) if every slot is full. See add_package_at().
func add_package(package: Package) -> bool:
	return has_room() and add_package_at(package, free_slots()[0])


## Puts [param package] (in the tree or not) in slot [param i]. Returns false
## (and leaves it alone) if it isn't sealed or can't go there (can_place()).
func add_package_at(package: Package, i: int) -> bool:
	return is_instance_valid(package) and package.is_sealed() and place(package, i)


## The shelf in [param tree] a package comes back to (return_package): the first with a free
## slot, or just the first with none free. Null without a shelf.
static func for_return(tree: SceneTree) -> PackageCounter:
	var first: PackageCounter = null
	for node in tree.get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter == null or counter.is_queued_for_deletion():
			continue
		if counter.has_room():
			return counter
		if first == null:
			first = counter
	return first


## A package comes back (lost, or drained by the creek) into a free slot. With none free it
## drops loose in front of the counter (drop_offset, drop_spacing from anything there).
func return_package(package: Package) -> void:
	if not is_instance_valid(package):
		return
	if not add_package(package):
		_drop_loose(package, _drop_spot(package))


## Where (global) [param package] drops: drop_position(), or the first spot to its
## right or left with nothing lying within drop_spacing.
func _drop_spot(package: Package) -> Vector3:
	var lying: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(&"packages"):
		var other := node as Package
		if other and other != package and other.loose_time() >= 0.0:
			lying.append(to_local(other.global_position))
	for step: int in [0, 1, -1, 2, -2, 3, -3]:
		var spot := drop_offset + Vector3.RIGHT * step * drop_spacing
		if lying.all(func(at: Vector3) -> bool:
				return Vector2(at.x - spot.x, at.z - spot.z).length() > drop_spacing - 0.05):
			return to_global(spot)
	return drop_position()


func _count_slots() -> int:
	return slot_count


## Sizes the collision (a per-instance copy) from the slots, and builds the shelf
## in place of the scene's plain box.
func _size_table() -> void:
	var size := Vector3(slot_count * slot_spacing, counter_height, counter_depth)
	var box := BoxShape3D.new()
	box.size = size
	_body_shape.shape = box
	_body_shape.position = Vector3(0.0, counter_height * 0.5, 0.0)
	_table.mesh = null
	_table.position = Vector3.ZERO
	_shelf = ShelfModel.new()
	_shelf.name = "Shelf"
	_shelf.build(slot_count, slot_spacing, counter_height, counter_depth)
	_table.add_child(_shelf)
