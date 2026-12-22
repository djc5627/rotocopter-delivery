class_name ElfReach
extends Node
## What the elf can reach. For Use: the pest or thief it would whack, the tree
## it would chop, what it would gather by holding (a harvest bin or a fishing
## spot) and the PackingTable with a log or box to work on (use_target). For
## Grab: what it would take, off the ground, a PackageCounter, a PackingTable or
## an ItemBin (grab_target), and what it would put its load in or on
## (put_target). ElfGrab acts on exactly these. Also the gathered package it
## would walk into its bag.
##
## Draws two markers in the elf's colour: a cone over what Grab is for
## (target_marker_target) and a small diamond over what Use would act on
## (use_marker_target), side by side when both are over one thing.
##
## A child of the Elf (node "Reach"). The tuning (pickup_range,
## facing_cone_degrees, walk_pickup_range, walk_pickup_delay, the
## target_marker_* heights, marker_side_gap, whack_range, whack_cone_degrees)
## stays on the Elf and is read from it.
##
## Picking is facing first: anything inside facing_cone_degrees ahead beats
## anything outside it, and the nearest wins within each (_reach_score). While
## the elf holds something, what's outside the cone doesn't count for Grab at
## all, so it can always turn away and set its load down. A package a pest is
## eating is never picked.

## Added to the pick score of anything outside the facing cone, so anything in
## front always beats anything behind (see _reach_score).
const BEHIND_PENALTY := 100.0

## How far above or below the elf (m) something on the ground still counts.
const MAX_HEIGHT_APART := 1.5

var _target_marker: MeshInstance3D
var _use_marker: MeshInstance3D
## What each marker was last put over (it may have been freed since).
var _target_marked: Node3D
var _use_marked: Node3D


func _ready() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 0.0
	cone.height = 0.28
	cone.radial_segments = 12
	_target_marker = _make_marker(&"TargetMarker", cone)
	# A sphere this coarse is an octahedron.
	var diamond := SphereMesh.new()
	diamond.radius = 0.11
	diamond.height = 0.3
	diamond.radial_segments = 4
	diamond.rings = 1
	_use_marker = _make_marker(&"UseMarker", diamond)


## The box on a PackageCounter within pickup_range (flat) that the elf would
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
## wins the pick or shows the marker. Harvest bins (ItemBin.harvest) never
## count: they're gathered by holding Use (gather_target), not taken by Grab.
func bin_in_reach() -> ItemBin:
	var elf := _elf()
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and not bin.harvest and bin.can_take():
			found.append(bin)
	return _best_in_reach(found, elf.pickup_range) as ItemBin


## What an empty-handed Use would start gathering from by holding (see
## ElfGather), or null: a harvest bin (ItemBin.harvest) that can_take(),
## within pickup_range (flat), or a free FishingSpot the elf could cast at
## (FishingSpot.can_cast, within the spot's own reach), picked like
## grab_target (in front first, then nearest). Null while carrying or with no
## free bag slot. While the elf is fishing, it's always the elf's own spot, so
## Use reels in (ElfGather.start).
func gather_target() -> Node3D:
	var elf := _elf()
	var own_spot: FishingSpot = elf.gather().fishing_spot() if elf.gather() else null
	if own_spot:
		return own_spot
	if elf.is_carrying() or not elf.bag().has_room():
		return null
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.harvest and bin.can_take() and _flat_distance(bin) <= elf.pickup_range:
			found.append(bin)
	for node in get_tree().get_nodes_in_group(&"fishing_spots"):
		var spot := node as FishingSpot
		if spot and spot.can_cast(elf):
			found.append(spot)
	# Each kind was filtered by its own reach above.
	return _best_in_reach(found, INF)


## The PackingTable within pickup_range (flat) that the elf would work at: one
## with something to work on (PackingTable.has_work). Or null.
func work_table_in_reach() -> PackingTable:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"packing_tables"):
		if node is PackingTable and (node as PackingTable).has_work():
			found.append(node)
	return _best_in_reach(found, _elf().pickup_range) as PackingTable


## The PackingTable in front of a loaded elf, in reach, that what it holds
## matters to (PackingTable.offer isn't NONE), or null.
func table_in_front() -> PackingTable:
	var carried := _elf().carried_package()
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"packing_tables"):
		var table := node as PackingTable
		if table and table.offer(carried) != PackingTable.Offer.NONE:
			found.append(table)
	return _best_in_front(found) as PackingTable


## The PackingTable [param package] stands on, or null.
func table_of(package: Package) -> PackingTable:
	for node in get_tree().get_nodes_in_group(&"packing_tables"):
		var table := node as PackingTable
		if table and package and table.current() == package:
			return table
	return null


## Everything lying loose on the ground about level with the elf: in group
## "packages", landed, and not spent, on its way out or in any elf's arms (a
## carried one keeps the loose_time it had when picked up, so it's skipped by
## name).
func loose_packages() -> Array[Package]:
	var carried: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var other := node as Elf
		if other and other.is_carrying():
			carried.append(other.carried_package())
	var loose: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.loose_time() >= 0.0 \
				and not carried.has(package) \
				and absf(package.global_position.y - _elf().global_position.y) <= MAX_HEIGHT_APART:
			loose.append(package)
	return loose


