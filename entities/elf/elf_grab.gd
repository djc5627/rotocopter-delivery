class_name ElfGrab
extends Node
## What the elf's Grab button does: taking, putting in, putting down and
## starting hand-overs. ElfReach decides what it's for (grab_target,
## put_spot), so the outline always shows what a press will do; this
## carries it out.
##
## A child of the Elf (node "Grab"). The tuning (set_down_distance,
## set_down_spacing, double_tap_time) stays on the Elf and is read from it. The elf calls press()
## on the frame Grab goes down. Everything happens on the press.
##
## Empty-handed, it takes the best thing in reach: a loose item or a package off the ground, a
## package or a whole pile off a slot (ItemSlots: the shelf's and the table's), or an item from
## an ItemBin. With something on the ground come all the others of its sort (items, or packages)
## in reach, whichever way the elf faces, as far as they fit (_take_loose). A net with fish in it
## is pulled in, and they come into the arms (FishingSpot.pull_in).
##
## Holding something, a package is first
## handed to the customer it's for or put in the crate that needs it (ElfHandOver), else a wrong
## customer shakes their head, or a crate that needs none of it refuses (PartCrate.refuse). Then the best of these (ElfReach.put_spot), the first four of them wherever they
## are in reach, and the others only in front (Elf.faces):
## - more packages, on the ground or one on a slot: on top of those in the arms, up to
##   Elf.stack_size;
## - loose items on the ground, with items in the arms: all that fit go on top;
## - an ItemBin, with items in the arms: one more goes on top;
## - a net with fish in it: as many as fit go on top of the items in the arms;
## - with any item that was lifted off a slot, an ItemBin: they all go back in the bins, each in
##   its own (DepositZone.put_back);
## - a slot that's free, or a pile with room: everything in the arms is put there, and what
##   can't share that slot on the free ones next to it (_put_on).
## With none of those it's all set down (_set_down).
##
## For Elf.double_tap_time after it took something a press never puts anything down, so a
## second tap meant for more doesn't drop what the first one took.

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

## Seconds left during which a press puts nothing down.
var _just_took := 0.0


func _physics_process(delta: float) -> void:
	_just_took = maxf(_just_took - delta, 0.0)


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
	var spot := elf.reach().put_spot()
	if spot.get("take", false):
		_take(spot.target)
		return
	if _just_took > 0.0:
		return
	if spot.is_empty():
		_set_down()
	elif spot.has("put_back"):
		elf.reach().deposit_zone().put_back(elf)
	else:
		_put_on(spot.slots, spot.slot)


## True for Elf.double_tap_time after a press took something.
func has_just_taken() -> bool:
	return _just_took > 0.0


## Puts all the elf holds on [param slots], from slot [param slot] on: things that make a pile
## together there, and the rest on the nearest free slots to it. No recipe has two of the same
## item, so those never share a pile (ItemSlots.can_share). What finds no slot stays in the arms.
func _put_on(slots: ItemSlots, slot: int) -> void:
	var elf := _elf()
	var left := elf.carried_packages()
	var items := elf.carried_package().is_item()
	if not items:
		# The top one goes where the elf is aiming.
		left.reverse()
	var from := slots.slot_position(slot)
	var others := slots.free_slots()
	others.erase(slot)
	others.sort_custom(func(a: int, b: int) -> bool:
		return from.distance_squared_to(slots.slot_position(a)) < from.distance_squared_to(slots.slot_position(b)))
	var order: Array[int] = [slot]
	order.append_array(others)
	for i in order:
		for thing: Package in left.duplicate():
			if items and slots.can_share(thing, i):
				slots.put_item(elf._let_go(thing), i)
			elif not items and slots.can_place(thing, i):
				slots.place(elf._let_go(thing), i)
			else:
				continue
			left.erase(thing)
	elf.reach().forget_taken()
	if items:
		Sfx.play(&"item_moved")


## Takes [param target] (from ElfReach.grab_target, or something to stack from put_spot)
## into the elf's arms, on top of what's there.
## Nothing happens with null, or if it's no longer there to take.
func _take(target: Node3D) -> void:
	var elf := _elf()
	var before := elf.carried_packages().size()
	if target is FishingSpot:
		(target as FishingSpot).pull_in(elf)
	elif target is ItemBin:
		var bin := target as ItemBin
		var item := bin.take()
		if item and bin.stored:
			item.came_from = Package.From.BIN
		elf._pick_up(item)
	elif target is Package:
		var package := target as Package
		var slots := elf.reach().slots_of(package)
		if slots == null:
			_take_loose(package)
		elif package.is_pile():
			for item in slots.take_pile(slots.slot_of(package)):
				item.came_from = Package.From.SLOT
				elf._pick_up(item)
		else:
			elf.reach().remember_taken(slots, slots.slot_of(package))
			elf._pick_up(slots.take(package))
	if elf.carried_packages().size() > before:
		_just_took = elf.double_tap_time
		Sfx.play(&"item_moved")


