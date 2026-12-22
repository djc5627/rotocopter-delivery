class_name ElfGrab
extends Node
## What the elf's Grab button does: taking, putting in, putting down and
## starting hand-overs. ElfReach decides what it's for (grab_target,
## put_target), so the outline always shows what a press will do; this
## carries it out.
##
## A child of the Elf (node "Grab"). The tuning (lift_hold_time,
## set_down_distance, set_down_spacing) stays on the Elf and is read from it.
## The elf calls press() on the frame Grab goes down, then update() every frame.
##
## Empty-handed, a press takes the best thing in reach at once: a loose item, an
## empty box or a package, on the ground or a counter, the log or empty box on a
## PackingTable, or an item from an ItemBin. At a box with items in it nothing
## happens on the press: letting go before lift_hold_time takes one item out,
## and reaching it lifts the whole box, after which the button does nothing
## until it's pressed again. The press stays with the box it began at. It's
## dropped if that box goes (another elf has it, it's sealed, eaten or freed) or
## the elf walks out of reach of it. If someone else empties the box meanwhile,
## letting go takes nothing and holding on lifts the empty box.
##
## Holding something, only what's in front (Elf.faces) counts, first that
## applies (PackingTable.offer says what the table does with it, which can be
## that it stays in the elf's hands: ElfReach.refusing_table):
## - an item: into the best open box it fits, the one on the table too, or a
##   log onto the empty table;
## - an open box: onto the table, or one item out of it onto or into what's
##   there; else scoops one loose item that fits, else onto a free counter slot;
## - a package: starts a hold at the customer it's for (ElfHandOver), else a
##   wrong customer shouts "Not mine!", else onto a free counter slot;
## and with none of those it's set down (_set_down).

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

## True while a press at a box with items is waiting to be a tap or a hold.
var _pressing := false
## The box that press began at, and how long it has lasted, in s.
var _pressed_box: Package
var _held := 0.0


## Does what Grab does now (see the class docs).
func press() -> void:
	_drop_press()
	var elf := _elf()
	var carried := elf.carried_package()
	var target := elf.grab_target()
	if carried == null:
		var box := target as Package
		if box and box.is_open_box() and box.count > 0:
			_pressing = true
			_pressed_box = box
		else:
			_take(target)
		return
	if carried.is_sealed() and _start_hand_over():
		return
	if target is Package:
		if carried.take_in((target as Package).item):
			_remove(target as Package)
		return
	var refusing := elf.reach().refusing_table()
	if refusing:
		if refusing.offer(carried) == PackingTable.Offer.NEEDS_BOX:
			refusing.ask_for_box()
		return
	var onto := elf.put_target()
	if onto == null:
		_set_down()
	elif onto is Package:
		if (onto as Package).take_in(carried.item):
			_remove(elf._let_go())
	elif onto is PackageCounter:
		var slot: int = elf.reach().counter_slot_in_reach().slot
		elf._let_go()
		if not (onto as PackageCounter).add_package_at(carried, slot):
			elf._pick_up(carried)
	elif onto is PackingTable:
		_put_on_table(onto as PackingTable, carried)


## Puts [param carried], or one item out of it, on [param table] or in the box
## there, as the table offers.
func _put_on_table(table: PackingTable, carried: Package) -> void:
	var elf := _elf()
	match table.offer(carried):
		PackingTable.Offer.PLACE:
			elf._let_go()
			if not table.place(carried):
				elf._pick_up(carried)
		PackingTable.Offer.PLACE_ONE:
			table.place(carried.take_out())
		PackingTable.Offer.PUT_IN:
			if not table.put_in(carried.item):
				return
			if carried.is_open_box():
				carried.count -= 1
			else:
				_remove(elf._let_go())


## Times a press at a box with items: a tap takes one out, a hold lifts it.
func update(delta: float) -> void:
	if not _pressing:
		return
	var elf := _elf()
	var box := pressed_box()
	if box == null or not box.is_open_box() or elf.is_carrying() or not elf.reach().can_grab(box):
		_drop_press()
		return
	if not elf.grab_held():
		_drop_press()
		var on_table := elf.reach().table_of(box) != null
		elf._pick_up(box.take_out())
		elf._from_stock = on_table
		return
	_held += delta
	if _held >= elf.lift_hold_time:
		_drop_press()
		_take(box)


## The box a press is waiting at (to be a tap or a hold), or null.
func pressed_box() -> Package:
	return _pressed_box if _pressing and is_instance_valid(_pressed_box) else null


func _drop_press() -> void:
	_pressing = false
	_pressed_box = null
	_held = 0.0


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