## The PackageCounter [param package] stands on, or null.
func counter_of(package: Package) -> PackageCounter:
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter and package and counter.packages().has(package):
			return counter
	return null


## True while [param package] is there for an empty-handed Grab: within
## pickup_range (flat), on a counter or a table or lying loose, not being eaten,
## and not a gathered one (Package.gathered: those go in the bag by walking over
## them).
func can_grab(package: Package) -> bool:
	return (_grabbable().has(package) or table_of(package) != null) \
			and _best_in_reach([package], _elf().pickup_range) != null


## What Grab would take, or null. Empty-handed: the best (in front first, then
## nearest) thing on the ground, a counter or a table, or item bin, in
## pickup_range. Holding an open box: the loose item in front it would scoop up,
## one that fits (Package.can_take_in), but not with a table_in_front. Holding
## anything else: nothing.
func grab_target() -> Node3D:
	var elf := _elf()
	var carried := elf.carried_package()
	var found: Array = []
	if carried == null:
		found.append_array(_grabbable())
		for node in get_tree().get_nodes_in_group(&"packing_tables"):
			if node is PackingTable:
				found.append((node as PackingTable).current())
		found.append(bin_in_reach())
		return _best_in_reach(found, elf.pickup_range)
	if not carried.is_open_box() or table_in_front():
		return null
	for each in _grabbable():
		if each.is_item() and carried.can_take_in(each.item):
			found.append(each)
	return _best_in_front(found)


## What Grab would put the carried thing in or on, only counting what's in
## front, or null (it would be set down). An item: an open box it fits, on the
## ground or a counter, or the table_in_front. An open box: that table before
## anything else. An open box or a package: the PackageCounter with the slot
## from counter_slot_in_reach, but not while there's an item to scoop, or a
## customer to hand the package to (or a wrong one to complain) in front. A
## table that wouldn't take it is never the target (see refusing_table).
func put_target() -> Node3D:
	var elf := _elf()
	var carried := elf.carried_package()
	if carried == null:
		return null
	var table := table_in_front()
	var taken := table != null and _takes(table, carried)
	if carried.is_item():
		var found: Array = [table if taken else null]
		for each in _grabbable():
			if each.can_take_in(carried.item):
				found.append(each)
		return _best_in_front(found)
	if table:
		return table if taken else null
	var slot := counter_slot_in_reach()
	if slot.is_empty() or grab_target():
		return null
	if carried.is_sealed() and (elf.hand_over().has_target() or elf.hand_over().wrong_customer_in_reach()):
		return null
	return slot.counter


## The table_in_front if it won't take what the elf holds, so Grab leaves that
## in its hands (PackingTable.Offer.NEEDS_BOX or KEEP), or null. A box in front
## that an item fits comes first.
func refusing_table() -> PackingTable:
	var table := table_in_front()
	if table == null or _takes(table, _elf().carried_package()) or put_target():
		return null
	return table


## True if [param table] would take [param carried], or one item out of it.
func _takes(table: PackingTable, carried: Package) -> bool:
	return table.offer(carried) in [PackingTable.Offer.PLACE, PackingTable.Offer.PLACE_ONE,
			PackingTable.Offer.PUT_IN]


## The free counter slot in front nearest the elf, within pickup_range (flat):
## {counter: PackageCounter, slot: int}, or empty.
func counter_slot_in_reach() -> Dictionary:
	var elf := _elf()
	var best := {}
	var best_distance := elf.pickup_range
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter == null:
			continue
		for i in counter.free_slots():
			var at := counter.slot_position(i)
			var distance := _flat(at - elf.global_position).length()
			if distance <= best_distance and elf.faces(at):
				best = {counter = counter, slot = i}
				best_distance = distance
	return best


## Everything on the ground and the counters a Grab could go for, near or far.
func _grabbable() -> Array[Package]:
	var found: Array[Package] = []
	for package in loose_packages():
		if not package.gathered:
			found.append(package)
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		if node is PackageCounter:
			for package in (node as PackageCounter).packages():
				if package:
					found.append(package)
	return found


## What an empty-handed Use would whack, chop, gather from or work at (see
## whack_target, chop_target, gather_target and work_table_in_reach, in that
## order). Null while carrying, or with nothing in reach.
func use_target() -> Node3D:
	if _elf().is_carrying():
		return null
	var hazard := whack_target()
	if hazard:
		return hazard
	var tree := chop_target()
	if tree:
		return tree
	var gather := gather_target()
	if gather:
		return gather
	return work_table_in_reach()


