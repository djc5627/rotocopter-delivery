extends GameTest
## The ground's decoration on the Wild board: how much is placed and where, what
## it keeps clear of, that it's the same for the same seed without touching the
## global random numbers, and that it follows the ground. Uses the board's own
## BoardGround and GroundScatter if it has them.

## Clumps are beside something: no piece is further than this from a path, a
## home or tree, or the board's edge, in m.
const BESIDE := 1.5
## Every home has a piece within this of its walls, in m.
const BY_HOME := 1.3
## Pieces may stand this much nearer than the clearance (rounding), in m.
const SLACK := 0.001

var board: Node
var layout: BoardLayout
var ground: BoardGround
var scatter: GroundScatter


func run() -> void:
	board = load_level()
	await wait_frames(3)
	layout = board.find_children("*", "BoardLayout", true, false)[0] as BoardLayout
	_find_or_add()
	await wait_frames(3)

	_amounts()
	_clear_ground()
	_clumps()
	_spots()
	_keep_clear()
	_same_seed()
	_global_random()
	await _follows_the_ground()
	await _late_and_tiny()


func _find_or_add() -> void:
	var grounds := board.find_children("*", "BoardGround", true, false)
	if grounds:
		ground = grounds[0] as BoardGround
	else:
		ground = BoardGround.new()
		ground.layout_root = layout.get_parent() as Node3D
		board.add_child(ground)
	var scatters := board.find_children("*", "GroundScatter", true, false)
	if scatters:
		scatter = scatters[0] as GroundScatter
	else:
		scatter = GroundScatter.new()
		scatter.ground = ground
		# Its places don't depend on where the node is.
		scatter.position = Vector3(3, 2, 1)
		board.add_child(scatter)


