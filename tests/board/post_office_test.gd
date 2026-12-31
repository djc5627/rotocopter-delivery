extends GameTest
## The board's post office on every layout: an open stand with no walls (a Node3D
## in group "post_office"): four stored bins in a row along the back (lamp, spore
## jar, fishbowl, wood) against the forest, with a table in the middle in front of
## them and a 2-slot counter on either side of it. The counters are in the safe zone and where thieves may steal. A walk leads from the counter out
## to every home's gate and from inside the stand out past the counter. Each bin, the packing table and every counter slot can be reached
## from a clear spot at the stand where it's the nearest thing the elf's
## action button would pick. Lost boxes go back to its counters.
##
## Layouts are swapped in place (reload_on_switch off), saving the choice to a
## temporary file that's deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const SAVE_PATH := "user://post_office_test_choice.cfg"
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
## The board's ground (x by z), for the walk grid.
const BOUNDS := Rect2(-15, -9.9, 30, 16.5)
## The walk grid's cell, as WalkDistances' default.
const CELL := 0.25
## Height of the walker's probe sphere, as WalkDistances' default.
const PROBE_HEIGHT := 0.5


func run() -> void:
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(3)
	await physics_frame
	var loader := level.get_node_or_null("LayoutLoader") as LayoutLoader
	check("the board has a LayoutLoader", loader != null)
	if loader == null:
		return
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH

	for i in loader.layouts.size():
		if i > 0:
			loader.next_layout()
			await wait_frames(2)
			await physics_frame
		var layout := loader.current()
		check("layout %d loads" % i, layout != null)
		if layout:
			_check_room(level, layout, i == 0)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	RunState.reset()


