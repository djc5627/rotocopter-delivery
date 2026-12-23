class_name PackingTable
extends Node3D
## The post office's packing table (a sawn stump with tools on it), where items
## are sealed into packages and boxes are made, both out of the wood in the
## post office's wood bin (wood()).
##
## Holds one loose packable item at a time: an elf carrying one puts it on top
## with its Grab button, and an empty-handed one takes it back (ElfGrab). Boxes,
## packages and logs don't go on (can_place()). What's on it is frozen, touching
## nothing and out of group "packages", like a counter box, so nothing but an elf
## at the table goes for it.
##
## Empty-handed elves in reach holding Use work at it: each one calls
## work(delta, its _pick_up) every physics frame it holds, so one elf fills the
## ProgressRing over the table in pack_time (an item on it) or craft_time (an
## empty table) and each extra elf adds the same rate again. Finishing takes one
## wood. The item then becomes a package: it goes into the first free slot of the
## counter (or the nearest PackageCounter with room), or with none free drops
## loose drop_offset in front of the table. At an empty table it's an empty open
## box, in the arms of the elf whose work finished it.
##
## Letting go pauses the ring and keeps the progress, and so does running out of
## wood; putting an item on or taking it off loses it. Any of those two, and
## finishing, also starts a new job(): an elf's hold only counts for the job it
## was started on, so each needs a new press for the next.
##
## In group "packing_tables", so elves can find it.

## Emitted when an item is sealed: [param package] is now a package, on the
## counter or loose in front of the table. Not for a box that's made.
signal item_packed(package: Package)

## Seconds one elf takes to make a box at the empty table. Each extra elf holding
## adds the same rate again.
@export_range(0.1, 10.0, 0.05) var craft_time := 1.5
## Seconds one elf takes to seal the item on it. Each extra elf holding adds the
## same rate again.
@export_range(0.1, 10.0, 0.05) var pack_time := 1.5
## Where (local, +Z is the front) the package drops when the counter is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## The counter packages go to. Null uses the nearest PackageCounter with room.
@export var counter: PackageCounter
## The bin the wood comes from. Null uses the nearest stored one of something that
## isn't packable (logs) in the same post office (under this table's parent).
@export var wood_bin: ItemBin
## Lifetime (Package.lifetime) of a package dropped loose, or of what's
## taken off the table: 0 keeps it lying until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## Height of the table top (where the item rests), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8
## The scene of a box made here, whose collision layer and mask an item gets back
## when it leaves the table.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## What pops up over the table when there's no wood to work with.
@export var needs_wood_text := "Needs wood!"
## How high over the table (m) that starts.
@export_range(0.0, 4.0, 0.05) var needs_wood_height := 1.5

var _item: Package
## Work done so far, 0 to 1.
var _progress := 0.0
var _job := 0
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


## The item on the table, or null.
func current() -> Package:
	return _item if is_instance_valid(_item) else null


## True if nothing is on the table.
func is_empty() -> bool:
	return current() == null


## How far the work on it has got (0 to 1).
func progress() -> float:
	return _progress


## A number for what there is to do now: it changes when an item goes on or comes
## off, and when a package or a box is finished.
func job() -> int:
	return _job


## The bin the wood comes from (see wood_bin), or null.
func wood() -> ItemBin:
	if is_instance_valid(wood_bin):
		return wood_bin
	var best: ItemBin = null
	var best_distance := INF
	for node in get_parent().find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		if not bin.stored or not bin.active or bin.item == null or bin.item.packable:
			continue
		var distance := global_position.distance_squared_to(bin.global_position)
		if distance < best_distance:
			best = bin
			best_distance = distance
	return best


## True if there's wood for a package or a box.
func has_wood() -> bool:
	var bin := wood()
	return bin != null and bin.can_take()


## True if [param package] could go on the table now: the table is empty and
## it's a loose packable item.
func can_place(package: Package) -> bool:
	return is_instance_valid(package) and is_empty() and package.is_item() and package.item.packable


## Puts [param package] on the table: frozen, touching nothing, not ageing and
## out of group "packages". Returns false (and leaves it alone) if it can't go on
## (can_place()).
func place(package: Package) -> bool:
	if not can_place(package):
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
	_next_job()
	return true


## Takes [param package] off the table, back in group "packages" with its own
## collisions, ready for Elf._pick_up (still parented to the table). Returns
## null if it isn't what's on the table.
func take(package: Package) -> Package:
	if package == null or package != current():
		return null
	_item = null
	_next_job()
	# release() zeroes the time it has lain; then it's frozen again.
	_set_loose(package)
	package.freeze = true
	return package


## One elf's work for [param delta] seconds: on the item on the table, or on a box
## at the empty table. Returns true on the call that finishes it. A finished box
## goes to [param give_box] (called with the Package), which puts it in that elf's
## arms. With no wood nothing happens, and the progress stays.
##
## Not the Elf itself: Elf refers to this class, and with this one referring back
## Godot often crashes while quitting.
func work(delta: float, give_box: Callable) -> bool:
	if not has_wood():
		return false
	_progress += delta / (craft_time if is_empty() else pack_time)
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return false
	# It's used up: only its count matters.
	wood().take().free()
	if is_empty():
		_make_box(give_box)
	else:
		_seal()
	return true


## Pops up needs_wood_text over the table.
func ask_for_wood() -> void:
	FloatingText.spawn(self, needs_wood_text, global_position + Vector3.UP * needs_wood_height,
			Color.WHITE, 48)


## Makes a new empty box and hands it to [param give_box].
func _make_box(give_box: Callable) -> void:
	_next_job()
	var box := package_scene.instantiate() as Package
	box.open = true
	box.lifetime = 0.0
	give_box.call(box)


## The item becomes a package: onto the counter, or loose in front.
func _seal() -> void:
	var package := _item
	_item = null
	_next_job()
	package.seal()
	Sfx.play(&"box_packed")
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


## There's something else to do now: no progress, and every hold is over.
func _next_job() -> void:
	_job += 1
	_progress = 0.0
	_ring.set_progress(0.0)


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


## Half the height of [param package]'s collision shape (an item has the small
## box's, and its model stands on that shape's bottom).
func _half_height(package: Package) -> float:
	var shape := package.get_node_or_null("Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size.y * 0.5
	return 0.21
