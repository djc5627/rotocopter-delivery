class_name PackingTable
extends Node3D
## The post office's packing table (placeholder: a greybox table), where logs
## become boxes and boxes are sealed into packages.
##
## Holds one thing at a time: a log (an item that isn't
## DeliveryItem.packable), or an open box with at most one item in it. What it
## makes of what an elf holds is offer(): ElfReach and ElfGrab both go by it,
## so the outline always matches the press. What's on it is frozen, touching
## nothing and out of group "packages", like a counter box, so nothing but an
## elf at the table goes for it.
##
## Empty-handed elves in reach holding Use work on it: each one calls
## work(delta) every physics frame it holds, so one elf fills the ProgressRing
## over the table in craft_time (a log) or pack_time (a box with one item) and
## each extra elf adds the same rate again. Letting go pauses the ring and
## keeps the progress; taking the thing off, or a change to what's in the box,
## loses it. A finished log is an empty box, still on the table. A finished box
## is a package: it goes into the first free slot of the counter (or the
## nearest PackageCounter with room), or with none free drops loose
## drop_offset in front of the table. An empty box can't be worked on.
##
## In group "packing_tables", so elves can find it.

## Emitted when a box is sealed: [param package] is now a package, on the
## counter or loose in front of the table. Not for a log made into a box.
signal item_packed(package: Package)

## What the table makes of what an elf in front of it holds (offer()).
enum Offer {
	## Nothing: the table doesn't matter to it.
	NONE,
	## All of it goes on the table.
	PLACE,
	## One log out of the box in hand goes on.
	PLACE_ONE,
	## One item goes in the empty box on the table.
	PUT_IN,
	## It isn't in a box, or is too many for one package: "Needs a box!".
	NEEDS_BOX,
	## A log can't go in the box on the table: nothing happens.
	KEEP,
}

## Seconds one elf takes to make a log into a box. Each extra elf holding adds
## the same rate again.
@export_range(0.1, 10.0, 0.05) var craft_time := 1.5
## Seconds one elf takes to seal a box with an item in it. Each extra elf
## holding adds the same rate again.
@export_range(0.1, 10.0, 0.05) var pack_time := 1.5
## Where (local, +Z is the front) the package drops when the counter is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## The counter packages go to. Null uses the nearest PackageCounter with room.
@export var counter: PackageCounter
## Lifetime (Package.lifetime) of a package dropped loose, or of what's
## taken off the table: 0 keeps it lying until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## Height of the table top (where the log or box rests), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8
## The package scene whose collision layer and mask a thing gets back when it
## leaves the table.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## What pops up over the table when something needs a box first.
@export var needs_box_text := "Needs a box!"
## How high over the table (m) that starts.
@export_range(0.0, 4.0, 0.05) var needs_box_height := 1.5

var _item: Package
## Work done so far, 0 to 1.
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


## The log or open box on the table, or null.
func current() -> Package:
	return _item if is_instance_valid(_item) else null


## True if nothing is on the table.
func is_empty() -> bool:
	return current() == null


## How far the work on it has got (0 to 1).
func progress() -> float:
	return _progress


## True if there's something to hold Use for: a log, or a box with one item.
func has_work() -> bool:
	return _is_log(current()) or (current() != null and current().count == 1)


## What pressing Grab at the table with [param carried] in hand is for.
func offer(carried: Package) -> Offer:
	if carried == null or carried.is_sealed():
		return Offer.NONE
	var empty_box := carried.is_open_box() and carried.count == 0
	if is_empty():
		if _can_place(carried):
			return Offer.PLACE
		return Offer.NEEDS_BOX if carried.item.packable else Offer.PLACE_ONE
	if empty_box or not current().is_open_box() or current().count > 0:
		return Offer.NONE
	return Offer.PUT_IN if carried.item.packable else Offer.KEEP


## Puts [param package] on the table: frozen, touching nothing, not ageing and
## out of group "packages". Returns false (and leaves it alone) if the table is
## taken, or it isn't a log, an empty box or a box with exactly one packable
## item.
func place(package: Package) -> bool:
	if not is_instance_valid(package) or not is_empty() or not _can_place(package):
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
	package.contents_changed.connect(_reset_progress)
	_reset_progress()
	return true


## Puts one [param item] in the empty box on the table. False, and nothing
## happens, if there's no empty box or the item isn't packable.
func put_in(item: DeliveryItem) -> bool:
	if item == null or not item.packable or is_empty() or current().count > 0:
		return false
	return current().take_in(item)


## Takes [param package] off the table, back in group "packages" with its own
## collisions, ready for Elf._pick_up (still parented to the table). Returns
## null if it isn't what's on the table.
func take(package: Package) -> Package:
	if package == null or package != current():
		return null
	_clear()
	# release() zeroes the time it has lain; then it's frozen again.
	_set_loose(package)
	package.freeze = true
	return package


## One elf's work for [param delta] seconds on what's on the table. Returns
## true on the call that finishes it. Does nothing if there's no has_work().
func work(delta: float) -> bool:
	if not has_work():
		return false
	var log_on_it := _is_log(current())
	_progress += delta / (craft_time if log_on_it else pack_time)
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return false
	if log_on_it:
		_make_box()
	else:
		_seal()
	return true


## Pops up needs_box_text over the table.
func ask_for_box() -> void:
	FloatingText.spawn(self, needs_box_text, global_position + Vector3.UP * needs_box_height,
			Color.WHITE, 48)


## The log becomes an empty box, still on the table.
func _make_box() -> void:
	# Without its item first: opening something with one keeps it inside.
	_item.item = null
	_item.open = true
	_reset_progress()


## The box becomes a package: onto the counter, or loose in front.
func _seal() -> void:
	var package := _item
	_clear()
	package.seal()
	var to := _counter_with_room()
	if to and to.add_package(package):
		item_packed.emit(package)
		return
	package.reparent(get_parent())
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.global_transform = Transform3D(global_basis,
			to_global(drop_offset) + Vector3.UP * (package.box_size().y * 0.5 + 0.05))
	_set_loose(package)
	item_packed.emit(package)


## Loose from now, with its own collisions, lifetime and group back.
func _set_loose(package: Package) -> void:
	package.release()
	package.lifetime = package_lifetime
	package.collision_layer = _package_layer
	package.collision_mask = _package_mask
	if not package.is_in_group(&"packages"):
		package.add_to_group(&"packages")


## Nothing is on the table any more.
func _clear() -> void:
	_item.contents_changed.disconnect(_reset_progress)
	_item = null
	_reset_progress()


func _reset_progress() -> void:
	_progress = 0.0
	_ring.set_progress(0.0)


## True for what the table takes as it is: a log, an empty box, or a box with
## exactly one packable item.
func _can_place(package: Package) -> bool:
	if package.is_open_box():
		return package.count == 0 or (package.count == 1 and package.item.packable)
	return _is_log(package)


## True for a loose item a box is made of: one that isn't packable.
func _is_log(package: Package) -> bool:
	return package != null and package.is_item() and not package.item.packable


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


## Half the height of [param package]'s collision shape (a log
## and an open box have the small box's, and stand on its bottom).
func _half_height(package: Package) -> float:
	var shape := package.get_node_or_null("Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size.y * 0.5
	return 0.21
