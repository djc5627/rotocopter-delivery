class_name ElfReach
extends Node
## What the elf can reach. For Use: the pest or thief it would whack, the tree
## it would chop, the firefly it would catch, what it would gather by holding (a
## harvest bin or a fishing spot), the box it would seal and, with none of
## those, the DayBell (use_target). For Grab: what it would take, off the ground, a slot
## (ItemSlots: the shelf's and the table's), an ItemBin or a net with fish in it
## (grab_target), and, holding something, what it's for (put_spot): an open box, an item on a slot, loose items on the ground
## (scoop_items), a net with fish in it or a free slot. ElfGrab acts on exactly these.
##
## Every frame it has ElfOutline outline exactly those, except a pest or thief
## (update_outline).
##
## A child of the Elf (node "Reach"). The tuning (pickup_range,
## facing_cone_degrees, whack_range, chop_range, whack_cone_degrees) stays on the
## Elf and is read from it.
##
## Picking is facing first: anything inside facing_cone_degrees ahead beats
## anything outside it, and the nearest wins within each (_reach_score). While
## the elf holds something, what's outside the cone doesn't count for Grab at
## all, so it can always turn away and set its load down. A package a pest is
## eating is never picked.
##
## Two things it remembers, so that press after press where the elf stands goes on doing
## the same (update_memory()), each until it's been out of pickup_range or out of the
## cone:
## - a package this elf put down, or an item it put on the ground, isn't for its Grab (it
##   would only take it up again);
## - a slot it took a package off isn't one to put a load on while there's another
##   package in front to stack, up to the next one it puts down.

## Added to the pick score of anything outside the facing cone, so anything in
## front always beats anything behind (see _reach_score).
const BEHIND_PENALTY := 100.0

## How far above or below the elf (m) something on the ground still counts.
const MAX_HEIGHT_APART := 1.5

## What each button was for on the last frame (it may have been freed since).
var _grab_shown: Node3D
var _use_shown: Node3D
## What this elf put down that isn't for its Grab yet (any may be freed).
var _put_down: Array[Package] = []
## The slots it took a package off, each {slots: ItemSlots, slot: int}.
var _taken_off: Array[Dictionary] = []


## The elf set [param thing] down or stood it on a slot. A package is remembered, and an item
## on the ground: one on a slot can be lifted straight back.
func remember_put_down(thing: Package) -> void:
	_taken_off.clear()
	if (thing.is_sealed() or (thing.is_item() and slots_of(thing) == null)) and not _put_down.has(thing):
		_put_down.append(thing)


## The elf took what stood on slot [param slot] of [param slots].
func remember_taken(slots: ItemSlots, slot: int) -> void:
	_taken_off.append({slots = slots, slot = slot})


## Forgets what's no longer in front and in reach (called by the elf each frame).
func update_memory() -> void:
	_put_down = _put_down.filter(func(each: Variant) -> bool:
		return is_instance_valid(each) and not each.in_arms and _is_in_front(each.global_position))
	_taken_off = _taken_off.filter(func(each: Dictionary) -> bool:
		return is_instance_valid(each.slots) and _is_in_front(each.slots.slot_position(each.slot)))


func _is_in_front(point: Vector3) -> bool:
	return _elf().faces(point) and _flat(point - _elf().global_position).length() <= _elf().pickup_range


## The package on a PackageCounter within pickup_range (flat) that the elf would
## pick, or null.
func counter_package_in_reach() -> Package:
	var elf := _elf()
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		if node is PackageCounter:
			found.append_array((node as PackageCounter).packages())
	return _best_in_reach(found, elf.pickup_range) as Package


## The ItemBin within pickup_range (flat) that the elf would pick, or null.
## Only bins that can_take() count, so an empty or switched-off one never
## wins the pick or is outlined. Harvest bins (ItemBin.harvest) never
## count: they're gathered by holding Use (gather_target), not taken by Grab.
## Nor do bins with hand_out off.
func bin_in_reach() -> ItemBin:
	return _best_in_reach(_bins_to_take_from(), _elf().pickup_range) as ItemBin


