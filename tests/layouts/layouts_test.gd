extends GameTest
## The board lists one layout, Wild, and it's playable: four cottages with the
## first four roof colours, a post office room (group "post_office") with
## a bin for each of the layout's items, a packing table, a counter and an
## order board, an active bin for each of the layout's items (in the post
## office, or Wild's spore patch) or its pests dropping it (Wild's lamps), customer spawners ordering the day's open ones, every home's
## gate reachable on foot from the counter, every counter slot inside the
## thieves' steal area, the thieves' ways in clear of buildings, and the
## elves' spawn points clear of obstacles. It prints each layout's walk distances
## (WalkDistances, with the elf's carrying speed) for the spec's log.
##
## A saved choice of a retired layout ("split", its old scene path) falls back
## to Wild, and switching to index 0 puts Wild on again. Layouts are swapped in
## place (reload_on_switch off), saving the choice to a temporary file that's
## deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const SAVE_PATH := "user://layouts_test_choice.cfg"
## The homes' roof colours, in order.
const ROOF_COLORS: Array[Color] = [
	Color(0.82, 0.18, 0.18), Color(0.98, 0.9, 0.15), Color(0.22, 0.66, 0.28),
	Color(0.56, 0.28, 0.78), Color(0.1, 0.66, 0.66),
]
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
const WORLD_MASK := 1
## A cottage's size: width, depth, wall and roof height.
const COTTAGE := [1.6, 1.5, 1.32, 1.4]
## Layouts the board must list, in order.
const EXPECTED_IDS: Array[String] = ["wild"]
## Layouts with fewer than five homes (Wild has no Home5).
const HOME_COUNTS := {"wild": 4}
## A retired layout's saved choice.
const RETIRED_PATH := "res://levels/greybox_board/layouts/split.tscn"
## Layouts that borrow another layout's week (none now: Wild has its own).
const WEEKS := {}


