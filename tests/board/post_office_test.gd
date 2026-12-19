extends GameTest
## The board's post office on every layout: a roofless sorting room (a Node3D
## in group "post_office") that is open at the front, so a walk leads from the
## counter out to every home's gate and from inside the room out past the
## counter. Each bin, the packing table and every counter slot can be reached
## from a clear spot inside the room where it's the nearest thing the elf's
## action button would pick. LostPackages sends boxes back to its counter, and
## the board has no handcart and no PackageShelf.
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
	remove_thieves()
	await wait_frames(3)
	await physics_frame
	var loader := level.get_node_or_null("LayoutLoader") as LayoutLoader
	check("the board has a LayoutLoader", loader != null)
	if loader == null:
		return
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH

	# The handcart is shelved after its playtest, and the shelf is retired.
	check("no handcart on the board", level.find_children("*", "Handcart", true, false).is_empty())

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
	check("%s: no PackageShelf" % tag, layout.find_children("*", "PackageShelf", true, false).is_empty()
			and level.find_children("*", "PackageShelf", true, false).is_empty())
	var post_office: Node3D = null
	for node in get_nodes_in_group(&"post_office"):
		if layout.is_ancestor_of(node) and not node.is_queued_for_deletion():
			post_office = node
	check("%s: a post office room (not a GreyboxHome)" % tag,
			post_office != null and not (post_office is GreyboxHome))
	if post_office == null:
		return
	var bins: Array[ItemBin] = []
	for node in post_office.find_children("*", "ItemBin", true, false):
		bins.append(node)
	var tables := post_office.find_children("*", "PackingTable", true, false)
	var counters := post_office.find_children("*", "PackageCounter", true, false)
	check("%s: bins, a table and a counter" % tag,
			bins.size() == 3 and tables.size() == 1 and counters.size() == 1,
			"%d bins, %d tables, %d counters" % [bins.size(), tables.size(), counters.size()])
	if bins.is_empty() or tables.size() != 1 or counters.size() != 1:
		return
	var table := tables[0] as PackingTable
	var counter := counters[0] as PackageCounter

	var elf := get_first_node_in_group(&"players") as Elf
	var debug := DistanceDebug.new()
	var radius := debug.elf_radius(elf)
	debug.free()
	var reach := elf.pickup_range
	var space := (level as Node3D).get_world_3d().direct_space_state
	var start := DistanceDebug.counter_point(counter)

	# Open at the front: out from the counter to every gate, and from inside
	# the room (beside the table) out to the counter point.
	var homes: Array[GreyboxHome] = []
	for node in layout.find_children("*", "GreyboxHome", true, false):
		homes.append(node)
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(DistanceDebug.gate_point(home))
	var distances := WalkDistances.measure(space, start, gates, BOUNDS, radius)
	var unreachable: Array[String] = []
	for i in homes.size():
		if distances[i] < 0.0:
			unreachable.append(str(homes[i].name))
	check("%s: a walk leads from the counter to every gate" % tag,
			homes.size() == 5 and unreachable.is_empty(), "no path to %s" % [unreachable])
	# Beside the table (its half width read from its body).
	var table_shape := table.get_node("Body/Shape") as CollisionShape3D
	var half_width := (table_shape.shape as BoxShape3D).size.x * 0.5
	var inside := table.to_global(Vector3(half_width + radius + 0.25, 0, 0))
	check("%s: beside the table is inside the room" % tag, _in_room(post_office, inside),
			"local %s" % post_office.to_local(inside))
	var out := WalkDistances.measure(space, inside, PackedVector3Array([start]), BOUNDS, radius)
	check("%s: a walk leads from inside the room out past the counter" % tag, out[0] >= 0.0,
			"%.2f m" % out[0])

	# Clear, reachable spots inside the room.
	var spots := _room_spots(space, post_office, radius)
	var walk := WalkDistances.measure(space, start, spots, BOUNDS, radius)
	var standable: Array[Vector3] = []
	for i in spots.size():
		if walk[i] >= 0.0:
			standable.append(spots[i])
	check("%s: clear spots inside the room can be walked to" % tag, standable.size() > 10,
			"%d of %d" % [standable.size(), spots.size()])

	# Every bin, nearest of the bins (and of the table, which may hold an item).
	var bin_points: Array[Vector3] = []
	for bin in bins:
		bin_points.append(bin.global_position)
	for bin in bins:
		var rivals := bin_points.filter(func(p: Vector3) -> bool: return p != bin.global_position)
		rivals.append(table.global_position)
		var spot: Variant = _spot_for(standable, bin.global_position, rivals, reach)
		check("%s: %s can be taken from inside the room" % [tag, bin.name], spot != null,
				"no clear spot within %.2f m where it's the nearest" % reach)
	# The table, to place an item (only empty tables count) and to pack (the
	# bins compete).
	var spot_at_table: Variant = _spot_for(standable, table.global_position, bin_points, reach)
	check("%s: the table can be packed at from inside the room" % tag, spot_at_table != null,
			"no clear spot within %.2f m nearer it than the bins" % reach)
	# Every counter slot, from inside.
	var all_rivals: Array = bin_points.duplicate()
	all_rivals.append(table.global_position)
	var unreached: Array[int] = []
	for i in counter.slot_count:
		if _spot_for(standable, counter.slot_position(i), all_rivals, reach) == null:
			unreached.append(i)
	check("%s: every counter slot can be reached from inside the room" % tag, unreached.is_empty(),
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


## True if [param point] is inside the post office room (7 x 4 m, local).
func _in_room(post_office: Node3D, point: Vector3) -> bool:
	var local := post_office.to_local(point)
	return absf(local.x) < 3.5 and local.z > -2.0 and local.z < 2.0


## The walk grid's nodes inside the room where an elf-sized sphere is clear.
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
