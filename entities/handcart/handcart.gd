class_name Handcart
extends StaticBody3D
## A handcart (placeholder: a greybox bed on two wheels with a handle): a
## mobile depot an elf pushes around the board and parks.
##
## The bed has four slots, one at each corner (Slot0..Slot3: front-left,
## front-right, back-left, back-right). A package in a slot sits frozen on the
## bed, touching nothing and out of group "packages", like a shelf package; it
## rides along as a child of its slot marker. take() gives one back.
##
## The back of the cart (+Z in its own space) has the handle; it's pushed
## towards its own -Z. While parked it's a solid body on the world layer, and
## its CatchZone (an Area3D on the "cart_catch" layer 9, above the bed) takes in a
## package thrown into it (Package._fly calls catch()).
##
## grab() hands it to a pusher (a CharacterBody3D): a copy of the cart's body
## shape goes onto the pusher, so its move_and_slide moves both as one, the
## cart's own body and catch zone go to no layer, and the cart follows the
## pusher's transform each physics frame. park() takes the shape back and sets
## the cart down where it is. In group "handcarts".

## Emitted when a pusher takes hold of the handle.
signal grabbed(elf: CharacterBody3D)
## Emitted when the pusher lets go and the cart is parked.
signal parked()
## Emitted when a package goes into a slot.
signal package_loaded(package: Package)
## Emitted when a package is taken out of its slot.
signal package_taken(package: Package)

## Slots on the bed, one at each corner.
const SLOT_COUNT := 4
## Gap between the ground and the underside of the cart's body, in m, so the
## body doesn't snag on the ground while pushed.
const CLEARANCE := 0.1
## How far above the bed the grip is, in m.
const GRIP_RISE := 0.3
## How far behind the grip the pusher stands (its origin), in m.
const PUSHER_BEHIND_GRIP := 0.3
## Height of the catch zone above the bed, in m.
const CATCH_HEIGHT := 0.5
## How far each slot sits from the bed centre, as a share of the bed's size
## (0.25 is the middle of each quarter; a bit more keeps 0.6 m boxes apart).
const SLOT_SPREAD := 0.3
const WHEEL_RADIUS := 0.25

## Size of the bed (x by z), in m.
@export var bed_size := Vector2(1.0, 1.0)
## Height of the bed top (where packages rest), in m.
@export_range(0.2, 2.0, 0.05) var bed_height := 0.6
## How far the grip sticks out behind the bed, in m.
@export_range(0.1, 2.0, 0.05) var handle_length := 0.5

## Slot index → the package in it, or null.
var _slots: Array[Package] = []
## Slot index → the package's own layer, mask and lifetime, given back by take().
var _slot_layers: Array[int] = []
var _slot_masks: Array[int] = []
var _slot_lifetimes: Array[float] = []
var _pusher: CharacterBody3D
## The copy of the body shape on the pusher while pushed.
var _pusher_shape: CollisionShape3D
## The cart's transform in the pusher's space while pushed.
var _offset := Transform3D.IDENTITY
var _body_layer := 1
var _zone_layer := 256

@onready var _shape: CollisionShape3D = $Shape
@onready var _bed: MeshInstance3D = $Bed
@onready var _catch_zone: Area3D = $CatchZone
@onready var _catch_shape: CollisionShape3D = $CatchZone/Shape
@onready var _markers: Array[Node3D] = [$Slot0, $Slot1, $Slot2, $Slot3]


func _ready() -> void:
	add_to_group(&"handcarts")
	# After the pusher has moved, so the cart doesn't lag a frame behind it.
	process_physics_priority = 10
	_slots.resize(SLOT_COUNT)
	_slot_layers.resize(SLOT_COUNT)
	_slot_masks.resize(SLOT_COUNT)
	_slot_lifetimes.resize(SLOT_COUNT)
	_body_layer = collision_layer
	_zone_layer = _catch_zone.collision_layer
	_size_parts()


## The cart a collider belongs to (its body or its catch zone), or null.
static func from_collider(collider: Object) -> Handcart:
	if collider is Handcart:
		return collider
	if collider is Area3D:
		return (collider as Area3D).get_parent() as Handcart
	return null


func _physics_process(_delta: float) -> void:
	if _pusher == null:
		return
	if not is_instance_valid(_pusher) or not _pusher.is_inside_tree():
		park()
		return
	global_transform = _pusher.global_transform * _offset


## Where (global) the package in slot [param i] rests: its centre, on the bed.
func slot_position(i: int) -> Vector3:
	return _markers[i].global_position + _markers[i].global_basis.y * _package_half_height(_slots[i])


## The packages in the cart, by slot (null for an empty slot).
func packages() -> Array[Package]:
	var result: Array[Package] = []
	for package in _slots:
		result.append(package if is_instance_valid(package) else null)
	return result


