class_name PackageShelf
extends Node3D
## The post office's package shelf (placeholder: a long greybox table).
##
## slot_count slots in a row along its local X axis, slot_spacing apart and
## centred on the shelf, with packages resting on top at shelf_height. The
## table (a StaticBody3D on the world layer) is sized from the slots in _ready.
##
## When its spawner (a CustomerSpawner) sends customer_spawned, it puts a
## package addressed to that customer's home in the first free slot. With no
## free slot the order waits in a queue, and goes on the shelf as soon as a
## slot frees. Customers already waiting when the spawner is wired get theirs
## too.
##
## Shelf packages are frozen, collide with nothing and are not in group
## "packages", so walking past doesn't pick them up. In group
## "package_shelves", so elves can find it: an empty-handed elf takes the
## nearest one in reach with its action button (Elf._handle_act), through
## take(), which gives the package back its collisions and its group.
##
## Giving up is cleaned up here (the shelf already listens to the spawner, so
## it stays in one place): on customer_gave_up, that home's queued order is
## dropped and every package addressed to it vanishes (Package.vanish), on
## the shelf (the slot frees and the queue fills it), in a handcart
## (Handcart.remove_addressed: its slot frees), in an elf's arms (the
## elf lets go first, Elf.drop_carried_silently), over a board thief's head
## (it drops it first, BoardThief.drop_carried) or loose on the ground. A
## served customer's package (spent) is left alone.

## The package scene each order makes.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## Lifetime (Package.lifetime) of the packages it makes, once taken off the
## shelf: 0 keeps one lying loose until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## How many packages the shelf holds at once.
@export_range(1, 20) var slot_count := 5
## Distance between neighbouring slots, in m.
@export_range(0.3, 3.0, 0.05) var slot_spacing := 0.9
## Height of the shelf top (where packages rest), in m.
@export_range(0.1, 3.0, 0.05) var shelf_height := 0.8
## Depth of the table, in m.
@export_range(0.2, 2.0, 0.05) var shelf_depth := 0.5
## The spawner whose customers get a package on the shelf. Left empty (a
## shelf in a layout scene), the first in group "customer_spawners" once the
## board is ready.
@export var spawner: CustomerSpawner:
	set(value):
		if is_instance_valid(spawner) and spawner.customer_spawned.is_connected(_on_customer_spawned):
			spawner.customer_spawned.disconnect(_on_customer_spawned)
			spawner.customer_gave_up.disconnect(_on_customer_gave_up)
		spawner = value
		if is_instance_valid(spawner):
			spawner.customer_spawned.connect(_on_customer_spawned)
			spawner.customer_gave_up.connect(_on_customer_gave_up)

## Slot index → the package on it, or null.
var _slots: Array[Package] = []
## Homes whose package is waiting for a free slot, oldest first.
var _queue: Array[GreyboxHome] = []
## The package scene's own collision layer and mask, given back by take().
var _package_layer := 0
var _package_mask := 0
## Half the height of the package's box, so it rests on the top.
var _package_half_height := 0.14

@onready var _body_shape: CollisionShape3D = $Body/Shape
@onready var _table: MeshInstance3D = $Table


func _ready() -> void:
	add_to_group(&"package_shelves")
	_slots.resize(slot_count)
	_size_table()
	_fill_from_queue()
	if is_instance_valid(spawner):
		_add_waiting_orders()
	else:
		# In a layout the spawner is in the board scene, maybe not ready yet.
		_find_spawner.call_deferred()


## With no spawner set, takes the first CustomerSpawner in group
## "customer_spawners".
func _find_spawner() -> void:
	if is_instance_valid(spawner) or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var found := node as CustomerSpawner
		if found and not found.is_queued_for_deletion():
			spawner = found
			_add_waiting_orders()
			return


## Customers who came out before the shelf was wired to the spawner.
func _add_waiting_orders() -> void:
	for customer in spawner.waiting_customers():
		var home := SoftLock.home_of(customer)
		if home and not _has_order(home):
			_add_order(home)


## Where (global) the package in slot [param i] rests: its centre, on top of
## the shelf.
func slot_position(i: int) -> Vector3:
	var x := (i - (slot_count - 1) * 0.5) * slot_spacing
	return to_global(Vector3(x, shelf_height + _package_half_height, 0.0))


## The packages on the shelf, by slot (null for an empty slot).
func packages() -> Array[Package]:
	var result: Array[Package] = []
	for package in _slots:
		result.append(package if is_instance_valid(package) else null)
	return result


## The shelf package nearest [param from] (flat), within [param reach], or null.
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


