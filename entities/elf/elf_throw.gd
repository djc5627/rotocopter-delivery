class_name ElfThrow
extends Node
## What the elf's Use button does with a load in its arms.
##
## press() is the button, or with the Hold to lob part a quick press of it (ElfLob): it throws. Of a stack of packages, it's the one for
## the nearest waiting customer in front, within free_throw_distance +
## customer_extra_distance (the topmost one that's for them), or the top one with no such
## customer. It flies the same either way: straight ahead, not at them. Of a stack of items
## it's the top one.
##
## lob(): throws it straight ahead, free_throw_distance
## (big_lob_distance for a big box), where it lands loose. Only
## a package is graded there (Deliveries). A
## thrown item never ages away: it lies there until someone picks it
## up.
##
## lob_to(): what the Hold to lob part adds: high over homes and trees (Package.lobbed), down
## onto a point anywhere on the board, in air_time however far that is. ElfLob aims it. Despite the names,
## lob() is the plain throw everybody has. It's a throw like the other in all else.
##
## A plain throw right up against a wall starts on the elf's side of it, so it bounces off.
##
## A child of the Elf (node "Throw"). The tuning (throw_angle,
## big_lob_distance, free_throw_distance) stays on the Elf and is read from
## it, and so does the package_thrown signal, which this emits through the elf
## for every throw. customer_extra_distance and air_time are its own.

## Physics layer 1 ("world"): walls, homes and the ground, which a throw bounces off.
const WALLS_LAYER := 1
## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3

## How much further than free_throw_distance (flat, in m) a customer in front can be for
## their package to be the one thrown from a stack.
@export_range(0.0, 10.0, 0.1) var customer_extra_distance := 2.0
## Seconds a lob_to() is in the air, however far it goes.
@export_range(0.5, 5.0, 0.05) var air_time := 1.6


## Does what Use does with what the elf carries (see the class docs).
func press() -> void:
	if _elf().carried_package().is_sealed():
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


## The plain throw (not the part's: lob_to()): what the elf carries (the top one of a stack) lands
## free_throw_distance ahead of the elf on flat ground (big_lob_distance for a
## big box), with no carried velocity, where it lies loose.
func lob() -> void:
	var elf := _elf()
	var origin := elf._carry_point.global_position
	var aim := plain_landing()
	var distance := elf.global_position.distance_to(aim)
	var forward := elf.global_position.direction_to(aim)
	var offset := origin - elf.global_position
	var ahead := Vector3(offset.x, 0.0, offset.z).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, distance - ahead, elf.throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	_send(elf._let_go(), _clear_of_walls(origin), velocity, aim)


## Where lob() throws what the elf carries now: on flat ground, straight ahead.
func plain_landing() -> Vector3:
	var elf := _elf()
	var forward := -elf.global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	return elf.global_position + forward * (elf.big_lob_distance if elf.is_carrying_big() else elf.free_throw_distance)


## Where lob_to() starts from, and how it sets off for [param point].
func lob_origin() -> Vector3:
	# Out of a wall the arms poke into, too: it touches nothing on its way up.
	return _elf()._carry_point.global_position


func lob_velocity(point: Vector3) -> Vector3:
	return ThrowArc.launch_velocity_in(lob_origin(), point, air_time, ThrowArc.default_gravity())


## Throws [param package], one of those the elf carries (the top one if left out), over
## everything in the way, to land at [param point] (world, on the ground) air_time from now.
## Nothing happens if the elf doesn't carry it.
func lob_to(point: Vector3, package: Package = null) -> void:
	var elf := _elf()
	if package == null:
		package = elf.carried_package()
	if package == null or not elf.carried_packages().has(package):
		return
	_send(elf._let_go(package), lob_origin(), lob_velocity(point), point, true)


## Off it goes, let go of already, and package_thrown says it's meant for [param aim].
func _send(package: Package, origin: Vector3, velocity: Vector3, aim: Vector3, lobbed := false) -> void:
	if not package.is_sealed():
		package.lifetime = 0.0
	# Mailboxes don't catch it: posting is a hold at the mailbox.
	package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, velocity)
	package.lobbed = lobbed
	_elf().package_thrown.emit(package, {aim = aim})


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
