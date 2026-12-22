extends GameTest
## Delivery walks start at the post office counter: WalkDistances.counter_point
## is 1 m in front of the PackageCounter's middle (its local +Z), on the
## ground, and a walk from it to a home starts there.
## Builds its own world at the origin: a floor, a counter turned a quarter
## turn (so its front is +X, and a wrong axis fails) and one home.
## Also the counter's shelf, with 3 and with 5 slots: it reaches past the boxes on
## the outer slots, and its top is where they rest.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const COUNTER_AT := Vector3(-4, 0, 3)
const BOUNDS := Rect2(-12, -12, 24, 24)
const CELL := 0.25
const RADIUS := 0.32


func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.position = Vector3(0, 0, -6)
	world.add_child(home)
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	counter.rotation.y = PI * 0.5
	world.add_child(counter)
	await wait_frames(3)
	var point := WalkDistances.counter_point(counter)
	var front := counter.global_basis.z
	var expected := COUNTER_AT + Vector3(front.x, 0, front.z).normalized()
	check("the counter point is 1 m in front of the counter's middle, on the ground",
			point.distance_to(expected) < 0.01 and absf(point.y) < 0.001
			and Vector2(point.x - COUNTER_AT.x, point.z - COUNTER_AT.z).length() > 0.99,
			"%s, expected %s" % [point, expected])

	var routes := WalkDistances.routes(world.get_world_3d().direct_space_state, point,
			PackedVector3Array([WalkDistances.gate_point(home)]), BOUNDS, RADIUS, CELL)
	var points: PackedVector3Array = routes[0].points
	var start_off := Vector2(points[0].x - point.x, points[0].z - point.z).length() if points.size() > 0 else INF
	check("the walk to the home starts at the counter point", points.size() >= 2
			and start_off <= CELL, "%d points, starts %.2f m off" % [points.size(), start_off])
	for slots: int in [3, 5]:
		await _check_shelf(world, slots)
	world.queue_free()
	await wait_frames(2)


func _check_shelf(world: Node3D, slots: int) -> void:
	var tag := "%d slots" % slots
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.slot_count = slots
	counter.position = Vector3(8, 0, 8)
	counter.rotation.y = PI * 0.5
	world.add_child(counter)
	await wait_frames(1)
	var shape := counter.get_node(^"Body/Shape") as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	var expected := Vector3(slots * counter.slot_spacing, counter.counter_height, counter.counter_depth)
	check("%s: the collision is a box round the slots" % tag, size.is_equal_approx(expected)
			and shape.position.is_equal_approx(Vector3.UP * counter.counter_height * 0.5),
			"%s at %s" % [size, shape.position])

	var parts: Array[MeshInstance3D] = []
	_meshes(counter, parts)
	var planks: Array[AABB] = []
	var highest := -INF
	var lowest := INF
	for part in parts:
		var bounds := (counter.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()
		highest = maxf(highest, bounds.end.y)
		lowest = minf(lowest, bounds.position.y)
		if part is ToyPart and (part as ToyPart).shape == ToyPart.Shape.BOX:
			planks.append(bounds)
	check("%s: three planks" % tag, planks.size() == 3, "%d" % planks.size())
	# Past a box standing on the outer slot.
	var outer := absf(counter.to_local(counter.slot_position(slots - 1)).x) + 0.3
	for plank in planks:
		check("%s: a plank reaches past the outer slots" % tag, plank.position.x < -outer and plank.end.x > outer,
				"%.2f to %.2f m, boxes to %.2f" % [plank.position.x, plank.end.x, outer])
		check("%s: a plank's top is at counter_height" % tag, absf(plank.end.y - counter.counter_height) <= 0.02,
				"%.3f m" % plank.end.y)
	check("%s: nothing sticks up into the boxes" % tag, highest <= counter.counter_height + 0.02, "%.3f m" % highest)
	check("%s: it stands on the ground" % tag, absf(lowest) < 0.01, "%.3f m" % lowest)
	check("%s: it's few meshes" % tag, parts.size() <= 20, "%d" % parts.size())
	counter.free()


## Adds every showing mesh under [param node] to [param into], internal ones too.
func _meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	var mesh := node as MeshInstance3D
	if mesh and mesh.mesh and mesh.is_visible_in_tree():
		into.append(mesh)
	for child in node.get_children(true):
		_meshes(child, into)
