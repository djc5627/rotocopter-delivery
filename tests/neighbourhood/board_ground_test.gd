extends GameTest
## The ground: its plan of a layout (turned pieces, distances, homes, trees),
## which strips and patches it hides, how it follows a swapped layout, and its
## limits. Each part builds its own small layout.

const STRIP_SCENE := "res://world/neighbourhood/path_strip.tscn"
const PATCH_SCENE := "res://world/neighbourhood/ground_patch.tscn"
const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const POND_SCENE := "res://world/neighbourhood/pond.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"

var holder: Node3D
var layout: Node3D
var ground: BoardGround


func run() -> void:
	await _turned_pieces()
	await _distances()
	await _homes_and_trees()
	await _hides_what_it_draws()
	await _swapped_layout()
	await _too_many()
	await _empty()


func _turned_pieces() -> void:
	await _build()
	var strip := _add(STRIP_SCENE, Vector3(2, 0, -3), 90.0) as PathStrip
	strip.length = 6.0
	strip.width = 1.0
	var patch := _add(PATCH_SCENE, Vector3(-4, 0, 1), -90.0) as GroundPatch
	patch.size = Vector2(3, 5)
	patch.color = Color.REBECCA_PURPLE
	var creek := _add(CREEK_SCENE, Vector3(0, 0, 8), 180.0) as Creek
	var plan := GroundPlan.of(layout)
	check("a strip turned a quarter turn is long along X", plan.paths.size() == 1
			and plan.paths[0].is_equal_approx(Vector4(2, -3, strip.length * 0.5, strip.width * 0.5)), "%s" % [plan.paths])
	check("a turned patch's rectangle and colour", plan.zones.size() == 1
			and plan.zones[0].is_equal_approx(Vector4(-4, 1, patch.size.y * 0.5, patch.size.x * 0.5))
			and plan.zone_colors[0].is_equal_approx(patch.color), "%s, %s" % [plan.zones, plan.zone_colors])
	check("a creek turned half round is still long along Z", plan.creeks.size() == 1
			and plan.creeks[0].is_equal_approx(Vector4(0, 8, creek.width * 0.5, creek.length * 0.5)), "%s" % [plan.creeks])


func _distances() -> void:
	await _build()
	var strip := _add(STRIP_SCENE, Vector3(-5, 0, 0)) as PathStrip
	var creek := _add(CREEK_SCENE, Vector3(5, 0, 0)) as Creek
	var pond := _add(POND_SCENE, Vector3(0, 0, 12)) as Pond
	var plan := GroundPlan.of(layout)
	var on_strip := plan.path_distance(strip.position)
	# Height doesn't count.
	var by_strip := plan.path_distance(strip.position + Vector3(strip.width * 0.5 + 1.0, 3, 0))
	check("path_distance is half the width in on a strip", is_equal_approx(on_strip, -strip.width * 0.5), "%.2f" % on_strip)
	check("and 1 m beside it", is_equal_approx(by_strip, 1.0), "%.2f" % by_strip)
	var in_creek := plan.water_distance(creek.position)
	var by_creek := plan.water_distance(creek.position + Vector3.LEFT * (creek.width * 0.5 + 1.0))
	check("water_distance is negative in a creek, 1 m beside it", in_creek < 0.0
			and is_equal_approx(by_creek, 1.0), "%.2f, %.2f" % [in_creek, by_creek])
	var in_pond := plan.water_distance(pond.position)
	# Diagonally: a square round the pond would give less.
	var by_pond := plan.water_distance(pond.position + Vector3(1, 0, 1).normalized() * (pond.radius + 1.0))
	check("and the same for a pond, which is round", is_equal_approx(in_pond, -pond.radius)
			and is_equal_approx(by_pond, 1.0), "%.2f, %.2f" % [in_pond, by_pond])


func _homes_and_trees() -> void:
	await _build()
	var home := _add(HOME_SCENE, Vector3(-6, 0, 0), 90.0) as Home
	home.width = 2.0
	home.depth = 4.0
	var tree := _add(TREE_SCENE, Vector3(6, 0, 0)) as Node3D
	ground.refresh()
	var plan := ground.plan
	var inside := plan.solid_distance(home.to_global(Vector3(0, 0, -home.depth * 0.5)))
	var behind := plan.solid_distance(home.to_global(Vector3(0, 0, -home.depth - 1.0)))
	var on_step := plan.solid_distance(home.to_global(Vector3(0, 0, home.doorstep_depth * 0.5)))
	check("solid_distance follows a turned home's walls, behind its front", is_equal_approx(inside, -home.width * 0.5)
			and is_equal_approx(behind, 1.0), "%.2f, %.2f" % [inside, behind])
	check("and its doorstep", on_step < 0.0, "%.2f" % on_step)
	var in_tree := plan.solid_distance(tree.position)
	var by_tree := plan.solid_distance(tree.position + Vector3.BACK * 2.0)
	check("and a tree", in_tree < 0.0 and by_tree > 1.0 and by_tree < 2.0, "%.2f, %.2f" % [in_tree, by_tree])
	check("each gets one dark patch", _count(&"dark_patch_count") == 2, "%d" % _count(&"dark_patch_count"))