## Takes [param first] off the ground, and with it every other of its sort (items, or packages)
## in reach, best first, as far as they fit (ElfReach.loose_in_reach).
func _take_loose(first: Package) -> void:
	var elf := _elf()
	var others := elf.reach().loose_in_reach(first.is_item())
	others.erase(first)
	var all: Array[Package] = [first]
	all.append_array(others)
	for each in all:
		if each != first and not elf.can_stack(each):
			break
		if each.is_item():
			each.came_from = Package.From.GROUND
		elf._pick_up(each)


## Carrying a package: hands it to its customer if they're in front (or fills the crate there,
## or starts the hold at their mailbox), or has a wrong customer shake their head, or a wrong
## crate refuse. False if there's none of them.
func _start_hand_over() -> bool:
	var elf := _elf()
	var hand_over := elf.hand_over()
	if hand_over.has_target():
		hand_over.press()
		return true
	var wrong := hand_over.wrong_customer_in_reach()
	if wrong:
		wrong.shake_head()
		return true
	var crate := hand_over.wrong_crate_in_reach()
	if crate:
		crate.refuse()
	return crate != null


## Sets all the elf holds down on the ground, the top one first (_set_one_down).
func _set_down() -> void:
	var elf := _elf()
	elf.reach().forget_taken()
	var all := elf.carried_packages()
	all.reverse()
	for each: Package in all:
		_set_one_down(each)


## Sets [param package], one of those in the arms, down loose and upright, with no throw,
## set_down_distance ahead or at the nearest free spot (_free_spot).
func _set_one_down(package: Package) -> void:
	var elf := _elf()
	var spot := _free_spot(package)
	elf._let_go(package)
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	# Its collision shape's bottom just clears the ground.
	var lift := package.body_size().y * 0.5 + 0.02
	package.global_transform = Transform3D(Basis(Vector3.UP, elf.rotation.y), spot + Vector3.UP * lift)
	# Loose from now (release() starts its loose time), with its own collisions.
	var layer := package.collision_layer
	var mask := package.collision_mask
	package.release()
	package.collision_layer = layer
	package.collision_mask = mask
	elf.package_set_down.emit(package)


## Where (at the elf's feet height) to set [param package] down:
## set_down_distance ahead, or, if something loose lies within set_down_spacing
## of that or it's inside or behind something solid, the nearest spot that's
## free of both and in reach to pick up again, or failing that just free. On each ring the
## elf's right is tried first, then ahead. With none free it's set_down_distance ahead anyway.
func _free_spot(package: Package) -> Vector3:
	var elf := _elf()
	var right := Vector3.RIGHT.rotated(Vector3.UP, elf.rotation.y)
	var size := package.body_size()
	# A box is as clear of the elf as an item is.
	var distance := elf.set_down_distance + (size.z - Package.ITEM_SIZE.z) * 0.5
	var ahead := elf.global_position + Vector3.FORWARD.rotated(Vector3.UP, elf.rotation.y) * distance
	var lying := elf.reach().loose_packages()
	if _is_free(package, ahead, lying, size):
		return ahead
	var out_of_reach := Vector3.INF
	for ring in range(1, roundi(SPOT_SEARCH_RADIUS / SPOT_RING_STEP) + 1):
		for i in SPOTS_PER_RING:
			var spot := ahead + right.rotated(Vector3.UP, TAU * i / SPOTS_PER_RING) * ring * SPOT_RING_STEP
			if _is_free(package, spot, lying, size):
				if spot.distance_to(elf.global_position) <= elf.pickup_range:
					return spot
				if not out_of_reach.is_finite():
					out_of_reach = spot
	return out_of_reach if out_of_reach.is_finite() else ahead


## True if [param spot] is far enough for [param package] from everything in [param lying]
## (Elf.set_down_spacing, or box_set_down_spacing between two boxes, halfway for one of
## each), and a thing [param size] big there is in the open, with nothing solid
## between it and the elf.
func _is_free(package: Package, spot: Vector3, lying: Array[Package], size: Vector3) -> bool:
	var elf := _elf()
	for other in lying:
		var offset := other.global_position - spot
		var boxes := (int(package.is_sealed()) + int(other.is_sealed())) * 0.5
		var apart := lerpf(elf.set_down_spacing, elf.box_set_down_spacing, boxes)
		if Vector2(offset.x, offset.z).length() < apart - 0.001:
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


func _elf() -> Elf:
	return get_parent() as Elf
