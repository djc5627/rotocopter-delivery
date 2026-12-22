extends GameTest
## The board's post office on every layout: an open stand with no walls (a Node3D
## in group "post_office"): a table and a 3-slot counter in front of it, and no
## bins. A walk leads from the counter out
## to every home's gate and from inside the stand out past the counter. The packing table and every counter slot can be reached
## from a clear spot at the stand where it's the nearest thing the elf's
## action button would pick. LostPackages sends boxes back to its counter.
##
## Layouts are swapped in place (reload_on_switch off), saving the choice to a
## temporary file that's deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const SAVE_PATH := "user://post_office_test_choice.cfg"
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
## The board's ground (x by z), for the walk grid.
const BOUNDS := Rect2(-12, -9, 24, 15.2)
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
	var bins := post_office.find_children("*", "ItemBin", true, false)
	var tables := post_office.find_children("*", "PackingTable", true, false)
	var counters := post_office.find_children("*", "PackageCounter", true, false)
	check("%s: a table and a counter, no bins" % tag,
			bins.is_empty() and tables.size() == 1 and counters.size() == 1,
			"%d bins, %d tables, %d counters" % [bins.size(), tables.size(), counters.size()])
	if tables.size() != 1 or counters.size() != 1:
		return
	_check_stand(post_office, counters[0] as PackageCounter, tag)
	var table := tables[0] as PackingTable
	var counter := counters[0] as PackageCounter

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
			homes.size() >= 4 and unreachable.is_empty(), "no path to %s" % [unreachable])
	# Beside the table (its half width read from its body).
	var table_shape := table.get_node("Body/Shape") as CollisionShape3D
	var half_width := (table_shape.shape as BoxShape3D).size.x * 0.5
	var inside := table.to_global(Vector3(half_width + radius + 0.25, 0, 0))
	check("%s: beside the table is at the stand" % tag, _in_room(post_office, inside),
			"local %s" % post_office.to_local(inside))
	var out := WalkDistances.measure(space, inside, PackedVector3Array([start]), BOUNDS, radius)
	check("%s: a walk leads from at the stand out past the counter" % tag, out[0] >= 0.0,
			"%.2f m" % out[0])

	# An elf fits between the table and the counter (too narrow for the walk
	# grid's cells).
	var table_z := table.position.z
	var table_half := (table_shape.shape as BoxShape3D).size.z * 0.5
	var counter_back := counter.position.z - counter.counter_depth * 0.5
	check("%s: an elf fits between the table and the counter" % tag,
			counter_back - table_z - table_half > radius * 2.0, "%.2f m" % (counter_back - table_z - table_half))

	# Clear, reachable spots at the stand.
	var spots := _room_spots(space, post_office, radius)
	var walk := WalkDistances.measure(space, start, spots, BOUNDS, radius)
	var standable: Array[Vector3] = []
	for i in spots.size():
		if walk[i] >= 0.0:
			standable.append(spots[i])
	check("%s: clear spots at the stand can be walked to" % tag, standable.size() > 10,
			"%d of %d" % [standable.size(), spots.size()])

	# The table, nearer than every counter slot (what's on them competes).
	var slots: Array[Vector3] = []
	for i in counter.slot_count:
		slots.append(counter.slot_position(i))
	check("%s: the table can be worked at from the stand" % tag,
			_spot_for(standable, table.global_position, slots, reach) != null,
			"no clear spot within %.2f m nearer it than the counter" % reach)
	# Every counter slot, nearer than the table and the other slots.
	var unreached: Array[int] = []
	for i in slots.size():
		var rivals := slots.filter(func(p: Vector3) -> bool: return p != slots[i])
		rivals.append(table.global_position)
		if _spot_for(standable, slots[i], rivals, reach) == null:
			unreached.append(i)
	check("%s: every counter slot can be reached from the stand" % tag, unreached.is_empty(),
			"slots %s" % [unreached])

	# LostPackages sends lost boxes back to this counter. It finds the counter
	# once, when the board loads: switching layouts in play reloads the board,
	# so only the first layout (swapped in place here) is checked.
	if not first:
		return
	var lost := level.find_children("*", "LostPackages", true, false)
	check("%s: LostPackages uses the counter" % tag,
			lost.size() == 1 and (lost[0] as LostPackages).counter == counter,
			"found %d" % lost.size())


## No walls, 3 slots on the counter, and the counter in front of the table.
func _check_stand(post_office: Node3D, counter: PackageCounter, tag: String) -> void:
	var walls := post_office.find_children("*Wall*", "", true, false)
	check("%s: the stand has no walls" % tag, walls.is_empty(), "%s" % [walls])
	check("%s: the counter has 3 slots" % tag, counter.slot_count == 3, "%d" % counter.slot_count)
	var table := post_office.get_node(^"PackingTable") as Node3D
	check("%s: the counter stands in front of the table" % tag, table.position.z < counter.position.z)


## True if [param point] is on the post office stand or a step round it (7 x
## 5.5 m, local): it's open, so elves work at it from every side.
func _in_room(post_office: Node3D, point: Vector3) -> bool:
	var local := post_office.to_local(point)
	return absf(local.x) < 3.5 and local.z > -2.75 and local.z < 2.75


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