## The cart package nearest [param from] (flat), within [param reach], or null.
func nearest_in_reach(from: Vector3, reach: float) -> Package:
	var best: Package = null
	var best_distance := reach
	for package in _slots:
		if not is_instance_valid(package):
			continue
		var distance := _flat_distance(package.global_position, from)
		if distance <= best_distance:
			best = package
			best_distance = distance
	return best


## The free slot nearest [param from] (flat), within [param reach], or -1.
func free_slot_in_reach(from: Vector3, reach: float) -> int:
	var best := -1
	var best_distance := reach
	for i in SLOT_COUNT:
		if is_instance_valid(_slots[i]):
			continue
		var distance := _flat_distance(_markers[i].global_position, from)
		if distance <= best_distance:
			best = i
			best_distance = distance
	return best


## True if a slot is free.
func has_room() -> bool:
	return _slots.any(func(p: Package) -> bool: return not is_instance_valid(p))


## True unless someone is pushing the cart.
func is_parked() -> bool:
	return _pusher == null


## Whoever is pushing the cart, or null while parked.
func pusher() -> Node3D:
	return _pusher if is_instance_valid(_pusher) else null


## Where (global) the handle's grip is: behind the bed, above it.
func grip_position() -> Vector3:
	return to_global(Vector3(0.0, bed_height + GRIP_RISE, bed_size.y * 0.5 + handle_length))


## The middle of the bed's top (global).
func bed_center() -> Vector3:
	return to_global(Vector3(0.0, bed_height, 0.0))


## Puts [param package] in slot [param slot], or in the free slot nearest it
## (flat) when [param slot] is -1: frozen, touching nothing, out of group
## "packages" and not ageing away, riding on the bed. False (and nothing
## changes) if that slot is taken, the cart is full or being pushed.
func load_package(package: Package, slot: int = -1) -> bool:
	if not is_instance_valid(package) or not is_parked() or _slots.has(package):
		return false
	if slot < 0:
		slot = free_slot_in_reach(package.global_position, INF)
	if slot < 0 or slot >= SLOT_COUNT or is_instance_valid(_slots[slot]):
		return false
	_slots[slot] = package
	_slot_layers[slot] = package.collision_layer
	_slot_masks[slot] = package.collision_mask
	_slot_lifetimes[slot] = package.lifetime
	if package.is_in_group(&"packages"):
		package.remove_from_group(&"packages")
	package.lifetime = 0.0
	package.freeze = true
	package.collision_layer = 0
	package.collision_mask = 0
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	var marker := _markers[slot]
	if package.is_inside_tree():
		package.reparent(marker)
	else:
		marker.add_child(package)
	package.transform = Transform3D(Basis.IDENTITY, Vector3.UP * _package_half_height(package))
	package_loaded.emit(package)
	return true


## A package flying into the catch zone at [param point]: loaded into the free
## slot nearest that point. False if there's no room (it bounces off).
func catch(package: Package, point: Vector3) -> bool:
	var slot := free_slot_in_reach(point, INF)
	if slot < 0:
		return false
	return load_package(package, slot)


## Takes [param package] out of its slot, back in group "packages" with its
## own collisions and lifetime, frozen and in the cart's parent, ready for
## Elf._pick_up. Returns null if it isn't in this cart.
func take(package: Package) -> Package:
	var i := _slots.find(package) if package else -1
	if i < 0:
		return null
	_slots[i] = null
	if get_parent():
		package.reparent(get_parent())
	# release() zeroes the time it has lain, so it isn't walked out of the
	# taker's hands; then it's frozen again with its own collisions back.
	package.release()
	package.lifetime = _slot_lifetimes[i]
	package.freeze = true
	package.collision_layer = _slot_layers[i]
	package.collision_mask = _slot_masks[i]
	package.add_to_group(&"packages")
	package_taken.emit(package)
	return package


## Vanishes every package in the cart addressed to [param home] (its customer
## gave up); their slots free.
func remove_addressed(home: GreyboxHome) -> void:
	for i in SLOT_COUNT:
		var package := _slots[i]
		if is_instance_valid(package) and package.address == home:
			_slots[i] = null
			package.vanish()