func _check_room(level: Node, layout: BoardLayout, first: bool) -> void:
	var tag := layout.display_name
	var post_office: Node3D = null
	for node in get_nodes_in_group(&"post_office"):
		if layout.is_ancestor_of(node) and not node.is_queued_for_deletion():
			post_office = node
	check("%s: a post office room (not a Home)" % tag,
			post_office != null and not (post_office is Home))
	if post_office == null:
		return
	var bins: Array[ItemBin] = []
	for node in post_office.find_children("*", "ItemBin", true, false):
		bins.append(node)
	var tables := post_office.find_children("*", "PackingTable", true, false)
	var counters := post_office.find_children("*", "PackageCounter", true, false)
	check("%s: four bins, a table and two counters" % tag,
			bins.size() == 4 and tables.size() == 1 and counters.size() == 2,
			"%d bins, %d tables, %d counters" % [bins.size(), tables.size(), counters.size()])
	if bins.is_empty() or tables.size() != 1 or counters.size() != 2:
		return
	_check_stand(post_office, counters, tag)
	var table := tables[0] as PackingTable
	var counter := post_office.get_node(^"PackageCounter") as PackageCounter

	var elf := get_first_node_in_group(&"players") as Elf
	var radius := (elf.get_node("Shape").shape as CapsuleShape3D).radius
	var reach := elf.pickup_range
	var space := (level as Node3D).get_world_3d().direct_space_state
	var start := WalkDistances.counter_point(counter)

	# Open at the front: out from the counter to every gate, and from inside
	# the room (beside the table) out to the counter point.
	var homes: Array[Home] = []
	for node in layout.find_children("*", "Home", true, false):
		homes.append(node)
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(WalkDistances.gate_point(home))
	var distances := WalkDistances.measure(space, start, gates, BOUNDS, radius)
	var unreachable: Array[String] = []
	for i in homes.size():
		if distances[i] < 0.0:
			unreachable.append(str(homes[i].name))
	check("%s: a walk leads from the counter to every gate" % tag,
			homes.size() == 3 and unreachable.is_empty(), "no path to %s" % [unreachable])
	# Beside the table (its half width read from its body).
	var table_shape := table.get_node("Body/Shape") as CollisionShape3D
	var half_width := (table_shape.shape as BoxShape3D).size.x * 0.5
	var inside := table.to_global(Vector3(half_width + radius + 0.25, 0, 0))
	check("%s: beside the table is at the stand" % tag, _in_room(post_office, inside),
			"local %s" % post_office.to_local(inside))
	var out := WalkDistances.measure(space, inside, PackedVector3Array([start]), BOUNDS, radius)
	check("%s: a walk leads from at the stand out past the counter" % tag, out[0] >= 0.0,
			"%.2f m" % out[0])

	# An elf fits between the bins and the table and counter, and between those two
	# (too narrow for the walk grid's cells).
	var bin_half := ((bins[0].get_node(^"Body/Shape") as CollisionShape3D).shape as BoxShape3D).size.z * 0.5
	var bins_front := bins[0].position.z + bin_half
	var table_z := table.position.z
	var table_half := (table_shape.shape as BoxShape3D).size.z * 0.5
	check("%s: an elf fits between the bins and the table" % tag,
			table_z - table_half - bins_front > radius * 2.0, "%.2f m" % (table_z - table_half - bins_front))
	var zone := post_office.get_node(^"SafeZone") as SafeZone
	var thief := (load("res://entities/hazards/thief/thief.tscn") as PackedScene).instantiate() as Thief
	for each: PackageCounter in counters:
		var back := each.position.z - each.counter_depth * 0.5
		var half := each.slot_count * each.slot_spacing * 0.5
		var beside := absf(each.position.x - table.position.x) - half - half_width
		check("%s: an elf fits between the bins and %s" % [tag, each.name],
				back - bins_front > radius * 2.0, "%.2f m" % (back - bins_front))
		check("%s: an elf fits between the table and %s" % [tag, each.name], beside > radius * 2.0, "%.2f m" % beside)
		# All of it is where nobody gets hit, and where thieves may steal.
		for side: int in [-1, 1]:
			var end := each.to_global(Vector3(side * half, 0, 0))
			check("%s: %s's end is in the safe zone and the steal area" % [tag, each.name], zone.contains(end)
					and layout.steal_area.has_point(Vector2(end.x, end.z)), "%s, %s" % [end, layout.steal_area])
			# Where the raider lurks past that end is clear.
			var lurk := each.to_global(Vector3(side * ((each.slot_count - 1) * 0.5 * each.slot_spacing
					+ thief.lurk_side_offset), 0, thief.shelf_stand_off))
			check("%s: the raider can lurk past %s's end %d" % [tag, each.name, side], _is_clear(space, lurk, radius))
	thief.free()
	# Straight through beside the table, from the path to the aisle by the bins.
	for each: PackageCounter in counters:
		var side := signf(each.position.x - table.position.x)
		var x := table.position.x + side * (half_width + absf(each.position.x - table.position.x)
				- each.slot_count * each.slot_spacing * 0.5) * 0.5
		var stuck: Array[float] = []
		for step in 13:
			var z := lerpf(table_z + 1.2, table_z - 1.1, step / 12.0)
			if not _is_clear(space, post_office.to_global(Vector3(x, 0, z)), radius):
				stuck.append(z)
		check("%s: an elf walks through on %s's side of the table" % [tag, each.name], stuck.is_empty(), str(stuck))
	# Nothing gets lost behind them, and no elf squeezes in.
	var behind := bins[0].global_position.z - bin_half - BOUNDS.position.y
	check("%s: the bins stand against the forest" % tag, behind > 0.0 and behind < radius * 2.0, "%.2f m behind" % behind)

	# Clear, reachable spots at the stand.
	var spots := _room_spots(space, post_office, radius)
	var walk := WalkDistances.measure(space, start, spots, BOUNDS, radius)
	var standable: Array[Vector3] = []
	for i in spots.size():
		if walk[i] >= 0.0:
			standable.append(spots[i])
	check("%s: clear spots at the stand can be walked to" % tag, standable.size() > 10,
			"%d of %d" % [standable.size(), spots.size()])

	# Every bin, nearest of them and of the table.
	var bin_points: Array[Vector3] = []
	for bin in bins:
		check("%s: Grab takes from %s" % [tag, bin.name], bin.hand_out)
		bin_points.append(bin.global_position)
	for point in bin_points:
		var rivals := bin_points.filter(func(p: Vector3) -> bool: return p != point)
		rivals.append(table.global_position)
		check("%s: the bin at %s can be taken from at the stand" % [tag, point],
				_spot_for(standable, point, rivals, reach) != null,
				"no clear spot within %.2f m where it's the nearest" % reach)

	# The table, nearer than every bin and counter slot (what's on them competes).
	var slots: Array[Vector3] = []
	for each: PackageCounter in counters:
		for i in each.slot_count:
			slots.append(each.slot_position(i))
	check("%s: the table can be worked at from the stand" % tag,
			_spot_for(standable, table.global_position, slots + bin_points, reach) != null,
			"no clear spot within %.2f m nearer it than the counter and the bins" % reach)
	# Every counter slot, nearer than the table, the bins and the other slots.
	var unreached: Array[int] = []
	for i in slots.size():
		var rivals := slots.filter(func(p: Vector3) -> bool: return p != slots[i])
		rivals.append(table.global_position)
		rivals.append_array(bin_points)
		if _spot_for(standable, slots[i], rivals, reach) == null:
			unreached.append(i)
	check("%s: every counter slot can be reached from the stand" % tag, unreached.is_empty(),
			"slots %s" % [unreached])

	# LostPackages finds these by itself. Only on the first layout: the others are swapped in
	# place here, with the old one's counters still about.
	if not first:
		return
	var lost := level.find_children("*", "LostPackages", true, false)
	check("%s: lost boxes go back to a counter here" % tag,
			lost.size() == 1 and (lost[0] as LostPackages).counter == null
			and counters.has(PackageCounter.for_return(self)), "found %d" % lost.size())


