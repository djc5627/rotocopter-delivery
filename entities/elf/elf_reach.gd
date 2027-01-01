class_name ElfReach
extends Node
## What the elf can reach. For Use: the pest or thief it would whack, the tree
## it would chop, the firefly it would catch, what it would gather by holding (a
## harvest bin or a fishing spot), the pile it would box up and, with none of
## those, the DayBell, then the CopterHorn (use_target). For Grab: what it would take, off the ground, a slot
## (ItemSlots: the shelf's and the table's), an ItemBin or a net with fish in it
## (grab_target), and, holding something, what it's for (put_spot): more to stack on it, bins
## to put a pile back in, a pile to put an item on or a free slot. ElfGrab acts on exactly
## these.
##
## Every frame it has ElfOutline outline exactly those, except a pest or thief, and nothing
## while the elf aims or boxes up its load (update_outline).
##
## A child of the Elf (node "Reach"). The tuning (pickup_range,
## facing_cone_degrees, whack_range, chop_range, whack_cone_degrees) stays on the
## Elf and is read from it.
##
## Picking is facing first: anything inside facing_cone_degrees ahead beats
## anything outside it, and the nearest wins within each (_reach_score). That's so with
## something in the arms too, for what Grab would take on top of it. Putting things
## somewhere only counts inside the cone, so the elf can always turn away and set its load
## down. A package a pest is eating is never picked.
##
## It remembers each slot it took a package off, until that has been out of pickup_range or
## out of the cone, or the elf puts something down (update_memory()): while there's another
## package in front to stack, such a slot isn't one to put the load on. So press after press
## at the shelf goes on lifting packages.

## Added to the pick score of anything outside the facing cone, so anything in
## front always beats anything behind (see _reach_score).
const BEHIND_PENALTY := 100.0

## How far above or below the elf (m) something on the ground still counts.
const MAX_HEIGHT_APART := 1.5

## What each button was for on the last frame (it may have been freed since).
var _grab_shown: Node3D
var _use_shown: Node3D
## The slots it took a package off, each {slots: ItemSlots, slot: int}.
var _taken_off: Array[Dictionary] = []


## The elf put something down.
func forget_taken() -> void:
	_taken_off.clear()


## The elf took the package that stood on slot [param slot] of [param slots].
func remember_taken(slots: ItemSlots, slot: int) -> void:
	_taken_off.append({slots = slots, slot = slot})


## Forgets what's no longer in front and in reach (called by the elf each frame).
func update_memory() -> void:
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


## The bins Grab puts everything in the arms back in, each thing in its own: every open one,
## empty ones too, while the elf holds something it lifted off a slot and there's a bin for
## something it holds. Else none.
func _bins_to_put_back_in() -> Array[ItemBin]:
	var held := _elf().carried_packages()
	var none: Array[ItemBin] = []
	var office := deposit_zone()
	if office == null or not held.any(func(each: Package) -> bool:
			return each.is_item() and each.came_from == Package.From.SLOT):
		return none
	return office.open_bins() if held.any(func(each: Package) -> bool:
			return each.is_item() and office.bin_for(each.item) != null) else none


## What puts things in the post office's bins, or null without one.
func deposit_zone() -> DepositZone:
	return get_tree().get_first_node_in_group(&"depositors") as DepositZone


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


## The pile on a slot within pickup_range (flat) that the elf would box up, or null: only one
## that makes something (Package.can_seal), where piles are boxed up (ItemSlots.packs).
func seal_target() -> Package:
	return _best_in_reach(_piles().filter(_can_box_up), _elf().pickup_range) as Package


## The pile within pickup_range (flat) that can't be boxed up, as it makes nothing or stands on
## a shelf, or null. Use shakes it when there's nothing else to do.
func useless_pile_in_reach() -> Package:
	return _best_in_reach(_piles().filter(func(pile: Package) -> bool: return not _can_box_up(pile)),
			_elf().pickup_range) as Package


func _can_box_up(pile: Package) -> bool:
	return pile.can_seal() and slots_of(pile).packs()


## The DayBell Use would ring, or null: the nearest in use, in front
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


