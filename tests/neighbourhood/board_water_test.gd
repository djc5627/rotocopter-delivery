extends GameTest
## The board's water: each creek's flow in the plan, which pieces it hides and
## shows again, how it follows a swapped layout, its limits, and where the lily
## pads go. All but the last part build their own small layout; the last uses the
## real board.

const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const POND_SCENE := "res://world/neighbourhood/pond.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"

var holder: Node3D
var layout: Node3D
var water: BoardWater


func run() -> void:
	await _flows()
	await _hides_and_shows()
	await _swapped_layout()
	await _limits()
	await _surface()
	await _lilies_keep_off()
	await _on_the_board()


func _flows() -> void:
	await _build()
	# First, so the flows would be one out if it were counted.
	_add(CREEK_SCENE, Vector3(-9, 0, 0), 30.0)
	var straight := _add(CREEK_SCENE, Vector3.ZERO) as Creek
	var turned := _add(CREEK_SCENE, Vector3(6, 0, 0), 90.0) as Creek
	straight.push_speed = 0.7
	turned.push_speed = 2.3
	water.refresh()
	var flows := water.plan.creek_flows
	check("a creek flows along -Z at its push_speed", flows.size() == 2
			and flows[0].is_equal_approx(Vector3(0, -1, straight.push_speed)), "%s" % [flows])
	check("one turned a quarter turn flows along X", flows.size() == 2
			and flows[1].is_equal_approx(Vector3(-1, 0, turned.push_speed)), "%s" % [flows])
	var drawn: PackedVector3Array = _uniform(&"flows")
	var rects: PackedVector4Array = _uniform(&"creeks")
	check("the shader gets each one's flow with its rectangle", _uniform(&"creek_count") == 2
			and drawn[1].is_equal_approx(flows[1])
			and is_equal_approx(rects[1].x, turned.position.x), "%s, %s" % [drawn[1], rects[1]])


func _hides_and_shows() -> void:
	await _build()
	var creek := _add(CREEK_SCENE, Vector3.ZERO, 90.0) as Creek
	var pond := _add(POND_SCENE, Vector3(8, 0, 0)) as Pond
	var askew := _add(CREEK_SCENE, Vector3(0, 0, 9), 30.0) as Creek
	check("setup: their own meshes show before a refresh", _shows(creek) and _shows(pond) and _shows(askew))
	water.refresh()
	check("the creek's and pond's own meshes hide while it draws them", not _shows(creek) and not _shows(pond))
	check("a creek turned 30 degrees keeps its own", _shows(askew) and _uniform(&"creek_count") == 1)
	var old_mesh := creek.get_child(0, true)
	creek.length += 1.0
	pond.radius += 0.5
	await wait_frames(2)
	check("they stay hidden when they rebuild their meshes", not is_instance_valid(old_mesh)
			and not _shows(creek) and not _shows(pond))
	# Their physics doesn't mind.
	check("and are still water", creek.contains(creek.position) and pond.contains(pond.position)
			and pond.collision_layer == Pond.FENCE_LAYER)
	askew.rotation.y = 0.0
	creek.rotation.y = deg_to_rad(45.0)
	water.refresh()
	check("a second refresh follows pieces that were turned", not _shows(askew) and _shows(creek))

	root.remove_child(water)
	check("taken out of the tree, it shows them again", _shows(askew) and _shows(pond))
	root.add_child(water)
	await wait_frames(2)
	check("and put back, it hides them", not _shows(askew) and not _shows(pond))
	water.free()
	check("freed, it shows them again", _shows(askew) and _shows(pond))


