class_name RollHome
extends Node
## What the copter part "Finds roll home" does: every loose item that has lain outside the
## post office for roll_after seconds rolls to its own bin in a straight line, at roll_speed,
## however it got there. RunBoosts has one of these while the run has the part.
##
## The DepositZone counts it, as anything else lying in its zone: as it comes in over the edge
## of that, so before it gets to the shelf or the bins. What has no open bin stays where it is,
## and so do boxes, and whatever is carried, flying, spent or being eaten.
##
## It hops over whatever is in the way: creeks, ponds, homes, trees, the copter, crates, other
## things lying there, customers and elves. Its speed over the ground stays the same. It looks
## LOOK_AHEAD, works out the tops of what's there (_tops) and takes an arc just high enough to
## clear them (_plan), to the first open ground behind. Things close behind each other are one
## hop. It looks again just before it lands. Beetles and the raider it rolls past: they move on.
##
## Package.roll() moves and turns it, so anyone who takes it ends the roll by that alone. If it's
## put down again it starts over. Several for one bin that start close together set off one after
## the other, ROOM_BETWEEN apart.
##
## Once the day is over nothing sets off any more, and those on their way stop, one that's
## hopping where it lands.

## Seconds an item lies still before it sets off.
@export_range(0.0, 30.0, 0.1) var roll_after := 1.0
## How fast it goes over the ground, in m/s.
@export_range(0.1, 10.0, 0.1) var roll_speed := 1.6
## The least a hop rises, as a share of how far it goes.
@export_range(0.0, 1.0, 0.01) var hop_rise := 0.3
## How far over what's in the way it stays, in m.
@export_range(0.0, 1.0, 0.01) var hop_clearance := 0.3

## What it hops over: the world, packages, characters, players and fences.
const SOLID_LAYERS := 1 | 2 | 16 | 64 | 128
## Half as wide, and half as long, as what's rolling, in m.
const HALF_WIDTH := 0.28
## How far ahead it looks, in m, and how often (every so many m).
const LOOK_AHEAD := 1.7
const LOOK_EVERY := 0.15
## How high up the tops are looked for from, and how close together, in m. Lower than
## GROUND is the ground.
const SKY := 8.0
const TOP_STEP := 0.1
const GROUND := 0.04
## How far before and behind something it takes off and lands: BESIDE, and BESIDE_TALL more for
## every m that's high, but no more than BESIDE_MOST (m).
const BESIDE := 0.3
const BESIDE_TALL := 0.3
const BESIDE_MOST := 0.85
## Open ground shorter than this (m) between two things isn't worth landing on.
const LANDING_ROOM := 0.5
## How far before it lands it looks whether it still can, in m.
const LAST_LOOK := 0.45
## The arcs to choose from, a parabola first, then ever steeper at the ends. It takes the first
## that needn't go higher than TOO_HIGH times what's in the way and TOO_HIGH_OVER (m) more.
const ARCS: Array[float] = [2.0, 3.0, 4.0, 6.0, 9.0, 14.0, 24.0]
const TOO_HIGH := 1.25
const TOO_HIGH_OVER := 0.5
## How wide a tree's crown is and where it starts, in m: its body is only the trunk.
const CROWN_RADIUS := 0.8
const CROWN_FROM := 0.8
const TRUNK_RADIUS := 0.35
## The copter's mast and how wide the propeller on it is, at size 1, in m: its body only
## reaches to the seats.
const MAST_RADIUS := 0.1
const PROPELLER_RADIUS := 0.8
const MAST_TOP := 2.75
## The part set out on a crate, in m: the crate's body is only the tray.
const PART_RADIUS := 0.85
const PART_TOP := 1.7
## Two that start within CLOSE (m) of each other set off this far apart, in m.
const ROOM_BETWEEN := 0.75
const CLOSE := 2.5
## Seconds the open bins are remembered for.
const BINS_FOR := 0.5


## One on its way.
class Roll extends RefCounted:
	var package: Package
	var bin: ItemBin
	var zone: SafeZone
	## How far it still goes before it looks ahead again, in m.
	var until_look := 0.0
	## The hop it's on, while in_air: how far along it is and goes (m), how high it started,
	## how far it rises, and which of the ARCS.
	var in_air := false
	var gone := 0.0
	var length := 0.0
	var from_height := 0.0
	var rise := 0.0
	var arc := 2.0
	var looked_last := false

	## How high the hop is, [param share] of the way along.
	func height(share: float) -> float:
		return from_height * (1.0 - share) + rise * (1.0 - pow(absf(2.0 * share - 1.0), arc))


