class_name ElfReach
extends Node
## What the elf can reach. For Use: the pest or thief it would whack, the tree
## it would chop, what it would gather by holding (a harvest bin or a fishing
## spot) and the PackingTable with an item to pack (use_target). For Grab: the
## PackageCounter box or ItemBin it would take from (grab_target), and the
## empty table a carried unpacked item would go on (put_target). Also the loose
## package it walks up (into its hands, or a gathered one into its bag). Draws
## the target marker over one of them (marker_target).
##
## A child of the Elf (node "Reach"). The tuning (pickup_range,
## facing_cone_degrees, walk_pickup_range, walk_pickup_delay and the
## target_marker_* heights, whack_range, whack_cone_degrees) stays on the
## Elf and is read from it.
##
## Picking is facing first: anything inside facing_cone_degrees ahead beats
## anything outside it, and the nearest wins within each (_reach_score). A
## package a pest is eating is never picked.

## Added to the pick score of anything outside the facing cone, so anything in
## front always beats anything behind (see _reach_score).
const BEHIND_PENALTY := 100.0

var _target_marker: MeshInstance3D
## The item the elf just set down: not walked back up until the elf has
## been out of walk_pickup_range of it once.
var _set_down: Package


func _ready() -> void:
	_make_target_marker()


## Remembers [param package] as just set down, so loose_package_in_reach()
## skips it until the elf has stepped out of walk_pickup_range of it once.
func note_set_down(package: Package) -> void:
	_set_down = package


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


## The PackingTable within pickup_range (flat) that the elf would pick: with
## [param with_item], one with an item on it; without, an empty one. Or null.
## Never an empty one while the elf carries an item that isn't packable
## (DeliveryItem.packable, a log): it can't go on.
func table_in_reach(with_item: bool) -> PackingTable:
	var elf := _elf()
	var carried := elf.carried_package()
	if not with_item and carried and carried.item and not carried.item.packable:
		return null
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"packing_tables"):
		if node is PackingTable and (node as PackingTable).is_empty() != with_item:
			found.append(node)
	return _best_in_reach(found, elf.pickup_range) as PackingTable


## What an empty-handed Grab would take: a box on a counter or an item bin.
## The one with the lowest _reach_score in pickup_range: in front first, then
## nearest. Null if none, and while carrying.
func grab_target() -> Node3D:
	if _elf().is_carrying():
		return null
	return _best_in_reach([counter_package_in_reach(), bin_in_reach()], _elf().pickup_range)


## The empty table Grab would put the carried unpacked item on, or null (see
## table_in_reach). Null while empty-handed or carrying a packed box.
func put_target() -> PackingTable:
	return table_in_reach(false) if _elf().is_carrying_unpacked() else null


## What an empty-handed Use would whack, chop, gather from or pack at (see
## whack_target, chop_target, gather_target and table_in_reach, in that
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
	return table_in_reach(true)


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


## What the target marker floats over: the use_target, else the grab_target,
## else the put_target. Null with none of them.
func marker_target() -> Node3D:
	var target := use_target()
	if target:
		return target
	target = grab_target()
	return target if target else put_target()


## The nearest loose package within walk_pickup_range (flat, and not far
## above or below), or null. A package in any elf's arms isn't loose: it
## keeps the loose_time it had when picked up, so it's skipped by name. Only
## packages whose Package.gathered is [param gathered] count: gathered ones go
## to the bag, every other one to the hands, so neither path takes the other's.
func loose_package_in_reach(gathered := false) -> Package:
	var elf := _elf()
	var best: Package = null
	var best_distance := elf.walk_pickup_range
	var carried := []
	for node in get_tree().get_nodes_in_group(&"players"):
		var other := node as Elf
		if other and other.is_carrying():
			carried.append(other.carried_package())
	if not is_instance_valid(_set_down) or _flat_distance(_set_down) > elf.walk_pickup_range:
		_set_down = null
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.gathered != gathered or package.is_queued_for_deletion() \
				or package.loose_time() < elf.walk_pickup_delay or carried.has(package) \
				or package.is_being_eaten():
			continue
		if package == _set_down:
			continue
		var offset := package.global_position - elf.global_position
		if absf(offset.y) > 1.5:
			continue
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = package
			best_distance = distance
	return best


## Puts the target marker over this frame's marker_target, bobbing, or hides it.
func update_target_marker() -> void:
	var elf := _elf()
	var target := marker_target()
	_target_marker.visible = target != null
	if target == null:
		return
	var height := elf.target_marker_height
	if target is Package:
		height = elf.target_marker_package_height
	elif target is PackingTable:
		height = elf.target_marker_table_height
	elif target is ChoppableTree:
		height = elf.target_marker_tree_height
	var bob := sin(Time.get_ticks_msec() * 0.006) * 0.06
	_target_marker.global_transform = Transform3D(Basis.IDENTITY,
			target.global_position + Vector3.UP * (height + bob))


## The node the target marker is over now, or null if hidden.
func target_marker_target() -> Node3D:
	return marker_target() if _target_marker and _target_marker.visible else null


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


## The marker over the marker_target: a small downward cone in the elf's
## colour, top_level, hidden until there's a target.
func _make_target_marker() -> void:
	_target_marker = MeshInstance3D.new()
	_target_marker.name = "TargetMarker"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 0.0
	cone.height = 0.28
	cone.radial_segments = 12
	_target_marker.mesh = cone
	_target_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker.top_level = true
	_target_marker.visible = false
	var material := StandardMaterial3D.new()
	material.albedo_color = _elf().color
	material.roughness = 0.8
	_target_marker.material_override = material
	add_child(_target_marker)


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - _elf().global_position).length()


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