## Every bin Grab could take an item out of, near or far (see bin_in_reach).
func _bins_to_take_from() -> Array[ItemBin]:
	var found: Array[ItemBin] = []
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.hand_out and not bin.harvest and bin.can_take():
			found.append(bin)
	return found


## What an empty-handed Use would start gathering from by holding (see
## ElfGather), or null: a harvest bin (ItemBin.harvest) that can_take(),
## within pickup_range (flat), or a FishingSpot with a net to throw in or haul
## (FishingSpot.can_use, within the spot's own reach), picked like
## grab_target (in front first, then nearest). Null while carrying.
func gather_target() -> Node3D:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.harvest and bin.can_take() and _flat_distance(bin) <= elf.pickup_range:
			found.append(bin)
	for node in get_tree().get_nodes_in_group(&"fishing_spots"):
		var spot := node as FishingSpot
		if spot and spot.can_use(elf):
			found.append(spot)
	# Each kind was filtered by its own reach above.
	return _best_in_reach(found, INF)


## The FishingSpot whose big fish this elf is fighting (FishingSpot.can_fight), or null.
## Use is for it before anything else.
func fight_spot() -> FishingSpot:
	for node in get_tree().get_nodes_in_group(&"fishing_spots"):
		var spot := node as FishingSpot
		if spot and spot.can_fight(_elf()):
			return spot
	return null


## The nets Grab would pull in (FishingSpot.can_pull_in, within the spot's own reach).
func _nets_to_pull_in() -> Array[FishingSpot]:
	var found: Array[FishingSpot] = []
	for node in get_tree().get_nodes_in_group(&"fishing_spots"):
		var spot := node as FishingSpot
		if spot and spot.can_pull_in(_elf()):
			found.append(spot)
	return found


## The open box within pickup_range (flat), on the ground or a slot, that the elf
## would seal, or null: only one that makes something (Package.can_seal).
func seal_target() -> Package:
	return _best_in_reach(_open_boxes().filter(func(box: Package) -> bool: return box.can_seal()),
			_elf().pickup_range) as Package


## The open box within pickup_range (flat) whose contents make nothing, or null. An
## empty one isn't counted. Use shakes it when there's nothing else to do.
func unsealable_box_in_reach() -> Package:
	return _best_in_reach(_open_boxes().filter(func(box: Package) -> bool:
			return box.count > 0 and not box.can_seal()), _elf().pickup_range) as Package


## The DayBell an empty-handed Use would ring, or null: the nearest in use, in front
## (Elf.faces) and within pickup_range (flat). Never with a slot of a shelf or a table
## nearer than it, so an elf working there doesn't ring it by accident.
func bell_in_reach() -> DayBell:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"day_bells"):
		var bell := node as DayBell
		if bell and bell.is_in_use():
			found.append(bell)
	var best := _best_in_front(found) as DayBell
	if best == null:
		return null
	var elf_at := _elf().global_position
	for slots in _all_slots():
		for i in slots.things().size():
			if _flat(slots.slot_position(i) - elf_at).length() <= _flat_distance(best):
				return null
	return best


## Every open box on the ground or on a slot, near or far.
func _open_boxes() -> Array[Package]:
	var found := loose_packages()
	for slots in _all_slots():
		found.append_array(slots.things())
	return found.filter(func(thing: Package) -> bool: return thing != null and thing.is_open_box())


## Everything lying loose on the ground about level with the elf: in group
## "packages", landed, and not spent, on its way out or in any elf's arms (a
## carried one keeps the loose_time it had when picked up).
func loose_packages() -> Array[Package]:
	var loose: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.loose_time() >= 0.0 \
				and not package.in_arms \
				and absf(package.global_position.y - _elf().global_position.y) <= MAX_HEIGHT_APART:
			loose.append(package)
	return loose


## The shelf or table [param thing] stands on, or null.
func slots_of(thing: Package) -> ItemSlots:
	for slots in _all_slots():
		if slots.slot_of(thing) >= 0:
			return slots
	return null


