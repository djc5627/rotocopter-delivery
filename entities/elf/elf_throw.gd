class_name ElfThrow
extends Node
## What the elf's Use button does with a load in its arms.
##
## lob(): throws an item, an empty box or a package straight ahead,
## free_throw_distance (big_lob_distance for a big box), where it lands loose.
## Only a package is graded there (Deliveries). A thrown item or open box
## never ages away: it lies there until someone picks it up.
##
## dump(): tips everything out of an open box. The items land loose in front,
## dump_distance ahead, and stay there, and the empty box stays in the arms.
##
## A child of the Elf (node "Throw"). The tuning of a throw (throw_angle,
## big_lob_distance, free_throw_distance) stays on the Elf and is read from
## it, and so does the package_thrown signal, which this emits through the elf
## for every throw (never for a dump).

## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3

## How far ahead (flat, in m, from the elf) dumped items land, side by side.
@export_range(0.3, 3.0, 0.05) var dump_distance := 0.95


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
	package.launch(origin, velocity)
	elf.package_thrown.emit(package, {aim = aim})


## Tips every item out of the carried open box, each to its own spot in front
## (_dump_spot), loose and upright. The box stays in the arms, empty.
func dump() -> void:
	var elf := _elf()
	var box := elf.carried_package()
	var from := box.global_position
	while box.count > 0:
		var item := box.take_out()
		elf.get_parent().add_child(item)
		var lift := elf.grab()._shape_size(item).y * 0.5 + 0.02
		var spot := _dump_spot(item)
		item.global_transform = Transform3D(Basis(Vector3.UP, elf.rotation.y), spot + Vector3.UP * lift)
		# Loose from now, so the next one's spot keeps clear of it.
		var layer := item.collision_layer
		var mask := item.collision_mask
		item.release()
		item.collision_layer = layer
		item.collision_mask = mask
		item.tip_out_from(from)


## Where (at the elf's feet height) a dumped [param item] goes: straight ahead,
## else beside that on the right or left, set_down_spacing apart; with none of
## those free, wherever setting it down would put it (ElfGrab).
func _dump_spot(item: Package) -> Vector3:
	var elf := _elf()
	var grab := elf.grab()
	var lying := elf.reach().loose_packages()
	# The turn that puts neighbours just over set_down_spacing apart.
	var turn := 2.0 * asin(minf((elf.set_down_spacing + 0.02) * 0.5 / dump_distance, 1.0))
	for angle: float in [0.0, -turn, turn]:
		var spot := elf.global_position \
				+ Vector3.FORWARD.rotated(Vector3.UP, elf.rotation.y + angle) * dump_distance
		if elf.faces(spot) and grab._is_free(spot, lying, grab._shape_size(item)):
			return spot
	return grab._free_spot(item)


func _elf() -> Elf:
	return get_parent() as Elf