## The CopterHorn Use would honk, or null: the nearest in use, within its horn_range of the
## copter, whichever side the elf is on and way it faces. A player won't know where on the
## copter the horn is.
func horn_in_reach() -> CopterHorn:
	var at := _elf().global_position
	var best: CopterHorn = null
	for node in get_tree().get_nodes_in_group(CopterHorn.GROUP):
		var horn := node as CopterHorn
		if horn and horn.is_in_use() and horn.distance_to(at) <= horn.horn_range \
				and (best == null or horn.distance_to(at) < best.distance_to(at)):
			best = horn
	return best


## Every pile on a slot, near or far.
func _piles() -> Array[Package]:
	var found: Array[Package] = []
	for slots in _all_slots():
		found.append_array(slots.things())
	return found.filter(func(thing: Package) -> bool: return thing != null and thing.is_pile())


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
## pickup_range, or net with fish in it (FishingSpot.can_pull_in). Holding anything: nothing.
func grab_target() -> Node3D:
	var elf := _elf()
	if elf.is_carrying():
		return null
	var found: Array = []
	found.append_array(loose_packages())
	for slots in _all_slots():
		found.append_array(slots.things())
	found.append(bin_in_reach())
	# A net was filtered by its spot's own reach.
	var nets: Array = _nets_to_pull_in()
	return _best_in_reach([_best_in_reach(found, elf.pickup_range)] + nets, INF)


## What Grab would put the carried thing in or on, or take on top of it,
## to outline, or null (it would be set down): put_spot()'s target.
func put_target() -> Node3D:
	return put_spot().get("target")


## What Grab does with something in the arms: {target: Node3D, take: true} to take target on
## top, {target, slots: ItemSlots, slot: int} to put it all on slots from that slot on,
## {target, put_back: true} to put it all back in the bins, or empty (it's set down). The best
## (in front first, then nearest) in pickup_range (flat) of all these together. To take, in
## front or not:
## - for a package, another one that fits on top (Elf.can_stack), on the ground or a slot;
## - for an item, with room for one more in the arms, another on the ground, a bin to
##   take one from, or a net with fish in it (FishingSpot.can_pull_in).
## To put it, only in front (Elf.faces):
## - for items of which any was lifted off a slot, any open bin instead, also with no room or an
##   empty one: they all go back (_bins_to_put_back_in);
## - for items, a free slot, or a pile one of them can go on (ItemSlots.can_share); for a
##   package, a free slot. target is the pile, or only what marks that one slot
##   (ItemSlots.slot_node), never the whole shelf. For a package not one it just took a package
##   off while there's another in front to stack.
## For a package it's empty while there's a customer to hand it to or a crate to put it in (or
## a wrong one to complain) in front.
func put_spot() -> Dictionary:
	var elf := _elf()
	var carried := elf.carried_package()
	if carried == null:
		return {}
	if carried.is_sealed() and (elf.hand_over().has_target() or elf.hand_over().wrong_customer_in_reach() \
			or elf.hand_over().wrong_crate_in_reach()):
		return {}
	var spots := {}
	for package in loose_packages():
		if elf.can_stack(package):
			spots[package] = {target = package, take = true}
	var back := _bins_to_put_back_in()
	if back.is_empty() and elf.can_stack_item():
		for bin in _bins_to_take_from():
			spots[bin] = {target = bin, take = true}
	for slots in _all_slots():
		for package in slots.things():
			if package and package.is_sealed() and elf.can_stack(package):
				spots[package] = {target = package, take = true}
	# Before anywhere to put it is in it.
	var can_go_on := carried.is_sealed() and _best_in_front(spots.keys()) != null
	for bin in back:
		if elf.faces(bin.global_position):
			spots[bin] = {target = bin, put_back = true}
	for slots in _all_slots():
		var things := slots.things()
		for i in things.size():
			var goes := elf.carried_packages().any(slots.can_share.bind(i)) if carried.is_item() else \
					slots.can_place(carried, i) and not (can_go_on and _was_taken_off(slots, i))
			var target: Node3D = things[i] if things[i] else slots.slot_node(i)
			if goes and target and elf.faces(target.global_position):
				spots[target] = {target = target, slots = slots, slot = i}
	# A net was filtered by its spot's own reach.
	var nets: Array = _nets_to_pull_in()
	for net: FishingSpot in nets:
		spots[net] = {target = net, take = true}
	return spots.get(_best_in_reach([_best_in_reach(spots.keys().filter(func(each: Node3D) -> bool:
			return not each is FishingSpot), elf.pickup_range)] + nets, INF), {})