## Something taller than its body: a cone standing at [member at], [member radius] wide at
## [member low] and coming to a point at [member top], or with [member low] as high as that a post.
class Tall extends RefCounted:
	var at: Vector3
	var radius: float
	var low: float
	var top: float

	func _init(new_at: Vector3, new_radius: float, new_low: float, new_top: float) -> void:
		at = new_at
		radius = new_radius
		low = new_low
		top = new_top


var _rolls: Array[Roll] = []
## Each open bin, with the zone it's in, and seconds until they're looked up again.
var _bins: Array[Array] = []
var _bins_for := 0.0
var _day_over := false
var _edges: Array[BoardEdge] = []
var _board_known := false
## What every look leaves out now: everything that's rolling.
var _rolling_rids: Array[RID] = []
## The ray that finds the tops: one for them all, as it's asked a lot.
var _down := PhysicsRayQueryParameters3D.new()


func _exit_tree() -> void:
	for roll in _rolls:
		# With the whole board going, they may be gone first.
		if is_instance_valid(roll.package) and roll.package.is_inside_tree():
			roll.package.stop_rolling()
	_rolls.clear()


func _physics_process(delta: float) -> void:
	_listen_to_day()
	_bins_for -= delta
	_drop_ended()
	if not _day_over:
		_start_rolls()
	if _rolls.is_empty():
		return
	_rolling_rids.clear()
	for roll in _rolls:
		_rolling_rids.append(roll.package.get_rid())
	for roll in _rolls:
		_move(roll, roll_speed * delta)


## How many are on their way.
func rolling() -> int:
	return _rolls.filter(func(roll: Roll) -> bool:
			return is_instance_valid(roll.package) and roll.package.is_rolling()).size()


## By its group and its signal: nothing here needs the Day itself.
func _listen_to_day() -> void:
	for node in get_tree().get_nodes_in_group(&"days"):
		if node.has_signal(&"day_ended") and not node.is_connected(&"day_ended", _on_day_ended):
			node.connect(&"day_ended", _on_day_ended)
			# The part may have been won as it ended.
			if node.has_method(&"day_progress") and node.call(&"day_progress") >= 1.0:
				_day_over = true


func _on_day_ended(_passed: Variant = null) -> void:
	_day_over = true


## Forgets those that were taken, counted or stopped, and stops those on the ground with
## nowhere to go any more.
func _drop_ended() -> void:
	var still: Array[Roll] = []
	for roll in _rolls:
		if not is_instance_valid(roll.package) or roll.package.is_queued_for_deletion() \
				or not roll.package.is_rolling():
			continue
		if not roll.in_air and (_day_over or not _is_open(roll.bin)):
			roll.package.stop_rolling()
			continue
		still.append(roll)
	_rolls = still


## Sets off the next one that can. One a frame, so a whole pile of things doesn't plan its way
## all at once.
func _start_rolls() -> void:
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		# A carried one stays in the group, with the loose_time it was picked up at.
		if package == null or package.in_arms or not package.is_item() or package.is_rolling() \
				or package.loose_time() < roll_after or package.is_queued_for_deletion() \
				or package.is_being_eaten():
			continue
		var place := _bin_for(package.item)
		if place.is_empty() or (place[1] as SafeZone).contains(package.global_position) \
				or not _has_room(package, place[0]):
			continue
		var high := package.lying_height()
		if not package.start_rolling():
			continue
		var roll := Roll.new()
		roll.package = package
		roll.bin = place[0]
		roll.zone = place[1]
		if high > GROUND:
			# On a roof or the like, or still bouncing: down from there first.
			roll.in_air = true
			roll.looked_last = true
			roll.from_height = high
		_rolls.append(roll)
		return


## The open bin [param item] goes in and its zone, or nothing.
func _bin_for(item: DeliveryItem) -> Array:
	if _bins_for <= 0.0:
		_bins_for = BINS_FOR
		_bins.clear()
		for node in get_tree().get_nodes_in_group(&"depositors"):
			var depositor := node as DepositZone
			if depositor and is_instance_valid(depositor.zone):
				for bin in depositor.open_bins():
					_bins.append([bin, depositor.zone])
	for place in _bins:
		if _is_open(place[0]) and is_instance_valid(place[1]) \
				and DeliveryRules.same_item((place[0] as ItemBin).item, item):
			return place
	return []


## [param bin] may have been freed.
static func _is_open(bin: Variant) -> bool:
	return is_instance_valid(bin) and (bin as ItemBin).active and not (bin as ItemBin).shut


## Whether [param package] would be clear of those nearby on their way to the same [param bin]:
## they all go as fast, so it stays as far behind them as it starts.
func _has_room(package: Package, bin: ItemBin) -> bool:
	var at := package.global_position
	var left := _flat(bin.global_position - at).length()
	for roll in _rolls:
		if roll.bin == bin and _flat(roll.package.global_position - at).length() < CLOSE \
				and absf(_flat(bin.global_position - roll.package.global_position).length() - left) < ROOM_BETWEEN:
			return false
	return true