## What Grab would take, or null. Empty-handed: the best (in front first, then
## nearest) thing on the ground or on a slot, or item bin, in
## pickup_range, or net with fish in it (FishingSpot.can_pull_in). Not what it just
## put down (update_memory). Holding anything: nothing.
func grab_target() -> Node3D:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var found: Array = []
	found.append_array(loose_packages())
	for slots in _all_slots():
		found.append_array(slots.things())
	found = found.filter(func(thing: Package) -> bool: return not _put_down.has(thing))
	found.append(bin_in_reach())
	# A net was filtered by its spot's own reach.
	var nets: Array = _nets_to_pull_in()
	return _best_in_reach([_best_in_reach(found, elf.pickup_range)] + nets, INF)


## What Grab would put the carried thing in or on, or take into the box in the
## arms first, to outline, or null (it would be set down): put_spot()'s target.
func put_target() -> Node3D:
	return put_spot().get("target")


## Where Grab would put the carried thing: {target: Node3D, slots: ItemSlots,
## slot: int}, or empty (it would be set down). The nearest in front (Elf.faces)
## within pickup_range (flat) of all these together:
## - for an item, an open box with room, on the ground or a slot. target is the
##   box, and slots is null for one on the ground;
## - for an open box with room, a loose item on a slot, which goes in the box
##   (ItemSlots.plate). target is the item;
## - for an open box with room, the nearest loose item on the ground, which goes in
##   with all the others that fit (scoop_items). target is the item, and slots is
##   null;
## - for an open box or a stack of items with room, a net with fish in it
##   (FishingSpot.can_pull_in). target is
##   the FishingSpot, and slots is null;
## - for a package, another one to go on top of it (Elf.can_stack), on the ground or a
##   slot, that it didn't just put down. target is that package, and slots is null for one
##   on the ground;
## - for an item, with room for one more in the arms, another on the ground that it didn't
##   just put down (every one in front that fits goes on top: items_in_front), or a bin to
##   take one from. target is the item or the ItemBin, and slots is null;
## - for anything, a free slot. target is only what marks that one
##   (ItemSlots.slot_node), never the whole shelf. Not one it just took a package off
##   while there's another to stack.
## For a package it's empty while there's a customer to hand it to (or a wrong
## one to complain) in front.
func put_spot() -> Dictionary:
	var elf := _elf()
	var carried := elf.carried_package()
	if carried == null:
		return {}
	if carried.is_sealed() and (elf.hand_over().has_target() or elf.hand_over().wrong_customer_in_reach()):
		return {}
	var spots := {}
	if carried.is_item():
		for box in loose_packages():
			if box.can_take_in(carried.item):
				spots[box] = {target = box, slots = null, slot = -1}
	for item in scoop_items():
		spots[item] = {target = item, slots = null, slot = -1}
	for spot in _nets_to_pull_in():
		spots[spot] = {target = spot, slots = null, slot = -1}
	for package in loose_packages():
		if _can_stack(package):
			spots[package] = {target = package, slots = null, slot = -1}
	if elf.can_stack_item():
		for bin in _bins_to_take_from():
			spots[bin] = {target = bin, slots = null, slot = -1}
	for slots in _all_slots():
		for package in slots.things():
			if package and package.is_sealed() and _can_stack(package):
				spots[package] = {target = package, slots = slots, slot = slots.slot_of(package)}
	# Before any free slot is in it.
	var can_go_on := carried.is_sealed() and _best_in_front(spots.keys()) is Package
	for slots in _all_slots():
		var things := slots.things()
		for i in things.size():
			var target: Node3D = null
			var thing := things[i]
			if thing == null:
				if slots.can_place(carried, i) and not (can_go_on and _was_taken_off(slots, i)):
					target = slots.slot_node(i)
			elif (carried.is_item() and thing.can_take_in(carried.item)) \
					or (thing.is_item() and carried.can_take_in(thing.item)):
				target = thing
			if target:
				spots[target] = {target = target, slots = slots, slot = i}
	return spots.get(_best_in_front(spots.keys()), {})


## True if Grab could put [param package] on top of what the elf holds.
func _can_stack(package: Package) -> bool:
	return _elf().can_stack(package) and not _put_down.has(package)