func _was_taken_off(slots: ItemSlots, slot: int) -> bool:
	return _taken_off.any(func(each: Dictionary) -> bool: return each.slots == slots and each.slot == slot)


## The loose items ([param items]) or packages on the ground that one Grab lifts together, as
## far as they fit: every one within pickup_range (flat), whichever way the elf faces, that
## isn't being eaten, in the order Grab would pick them (_reach_score).
func loose_in_reach(items: bool) -> Array[Package]:
	var elf := _elf()
	var found := loose_packages().filter(func(each: Package) -> bool:
			return each.is_item() == items and not each.is_being_eaten() \
					and _flat_distance(each) <= elf.pickup_range)
	found.sort_custom(func(a: Package, b: Package) -> bool: return _reach_score(a) < _reach_score(b))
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
## to catch (catch_target), something to gather from (gather_target) and a pile to box
## up (seal_target). With none of those, in front or behind, the bell (bell_in_reach), and then
## the copter's horn (horn_in_reach). While
## carrying only what full hands can do (_full_handed_target), or null: Use then throws.
func use_target() -> Node3D:
	var elf := _elf()
	if elf.is_carrying():
		return _full_handed_target()
	var fight := fight_spot()
	if fight:
		return fight
	var hazard := whack_target()
	if hazard:
		return hazard
	# Each was filtered by its own reach already.
	var best := _best_in_reach([chop_target(), catch_target(), gather_target(), seal_target()], INF)
	if best:
		return best
	var bell := bell_in_reach()
	return bell if bell else horn_in_reach()


## What Use does in front of the elf with something in its arms, instead of throwing it: a pile
## to box up, else the bell while it can be rung, else the copter's horn while it's ready, with
## the side of the copter nearest the elf in front of it. Null for none.
func _full_handed_target() -> Node3D:
	var pile := seal_target()
	if pile and _elf().faces(pile.global_position):
		return pile
	var bell := bell_in_reach()
	if bell and bell.can_ring():
		return bell
	var horn := horn_in_reach()
	return horn if horn and horn.can_honk() and _elf().faces(horn.nearest_point(_elf().global_position)) else null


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
## the customers, crate or mailbox it would hand packages to, and Use's. A pest or
## thief Use would whack is never outlined, but shown_use_target() is still it. While the elf
## aims (ElfLob) or boxes up what's in its arms (ElfPack) neither button is for any of it, and
## nothing is.
func update_outline() -> void:
	var elf := _elf()
	if elf.lob().is_aiming() or elf.pack().is_packing_load():
		# Not clear_shown(): it still knows what it took.
		_grab_shown = null
		_use_shown = null
		elf.outline().show_on([])
		return
	var grab := grab_target()
	if grab == null:
		grab = put_target()
	_grab_shown = grab
	_use_shown = use_target()
	var use := _use_shown if not _use_shown is Hazard else null
	if use is CopterHorn:
		# The horn itself is the copter's.
		use = (use as CopterHorn).model()
	var shown: Array[Node3D] = [grab, use]
	shown.append_array(elf.hand_over().receivers())
	elf.outline().show_on(shown)


## Forgets what the buttons were for and what it took, and empties the outline, for
## an elf that's knocked out.
func clear_shown() -> void:
	_grab_shown = null
	_use_shown = null
	_taken_off.clear()
	_elf().outline().show_on([])


## What Grab was for on the last frame: what it would take (on top of what it holds
## too), or put its load in or on. Null with nothing in reach, and for a hand-over: that's
## ElfHandOver.holds_at().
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
