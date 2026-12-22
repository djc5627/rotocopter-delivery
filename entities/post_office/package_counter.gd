class_name PackageCounter
extends Node3D
## The post office's counter at its open front: a rough shelf (ShelfModel) where
## packages stand. Nothing else goes on it.
##
## slot_count slots in a row along its local X axis, slot_spacing apart and
## centred on the counter, with boxes resting on top at counter_height. The
## shelf and its body (a StaticBody3D on the world layer) are sized from the slots
## in _ready.
## It makes no orders of its own: boxes come from the packing table
## (add_package), from an elf putting one on a slot with Grab (add_package_at)
## and from lost or drained ones coming back (return_package; open boxes come
## back to the ground in front of it).
##
## Counter boxes are frozen, collide with nothing, don't age away and are not
## in group "packages", so they don't count as lying loose. In group
## "package_counters", so elves can find it: an empty-handed elf takes a box
## in reach with its Grab button (ElfGrab), through take(), which gives the box
## back its collisions and its group.

## The package scene whose collision layer and mask take() gives back.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## Lifetime (Package.lifetime) of a box once taken off the counter (or dropped
## in front of it): 0 keeps one lying loose until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## How many boxes the counter holds at once.
@export_range(1, 20) var slot_count := 4
## Distance between neighbouring slots, in m (a big box is about 0.96 m wide).
@export_range(0.3, 3.0, 0.05) var slot_spacing := 1.05
## Height of the counter top (where boxes rest), in m.
@export_range(0.1, 3.0, 0.05) var counter_height := 0.8
## Depth of the shelf, in m.
@export_range(0.2, 2.0, 0.05) var counter_depth := 0.6
## Where (local, +Z is the front) an open box that comes back drops, and a package
## when every slot is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## How far (flat, in m) that is from anything else lying there: it drops as many
## times this far to one side as it takes.
@export_range(0.1, 3.0, 0.05) var drop_spacing := 0.7

## Slot index → the box on it, or null.
var _slots: Array[Package] = []
## The package scene's own collision layer and mask, given back by take().
var _package_layer := 2
var _package_mask := 17

@onready var _body_shape: CollisionShape3D = $Body/Shape
@onready var _table: MeshInstance3D = $Table


func _ready() -> void:
	add_to_group(&"package_counters")
	_slots.resize(slot_count)
	_size_table()
	if package_scene:
		var sample := package_scene.instantiate() as RigidBody3D
		if sample:
			_package_layer = sample.collision_layer
			_package_mask = sample.collision_mask
			sample.free()


## Where (global) a box in slot [param i] stands: the middle of the slot, on
## top of the counter. A box rests with its bottom here (see _rest_position).
func slot_position(i: int) -> Vector3:
	var x := (i - (slot_count - 1) * 0.5) * slot_spacing
	return to_global(Vector3(x, counter_height, 0.0))


## Where (global) what comes back drops, if nothing lies there (drop_offset).
func drop_position() -> Vector3:
	return to_global(drop_offset)


## The boxes on the counter, by slot (null for an empty slot).
func packages() -> Array[Package]:
	var result: Array[Package] = []
	for package in _slots:
		result.append(package if is_instance_valid(package) else null)
	return result


## The slots with nothing on them.
func free_slots() -> Array[int]:
	var free_ones: Array[int] = []
	for i in _slots.size():
		if not is_instance_valid(_slots[i]):
			free_ones.append(i)
	return free_ones


## True if at least one slot is free.
func has_room() -> bool:
	return _free_slot() >= 0


## The counter box nearest [param from] (flat), within [param reach], or null.
func nearest_in_reach(from: Vector3, reach: float) -> Package:
	var best: Package = null
	var best_distance := reach
	for package in _slots:
		if not is_instance_valid(package):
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
	return add_package_at(package, _free_slot())


## Puts [param package] (in the tree or not) in slot [param i]: frozen,
## touching nothing, not ageing and out of group "packages". Returns false
## (and leaves it alone) if it isn't sealed, there's no such slot or it's taken.
func add_package_at(package: Package, i: int) -> bool:
	if not is_instance_valid(package) or not package.is_sealed() or not free_slots().has(i):
		return false
	if package.get_parent():
		package.get_parent().remove_child(package)
	# Never ages away on the counter: take() gives it package_lifetime.
	package.lifetime = 0.0
	add_child(package)
	# Its _ready (on a fresh one) put it in the group.
	if package.is_in_group(&"packages"):
		package.remove_from_group(&"packages")
	package.freeze = true
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.collision_layer = 0
	package.collision_mask = 0
	package.global_transform = Transform3D(global_basis, _rest_position(i, package))
	_slots[i] = package
	return true


## Takes [param package] off its slot, back in group "packages" with its own
## collisions, ready for Elf._pick_up (still parented to the counter).
## Returns null if it isn't on this counter.
func take(package: Package) -> Package:
	var i := _slots.find(package) if package else -1
	if i < 0:
		return null
	_slots[i] = null
	# release() zeroes the time it has lain (on the counter it kept counting),
	# so it doesn't look long-loose;
	# then it's frozen again with its own collisions back.
	package.release()
	package.lifetime = package_lifetime
	package.freeze = true
	package.collision_layer = _package_layer
	package.collision_mask = _package_mask
	package.add_to_group(&"packages")
	return package


## Something comes back (lost, or drained by the creek): a package into a free
## slot. An open box, with what's in it, or a package with none free, drops loose
## in front of the counter (drop_offset, drop_spacing from anything there).
func return_package(package: Package) -> void:
	if not is_instance_valid(package):
		return
	if add_package(package):
		return
	var at := _drop_spot(package)
	var parent := get_parent()
	if package.get_parent() != parent:
		if package.get_parent():
			package.reparent(parent)
		else:
			parent.add_child(package)
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.global_transform = Transform3D(global_basis,
			at + Vector3.UP * (package.box_size().y * 0.5 + 0.05))
	package.release()
	package.lifetime = package_lifetime
	package.collision_layer = _package_layer
	package.collision_mask = _package_mask
	if not package.is_in_group(&"packages"):
		package.add_to_group(&"packages")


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


## Where [param package]'s centre rests on slot [param i]: half its box above
## the counter top.
func _rest_position(i: int, package: Package) -> Vector3:
	var half := package.box_size().y * 0.5
	return slot_position(i) + global_basis.y.normalized() * half


func _free_slot() -> int:
	for i in _slots.size():
		if not is_instance_valid(_slots[i]):
			_slots[i] = null
			return i
	return -1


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
	var shelf := ShelfModel.new()
	shelf.name = "Shelf"
	shelf.build(slot_count, slot_spacing, counter_height, counter_depth)
	_table.add_child(shelf)
