class_name ItemSlots
extends Node3D
## Somewhere with slots that things stand on: the shared base of the shelf
## (PackageCounter) and the PackingTable. Each slot holds one package (place(), take()), or a
## pile of up to Package.pile_size loose items of any mix (put_item(), take_pile()). A pile is
## a Package too (Package.is_pile), also with a single item in it.
##
## What stands here is frozen, collides with nothing, doesn't age away and is not
## in group "packages", so it doesn't count as lying loose. take() gives all of
## that back. Something freed while it stands here leaves its slot free.
##
## A pile is only boxed up where packs() says so: on the table, not on a shelf.
##
## A scene using this says how many slots it has (_count_slots()), where they are
## (slot_position()) and what shows where a free one is (slot_node()).
## In group "item_slots".
##
## Must never refer to Elf: Elf refers to this class, and with this one referring
## back Godot often crashes while quitting.

## Seconds one elf takes to box up a pile standing here. Each extra elf holding adds
## the same rate again.
@export_range(0.1, 10.0, 0.05) var seal_time := 1.0
## The scene of a pile, the items in it and a package, whose collision layer and mask a thing
## gets back when it leaves its slot.
## (Loaded, not preloaded: its script leads back to this one.)
@export var package_scene: PackedScene = load("res://entities/package/package.tscn")
## Lifetime (Package.lifetime) of a thing once taken off its slot (or dropped
## loose from here): 0 keeps it lying until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0

## Slot index → what's on it, or null (or something freed since).
var _slots: Array[Package] = []
## The package scene's own collision layer and mask.
var _package_layer := 2
var _package_mask := 17


func _ready() -> void:
	add_to_group(&"item_slots")
	_slots.resize(_count_slots())
	if package_scene:
		var sample := package_scene.instantiate() as RigidBody3D
		if sample:
			_package_layer = sample.collision_layer
			_package_mask = sample.collision_mask
			sample.free()


## Whether a pile standing here can be boxed up here (ElfReach.seal_target).
func packs() -> bool:
	return true


## Where (global) a thing on slot [param _i] stands: its bottom rests here.
func slot_position(_i: int) -> Vector3:
	return global_position


## What to outline for slot [param _i] while it's free, standing where the slot
## is, or null.
func slot_node(_i: int) -> Node3D:
	return null


## What stands on each slot (null for a free one).
func things() -> Array[Package]:
	var result: Array[Package] = []
	for i in _slots.size():
		result.append(thing_at(i))
	return result


## What stands on slot [param i], or null if it's free or there's no such slot.
func thing_at(i: int) -> Package:
	if i < 0 or i >= _slots.size() or not is_instance_valid(_slots[i]):
		return null
	return _slots[i]


## The slot [param thing] stands on, or -1.
func slot_of(thing: Package) -> int:
	return _slots.find(thing) if is_instance_valid(thing) else -1


## The slots with nothing on them.
func free_slots() -> Array[int]:
	var free_ones: Array[int] = []
	for i in _slots.size():
		if thing_at(i) == null:
			free_ones.append(i)
	return free_ones


## True if at least one slot is free.
func has_room() -> bool:
	return not free_slots().is_empty()


## The free slot nearest [param from] (flat), within [param reach], or -1.
func nearest_free_slot(from: Vector3, reach := INF) -> int:
	var best := -1
	var best_distance := reach
	for i in free_slots():
		var offset := slot_position(i) - from
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = i
			best_distance = distance
	return best


## True if [param thing] could stand on slot [param i] now: it's a package, there is such a
## slot, it's free, and the thing isn't already standing here.
func can_place(thing: Package, i: int) -> bool:
	return is_instance_valid(thing) and thing.is_sealed() and free_slots().has(i) and slot_of(thing) < 0


## Stands [param thing] (in the tree or not) on slot [param i]. Returns false (and
## leaves it alone) if it can't go there (can_place()).
func place(thing: Package, i: int) -> bool:
	if not can_place(thing, i):
		return false
	_stand(thing, i)
	return true


## True if one more loose item could go on slot [param i] now: there is such a slot, and it's
## free or has a pile with room.
func can_put_item(i: int) -> bool:
	if i < 0 or i >= _slots.size():
		return false
	var there := thing_at(i)
	return there == null or (there.is_pile() and there.count < there.pile_size)


