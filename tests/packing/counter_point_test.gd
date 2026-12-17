extends GameTest
## F3's walks (DistanceDebug) start at the post office counter: 1 m in front
## of the PackageCounter's middle (its local +Z), on the ground. A board with
## a counter measures from it even if it still has a shelf; one with only a
## shelf measures from the shelf.
## Builds its own world at the origin: a floor, a counter turned a quarter
## turn (so its front is +X, and a wrong axis fails), a shelf elsewhere, one
## home, and a DistanceDebug.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const COUNTER_AT := Vector3(-4, 0, 3)
const SHELF_AT := Vector3(4, 0, 5)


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
	var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	shelf.position = SHELF_AT
	world.add_child(shelf)
	var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
	home.position = Vector3(0, 0, -6)
	world.add_child(home)
	var debug := DistanceDebug.new()
	world.add_child(debug)
	# With no layout loader it measures the homes under its owner.
	debug.owner = world
	await wait_frames(3)

	check("with only a shelf, walks start from the shelf", debug.start_node() == shelf,
			str(debug.start_node()))

	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	counter.rotation.y = PI * 0.5
	world.add_child(counter)
	await wait_frames(3)
	check("with a counter, walks start from the counter, not the shelf", debug.start_node() == counter,
			str(debug.start_node()))
	var point := DistanceDebug.counter_point(counter)
	var front := counter.global_basis.z
	var expected := COUNTER_AT + Vector3(front.x, 0, front.z).normalized()
	check("the counter point is 1 m in front of the counter's middle, on the ground",
			point.distance_to(expected) < 0.01 and absf(point.y) < 0.001
			and Vector2(point.x - COUNTER_AT.x, point.z - COUNTER_AT.z).length() > 0.99,
			"%s, expected %s" % [point, expected])

	# Measured on the next physics frame, as F3 does.
	debug.set_shown(true)
	await wait_frames(3)
	var points: PackedVector3Array = debug.results[0].points if debug.results.size() == 1 \
			else PackedVector3Array()
	var start_off := Vector2(points[0].x - point.x, points[0].z - point.z).length() if points.size() > 0 else INF
	check("F3's walk to the home starts at the counter point", points.size() >= 2
			and start_off <= debug.cell, "%d points, starts %.2f m off" % [points.size(), start_off])
	world.queue_free()
	await wait_frames(2)
