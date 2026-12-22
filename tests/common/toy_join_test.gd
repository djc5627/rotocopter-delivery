extends GameTest
## ToyJoin draws a model's ToyParts as one mesh with the same shape, colours and
## gradients, leaves out what it should, and shares the mesh between copies.


func run() -> void:
	var world := make_world()
	await wait_frames(1)
	var model := _model()
	var size := _bounds(model)
	world.add_child(model)
	var joined := ToyJoin.join(model, [model.get_node("Hand")])

	check("it's one mesh under the root", joined != null and joined.get_parent() == model)
	check("it's as big as the parts were", joined.mesh.get_aabb().is_equal_approx(size),
			"%s, was %s" % [joined.mesh.get_aabb(), size])
	check("the joined parts draw nothing", (model.get_node("Base") as ToyPart).mesh == null
			and (model.get_node("Base/Knob") as ToyPart).mesh == null)
	check("a kept part, a hidden one and an internal one still draw",
			(model.get_node("Hand") as ToyPart).mesh != null and (model.get_node("Hidden") as ToyPart).mesh != null
			and (model.get_child(-1, true) as ToyPart).mesh != null)

	(model.get_node("Base") as ToyPart).color = Color.WHITE
	await wait_frames(2)
	check("a joined part doesn't come back when it's changed", (model.get_node("Base") as ToyPart).mesh == null)

	var arrays := joined.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var heights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var reds := 0
	var lowest := INF
	var highest := -INF
	for i in colors.size():
		if colors[i].is_equal_approx(Color.RED):
			reds += 1
			lowest = minf(lowest, heights[i].x)
			highest = maxf(highest, heights[i].x)
			if not is_equal_approx(heights[i].y, 0.4):
				reds = -100000
	check("the red part kept its colour and shade", reds == _vertex_count(ToyMesh.ball(0.1)), "%d vertices" % reds)
	check("and its gradient runs over its own height", is_zero_approx(lowest) and is_equal_approx(highest, 1.0),
			"%.2f to %.2f" % [lowest, highest])
	_check_normals(arrays)

	var twin := _model()
	world.add_child(twin)
	check("a copy shares the mesh", ToyJoin.join(twin, [twin.get_node("Hand")]).mesh == joined.mesh)
	var other := _model()
	(other.get_node("Base/Knob") as ToyPart).color = Color.BLUE
	world.add_child(other)
	check("one with another colour doesn't", ToyJoin.join(other, [other.get_node("Hand")]).mesh != joined.mesh)
	check("a node with no parts gives nothing", ToyJoin.join(world.get_child(0)) == null)


## Outward: for a squashed ball on its own, along the slope and not the stretch.
func _check_normals(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var worst := 1.0
	for i in points.size():
		if colors[i].is_equal_approx(Color.RED):
			var out := points[i] - Vector3(0.0, 1.2, 0.0)
			# The gradient of the ellipsoid it is.
			worst = minf(worst, normals[i].dot(Vector3(out.x / 4.0, out.y, out.z).normalized()))
	check("a stretched part's normals still point out", worst > 0.97, "worst %.3f" % worst)


func _model() -> Node3D:
	var model := Node3D.new()
	var base := ToyPart.box(Vector3(1, 0.4, 0.6), Color.GREEN, Vector3(0, 0.2, 0))
	base.name = "Base"
	model.add_child(base)
	var knob := ToyPart.ball(0.1, Color.RED, Vector3(0, 1.0, 0), Vector3(2, 1, 1), 0.4)
	knob.name = "Knob"
	base.add_child(knob)
	var hand := ToyPart.ball(0.1, Color.YELLOW, Vector3(3, 0, 0))
	hand.name = "Hand"
	model.add_child(hand)
	var hidden := ToyPart.ball(0.1, Color.YELLOW, Vector3(-3, 0, 0))
	hidden.name = "Hidden"
	hidden.visible = false
	model.add_child(hidden)
	model.add_child(ToyPart.ball(0.1, Color.YELLOW, Vector3(0, 5, 0)), false, Node.INTERNAL_MODE_BACK)
	return model


## What Base and Knob take up.
func _bounds(model: Node3D) -> AABB:
	var base := model.get_node("Base") as ToyPart
	var knob := model.get_node("Base/Knob") as ToyPart
	base.ensure_built()
	knob.ensure_built()
	return (base.transform * base.get_aabb()).merge(base.transform * knob.transform * knob.get_aabb())


func _vertex_count(mesh: Mesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