## True if the loose [param item] could go on slot [param i] now (can_put_item()) and make a
## pile with what's there: no recipe has two of the same item.
func can_share(item: Package, i: int) -> bool:
	return can_put_item(i) and (thing_at(i) == null or not thing_at(i).contents().has(item.item))


## Puts the loose [param item] on slot [param i], on the pile there or as the first of a new
## one. The item itself is gone: it's only counted in the pile now. Returns false (and leaves
## it alone) if it isn't a loose item or can't go there (can_put_item()).
func put_item(item: Package, i: int) -> bool:
	if not is_instance_valid(item) or not item.is_item() or not can_put_item(i):
		return false
	var pile := thing_at(i)
	if pile:
		pile.add_to_pile(item.item)
	else:
		pile = package_scene.instantiate() as Package
		pile.pile_up([item.item])
		_stand(pile, i)
	# Out of its group at once, so nothing else goes for it this frame.
	if item.is_in_group(&"packages"):
		item.remove_from_group(&"packages")
	item.queue_free()
	return true


## Takes the pile off slot [param i]: its items, loose and not in the tree, the first one put
## down first. Empty if there's no pile there.
func take_pile(i: int) -> Array[Package]:
	var items: Array[Package] = []
	var pile := thing_at(i)
	if pile == null or not pile.is_pile():
		return items
	for each in pile.contents():
		items.append(ItemBin.make_item(each, package_scene, package_lifetime))
	_slots[i] = null
	remove_child(pile)
	pile.queue_free()
	return items


## Takes the package [param thing] off its slot, back in group "packages" with its own
## collisions, ready for Elf._pick_up (still frozen, and parented here). Returns
## null if it isn't standing here, or is a pile (take_pile()).
func take(thing: Package) -> Package:
	var i := slot_of(thing)
	if i < 0 or thing.is_pile():
		return null
	_slots[i] = null
	_set_loose(thing)
	thing.freeze = true
	return thing


## How many slots there are. Asked once, in _ready.
func _count_slots() -> int:
	return 1


## Stands [param thing] on slot [param i], whatever was there: frozen, touching
## nothing, not ageing and out of group "packages".
func _stand(thing: Package, i: int) -> void:
	if thing.get_parent():
		thing.get_parent().remove_child(thing)
	# Never ages away here: _set_loose() gives it package_lifetime.
	thing.lifetime = 0.0
	add_child(thing)
	# Its _ready (on a fresh one) put it in the group.
	if thing.is_in_group(&"packages"):
		thing.remove_from_group(&"packages")
	thing.freeze = true
	thing.linear_velocity = Vector3.ZERO
	thing.angular_velocity = Vector3.ZERO
	thing.collision_layer = 0
	thing.collision_mask = 0
	thing.global_transform = Transform3D(global_basis,
			slot_position(i) + global_basis.y.normalized() * _half_height(thing))
	_slots[i] = thing


## Loose from now, with its own collisions, lifetime and group back.
func _set_loose(thing: Package) -> void:
	# This zeroes the time it has lain (on a slot it kept counting), so it doesn't
	# look long-loose.
	thing.release()
	thing.lifetime = package_lifetime
	thing.collision_layer = _package_layer
	thing.collision_mask = _package_mask
	if not thing.is_in_group(&"packages"):
		thing.add_to_group(&"packages")


## Drops [param thing] (on no slot, in the tree or not) loose on the ground at
## [param at] (global), beside this node in the tree.
func _drop_loose(thing: Package, at: Vector3) -> void:
	var parent := get_parent()
	if thing.get_parent() != parent:
		if thing.get_parent():
			thing.reparent(parent)
		else:
			parent.add_child(thing)
	thing.linear_velocity = Vector3.ZERO
	thing.angular_velocity = Vector3.ZERO
	thing.global_transform = Transform3D(global_basis, at + Vector3.UP * (_half_height(thing) + 0.05))
	_set_loose(thing)


## Half the height of [param thing]'s collision shape (a pile has the small
## box's, and its models stand on that shape's bottom).
func _half_height(thing: Package) -> float:
	var shape := thing.get_node_or_null(^"Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size.y * 0.5
	return 0.21
