extends GameTest
## The board's post office on every layout: an open stand with no walls (a Node3D
## in group "post_office"): four stored bins in a row along the back (lamp, spore
## jar, fishbowl, wood) against the forest, with a table and a 5-slot counter side by
## side in front of them, and the recipe board left of the table, with a row per
## recipe of the week. The whole counter is in the safe zone and where thieves may steal. A walk leads from the counter out
## to every home's gate and from inside the stand out past the counter. Each bin, the packing table and every counter slot can be reached
## from a clear spot at the stand where it's the nearest thing the elf's
## action button would pick. LostPackages sends boxes back to its counter.
##
## Layouts are swapped in place (reload_on_switch off), saving the choice to a
## temporary file that's deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const SAVE_PATH := "user://post_office_test_choice.cfg"
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
## The board's ground (x by z), for the walk grid.
const BOUNDS := Rect2(-14, -9.9, 28, 16.5)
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
	check("%s: four bins, a table and a counter" % tag,
			bins.size() == 4 and tables.size() == 1 and counters.size() == 1,
			"%d bins, %d tables, %d counters" % [bins.size(), tables.size(), counters.size()])
	if bins.is_empty() or tables.size() != 1 or counters.size() != 1:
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

	# An elf fits between the bins and the table and counter, and between those two
	# (too narrow for the walk grid's cells).
	var bin_half := ((bins[0].get_node(^"Body/Shape") as CollisionShape3D).shape as BoxShape3D).size.z * 0.5
	var bins_front := bins[0].position.z + bin_half
	var table_z := table.position.z
	var table_half := (table_shape.shape as BoxShape3D).size.z * 0.5
	var counter_back := counter.position.z - counter.counter_depth * 0.5
	var beside := counter.position.x - counter.slot_count * counter.slot_spacing * 0.5 - table.position.x - half_width
	check("%s: an elf fits between the bins and the table" % tag,
			table_z - table_half - bins_front > radius * 2.0, "%.2f m" % (table_z - table_half - bins_front))
	check("%s: an elf fits between the bins and the counter" % tag,
			counter_back - bins_front > radius * 2.0, "%.2f m" % (counter_back - bins_front))
	check("%s: an elf fits between the table and the counter" % tag, beside > radius * 2.0, "%.2f m" % beside)
	var board := post_office.get_node(^"RecipeBoard") as RecipeBoard
	var left := table.position.x - half_width - board.position.x - board.board_width * 0.5
	check("%s: an elf fits between the recipe board and the table" % tag, left > radius * 2.0, "%.2f m" % left)
	_check_recipe_board(space, board, tag)
	# All of the counter is where nobody gets hit, and where thieves may steal.
	var zone := post_office.get_node(^"SafeZone") as SafeZone
	for side: int in [-1, 1]:
		var end := counter.to_global(Vector3(side * counter.slot_count * counter.slot_spacing * 0.5, 0, 0))
		check("%s: the counter's end is in the safe zone and the steal area" % tag, zone.contains(end)
				and layout.steal_area.has_point(Vector2(end.x, end.z)), "%s, %s" % [end, layout.steal_area])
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
	for i in counter.slot_count:
		slots.append(counter.slot_position(i))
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

	# LostPackages sends lost boxes back to this counter. It finds the counter
	# once, when the board loads: switching layouts in play reloads the board,
	# so only the first layout (swapped in place here) is checked.
	if not first:
		return
	var lost := level.find_children("*", "LostPackages", true, false)
	check("%s: LostPackages uses the counter" % tag,
			lost.size() == 1 and (lost[0] as LostPackages).counter == counter,
			"found %d" % lost.size())


## No walls, 5 slots on the counter, a row of bins (lamp, spore jar, fishbowl,
## wood) at the back, and in front of them the table with the counter on its right.
func _check_stand(post_office: Node3D, counter: PackageCounter, tag: String) -> void:
	var walls := post_office.find_children("*Wall*", "", true, false)
	check("%s: the stand has no walls" % tag, walls.is_empty(), "%s" % [walls])
	check("%s: the counter has 5 slots" % tag, counter.slot_count == 5, "%d" % counter.slot_count)
	var table := post_office.get_node(^"PackingTable") as Node3D
	check("%s: the counter stands beside the table" % tag, table.position.z == counter.position.z
			and table.position.x < counter.position.x)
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


## A row per recipe, each with its own sticker and its ingredients', and nothing
## of the map standing where the board is.
func _check_recipe_board(space: PhysicsDirectSpaceState3D, board: RecipeBoard, tag: String) -> void:
	var recipes: Array[DeliveryItem] = []
	for id: String in ["firewood", "fish_stump", "mushroom_log"]:
		recipes.append(load("res://data/items/%s.tres" % id))
	var rows := board.rows()
	check("%s: a row per recipe the week has" % tag, rows.size() == recipes.size(), "%d" % rows.size())
	for i in mini(rows.size(), recipes.size()):
		var items: Array[DeliveryItem] = [recipes[i]]
		items.append_array(recipes[i].ingredients)
		var right := rows[i].size() == items.size()
		for j in mini(rows[i].size(), items.size()):
			var material: Material = (rows[i][j] as MeshInstance3D).material_override
			right = right and material == PackageLook.sticker_material(ItemPicture.sticker_for(items[j].model))
		check("%s: %s's row shows what it's made of" % [tag, items[0].display_name], right)
	var params := PhysicsShapeQueryParameters3D.new()
	var shape := board.get_node(^"Body/Shape") as CollisionShape3D
	params.shape = shape.shape
	params.transform = shape.global_transform.translated(Vector3.UP * 0.1)
	params.collision_mask = BLOCKING_MASK
	params.exclude = [(board.get_node(^"Body") as StaticBody3D).get_rid()]
	var hits := space.intersect_shape(params).map(func(hit: Dictionary) -> String: return str((hit.collider as Node).get_path()))
	check("%s: nothing stands where the recipe board is" % tag, hits.is_empty(), str(hits))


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
