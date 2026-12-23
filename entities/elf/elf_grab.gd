class_name ElfGrab
extends Node
## What the elf's Grab button does: taking, putting in, putting down and
## starting hand-overs. ElfReach decides what it's for (grab_target,
## put_target), so the outline always shows what a press will do; this
## carries it out.
##
## A child of the Elf (node "Grab"). The tuning (set_down_distance,
## set_down_spacing) stays on the Elf and is read from it. The elf calls press()
## on the frame Grab goes down. Everything happens on the press.
##
## Empty-handed, it takes the best thing in reach, always whole: a loose item, an
## open box with whatever is in it or a package, off the ground, a package off a
## counter, the item off a PackingTable, or an item from an ItemBin.
##
## Holding something, only what's in front (Elf.faces) counts, first that
## applies:
## - an item: into the best open box it fits or onto an empty table (one that
##   isn't packable doesn't go there);
## - a package: starts a hold at the customer it's for (ElfHandOver), else a
##   wrong customer shouts "Not mine!", else onto a free counter slot;
## and with none of those, or holding an open box, it's set down (_set_down).
##
## A carried open box needs no press to fill: sweep(), every frame, takes in what
## lies near it.

## What a set-down thing can't be put inside or behind: the world and fences.
const SOLID_LAYERS := Elf.WORLD_LAYER | Elf.FENCES_LAYER
## Height over the elf's feet and thickness (m) of the slab checked for solid
## things: off the ground, but low enough to find a stump.
const SOLID_CHECK_HEIGHT := 0.27
const SOLID_CHECK_THICKNESS := 0.3
## How the search for a free spot goes: rings this far apart (m), out to this
## far (m) from where it would have gone, with this many spots on each.
const SPOT_RING_STEP := 0.1
const SPOT_SEARCH_RADIUS := 2.5
const SPOTS_PER_RING := 24


## Does what Grab does now (see the class docs).
func press() -> void:
	var elf := _elf()
	var carried := elf.carried_package()
	var target := elf.grab_target()
	if carried == null:
		_take(target)
		return
	if carried.is_sealed() and _start_hand_over():
		return
	var onto := elf.put_target()
	if onto == null:
		_set_down()
	elif onto is Package:
		if (onto as Package).take_in(carried.item):
			Sfx.play(&"item_moved")
			_remove(elf._let_go())
	elif onto is PackageCounter:
		var slot: int = elf.reach().counter_slot_in_reach().slot
		elf._let_go()
		if not (onto as PackageCounter).add_package_at(carried, slot):
			elf._pick_up(carried)
	elif onto is PackingTable:
		elf._let_go()
		if not (onto as PackingTable).place(carried):
			elf._pick_up(carried)


## Pulls loose items near a carried open box into it, nearest first, while it has
## room: everything within Package.box_pull_range (flat) of the box that lies on
## the ground and isn't being eaten.
func sweep() -> void:
	var elf := _elf()
	var box := elf.carried_package()
	if box == null or not box.is_open_box() or box.count >= box.box_capacity:
		return
	var distances := {}
	for thing in elf.reach().loose_packages():
		var offset := thing.global_position - box.global_position
		var distance := Vector2(offset.x, offset.z).length()
		if thing.is_item() and not thing.is_being_eaten() and distance <= box.box_pull_range:
			distances[thing] = distance
	var near := distances.keys()
	near.sort_custom(func(a: Package, b: Package) -> bool: return distances[a] < distances[b])
	for thing: Package in near:
		if not box.take_in(thing.item):
			return
		box.hop_in_from(thing.item, thing.global_position)
		_remove(thing)


## Takes [param target] (from ElfReach.grab_target) into the elf's arms.
## Nothing happens with null, or if it's no longer there to take.
func _take(target: Node3D) -> void:
	var elf := _elf()
	if target is ItemBin:
		elf._pick_up((target as ItemBin).take())
		elf._from_stock = elf.is_carrying()
	elif target is Package:
		var package := target as Package
		var counter := elf.reach().counter_of(package)
		var table := elf.reach().table_of(package)
		if counter:
			package = counter.take(package)
		elif table:
			package = table.take(package)
		elf._pick_up(package)
		elf._from_stock = table != null
	if elf.is_carrying():
		Sfx.play(&"item_moved")