## [param elf] takes hold of the handle: it's moved to stand behind the grip
## facing the cart's front, a copy of the cart's body shape goes onto it, the
## cart's body and catch zone go to no layer, and the cart follows it. False
## if someone is already pushing.
func grab(elf: CharacterBody3D) -> bool:
	if not is_parked() or not is_instance_valid(elf):
		return false
	_pusher = elf
	var flat_basis := Basis(Vector3.UP, global_rotation.y)
	var behind := flat_basis.z * PUSHER_BEHIND_GRIP
	var stand := grip_position() + behind
	elf.global_transform = Transform3D(flat_basis, Vector3(stand.x, elf.global_position.y, stand.z))
	_offset = elf.global_transform.affine_inverse() * global_transform
	_pusher_shape = CollisionShape3D.new()
	_pusher_shape.name = "HandcartShape"
	_pusher_shape.shape = _shape.shape
	elf.add_child(_pusher_shape)
	_pusher_shape.global_transform = _shape.global_transform
	_shape.disabled = true
	collision_layer = 0
	_catch_zone.collision_layer = 0
	grabbed.emit(elf)
	return true


## Lets go: the shape comes back off the pusher, the cart sits on the ground
## where it is, upright and facing the way it faces, back on its layers.
func park() -> void:
	if is_parked():
		return
	var pusher_body := _pusher
	_pusher = null
	if is_instance_valid(_pusher_shape):
		_pusher_shape.get_parent().remove_child(_pusher_shape)
		_pusher_shape.queue_free()
	_pusher_shape = null
	_shape.disabled = false
	var place := global_position
	var query := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.0, place + Vector3.DOWN * 3.0, 1)
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(pusher_body):
		exclude.append(pusher_body.get_rid())
	query.exclude = exclude
	if is_inside_tree():
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			place.y = hit.position.y
	global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), place)
	collision_layer = _body_layer
	_catch_zone.collision_layer = _zone_layer
	parked.emit()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Half the height of [param package]'s box (or a default package's).
func _package_half_height(package: Package) -> float:
	var shape := package.get_node_or_null("Shape") as CollisionShape3D if is_instance_valid(package) else null
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size.y * 0.5
	return 0.21


## Sizes the body, bed, catch zone, wheels, handle and slots (per-instance
## copies) from bed_size, bed_height and handle_length.
func _size_parts() -> void:
	var body_size := Vector3(bed_size.x, bed_height - CLEARANCE, bed_size.y)
	var box := BoxShape3D.new()
	box.size = body_size
	_shape.shape = box
	_shape.position = Vector3(0.0, CLEARANCE + body_size.y * 0.5, 0.0)
	var old := _bed.mesh as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = body_size
	if old:
		mesh.material = old.material
	_bed.mesh = mesh
	_bed.position = _shape.position

	var zone := BoxShape3D.new()
	zone.size = Vector3(bed_size.x, CATCH_HEIGHT, bed_size.y)
	_catch_shape.shape = zone
	_catch_zone.position = Vector3(0.0, bed_height + CATCH_HEIGHT * 0.5 + 0.05, 0.0)

	for i in SLOT_COUNT:
		var side_x := -1.0 if i % 2 == 0 else 1.0
		var side_z := -1.0 if i < 2 else 1.0
		_markers[i].position = Vector3(side_x * bed_size.x * SLOT_SPREAD, bed_height,
				side_z * bed_size.y * SLOT_SPREAD)

	for wheel_name: String in ["WheelLeft", "WheelRight"]:
		var wheel := get_node_or_null(wheel_name) as Node3D
		if wheel:
			var side := -1.0 if wheel_name == "WheelLeft" else 1.0
			wheel.position = Vector3(side * (bed_size.x * 0.5 + 0.06), WHEEL_RADIUS, 0.0)

	var handle := get_node_or_null("Handle") as Node3D
	if handle:
		var back := Vector3(0.0, bed_height, bed_size.y * 0.5)
		var grip := Vector3(0.0, bed_height + GRIP_RISE, bed_size.y * 0.5 + handle_length)
		for arm_name: String in ["ArmLeft", "ArmRight"]:
			var arm := handle.get_node_or_null(arm_name) as MeshInstance3D
			if arm == null:
				continue
			var side := -1.0 if arm_name == "ArmLeft" else 1.0
			var x := side * bed_size.x * 0.4
			var from := back + Vector3(x, 0.0, 0.0)
			var to := grip + Vector3(x, 0.0, 0.0)
			var arm_mesh := BoxMesh.new()
			arm_mesh.size = Vector3(0.05, 0.05, from.distance_to(to))
			arm_mesh.material = (arm.mesh as BoxMesh).material if arm.mesh is BoxMesh else null
			arm.mesh = arm_mesh
			arm.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), (from + to) * 0.5)
		var bar := handle.get_node_or_null("Grip") as MeshInstance3D
		if bar:
			var bar_mesh := BoxMesh.new()
			bar_mesh.size = Vector3(bed_size.x * 0.8 + 0.05, 0.06, 0.06)
			bar_mesh.material = (bar.mesh as BoxMesh).material if bar.mesh is BoxMesh else null
			bar.mesh = bar_mesh
			bar.position = grip