func run() -> void:
	RunState.reset()
	# The list's first, so the loop below sees every layout in order.
	LayoutLoader.start_id = ""
	var level := load_level(LEVEL)
	await wait_frames(3)
	var loader := level.get_node_or_null("LayoutLoader") as LayoutLoader
	check("the board has a LayoutLoader", loader != null)
	if loader == null:
		return
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH
	var thieves := level.find_children("*", "ThiefSpawner", true, false).front() as ThiefSpawner

	var ids: Array[String] = []
	for i in loader.layouts.size():
		if i > 0:
			loader.next_layout()
			await wait_frames(2)
			await physics_frame
		var layout := loader.current()
		check("layout %d loads" % i, layout != null)
		if layout == null:
			continue
		ids.append(layout.id)
		_check_layout(level, layout, thieves)
	check("the board lists only Wild", ids == EXPECTED_IDS, "%s" % [ids])

	# switch_to(0) with one layout puts Wild on again.
	loader.switch_to(0)
	await wait_frames(3)
	check("switch_to(0) puts Wild on again", loader.current() != null and loader.current().id == "wild",
			loader.current().id if loader.current() else "none")

	# A saved choice of a retired layout falls back to Wild.
	var config := ConfigFile.new()
	config.set_value(LayoutLoader.SAVE_SECTION, LayoutLoader.SAVE_PATH_KEY, RETIRED_PATH)
	config.set_value(LayoutLoader.SAVE_SECTION, LayoutLoader.SAVE_ID_KEY, "split")
	config.save(SAVE_PATH)
	LayoutLoader.use_saved_choice = true
	var chosen := loader._chosen_index()
	LayoutLoader.use_saved_choice = false
	check("a saved \"split\" falls back to Wild", chosen == 0, "index %d" % chosen)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _check_layout(level: Node, layout: BoardLayout, thieves: ThiefSpawner) -> void:
	var tag := layout.display_name
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state

	# Homes and the post office room.
	var homes: Array[Home] = []
	for node in layout.find_children("*", "Home", true, false):
		homes.append(node)
	var post_office: Node3D = null
	for node in get_nodes_in_group(&"post_office"):
		if layout.is_ancestor_of(node) and not node.is_queued_for_deletion():
			post_office = node
	check("%s: a post office room (not a Home)" % tag,
			post_office != null and not (post_office is Home))
	var home_count: int = HOME_COUNTS.get(layout.id, 5)
	check("%s: %d homes" % [tag, home_count], homes.size() == home_count, "found %d" % homes.size())
	var not_cottages: Array[String] = []
	for home in homes:
		var size := [home.width, home.depth, home.wall_height, home.roof_height]
		for i in size.size():
			if not is_equal_approx(size[i], COTTAGE[i]):
				not_cottages.append("%s %s" % [home.name, size])
				break
	check("%s: every home is a cottage" % tag, not_cottages.is_empty(), str(not_cottages))
	var missing: Array[Color] = []
	for want in ROOF_COLORS.slice(0, home_count):
		var found := false
		for home in homes:
			if home.roof_color.is_equal_approx(want):
				found = true
		if not found:
			missing.append(want)
	check("%s: the first %d roof colours" % [tag, home_count], missing.is_empty(),
			"missing %s" % [missing])
	var week: String = WEEKS.get(layout.id, layout.id)
	check("%s: the run plays the %s week" % [tag, week],
			layout.plan != null and layout.plan.resource_path.ends_with("%s_week.tres" % week))

	# What customers order: the layout's items, one bin each.
	var item_ids: Array[String] = []
	for item in layout.items:
		if item:
			item_ids.append(str(item.id))
	item_ids.sort()
	check("%s: customers order three items" % tag, item_ids.size() == 3, "%s" % [item_ids])
	var spawners := level.find_children("*", "CustomerSpawner", true, false)
	var wrong_spawners: Array[String] = []
	var open_ids: Array[String] = []
	for item in DayDemand.open_items(RunState.day_index):
		open_ids.append(str(item.id))
	open_ids.sort()
	for node in spawners:
		var ids: Array[String] = []
		for item in (node as CustomerSpawner).items:
			ids.append(str(item.id) if item else "")
		ids.sort()
		if ids != open_ids:
			wrong_spawners.append("%s %s" % [node.name, ids])
	check("%s: every customer spawner orders the day's open items" % tag,
			not spawners.is_empty() and wrong_spawners.is_empty(), str(wrong_spawners))
	if post_office == null:
		return
	var bin_ids: Array[String] = []
	for node in layout.find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		# A stored one (the post office's) only holds what was gathered elsewhere.
		if bin.active and not bin.stored:
			bin_ids.append(str(bin.item.id) if bin.item else "")
	# An item its pests drop or its fishing spots give needs no bin.
	for node in layout.find_children("*", "FishingSpot", true, false):
		bin_ids.append(str((node as FishingSpot).item.id))
	if layout.pest_drop and not bin_ids.has(str(layout.pest_drop.id)):
		bin_ids.append(str(layout.pest_drop.id))
	var unique_ids: Array[String] = []
	for id in bin_ids:
		if not unique_ids.has(id):
			unique_ids.append(id)
	unique_ids.sort()
	check("%s: somewhere to get each item (a bin, a fishing spot or a pest drop)" % tag,
			unique_ids == item_ids, "gives %s, orders %s" % [bin_ids, item_ids])
	var tables := post_office.find_children("*", "PackingTable", true, false)
	var counters := post_office.find_children("*", "PackageCounter", true, false)
	check("%s: a packing table and a counter" % tag,
			tables.size() == 1 and counters.size() == 1,
			"%d tables, %d counters" % [tables.size(), counters.size()])
	if counters.size() != 1:
		return
	var counter := counters.front() as PackageCounter

	# Every home reachable from the counter.
	var elf := get_first_node_in_group(&"players") as Elf
	var speed := elf.walk_speed * elf.carry_speed_scale
	var radius := (elf.get_node("Shape").shape as CapsuleShape3D).radius
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(WalkDistances.gate_point(home))
	var distances := WalkDistances.measure(space, WalkDistances.counter_point(counter), gates,
			Rect2(-14, -9.9, 28, 16.5), radius)
	var unreachable: Array[String] = []
	var report: Array[String] = []
	for i in homes.size():
		report.append("%s %s" % [homes[i].name, WalkDistances.label_text(distances[i], speed)])
		if distances[i] < 0.0:
			unreachable.append(str(homes[i].name))
	print("  %s walk distances: %s" % [tag, ", ".join(report)])
	check("%s: every home's gate can be walked to from the counter" % tag, unreachable.is_empty(),
			"no path to %s" % [unreachable])

	# The counter within the thieves' reach.
	if thieves:
		var area := thieves.world_steal_area()
		var outside: Array[int] = []
		for i in counter.slot_count:
			var at := counter.slot_position(i)
			if not area.has_point(Vector2(at.x, at.z)):
				outside.append(i)
		check("%s: every counter slot is inside the steal area" % tag, outside.is_empty(),
				"outside %s, area %s" % [outside, area])
		# The thief walks in straight from each edge to its gate, through
		# fences (it hops) but not through buildings.
		var blocked_ways: Array[int] = []
		for i in mini(thieves.edges.size(), thieves.gates.size()):
			var query := PhysicsRayQueryParameters3D.create(
					thieves.edges[i] + Vector3.UP, thieves.gates[i] + Vector3.UP, WORLD_MASK)
			if not space.intersect_ray(query).is_empty():
				blocked_ways.append(i)
		check("%s: the thieves' ways in don't go through a building" % tag, blocked_ways.is_empty(),
				"blocked %s" % [blocked_ways])

	# The elves start in the open.
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var stuck: Array[String] = []
	for marker in layout.elf_spawns():
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = sphere
		params.collision_mask = BLOCKING_MASK
		params.transform = Transform3D(Basis(), marker.global_position + Vector3(0, 0.5, 0))
		if not space.intersect_shape(params, 1).is_empty():
			stuck.append(str(marker.name))
	check("%s: two elf spawns, both clear of obstacles" % tag,
			layout.elf_spawns().size() == 2 and stuck.is_empty(), "stuck %s" % [stuck])