func _was_taken_off(slots: ItemSlots, slot: int) -> bool:
	return _taken_off.any(func(each: Dictionary) -> bool: return each.slots == slots and each.slot == slot)


## The loose items on the ground that one Grab lifts together, as far as they fit, nearest
## first: in front (Elf.faces), within pickup_range (flat), not being eaten and not ones the
## elf just put down.
func items_in_front() -> Array[Package]:
	var elf := _elf()
	var found := loose_packages().filter(func(each: Package) -> bool:
			return each.is_item() and not each.is_being_eaten() and not _put_down.has(each) \
					and elf.faces(each.global_position) and _flat_distance(each) <= elf.pickup_range)
	found.sort_custom(func(a: Package, b: Package) -> bool: return _flat_distance(a) < _flat_distance(b))
	return found


## The loose items on the ground that Grab could put in the open box in the arms,
## nearest first: in front (Elf.faces), within pickup_range (flat), and not being
## eaten. There may be more than the box has room for. Empty without an open box
## with room in the arms.
func scoop_items() -> Array[Package]:
	var elf := _elf()
	var box := elf.carried_package()
	var found: Array[Package] = []
	if box == null or not box.is_open_box():
		return found
	for each in loose_packages():
		if each.is_item() and box.can_take_in(each.item) and not each.is_being_eaten() \
				and elf.faces(each.global_position) and _flat_distance(each) <= elf.pickup_range:
			found.append(each)
	found.sort_custom(func(a: Package, b: Package) -> bool: return _flat_distance(a) < _flat_distance(b))
	return found


## Every shelf and table.
func _all_slots() -> Array[ItemSlots]:
	var found: Array[ItemSlots] = []
	for node in get_tree().get_nodes_in_group(&"item_slots"):
		if node is ItemSlots:
			found.append(node)
	return found


## What an empty-handed Use would act on, or null: the big fish it's fighting
## (fight_spot) or a pest or thief to whack (whack_target) before anything else. Else
## the best (in front first, then nearest) of a tree to chop (chop_target), a firefly
## to catch (catch_target), something to gather from (gather_target) and a box to
## seal (seal_target). With a tree to chop, a box of nothing but logs isn't one to seal: it's
## being filled. With none of those, in front or behind, the bell (bell_in_reach). Null while
## carrying.
func use_target() -> Node3D:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var fight := fight_spot()
	if fight:
		return fight
	var hazard := whack_target()
	if hazard:
		return hazard
	var tree := chop_target()
	var seal := seal_target()
	if tree and seal and seal.contents().all(func(item: DeliveryItem) -> bool: return not item.packable):
		seal = null
	# Each was filtered by its own reach already.
	var best := _best_in_reach([tree, catch_target(), gather_target(), seal], INF)
	return best if best else bell_in_reach()


## The pest or thief an empty-handed Use would whack: the nearest active
## Hazard (groups "pests" and "thieves") within whack_range (flat) and inside
## whack_cone_degrees around the way the elf faces. One right under the elf
## counts as in front. Null if none, and null while the elf fights the big fish
## (fight_spot): Use is then for that.
func whack_target() -> Hazard:
	var elf := _elf()
	if fight_spot():
		return null
	var found: Array[Node3D] = []
	for group: StringName in [&"pests", &"thieves"]:
		for node in get_tree().get_nodes_in_group(group):
			var hazard := node as Hazard
			if hazard and hazard.is_active():
				found.append(hazard)
	return _nearest_to_whack(found, elf.whack_range) as Hazard


## The tree an empty-handed Use would chop: the nearest ChoppableTree (group
## "choppable_trees") that is_choppable(), so not a stump, within chop_range
## (flat) and in the same cone as whack_target. Null if none, and while carrying.
func chop_target() -> ChoppableTree:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"choppable_trees"):
		var tree := node as ChoppableTree
		if tree and tree.is_choppable():
			found.append(tree)
	return _nearest_to_whack(found, elf.chop_range) as ChoppableTree


