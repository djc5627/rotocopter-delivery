class_name ElfThrow
extends Node
## What the elf's Use button does with a load in its arms.
##
## lob(): throws whatever it is straight ahead, free_throw_distance
## (big_lob_distance for a big box), where it lands loose. An open box lands
## upright with what's in it. Only a package is graded there (Deliveries). An item
## goes into an open box it fits that it passes or lands close to
## (Package.box_pull_range). A
## thrown item or open box never ages away: it lies there until someone picks it
## up.
##
## A child of the Elf (node "Throw"). The tuning (throw_angle,
## big_lob_distance, free_throw_distance) stays on the Elf and is read from
## it, and so does the package_thrown signal, which this emits through the elf
## for every throw.

## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3


## Throws what the elf carries so it lands free_throw_distance ahead of the
## elf on flat ground (big_lob_distance for a big box), with no carried
## velocity, where it lies loose.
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
	package.launch(origin, velocity)
	elf.package_thrown.emit(package, {aim = aim})


func _elf() -> Elf:
	return get_parent() as Elf