## Carrying a package: starts the hold if its customer (or their mailbox) is in
## front, or has a wrong one complain. False if there's neither.
func _start_hand_over() -> bool:
	var elf := _elf()
	var hand_over := elf.hand_over()
	if hand_over.has_target():
		# The hold is timed by ElfHandOver.
		hand_over.arm()
		return true
	var wrong := hand_over.wrong_customer_in_reach()
	if wrong:
		DeliveryRules.shout_not_mine(wrong, elf.wrong_shouts, elf.wrong_shout_cooldown)
	return wrong != null


## Frees an item that's now only a count in a box. Out of its group at once, so
## nothing else goes for it this frame.
func _remove(item: Package) -> void:
	item.remove_from_group(&"packages")
	item.queue_free()


## Sets the carried thing down loose and upright on the ground, with no throw,
## set_down_distance ahead or at the nearest free spot (_free_spot).
func _set_down() -> void:
	var elf := _elf()
	var spot := _free_spot(elf.carried_package())
	var package := elf._let_go()
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	# Its collision shape's bottom just clears the ground.
	var lift := _shape_size(package).y * 0.5 + 0.02
	package.global_transform = Transform3D(Basis(Vector3.UP, elf.rotation.y), spot + Vector3.UP * lift)
	# Loose from now (release() starts its loose time), with its own collisions.
	var layer := package.collision_layer
	var mask := package.collision_mask
	package.release()
	package.collision_layer = layer
	package.collision_mask = mask


## Where (at the elf's feet height) to set [param package] down:
## set_down_distance ahead, or, if something loose lies within set_down_spacing
## of that or it's inside or behind something solid, the nearest spot that's
## free of both. On each ring the elf's right is tried first, then ahead. With
## none free it's set_down_distance ahead anyway.
func _free_spot(package: Package) -> Vector3:
	var elf := _elf()
	var right := Vector3.RIGHT.rotated(Vector3.UP, elf.rotation.y)
	var ahead := elf.global_position + Vector3.FORWARD.rotated(Vector3.UP, elf.rotation.y) * elf.set_down_distance
	var lying := elf.reach().loose_packages()
	var size := _shape_size(package)
	if _is_free(ahead, lying, size):
		return ahead
	for ring in range(1, roundi(SPOT_SEARCH_RADIUS / SPOT_RING_STEP) + 1):
		for i in SPOTS_PER_RING:
			var spot := ahead + right.rotated(Vector3.UP, TAU * i / SPOTS_PER_RING) * ring * SPOT_RING_STEP
			if _is_free(spot, lying, size):
				return spot
	return ahead


## True if [param spot] is set_down_spacing from everything in [param lying],
## and a thing [param size] big there is in the open, with nothing solid
## between it and the elf.
func _is_free(spot: Vector3, lying: Array[Package], size: Vector3) -> bool:
	var elf := _elf()
	for other in lying:
		var offset := other.global_position - spot
		if Vector2(offset.x, offset.z).length() < elf.set_down_spacing - 0.001:
			return false
	var space := elf.get_world_3d().direct_space_state
	var up := Vector3.UP * SOLID_CHECK_HEIGHT
	var slab := BoxShape3D.new()
	slab.size = Vector3(size.x, SOLID_CHECK_THICKNESS, size.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.transform = Transform3D(Basis(Vector3.UP, elf.rotation.y), spot + up)
	query.collision_mask = SOLID_LAYERS
	if not space.intersect_shape(query, 1).is_empty():
		return false
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(
			elf.global_position + up, spot + up, SOLID_LAYERS)).is_empty()


## The size of [param package]'s collision box.
func _shape_size(package: Package) -> Vector3:
	var shape := package.get_node_or_null(^"Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return (shape.shape as BoxShape3D).size
	return Vector3.ONE * 0.45


func _elf() -> Elf:
	return get_parent() as Elf
