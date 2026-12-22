class_name Gathered
extends RefCounted
## Where something an elf gathers goes: a harvested spore, a caught fish, a
## chopped log, the lamp of a beetle it whacked.
##
## give() is the one rule for all of them. The item hops into the best open box
## standing on the ground within Elf.box_catch_range (flat) of the elf
## (box_for()), and with none it lands loose on the ground (drop()), where it
## stays until it's picked up or its lifetime is over.

## How far (flat, in m) from what it came from an item lands, unless the caller
## says where: clear of the spore patch's mound.
const BESIDE := 1.0
## How far (degrees) round from the elf's side that is, so it isn't under the elf.
const BESIDE_TURN := 45.0
## How far (flat, in m) an item lands from anything else lying there: wide enough
## that two logs side by side don't touch.
const SPACING := 0.7
## What an item can't land in or behind (a pond is solid too, on the fences layer).
const SOLID_LAYERS := Elf.WORLD_LAYER | Elf.FENCES_LAYER
## Height over the ground and thickness (m) of the slab checked for solid things:
## off the ground, but low enough to find a stump.
const SOLID_CHECK_HEIGHT := 0.27
const SOLID_CHECK_THICKNESS := 0.3
## How the search for a free spot goes: rings this far apart (m), out to this far
## (m) from where it would have landed, with this many spots on each.
const RING_STEP := 0.1
const SEARCH_RADIUS := 2.5
const SPOTS_PER_RING := 24
const PACKAGE_SCENE := "res://entities/package/package.tscn"


## Gives [param elf] the [param item] it gathered from something at
## [param from] (world, the height it comes out at): into the best box, else
## loose on the ground with [param lifetime] (Package.lifetime; 0 never ages).
## [param land] is where on the ground it lands if it's free there; left out,
## that's beside [param from] (beside()). Returns the box it went
## into or the loose item, or null with no item.
static func give(elf: Elf, item: DeliveryItem, from: Vector3, lifetime := 0.0, land := Vector3.INF) -> Package:
	if item == null:
		return null
	var box := box_for(elf, item)
	if box:
		box.take_in(item)
		box.hop_in_from(item, from)
		return box
	if not land.is_finite():
		land = beside(elf, from)
	land.y = elf.global_position.y
	return drop(elf.get_parent(), item, from, land, lifetime)


## A spot BESIDE from [param from], on the elf's side but not under the elf.
static func beside(elf: Elf, from: Vector3) -> Vector3:
	var towards := _flat(elf.global_position - from)
	if towards.length_squared() < 0.0001:
		towards = _flat(elf.global_basis.z)
	return from + towards.normalized().rotated(Vector3.UP, deg_to_rad(BESIDE_TURN)) * BESIDE


## The box an item gathered by [param elf] goes into, or null: an open box it
## fits (Package.can_take_in) on the ground within box_catch_range, not in
## anyone's arms or on a counter or table. One with the same item in it comes
## before an empty one, then the nearest wins.
static func box_for(elf: Elf, item: DeliveryItem) -> Package:
	var best: Package = null
	var best_distance := INF
	for box in elf.reach().loose_packages():
		if not box.can_take_in(item):
			continue
		var distance := _flat(box.global_position - elf.global_position).length()
		if distance > elf.box_catch_range:
			continue
		var same := box.count > 0
		if best and same != (best.count > 0):
			if not same:
				continue
		elif distance >= best_distance:
			continue
		best = box
		best_distance = distance
	return best


## Puts a new loose [param item] under [param parent], on the ground (its height
## is [param land]'s) at [param land] or the nearest free spot to it, and shows
## it hopping there from [param from]. It lies still at once, so nothing dropped
## after it lands on it. Null with no item or parent.
static func drop(parent: Node, item: DeliveryItem, from: Vector3, land: Vector3, lifetime := 0.0) -> Package:
	if parent == null:
		return null
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, lifetime)
	if package == null:
		return null
	var shape := package.get_node(^"Shape") as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	# Looked for before it's in the tree, or it would be in its own way.
	var spot := _free_spot(parent.get_tree(), from, land, size)
	parent.add_child(package)
	package.global_transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (size.y * 0.5 + 0.02))
	# Loose, with its own collisions.
	var layer := package.collision_layer
	var mask := package.collision_mask
	package.release()
	package.collision_layer = layer
	package.collision_mask = mask
	package.tip_out_from(from)
	return package


## The free spot (_is_free) nearest [param land], or [param land] itself if
## there's none.
static func _free_spot(tree: SceneTree, from: Vector3, land: Vector3, size: Vector3) -> Vector3:
	if _is_free(tree, from, land, size):
		return land
	for ring in range(1, roundi(SEARCH_RADIUS / RING_STEP) + 1):
		for i in SPOTS_PER_RING:
			var spot := land + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SPOTS_PER_RING) * ring * RING_STEP
			if _is_free(tree, from, spot, size):
				return spot
	return land


## True if [param spot] is SPACING from everything lying loose, out of any
## creek, and a thing [param size] big there is in the open, with nothing solid
## between it and [param from] (what [param from] itself is inside of doesn't
## count).
static func _is_free(tree: SceneTree, from: Vector3, spot: Vector3, size: Vector3) -> bool:
	for node in tree.get_nodes_in_group(&"packages"):
		var other := node as Package
		if other and other.loose_time() >= 0.0 and _flat(other.global_position - spot).length() < SPACING - 0.001:
			return false
	for node in tree.get_nodes_in_group(&"creeks"):
		if (node as Creek).contains(spot):
			return false
	var space := tree.root.find_world_3d().direct_space_state
	var up := Vector3.UP * SOLID_CHECK_HEIGHT
	var slab := BoxShape3D.new()
	slab.size = Vector3(size.x, SOLID_CHECK_THICKNESS, size.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.transform = Transform3D(Basis.IDENTITY, spot + up)
	query.collision_mask = SOLID_LAYERS
	if not space.intersect_shape(query, 1).is_empty():
		return false
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(from.x, spot.y, from.z) + up, spot + up, SOLID_LAYERS)).is_empty()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