## Swapped as LayoutLoader does it, and with the old layout still in the tree,
## waiting to be deleted.
func _swapped_layout() -> void:
	for removed_first: bool in [true, false]:
		await _build()
		_add(CREEK_SCENE, Vector3.ZERO)
		_add(POND_SCENE, Vector3(8, 0, 0))
		water.refresh()
		check("setup: one creek and a pond", _uniform(&"creek_count") == 1 and _uniform(&"pond_count") == 1
				and water.lily_pads().size() > 0)
		var old := layout
		if removed_first:
			holder.remove_child(old)
		old.queue_free()
		layout = Node3D.new()
		var creeks: Array[Creek] = []
		for i in 3:
			creeks.append(_add(CREEK_SCENE, Vector3(i * 4.0, 0, 0)) as Creek)
		holder.add_child(layout)
		await wait_frames(2)
		var how := "removed" if removed_first else "queued"
		check("a new layout is drawn without being asked (old one %s)" % how, _uniform(&"creek_count") == 3
				and creeks.all(func(creek: Creek) -> bool: return not _shows(creek)),
				"%d creeks" % _uniform(&"creek_count"))
		check("with no pond, and no lily pads left over", _uniform(&"pond_count") == 0
				and water.lily_pads().is_empty(), "%d pads" % water.lily_pads().size())


func _limits() -> void:
	await _build()
	var creeks: Array[Creek] = []
	for i in BoardGround.MAX_CREEKS + 1:
		creeks.append(_add(CREEK_SCENE, Vector3(i * 3.0, 0, 0)) as Creek)
	var ponds: Array[Pond] = []
	for i in BoardGround.MAX_PONDS + 1:
		ponds.append(_add(POND_SCENE, Vector3(i * 8.0, 0, 12)) as Pond)
	water.refresh()
	var flows: PackedVector3Array = _uniform(&"flows")
	check("it draws no more creeks than the shader can", _uniform(&"creek_count") == BoardGround.MAX_CREEKS
			and flows.size() == BoardGround.MAX_CREEKS, "%d, %d" % [_uniform(&"creek_count"), flows.size()])
	check("and the last creek and pond keep their own meshes", _shows(creeks[-1]) and not _shows(creeks[-2])
			and _shows(ponds[-1]) and not _shows(ponds[-2]))


## The surface covers all the water in the world, wherever the node is.
func _surface() -> void:
	await _build()
	check("an empty layout has no surface", water.mesh == null)
	water.position = Vector3(-3, 0.5, 2)
	var creek := _add(CREEK_SCENE, Vector3(-4, 0, 1), 90.0) as Creek
	var pond := _add(POND_SCENE, Vector3(5, 0, 3)) as Pond
	water.refresh()
	var bounds := water.global_transform * water.get_aabb()
	var west := creek.position.x - creek.length * 0.5
	var east := pond.position.x + pond.radius
	check("the surface reaches past the creek and the pond, but not far",
			bounds.position.x < west and bounds.position.x > west - 1.0
			and bounds.end.x > east and bounds.end.x < east + 1.0, "%s" % bounds)
	water.layout_root = null
	await wait_frames(2)
	check("with no layout_root it's gone, and the pieces show", water.mesh == null and _shows(creek) and _shows(pond))


## With a creek's mouth and a fishing spot, over several seeds, so it isn't one
## lucky layout.
func _lilies_keep_off() -> void:
	await _build()
	var pond := _add(POND_SCENE, Vector3(3, 0, -2)) as Pond
	var creek := _add(CREEK_SCENE, pond.position + Vector3(0, 0, -pond.radius - 1.0), 180.0) as Creek
	var spot := _add(SPOT_SCENE, pond.position + Vector3(-pond.radius - 0.5, 0, 0), -90.0) as FishingSpot
	check("setup: the creek runs in and the bobber is over the pond",
			pond.contains(creek.to_global(Vector3(0, 0, -creek.length * 0.5)))
			and pond.contains(spot.bobber().global_position))
	var fewest := water.lily_count
	var trouble := ""
	for lily_seed in 30:
		water.lily_seed = lily_seed
		water.refresh()
		fewest = mini(fewest, water.lily_pads().size())
		trouble += _pad_trouble(pond, [creek], spot)
	check("every seed finds room for all the pads", fewest == water.lily_count and fewest > 0, "%d" % fewest)
	check("no pad touches the bank, the creek's mouth, the jetty or the bobber", trouble == "", trouble)
	var before := water.lily_pads()
	water.refresh()
	check("the same seed gives the same places", water.lily_pads() == before)
	water.lily_seed += 1
	water.refresh()
	check("another seed gives others", water.lily_pads() != before)
	pond.radius = 0.3
	water.refresh()
	check("a pond too small for them has none", water.lily_pads().is_empty())