## Takes [param package] off its slot, back in group "packages" with its own
## collisions, ready for Elf._pick_up (still parented to the shelf). The slot
## fills from the queue at once. Returns null if it isn't on this shelf.
func take(package: Package) -> Package:
	var i := _slots.find(package) if package else -1
	if i < 0:
		return null
	_slots[i] = null
	# release() zeroes the time it has lain (on the shelf it kept counting), so
	# it doesn't look long-loose and get walked out of the taker's hands; then
	# it's frozen again with its own collisions back.
	package.release()
	package.lifetime = package_lifetime
	package.freeze = true
	package.collision_layer = _package_layer
	package.collision_mask = _package_mask
	package.add_to_group(&"packages")
	_fill_from_queue()
	return package


## How many orders are waiting for a free slot.
func queued_count() -> int:
	return _queue.size()


## A lost package (LostPackages: out of reach too long) comes back: it
## vanishes, and if its home's customer is still waiting (and has no other
## order on the shelf or in the queue) a fresh package for that home goes on
## the shelf, or into the queue if it's full. An unaddressed package, or one
## whose customer is gone, just vanishes.
func return_order(package: Package) -> void:
	if not is_instance_valid(package):
		return
	var home := package.address
	package.vanish()
	if is_instance_valid(home) and _is_waiting(home) and not _has_order(home):
		_add_order(home)


func _on_customer_spawned(_customer: Character, home: GreyboxHome) -> void:
	_add_order(home)


## [param home]'s customer gave up: drops its queued order and vanishes every
## package addressed to it, wherever it is.
func _on_customer_gave_up(_customer: Character, home: GreyboxHome) -> void:
	while _queue.has(home):
		_queue.erase(home)
	for i in _slots.size():
		var shelved := _slots[i]
		if is_instance_valid(shelved) and shelved.address == home:
			_slots[i] = null
			shelved.vanish()
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group(&"handcarts"):
			var cart := node as Handcart
			if cart:
				cart.remove_addressed(home)
		for node in get_tree().get_nodes_in_group(&"players"):
			var elf := node as Elf
			var carried := elf.carried_package() if elf else null
			if carried and carried.address == home:
				elf.drop_carried_silently()
				carried.vanish()
		# Before the loose ones: dropping puts it back in group "packages".
		for node in get_tree().get_nodes_in_group(&"board_thieves"):
			var thief := node as BoardThief
			var stolen := thief.carried_package() if thief else null
			if stolen and stolen.address == home:
				var dropped := thief.drop_carried()
				if dropped:
					dropped.vanish()
		for node in get_tree().get_nodes_in_group(&"packages"):
			var package := node as Package
			if package and package.address == home and not package.is_spent():
				package.vanish()
	_fill_from_queue()


## Puts a package for [param home] in the first free slot, or queues it.
func _add_order(home: GreyboxHome) -> void:
	var i := _free_slot()
	if i < 0 or not is_inside_tree():
		_queue.append(home)
		return
	_place(i, home)


func _fill_from_queue() -> void:
	while not _queue.is_empty():
		var i := _free_slot()
		if i < 0:
			return
		var home: GreyboxHome = _queue.pop_front()
		if is_instance_valid(home):
			_place(i, home)


## Makes a package addressed to [param home] and sets it on slot [param i]:
## frozen, touching nothing and out of group "packages".
func _place(i: int, home: GreyboxHome) -> void:
	var package := package_scene.instantiate() as Package
	# Never ages away on the shelf: take() gives it package_lifetime.
	package.lifetime = 0.0
	package.address = home
	add_child(package)
	# Its _ready put it in the group and gave it the scene's collisions.
	package.remove_from_group(&"packages")
	_package_layer = package.collision_layer
	_package_mask = package.collision_mask
	package.freeze = true
	package.collision_layer = 0
	package.collision_mask = 0
	var shape := package.get_node_or_null("Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		_package_half_height = (shape.shape as BoxShape3D).size.y * 0.5
	package.global_position = slot_position(i)
	_slots[i] = package


func _free_slot() -> int:
	for i in _slots.size():
		if not is_instance_valid(_slots[i]):
			_slots[i] = null
			return i
	return -1


## True if [param home]'s customer is still waiting for a package (one of the
## spawner's waiting customers).
func _is_waiting(home: GreyboxHome) -> bool:
	var customer := home.customer
	if not is_instance_valid(customer) or not customer.wants_package():
		return false
	return not is_instance_valid(spawner) or spawner.waiting_customers().has(customer)


func _has_order(home: GreyboxHome) -> bool:
	if _queue.has(home):
		return true
	for package in _slots:
		if is_instance_valid(package) and package.address == home:
			return true
	return false


## Sizes the table's collision and mesh (per-instance copies) from the slots.
func _size_table() -> void:
	var size := Vector3(slot_count * slot_spacing, shelf_height, shelf_depth)
	var box := BoxShape3D.new()
	box.size = size
	_body_shape.shape = box
	_body_shape.position = Vector3(0.0, shelf_height * 0.5, 0.0)
	var old := _table.mesh as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	if old:
		mesh.material = old.material
	_table.mesh = mesh
	_table.position = Vector3(0.0, shelf_height * 0.5, 0.0)