## Moves one on by [param step] m.
func _move(roll: Roll, step: float) -> void:
	# From where it is now: a crate coming down may have pushed it.
	var at := _flat(roll.package.global_position)
	var way := _flat(roll.bin.global_position) - at
	if way.length() < 0.01:
		return
	way = way.normalized()
	if roll.in_air and roll.length <= 0.0:
		_plan(roll, at, way, step)
	elif not roll.in_air:
		roll.until_look -= step
		if roll.until_look <= 0.0:
			roll.until_look = LOOK_EVERY
			if _is_something_ahead(at, way):
				_plan(roll, at, way, step)
	var height := 0.0
	if roll.in_air:
		roll.gone += step
		if not roll.looked_last and roll.length - roll.gone < LAST_LOOK:
			roll.looked_last = true
			var land := at + way * (roll.length - roll.gone + step)
			_down.exclude = _left_out(land)
			if not roll.zone.contains(land) and _top_across(land, way, [], _creeks()) >= 0.0:
				# Somebody is standing there by now.
				roll.from_height = roll.height((roll.gone - step) / roll.length)
				_plan(roll, at, way, step)
				roll.gone += step
		if roll.gone >= roll.length:
			roll.in_air = false
			roll.until_look = 0.0
		else:
			height = roll.height(roll.gone / roll.length)
	at += way * step
	roll.package.roll(at, height, way, step, _is_out_of_reach(roll, at, height))


## Whether anything to hop over is within LOOK_AHEAD of [param at], going [param way]. Quick:
## it's asked all the time.
func _is_something_ahead(at: Vector3, way: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(HALF_WIDTH * 2.0, 0.5, LOOK_AHEAD)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.looking_at(way), at + way * LOOK_AHEAD * 0.5 + Vector3.UP * 0.35)
	query.collision_mask = SOLID_LAYERS
	query.exclude = _left_out(at)
	if not _space().intersect_shape(query, 1).is_empty():
		return true
	var creeks := _creeks()
	var ahead := 0.0
	while ahead <= LOOK_AHEAD:
		for creek in creeks:
			if creek.contains(at + way * ahead):
				return true
		ahead += 0.2
	return false


## Plans the next hop from [param at], going [param way]: it starts it if it takes off within
## [param step] m, or is in the air already (from its from_height), and else looks again on the
## way there.
func _plan(roll: Roll, at: Vector3, way: Vector3, step: float) -> void:
	var start := roll.from_height if roll.in_air else 0.0
	var tall := _tall_in_line(at, way)
	var creeks := _creeks()
	_down.exclude = _left_out(at)
	# How far it is to the zone: in there it's counted.
	var until := _flat(roll.bin.global_position - at).length()
	var tops := PackedFloat32Array()
	var first := -1
	var last := -1
	var i := 0
	while i * TOP_STEP <= until:
		var ahead := i * TOP_STEP
		var point := at + way * ahead
		if roll.zone.contains(point):
			break
		var top := _top_across(point, way, tall, creeks)
		tops.append(top)
		if top >= 0.0:
			if first < 0:
				first = i
			last = i
		elif last >= 0:
			if ahead - last * TOP_STEP > _beside(tops[last]) + LANDING_ROOM:
				break
		elif ahead > maxf(LOOK_AHEAD, start):
			break
		i += 1
	if first < 0 and not roll.in_air:
		return
	var takes_off := 0.0
	if not roll.in_air:
		takes_off = maxf(first * TOP_STEP - _beside(tops[first]), 0.0)
		if takes_off > step:
			roll.until_look = clampf(takes_off * 0.5, step, LOOK_EVERY)
			return
	var lands := maxf(start * 0.6, 0.3)
	if last >= 0:
		lands = maxf(lands, last * TOP_STEP + _beside(tops[last]))
	roll.in_air = true
	roll.looked_last = false
	roll.gone = 0.0
	roll.from_height = start
	roll.length = maxf(lands, step)
	_choose_arc(roll, _widened(tops))


## Gives [param roll]'s hop the arc and the height that clear [param tops], TOP_STEP apart
## from where it starts.
func _choose_arc(roll: Roll, tops: PackedFloat32Array) -> void:
	var highest := 0.0
	for top in tops:
		highest = maxf(highest, top)
	var most := highest * TOO_HIGH + TOO_HIGH_OVER
	for arc in ARCS:
		roll.arc = arc
		roll.rise = roll.length * hop_rise if roll.from_height <= 0.0 else 0.0
		for i in tops.size():
			var share := i * TOP_STEP / roll.length
			if tops[i] < 0.0 or share <= 0.0 or share >= 1.0:
				continue
			var needs := tops[i] + hop_clearance - roll.from_height * (1.0 - share)
			roll.rise = maxf(roll.rise, needs / (1.0 - pow(absf(2.0 * share - 1.0), arc)))
		if roll.rise <= most:
			return
	# Right against something: up as steeply as it can.
	roll.rise = most


