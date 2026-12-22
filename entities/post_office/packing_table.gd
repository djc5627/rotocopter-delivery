class_name PackingTable
extends Node3D
## The post office's packing table (placeholder: a greybox table), where an
## unpacked item becomes a packed box.
##
## Holds one unpacked item at a time: an elf carrying one puts it on top with
## its action button (place(), from Elf._handle_act); an item that isn't
## DeliveryItem.packable (a log) doesn't go on. The item on the table is
## frozen, touching nothing and out of group "packages", like a counter box.
##
## Empty-handed elves in reach holding their action button pack it: each one
## calls pack(delta) every physics frame it holds, so one elf fills the
## ProgressRing over the table in pack_time and each extra elf adds the same
## rate again. Letting go pauses the ring and keeps the progress. When it's
## full the item becomes a packed box of the same item and goes into the
## first free slot of the counter (or the nearest PackageCounter with room);
## with none free it drops loose drop_offset in front of the table. The table
## is then free for the next item.
##
## In group "packing_tables", so elves can find it.

## Emitted when packing finishes: [param package] is now a packed box, on the
## counter or loose in front of the table.
signal item_packed(package: Package)

## Seconds one elf takes to pack an item. Each extra elf holding adds the
## same rate again.
@export_range(0.1, 10.0, 0.05) var pack_time := 1.5
## Where (local, +Z is the front) the packed box drops when the counter is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## The counter packed boxes go to. Null uses the nearest PackageCounter with room.
@export var counter: PackageCounter
## Lifetime (Package.lifetime) of a packed box dropped loose: 0 keeps it
## lying until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## Height of the table top (where the item rests), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8
## The package scene whose collision layer and mask a dropped box gets back.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")

var _item: Package
## Packing done so far, 0 to 1.
var _progress := 0.0
var _package_layer := 2
var _package_mask := 17

@onready var _ring: ProgressRing = $Ring


func _ready() -> void:
	add_to_group(&"packing_tables")
	if package_scene:
		var sample := package_scene.instantiate() as RigidBody3D
		if sample:
			_package_layer = sample.collision_layer
			_package_mask = sample.collision_mask
			sample.free()


## The unpacked item on the table, or null.
func current() -> Package:
	return _item if is_instance_valid(_item) else null


## True if nothing is on the table.
func is_empty() -> bool:
	return current() == null


## How far packing has got (0 to 1).
func progress() -> float:
	return _progress


## Puts unpacked [param package] on the table: frozen, touching nothing, not
## ageing and out of group "packages". Returns false (and leaves it alone) if
## the table is taken, or it isn't an unpacked item, or not a packable one.
func place(package: Package) -> bool:
	if not is_instance_valid(package) or not is_empty():
		return false
	if package.item == null or package.packed or not package.item.packable:
		return false
	if package.get_parent():
		package.get_parent().remove_child(package)
	package.lifetime = 0.0
	add_child(package)
	if package.is_in_group(&"packages"):
		package.remove_from_group(&"packages")
	package.freeze = true
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.collision_layer = 0
	package.collision_mask = 0
	package.global_transform = Transform3D(global_basis,
			to_global(Vector3(0.0, table_height, 0.0)) + global_basis.y.normalized() * _half_height(package))
	_item = package
	_progress = 0.0
	_ring.set_progress(0.0)
	return true


## One elf's packing for [param delta] seconds: adds delta / pack_time.
## Returns true on the call that finishes the item (it's then packed and on
## its way to the counter). Does nothing with an empty table.
func pack(delta: float) -> bool:
	if is_empty():
		return false
	_progress += delta / pack_time
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return false
	_finish()
	return true


## The item becomes a packed box: onto the counter, or loose in front.
func _finish() -> void:
	var package := _item
	_item = null
	_progress = 0.0
	_ring.set_progress(0.0)
	package.packed = true
	var to := _counter_with_room()
	if to and to.add_package(package):
		item_packed.emit(package)
		return
	package.reparent(get_parent())
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.global_transform = Transform3D(global_basis,
			to_global(drop_offset) + Vector3.UP * (package.box_size().y * 0.5 + 0.05))
	package.release()
	package.lifetime = package_lifetime
	package.collision_layer = _package_layer
	package.collision_mask = _package_mask
	if not package.is_in_group(&"packages"):
		package.add_to_group(&"packages")
	item_packed.emit(package)


## The counter export if it has room, else the nearest PackageCounter with
## room, or null.
func _counter_with_room() -> PackageCounter:
	if is_instance_valid(counter):
		return counter if counter.has_room() else null
	var best: PackageCounter = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var candidate := node as PackageCounter
		if candidate == null or not candidate.has_room():
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best


## Half the height of [param package]'s collision shape (an unpacked item
## keeps the small box's shape, and its model stands on that shape's bottom).
func _half_height(package: Package) -> float:
	var shape := package.get_node_or_null("Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size.y * 0.5
	return 0.21