func _on_the_board() -> void:
	holder.free()
	water.free()
	var level := load_level()
	await wait_frames(3)
	var found := level.find_children("*", "BoardWater", true, false)
	if found:
		water = found[0] as BoardWater
	else:
		water = BoardWater.new()
		water.layout_root = level.get_node("Layout") as Node3D
		level.add_child(water)
		await wait_frames(2)
	var creeks := level.find_children("*", "Creek", true, false)
	var pond := level.find_children("*", "Pond", true, false)[0] as Pond
	var spot := level.find_children("*", "FishingSpot", true, false)[0] as FishingSpot
	check("on the board it draws every creek and the pond", creeks.size() > 0
			and _uniform(&"creek_count") == creeks.size() and _uniform(&"pond_count") == 1 and not _shows(pond)
			and creeks.all(func(creek: Creek) -> bool: return not _shows(creek)),
			"%d of %d creeks" % [_uniform(&"creek_count"), creeks.size()])
	var trouble := _pad_trouble(pond, creeks, spot)
	check("its lily pads keep off everything", water.lily_pads().size() == water.lily_count and trouble == "",
			"%d pads %s" % [water.lily_pads().size(), trouble])
	seed(TEST_SEED)
	var expected := randi()
	seed(TEST_SEED)
	water.refresh()
	check("and placing them leaves the level's random rolls alone", randi() == expected)


## What's wrong with where the pads are, or "".
func _pad_trouble(pond: Pond, creeks: Array, spot: FishingSpot) -> String:
	# The deck, its posts and the bucket.
	var wood := spot.get_node("Jetty/Still/Joined") as MeshInstance3D
	var jetty := wood.global_transform * wood.get_aabb()
	var bobber := flat(spot.bobber().global_position)
	var trouble := ""
	for pad in water.lily_pads():
		var at := flat(pad.origin)
		var size := pad.basis.get_scale().x
		if at.distance_to(flat(pond.global_position)) + size > pond.radius - water.water_wobble:
			trouble += "over the bank at %s; " % at
		for creek: Creek in creeks:
			var local := creek.to_local(at)
			if absf(local.x) < creek.width * 0.5 + size and absf(local.z) < creek.length * 0.5 + size:
				trouble += "in the creek's mouth at %s; " % at
		if jetty.grow(size).has_point(Vector3(at.x, jetty.get_center().y, at.z)):
			trouble += "under the jetty at %s; " % at
		if at.distance_to(bobber) < size + 0.2:
			trouble += "on the bobber at %s; " % at
	return trouble


## True if the piece's own water mesh can be seen.
func _shows(piece: Node3D) -> bool:
	return (piece.get_child(0, true) as MeshInstance3D).is_visible_in_tree()


func _uniform(uniform: StringName) -> Variant:
	return water._material.get_shader_parameter(uniform)


## Adds a piece to the layout, turned [param degrees] about Y.
func _add(path: String, at: Vector3, degrees := 0.0) -> Node:
	var piece := add_scene(path, at, layout) as Node3D
	piece.rotation.y = deg_to_rad(degrees)
	return piece


## An empty layout under a holder, as on the board, and a water reading it.
func _build() -> void:
	if is_instance_valid(holder):
		holder.free()
	if is_instance_valid(water):
		water.free()
	holder = Node3D.new()
	root.add_child(holder)
	layout = Node3D.new()
	holder.add_child(layout)
	water = BoardWater.new()
	water.layout_root = holder
	root.add_child(water)
	await wait_frames(2)
