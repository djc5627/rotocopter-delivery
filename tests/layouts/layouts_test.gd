extends GameTest
## Every layout the board's LayoutLoader lists is playable: five homes with
## the five roof colours, a shelf and a post office, every home's gate
## reachable on foot from the counter, every shelf slot inside the thieves'
## steal area, the thieves' ways in clear of buildings, and the elves' spawn
## points clear of obstacles. It prints each layout's walk distances (the
## same measure as the F3 labels) for the spec's log.
##
## Layouts are swapped in place (reload_on_switch off), saving the choice to
## a temporary file that's deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const SAVE_PATH := "user://layouts_test_choice.cfg"
## The five homes' roof colours, the same on every layout.
const ROOF_COLORS: Array[Color] = [
	Color(0.82, 0.18, 0.18), Color(0.98, 0.9, 0.15), Color(0.22, 0.66, 0.28),
	Color(0.56, 0.28, 0.78), Color(0.1, 0.66, 0.66),
]
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
const WORLD_MASK := 1
## Layouts the board must list, in order.
const EXPECTED_IDS: Array[String] = ["open", "far_side", "winding", "split"]


func run() -> void:
	RunState.reset()
	var level := load_level(LEVEL)
	remove_thieves()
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
	check("the board lists every layout, in order", ids == EXPECTED_IDS, "%s" % [ids])

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _check_layout(level: Node, layout: BoardLayout, thieves: ThiefSpawner) -> void:
	var tag := layout.display_name
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state

	# Homes, shelf and post office.
	var homes: Array[GreyboxHome] = []
	var post_office: GreyboxHome = null
	for node in layout.find_children("*", "GreyboxHome", true, false):
		if node.is_in_group(&"post_office"):
			post_office = node
		else:
			homes.append(node)
	var shelves := layout.find_children("*", "PackageShelf", true, false)
	check("%s: a post office and a shelf" % tag, post_office != null and shelves.size() == 1)
	check("%s: five homes" % tag, homes.size() == 5, "found %d" % homes.size())
	var missing: Array[Color] = []
	for want in ROOF_COLORS:
		var found := false
		for home in homes:
			if home.roof_color.is_equal_approx(want):
				found = true
		if not found:
			missing.append(want)
	check("%s: the five roof colours" % tag, missing.is_empty(), "missing %s" % [missing])
	check("%s: the run plays the layout's week" % tag,
			layout.plan != null and layout.plan.resource_path.ends_with("%s_week.tres" % layout.id))
	if shelves.is_empty():
		return
	var shelf := shelves.front() as PackageShelf

	# Every home reachable from the counter.
	var elf := get_first_node_in_group(&"players")
	var debug := DistanceDebug.new()
	var speed := debug.carry_speed(elf)
	var radius := debug.elf_radius(elf)
	debug.free()
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(DistanceDebug.gate_point(home))
	var distances := WalkDistances.measure(space, DistanceDebug.counter_point(shelf), gates,
			Rect2(-12, -9, 24, 18), radius)
	var unreachable: Array[String] = []
	var report: Array[String] = []
	for i in homes.size():
		report.append("%s %s" % [homes[i].name, DistanceDebug.label_text(distances[i], speed)])
		if distances[i] < 0.0:
			unreachable.append(str(homes[i].name))
	print("  %s walk distances: %s" % [tag, ", ".join(report)])
	check("%s: every home's gate can be walked to from the counter" % tag, unreachable.is_empty(),
			"no path to %s" % [unreachable])

	# The shelf within the thieves' reach.
	if thieves:
		var area := thieves.world_steal_area()
		var outside: Array[int] = []
		for i in shelf.slot_count:
			var at := shelf.slot_position(i)
			if not area.has_point(Vector2(at.x, at.z)):
				outside.append(i)
		check("%s: every shelf slot is inside the steal area" % tag, outside.is_empty(),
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