## The pest or thief an empty-handed Use would whack: the nearest active
## Hazard (groups "pests" and "thieves") within whack_range (flat) and inside
## whack_cone_degrees around the way the elf faces. One right under the elf
## counts as in front. Null if none, and null while the elf is fishing
## (ElfGather.fishing_spot): Use then goes to the fishing.
func whack_target() -> Hazard:
	var elf := _elf()
	if elf.gather() and elf.gather().fishing_spot():
		return null
	var found: Array[Node3D] = []
	for group: StringName in [&"pests", &"thieves"]:
		for node in get_tree().get_nodes_in_group(group):
			var hazard := node as Hazard
			if hazard and hazard.is_active():
				found.append(hazard)
	return _nearest_to_whack(found) as Hazard


## The tree an empty-handed Use would chop: the nearest ChoppableTree (group
## "choppable_trees") that is_choppable(), so not a stump, in the same reach
## and cone as whack_target. Null if none, while carrying, and while fishing.
func chop_target() -> ChoppableTree:
	var elf := _elf()
	if elf.is_carrying() or (elf.gather() and elf.gather().fishing_spot()):
		return null
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"choppable_trees"):
		var tree := node as ChoppableTree
		if tree and tree.is_choppable():
			found.append(tree)
	return _nearest_to_whack(found) as ChoppableTree


## The nearest of [param nodes] within whack_range (flat) and inside
## whack_cone_degrees around the way the elf faces, or null.
func _nearest_to_whack(nodes: Array[Node3D]) -> Node3D:
	var elf := _elf()
	var forward := _flat(-elf.global_basis.z)
	var half_cone := deg_to_rad(elf.whack_cone_degrees) * 0.5
	var best: Node3D = null
	var best_distance := elf.whack_range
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


## The nearest gathered package (Package.gathered) within walk_pickup_range
## (flat) that has lain for walk_pickup_delay, or null: walking over it puts
## its item in the bag.
func gathered_package_in_reach() -> Package:
	var elf := _elf()
	var best: Package = null
	var best_distance := elf.walk_pickup_range
	for package in loose_packages():
		if not package.gathered or package.is_being_eaten() or package.loose_time() < elf.walk_pickup_delay:
			continue
		var distance := _flat_distance(package)
		if distance <= best_distance:
			best = package
			best_distance = distance
	return best


## Puts both markers over this frame's targets, or hides them.
func update_markers() -> void:
	# A press waiting at a box is for that box, whatever is nearer now.
	var grab: Node3D = _elf().grab().pressed_box()
	if grab == null:
		grab = grab_target()
	if grab == null:
		grab = put_target()
	_place_markers(grab, use_target())


## Puts the cone over [param grab] and the diamond over [param use], bobbing,
## and hides one with no target. Over the same thing, or a table and what's on
## it, they stand side by side, as the camera sees it.
func _place_markers(grab: Node3D, use: Node3D) -> void:
	_target_marked = grab
	_use_marked = use
	_target_marker.visible = grab != null
	_use_marker.visible = use != null
	var aside := Vector3.ZERO
	if grab and (grab == use or (use is PackingTable and table_of(grab as Package) == use)):
		var camera := get_viewport().get_camera_3d()
		var right := _flat(camera.global_basis.x).normalized() if camera else Vector3.RIGHT
		aside = right * _elf().marker_side_gap * 0.5
	var bob := Vector3.UP * sin(Time.get_ticks_msec() * 0.006) * 0.06
	if grab:
		_target_marker.global_position = _marker_point(grab) - aside + bob
	if use:
		_use_marker.global_position = _marker_point(use) + aside + bob


## Where a marker over [param target] floats. Over a counter it's over the slot
## the carried box would go on, and over what's on a table it's as high as over
## the table.
func _marker_point(target: Node3D) -> Vector3:
	var elf := _elf()
	var height := elf.target_marker_height
	if target is Package:
		var table := table_of(target as Package)
		if table:
			return table.global_position + Vector3.UP * elf.target_marker_table_height
		height = elf.target_marker_package_height
	elif target is PackingTable:
		height = elf.target_marker_table_height
	elif target is ChoppableTree:
		height = elf.target_marker_tree_height
	elif target is PackageCounter:
		var slot := counter_slot_in_reach()
		if not slot.is_empty():
			return (target as PackageCounter).slot_position(slot.slot) \
					+ Vector3.UP * elf.target_marker_package_height
	return target.global_position + Vector3.UP * height


## The node the cone is over now (what Grab would take, or put its load in or
## on), or null if hidden.
func target_marker_target() -> Node3D:
	return _target_marked if is_instance_valid(_target_marked) else null


## The node the diamond is over now (what Use would act on), or null if hidden.
func use_marker_target() -> Node3D:
	return _use_marked if is_instance_valid(_use_marked) else null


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


## A marker of [param mesh] in the elf's colour, top_level, hidden until it has
## a target.
func _make_marker(marker_name: StringName, mesh: Mesh) -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	marker.name = marker_name
	marker.mesh = mesh
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.top_level = true
	marker.visible = false
	var material := StandardMaterial3D.new()
	material.albedo_color = _elf().color
	material.roughness = 0.8
	marker.material_override = material
	add_child(marker)
	return marker


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - _elf().global_position).length()


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
