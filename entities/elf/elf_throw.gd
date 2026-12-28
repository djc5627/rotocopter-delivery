class_name ElfThrow
extends Node
## What the elf's Use button does with a load in its arms.
##
## press() is the button: an open box with something in it is tipped out, and
## anything else (an empty box too) is thrown. Of a stack of packages, it's the one for
## the nearest waiting customer in front, within free_throw_distance +
## customer_extra_distance (the topmost one that's for them), or the top one with no such
## customer. It flies the same either way: straight ahead, not at them.
##
## tip_out(): everything in the box lands loose on the ground, in a row across
## tip_out_distance ahead, each on the nearest free spot (Gathered.drop). The empty
## box stays in the arms. Tipped out by an elf standing in the post office's zone,
## they all land inside it, and so go to their bins (DepositZone).
##
## lob(): throws whatever it is straight ahead, free_throw_distance
## (big_lob_distance for a big box), where it lands loose, an open box upright. Only
## a package is graded there (Deliveries). An item
## goes into an open box it fits that it passes or lands close to
## (Package.box_pull_range), except in the post office. A
## thrown item or open box never ages away: it lies there until someone picks it
## up.
##
## Thrown right up against a wall it starts on the elf's side of it, so it bounces off.
##
## A child of the Elf (node "Throw"). The tuning (throw_angle, tip_out_distance,
## big_lob_distance, free_throw_distance) stays on the Elf and is read from
## it, and so does the package_thrown signal, which this emits through the elf
## for every throw (not for tipping out). customer_extra_distance is its own.

## Physics layer 1 ("world"): walls, homes and the ground, which a throw bounces off.
const WALLS_LAYER := 1
## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3
## Where in its row each tipped-out item goes, in steps of Gathered.SPACING to the
## elf's right: the middle first. More than these start another row further off.
const TIP_OUT_ROW: Array[int] = [0, 1, -1]

## How much further than free_throw_distance (flat, in m) a customer in front can be for
## their package to be the one thrown from a stack.
@export_range(0.0, 10.0, 0.1) var customer_extra_distance := 2.0


## Does what Use does with what the elf carries (see the class docs).
func press() -> void:
	var carried := _elf().carried_package()
	if carried.is_open_box() and carried.count > 0:
		tip_out()
		return
	if carried.is_sealed():
		_bring_up_wanted()
	lob()


## Brings the package for the nearest customer in front to the top of the stack, to be the
## one thrown (see the class docs). With no such customer the stack stays as it is.
func _bring_up_wanted() -> void:
	var elf := _elf()
	var hand_over := elf.hand_over()
	var customer := hand_over.customer_within(elf.free_throw_distance + customer_extra_distance)
	if customer:
		elf.bring_up(hand_over.package_for(customer, Home.of_customer(customer)))


## Tips everything out of the open box in the elf's arms onto the ground ahead. The
## box stays in the arms, empty.
func tip_out() -> void:
	var elf := _elf()
	var box := elf.carried_package()
	var items := box.contents()
	box.empty_out()
	var office: SafeZone = null
	for node in get_tree().get_nodes_in_group(&"deposit_zones"):
		if (node as SafeZone).contains(elf.global_position):
			office = node
	for i in items.size():
		var row := floori(float(i) / TIP_OUT_ROW.size())
		var offset := Vector3(TIP_OUT_ROW[i % TIP_OUT_ROW.size()] * Gathered.SPACING, 0.0,
				-elf.tip_out_distance - row * Gathered.SPACING)
		var land := elf.global_position + offset.rotated(Vector3.UP, elf.rotation.y)
		# Seen from the elf, not the box: up against a fence the box pokes through it.
		Gathered.drop(elf.get_parent(), items[i], box.global_position, land, 0.0, elf.global_position, office)
	Sfx.play(&"item_moved")


## Throws what the elf carries (the top one of a stack) so it lands
## free_throw_distance ahead of the elf on flat ground (big_lob_distance for a
## big box), with no carried velocity, where it lies loose.
func lob() -> void:
	var elf := _elf()
	var distance := elf.free_throw_distance
	if elf.is_carrying_big():
		distance = elf.big_lob_distance
	var origin := elf._carry_point.global_position
	var forward := -elf.global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var aim := elf.global_position + forward * distance
	var offset := origin - elf.global_position
	var ahead := Vector3(offset.x, 0.0, offset.z).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, distance - ahead, elf.throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := elf._let_go()
	if not package.is_sealed():
		package.lifetime = 0.0
	# Mailboxes don't catch it: posting is a hold at the mailbox.
	package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.seeks_box = package.is_item()
	package.launch(_clear_of_walls(origin), velocity)
	elf.package_thrown.emit(package, {aim = aim})


## [param origin], or just this side of a wall it's in: right up against one the arms poke
## into it, and a throw from there would go through.
func _clear_of_walls(origin: Vector3) -> Vector3:
	var elf := _elf()
	var from := Vector3(elf.global_position.x, origin.y, elf.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(from, origin, WALLS_LAYER, [elf.get_rid()])
	var hit := elf.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider is StaticBody3D:
		return origin
	return hit.position.move_toward(from, 0.05)


func _elf() -> Elf:
	return get_parent() as Elf