func _amounts() -> void:
	var asked := {
		GroundScatter.Kind.TUFT: scatter.tufts,
		GroundScatter.Kind.FLOWER: scatter.flowers,
		GroundScatter.Kind.PEBBLE: scatter.pebbles,
	}
	var total := 0
	for kind: GroundScatter.Kind in asked:
		var placed := scatter.transforms(kind)
		total += placed.size()
		check("at least 80%% of the %ss are placed, and no more than asked" % _kind_name(kind),
				asked[kind] > 0 and placed.size() >= asked[kind] * 0.8 and placed.size() <= asked[kind],
				"%d of %d" % [placed.size(), asked[kind]])
	var drawn := 0
	var tallest := 0.0
	var shadows := 0
	for shown in _drawn():
		drawn += shown.multimesh.instance_count
		tallest = maxf(tallest, shown.multimesh.mesh.get_aabb().end.y * GroundScatter.SCALE_MAX)
		shadows += int(shown.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check("all of them are drawn, and positions() gives them all", drawn == total
			and scatter.positions().size() == total, "%d drawn, %d placed" % [drawn, total])
	check("none can be over 0.3 m tall", tallest > 0.0 and tallest <= 0.3, "%.3f m" % tallest)
	check("and they cast no shadow", shadows == 0)
	check("in world space, on the ground", scatter.positions().all(func(at: Vector3) -> bool:
			return is_equal_approx(at.y, ground.global_position.y))
			and (_drawn()[0].global_transform.is_equal_approx(Transform3D.IDENTITY)))


func _clear_ground() -> void:
	var plan := ground.plan
	var path := INF
	var water := INF
	var solid := INF
	for at in scatter.positions():
		path = minf(path, plan.path_distance(at))
		water = minf(water, plan.water_distance(at))
		solid = minf(solid, plan.solid_distance(at))
	check("nothing on a path, wobble and all", plan.paths.size() > 0 and path > ground.path_wobble, "%.2f m" % path)
	check("nothing in the water or on its bank", plan.creeks.size() > 0 and plan.ponds.size() > 0
			and water > ground.bank_width, "%.2f m" % water)
	check("nothing in a home or tree", plan.solids.size() > 0 and solid > 0.0, "%.2f m" % solid)
	# Wild's bridges are over water and paths, which are clear anyway, so one is
	# moved to where something stands.
	var bridge := get_nodes_in_group(&"bridges")[0] as Bridge
	var was := bridge.global_position
	bridge.global_position = scatter.positions()[0]
	ground.refresh()
	var on_bridge := scatter.positions().filter(bridge.covers)
	check("nothing on a bridge moved onto a piece", on_bridge.is_empty() and scatter.positions().size() > 0, "%s" % [on_bridge])
	bridge.global_position = was
	ground.refresh()


func _clumps() -> void:
	var half := ground.board_size * 0.5
	var furthest := 0.0
	for at in scatter.positions():
		var from_middle := (Vector2(at.x, at.z) - ground.board_center).abs()
		var edge := minf(half.x - from_middle.x, half.y - from_middle.y)
		furthest = maxf(furthest, minf(edge, minf(ground.plan.path_distance(at), ground.plan.solid_distance(at))))
	check("everything is beside a path, home, tree or the board's edge", furthest < BESIDE, "%.2f m" % furthest)
	var bare: Array[String] = []
	var homes := layout.find_children("*", "Home", true, false)
	for home: Home in homes:
		var walls := Rect2(-home.width * 0.5, -home.depth, home.width, home.depth).grow(BY_HOME)
		if not scatter.positions().any(func(at: Vector3) -> bool:
				var local := home.to_local(at)
				return walls.has_point(Vector2(local.x, local.z))):
			bare.append(home.name)
	check("every home has something growing by it", homes.size() > 0 and bare.is_empty(), "bare: %s" % [bare])


## Wild's own elf spawns are in the post office, which is kept clear anyway, so
## one is moved to where something stands.
func _spots() -> void:
	var spawns := layout.elf_spawns()
	var homes := layout.find_children("*", "Home", true, false)
	check("setup: the board has spawns and homes", spawns.size() > 0 and homes.size() > 0)
	var nearest := INF
	for spawn in spawns:
		nearest = minf(nearest, _nearest_to(spawn.global_position))
	check("clear of the elf spawns", nearest >= scatter.spot_clearance - SLACK, "%.2f m" % nearest)
	nearest = INF
	for home: Home in homes:
		nearest = minf(nearest, _nearest_to(home.customer_spot().origin))
	check("clear of the customer spots", nearest >= scatter.spot_clearance - SLACK, "%.2f m" % nearest)

	var spawn := spawns[0]
	var was := spawn.global_position
	spawn.global_position = scatter.positions()[0]
	ground.refresh()
	nearest = _nearest_to(spawn.global_position)
	check("a spawn moved onto a piece is clear after a refresh", nearest >= scatter.spot_clearance - SLACK, "%.2f m" % nearest)
	spawn.global_position = was
	ground.refresh()


func _keep_clear() -> void:
	var was := scatter.keep_clear
	var inside := func(rect: Rect2) -> int:
		return scatter.positions().filter(func(at: Vector3) -> bool: return rect.has_point(Vector2(at.x, at.z))).size()
	check("setup: something is kept clear", was.size() > 0)
	for rect in was:
		check("nothing in keep_clear", inside.call(rect) == 0)
	var at := scatter.positions()[0]
	var round_piece := Rect2(at.x - 1.0, at.z - 1.0, 2.0, 2.0)
	check("setup: a piece in the new rectangle", inside.call(round_piece) > 0)
	scatter.keep_clear = was + ([round_piece] as Array[Rect2])
	scatter.rebuild()
	check("nor in one put round a piece", inside.call(round_piece) == 0 and scatter.positions().size() > 0)
	scatter.keep_clear = was
	scatter.rebuild()


func _same_seed() -> void:
	var before := scatter.positions()
	scatter.rebuild()
	check("the same seed gives the same places", before.size() > 0 and scatter.positions() == before)
	scatter.scatter_seed += 1
	scatter.rebuild()
	check("another seed gives others", scatter.positions() != before)
	scatter.scatter_seed -= 1
	scatter.rebuild()


func _global_random() -> void:
	seed(1)
	var expected := randf()
	seed(1)
	scatter.rebuild()
	var got := randf()
	check("the global random numbers aren't touched", got == expected and scatter.positions().size() > 0,
			"%f, %f" % [got, expected])


func _follows_the_ground() -> void:
	var before := scatter.positions()
	ground.refresh()
	check("a refresh of the same layout puts everything back", scatter.positions() == before)
	await wait_frames(2)
	check("and leaves nothing old behind", scatter.get_children(true).size() == 1
			and _drawn().size() == 2 + scatter.flower_colors.size(),
			"%d holders, %d meshes" % [scatter.get_children(true).size(), _drawn().size()])
	var strip := add_scene("res://world/neighbourhood/path_strip.tscn", before[0], layout) as PathStrip
	check("setup: a new path lies over a piece", GroundPlan.of(layout).path_distance(before[0]) < 0.0)
	ground.refresh()
	var nearest := INF
	for at in scatter.positions():
		nearest = minf(nearest, ground.plan.path_distance(at))
	check("a new path is cleared", nearest > 0.0, "%.2f m" % nearest)
	strip.free()
	ground.refresh()


## One added after the ground refreshed, and one with nowhere to put anything.
func _late_and_tiny() -> void:
	var expected := scatter.positions()
	var late := GroundScatter.new()
	# Set up like the board's, however that's tuned.
	for property in late.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_EDITOR:
			late.set(property.name, scatter.get(property.name))
	board.add_child(late)
	await wait_frames(2)
	check("one added after the ground refreshed is placed the same", late.positions() == expected,
			"%d pieces" % late.positions().size())
	late.free()

	var tiny := BoardGround.new()
	tiny.board_size = Vector2(1, 1)
	tiny.board_center = Vector2(40, 40)
	root.add_child(tiny)
	var crowded := GroundScatter.new()
	crowded.ground = tiny
	root.add_child(crowded)
	await wait_frames(2)
	check("a tiny board gets what fits, and doesn't hang", crowded.positions().size() > 0
			and crowded.positions().size() < crowded.tufts, "%d pieces" % crowded.positions().size())


## The MultiMeshes shown now.
func _drawn() -> Array[MultiMeshInstance3D]:
	var found: Array[MultiMeshInstance3D] = []
	for holder in scatter.get_children(true):
		for child in holder.get_children():
			if child is MultiMeshInstance3D:
				found.append(child)
	return found


## Flat distance from [param spot] to the nearest piece.
func _nearest_to(spot: Vector3) -> float:
	var nearest := INF
	for at in scatter.positions():
		nearest = minf(nearest, flat(at - spot).length())
	return nearest


func _kind_name(kind: GroundScatter.Kind) -> String:
	return (GroundScatter.Kind.keys()[kind] as String).to_lower()