func _hides_what_it_draws() -> void:
	await _build()
	var strip := _add(STRIP_SCENE, Vector3.ZERO, 90.0) as PathStrip
	var patch := _add(PATCH_SCENE, Vector3(5, 0, 5)) as GroundPatch
	var turned_strip := _add(STRIP_SCENE, Vector3(-5, 0, 0), 30.0) as PathStrip
	var turned_patch := _add(PATCH_SCENE, Vector3(-5, 0, 9), 30.0) as GroundPatch
	check("setup: they all show before a refresh", strip.visible and patch.visible)
	ground.refresh()
	check("the strip and patch it draws are hidden", not strip.visible and not patch.visible)
	check("ones turned 30 degrees keep their own mesh, and aren't drawn", turned_strip.visible and turned_patch.visible
			and _count(&"path_count") == 1 and _count(&"zone_count") == 1,
			"%d paths, %d zones" % [_count(&"path_count"), _count(&"zone_count")])
	# Hidden pieces are still part of the layout.
	turned_strip.rotation.y = 0.0
	strip.rotation.y = deg_to_rad(45.0)
	ground.refresh()
	check("a second refresh follows pieces that were turned", not turned_strip.visible and strip.visible
			and _count(&"path_count") == 1 and _count(&"zone_count") == 1)


## Swapped as LayoutLoader does it, and with the old layout still in the tree,
## waiting to be deleted.
func _swapped_layout() -> void:
	for removed_first: bool in [true, false]:
		await _build()
		_add(STRIP_SCENE, Vector3.ZERO)
		ground.refresh()
		check("setup: one path", _count(&"path_count") == 1)
		var refreshes := [0]
		ground.refreshed.connect(func() -> void: refreshes[0] += 1)
		var old := layout
		if removed_first:
			holder.remove_child(old)
		old.queue_free()
		layout = Node3D.new()
		for i in 3:
			_add(STRIP_SCENE, Vector3(i * 3.0, 0, 0))
		holder.add_child(layout)
		await wait_frames(2)
		check("a new layout is read without being asked (old one %s)" % ("removed" if removed_first else "queued"),
				_count(&"path_count") == 3 and ground.plan.paths.size() == 3, "%d paths" % _count(&"path_count"))
		check("once", refreshes[0] == 1, "%d times" % refreshes[0])


func _too_many() -> void:
	await _build()
	var strips: Array[PathStrip] = []
	for i in BoardGround.MAX_PATHS + 1:
		strips.append(_add(STRIP_SCENE, Vector3(i * 2.0, 0, 0)) as PathStrip)
	ground.refresh()
	var rects: PackedVector4Array = _material().get_shader_parameter(&"paths")
	check("of 17 strips, 16 are drawn", _count(&"path_count") == BoardGround.MAX_PATHS
			and rects.size() == BoardGround.MAX_PATHS, "%d, %d" % [_count(&"path_count"), rects.size()])
	check("and the last keeps its own mesh", strips[-1].visible and not strips[-2].visible)
	check("but it's still in the plan", ground.plan.path_distance(strips[-1].position) < 0.0)


func _empty() -> void:
	await _build()
	ground.refresh()
	check("an empty layout draws no pond, and is far from everything", _count(&"pond_count") == 0
			and is_inf(ground.plan.water_distance(Vector3.ZERO)) and is_inf(ground.plan.path_distance(Vector3.ZERO)))
	ground.layout_root = null
	ground.refresh()
	check("so does no layout_root", _count(&"path_count") == 0 and ground.plan != null)


func _material() -> ShaderMaterial:
	return (ground.mesh as PlaneMesh).material as ShaderMaterial


func _count(uniform: StringName) -> int:
	return int(_material().get_shader_parameter(uniform))


## Adds a piece to the layout, turned [param degrees] about Y.
func _add(path: String, at: Vector3, degrees := 0.0) -> Node:
	var piece := add_scene(path, at, layout) as Node3D
	piece.rotation.y = deg_to_rad(degrees)
	return piece


## An empty layout under a holder, as on the board, and a ground reading it.
func _build() -> void:
	if is_instance_valid(holder):
		holder.free()
		ground.free()
	holder = Node3D.new()
	root.add_child(holder)
	layout = Node3D.new()
	holder.add_child(layout)
	ground = BoardGround.new()
	ground.layout_root = holder
	root.add_child(ground)
	await wait_frames(2)
