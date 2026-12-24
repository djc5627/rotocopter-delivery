class_name Gathered
extends RefCounted
## Where something an elf gathers goes: a harvested spore, a caught fish, a
## chopped log, the lamp of a beetle it whacked.
##
## give() is the one rule for all of them: it lands loose on the ground, on the
## nearest free spot (drop()), never in a box, however near. It stays there until
## it's picked up or its lifetime is over. What an elf tips out of a box is dropped
## by the same rule (ElfThrow.tip_out).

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
## [param from] (world, the height it comes out at): loose on the ground with
## [param lifetime] (Package.lifetime; 0 never ages).
## [param land] is where on the ground it lands if it's free there; left out,
## that's beside [param from] (beside()). Returns the loose item, or null with no
## item.
static func give(elf: Elf, item: DeliveryItem, from: Vector3, lifetime := 0.0, land := Vector3.INF) -> Package:
	if item == null:
		return null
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


## Puts a new loose [param item] under [param parent], on the ground (its height
## is [param land]'s) at [param land] or the nearest free spot to it, and shows
## it hopping there from [param from]. It lies still at once, so nothing dropped
## after it lands on it. Nothing solid may be between the spot and
## [param seen_from] (world), which is [param from] if left out. With
## [param keep_in] the spot is inside that zone. Null with no item or parent.
static func drop(parent: Node, item: DeliveryItem, from: Vector3, land: Vector3, lifetime := 0.0,
		seen_from := Vector3.INF, keep_in: SafeZone = null) -> Package:
	if parent == null:
		return null
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, lifetime)
	if package == null:
		return null
	var shape := package.get_node(^"Shape") as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	# Looked for before it's in the tree, or it would be in its own way.
	if not seen_from.is_finite():
		seen_from = from
	var spot := _free_spot(parent.get_tree(), seen_from, land, size, keep_in)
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
static func _free_spot(tree: SceneTree, from: Vector3, land: Vector3, size: Vector3, keep_in: SafeZone) -> Vector3:
	if _is_free(tree, from, land, size, keep_in):
		return land
	for ring in range(1, roundi(SEARCH_RADIUS / RING_STEP) + 1):
		for i in SPOTS_PER_RING:
			var spot := land + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SPOTS_PER_RING) * ring * RING_STEP
			if _is_free(tree, from, spot, size, keep_in):
				return spot
	return land


## True if [param spot] is SPACING from everything lying loose (what's in an elf's
## arms doesn't count), out of any
## creek, and a thing [param size] big there is in the open, with nothing solid
## between it and [param from] (what [param from] itself is inside of doesn't
## count). With [param keep_in], only inside that zone.
static func _is_free(tree: SceneTree, from: Vector3, spot: Vector3, size: Vector3, keep_in: SafeZone) -> bool:
	if keep_in and not keep_in.contains(spot):
		return false
	for node in tree.get_nodes_in_group(&"packages"):
		var other := node as Package
		# A carried one stays in the group, with the loose_time it was picked up at.
		if other and not other.in_arms and other.loose_time() >= 0.0 \
				and _flat(other.global_position - spot).length() < SPACING - 0.001:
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