## [param tops], each reaching HALF_WIDTH further both ways, as what goes over is that long.
static func _widened(tops: PackedFloat32Array) -> PackedFloat32Array:
	var reach := ceili(HALF_WIDTH / TOP_STEP)
	var wide := PackedFloat32Array()
	for i in tops.size():
		var top := -1.0
		for j in range(maxi(i - reach, 0), mini(i + reach + 1, tops.size())):
			top = maxf(top, tops[j])
		wide.append(top)
	return wide


static func _beside(top: float) -> float:
	return minf(BESIDE + BESIDE_TALL * top, BESIDE_MOST)


## How high what's in the way at [param point] is, as wide as something rolling [param way]:
## 0 for water (one of [param creeks]), -1 for open ground. [param tall] are those
## _tall_in_line(). _down has to know what to leave out.
func _top_across(point: Vector3, way: Vector3, tall: Array[Tall], creeks: Array[Creek]) -> float:
	var top := -1.0
	for creek in creeks:
		if creek.contains(point):
			top = 0.0
	_down.collision_mask = SOLID_LAYERS
	var space := _space()
	var side := way.cross(Vector3.UP) * HALF_WIDTH
	for across: Vector3 in [-side, Vector3.ZERO, side]:
		_down.from = point + across + Vector3.UP * SKY
		_down.to = point + across
		var hit := space.intersect_ray(_down)
		if not hit.is_empty() and hit.position.y > GROUND:
			top = maxf(top, hit.position.y)
	for each in tall:
		var out := _flat(each.at - point).length()
		if out < each.radius:
			top = maxf(top, lerpf(each.top, each.low, out / each.radius))
	return top


## The standing trees, the copter's mast and the parts on crates that the way from [param at]
## goes through.
func _tall_in_line(at: Vector3, way: Vector3) -> Array[Tall]:
	var found: Array[Tall] = []
	for tree: ChoppableTree in get_tree().get_nodes_in_group(&"choppable_trees"):
		if tree.is_choppable() and _is_in_line(tree.global_position, at, way, TRUNK_RADIUS):
			found.append(Tall.new(_flat(tree.global_position), CROWN_RADIUS, CROWN_FROM, tree.top().y))
	for copter: Copter in get_tree().get_nodes_in_group(Copter.GROUP):
		if _is_in_line(copter.global_position, at, way, MAST_RADIUS * copter.size):
			var top := MAST_TOP * copter.size
			found.append(Tall.new(_flat(copter.global_position), PROPELLER_RADIUS * copter.size, top, top))
	for crate: PartCrate in get_tree().get_nodes_in_group(PartCrate.GROUP):
		if crate.is_open() and _is_in_line(crate.global_position, at, way, PART_RADIUS):
			found.append(Tall.new(_flat(crate.global_position), PART_RADIUS, PART_TOP, PART_TOP))
	return found


static func _is_in_line(thing: Vector3, at: Vector3, way: Vector3, radius: float) -> bool:
	var to := _flat(thing - at)
	return to.dot(way) > 0.0 and absf(to.cross(way).y) < radius + HALF_WIDTH


## What a look at [param point] leaves out: whatever is rolling, and the walls round the board,
## which can't be seen, for what's inside them.
func _left_out(point: Vector3) -> Array[RID]:
	_find_board()
	var rids := _rolling_rids.duplicate()
	for edge in _edges:
		if not is_instance_valid(edge):
			continue
		var local := edge.to_local(point)
		if absf(local.x) <= edge.size.x * 0.5 and absf(local.z) <= edge.size.y * 0.5:
			for wall in edge.walls:
				rids.append(wall.get_rid())
	return rids


## Whether it's hopping higher than an elf reaches, with its underside [param height] over
## [param at]. Never in the zone, where it's to be counted at once.
func _is_out_of_reach(roll: Roll, at: Vector3, height: float) -> bool:
	return height + Package.ITEM_SIZE.y * 0.5 + Package.LYING_GAP > ElfReach.MAX_HEIGHT_APART \
			and not roll.zone.contains(at)


func _creeks() -> Array[Creek]:
	var found: Array[Creek] = []
	found.assign(get_tree().get_nodes_in_group(&"creeks"))
	return found


func _find_board() -> void:
	if _board_known:
		return
	_board_known = true
	for node in get_tree().root.find_children("*", "BoardEdge", true, false):
		_edges.append(node as BoardEdge)


func _space() -> PhysicsDirectSpaceState3D:
	return get_viewport().find_world_3d().direct_space_state


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