## The firefly an empty-handed Use would catch: the nearest Firefly (group "fireflies")
## that's out (is_catchable), within its own catch_range (flat) and in the same cone as
## whack_target. Null if none, and while carrying.
func catch_target() -> Firefly:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"fireflies"):
		var firefly := node as Firefly
		if firefly and firefly.is_catchable() and _flat_distance(firefly) <= firefly.catch_range:
			found.append(firefly)
	# Each was filtered by its own reach above.
	return _nearest_to_whack(found, INF) as Firefly


## The nearest of [param nodes] within [param reach] (m, flat) and inside
## whack_cone_degrees around the way the elf faces, or null.
func _nearest_to_whack(nodes: Array[Node3D], reach: float) -> Node3D:
	var elf := _elf()
	var forward := _flat(-elf.global_basis.z)
	var half_cone := deg_to_rad(elf.whack_cone_degrees) * 0.5
	var best: Node3D = null
	var best_distance := reach
	for node in nodes:
		var offset := _flat(node.global_position - elf.global_position)
		var distance := offset.length()
		if distance > best_distance:
			continue
		if distance >= 0.05 and forward.length_squared() > 0.0001 \
				and forward.normalized().angle_to(offset / distance) > half_cone:
			continue
		best = node
		best_distance = distance
	return best


## Outlines what each button is for this frame (ElfOutline): Grab's target, or
## the customer or mailbox it would hand the package to, and Use's. A pest or
## thief Use would whack is never outlined, but shown_use_target() is still it.
func update_outline() -> void:
	var elf := _elf()
	var grab := grab_target()
	if grab == null:
		grab = put_target()
	_grab_shown = grab
	_use_shown = use_target()
	var use := _use_shown if not _use_shown is Hazard else null
	elf.outline().show_on([grab, use, elf.hand_over().holds_at()])


## Forgets what the buttons were for and what it put down, and empties the outline, for
## an elf that's knocked out.
func clear_shown() -> void:
	_grab_shown = null
	_use_shown = null
	_put_down.clear()
	_taken_off.clear()
	_elf().outline().show_on([])


## What Grab was for on the last frame: what it would take (into a box in the arms
## too), or put its load in or on. Null with nothing in reach.
func shown_grab_target() -> Node3D:
	return _grab_shown if is_instance_valid(_grab_shown) else null


## What Use would have acted on on the last frame, or null.
func shown_use_target() -> Node3D:
	return _use_shown if is_instance_valid(_use_shown) else null


## The best of [param nodes] (nulls skipped) in pickup_range and in front
## (Elf.faces), or null.
func _best_in_front(nodes: Array) -> Node3D:
	var ahead: Array = []
	for node: Node3D in nodes:
		if node and _elf().faces(node.global_position):
			ahead.append(node)
	return _best_in_reach(ahead, _elf().pickup_range)


## The node among [param nodes] (nulls and freed ones skipped) within
## [param reach] (flat) with the lowest _reach_score, or null. A package a pest
## is eating is never picked.
func _best_in_reach(nodes: Array, reach: float) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for node: Variant in nodes:
		if not is_instance_valid(node) or not node is Node3D:
			continue
		if node is Package and (node as Package).is_being_eaten():
			continue
		var each := node as Node3D
		if _flat_distance(each) > reach:
			continue
		var score := _reach_score(each)
		if score < best_score:
			best = each
			best_score = score
	return best


## How the elf ranks [param node] (lower wins): its flat distance, plus
## BEHIND_PENALTY when it's outside facing_cone_degrees around the way the elf
## faces. Something right under the elf counts as in front.
func _reach_score(node: Node3D) -> float:
	var elf := _elf()
	var offset := _flat(node.global_position - elf.global_position)
	var distance := offset.length()
	var forward := _flat(-elf.global_basis.z)
	if distance < 0.05 or forward.length_squared() < 0.0001:
		return distance
	var angle := forward.normalized().angle_to(offset / distance)
	if angle > deg_to_rad(elf.facing_cone_degrees) * 0.5:
		return distance + BEHIND_PENALTY
	return distance


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - _elf().global_position).length()


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