## Whether an elf-sized sphere fits at [param at] (on the ground).
func _is_clear(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.collision_mask = BLOCKING_MASK
	params.transform = Transform3D(Basis(), Vector3(at.x, PROBE_HEIGHT, at.z))
	return space.intersect_shape(params, 1).is_empty()


## No walls, a row of bins (lamp, spore jar, fishbowl, wood) at the back, and in front of
## their middle the table, with a counter of 2 slots on either side, equally far off.
func _check_stand(post_office: Node3D, counters: Array[Node], tag: String) -> void:
	var walls := post_office.find_children("*Wall*", "", true, false)
	check("%s: the stand has no walls" % tag, walls.is_empty(), "%s" % [walls])
	check("%s: the counters have 2 slots each" % tag, counters.all(func(each: PackageCounter) -> bool:
			return each.slot_count == 2))
	var table := post_office.get_node(^"PackingTable") as Node3D
	var right := post_office.get_node(^"PackageCounter") as Node3D
	var left := post_office.get_node(^"PackageCounterLeft") as Node3D
	check("%s: a counter stands on either side of the table" % tag, table.position.z == right.position.z
			and table.position.z == left.position.z and left.position.x < table.position.x
			and is_equal_approx(right.position.x - table.position.x, table.position.x - left.position.x))
	var row: Array[Vector3] = []
	for bin_name: String in ["LampBin", "SporeJarBin", "FishbowlBin", "WoodBin"]:
		var bin := post_office.get_node_or_null(bin_name) as Node3D
		if bin:
			row.append(bin.position)
	var in_row := row.size() == 4
	for i in range(1, row.size()):
		in_row = in_row and row[i - 1].x < row[i].x and row[i - 1].z == row[i].z
	check("%s: the bins stand in a row behind the table: lamp, spore jar, fishbowl, wood" % tag,
			in_row and row[0].z < table.position.z, "%s" % [row])
	check("%s: the table is in front of the row's middle" % tag, in_row
			and absf((row[0].x + row[3].x) * 0.5 - table.position.x) < 0.05)


## True if [param point] is on the post office stand or a step round it (7 x
## 5.5 m, local): it's open, so elves work at it from every side.
func _in_room(post_office: Node3D, point: Vector3) -> bool:
	var local := post_office.to_local(point)
	var zone := post_office.get_node(^"SafeZone") as SafeZone
	return absf(local.x - zone.center.x) < zone.size.x * 0.5 and absf(local.z - zone.center.y) < zone.size.y * 0.5


## The walk grid's nodes at the stand where an elf-sized sphere is clear.
func _room_spots(space: PhysicsDirectSpaceState3D, post_office: Node3D, radius: float) -> PackedVector3Array:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.collision_mask = BLOCKING_MASK
	var result := PackedVector3Array()
	var cols := int(BOUNDS.size.x / CELL) + 1
	var rows := int(BOUNDS.size.y / CELL) + 1
	for row in rows:
		for col in cols:
			var point := Vector3(BOUNDS.position.x + col * CELL, 0, BOUNDS.position.y + row * CELL)
			if not _in_room(post_office, point):
				continue
			params.transform = Transform3D(Basis(), point + Vector3.UP * PROBE_HEIGHT)
			if space.intersect_shape(params, 1).is_empty():
				result.append(point)
	return result


## A spot among [param spots] within [param reach] (flat) of [param target]
## and nearer it than every point in [param rivals], or null.
func _spot_for(spots: Array[Vector3], target: Vector3, rivals: Array, reach: float) -> Variant:
	for spot in spots:
		var d := _flat_distance(spot, target)
		if d > reach:
			continue
		var nearest := true
		for rival: Vector3 in rivals:
			if _flat_distance(spot, rival) <= d:
				nearest = false
				break
		if nearest:
			return spot
	return null


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
