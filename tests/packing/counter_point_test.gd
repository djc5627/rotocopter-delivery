extends GameTest
## Delivery walks start at the post office counter: WalkDistances.counter_point
## is 1 m in front of the PackageCounter's middle (its local +Z), on the
## ground, and a walk from it to a home starts there.
## Builds its own world at the origin: a floor, a counter turned a quarter
## turn (so its front is +X, and a wrong axis fails) and one home.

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
	world.queue_free()
	await wait_frames(2)
