extends GameTest
## Walk distances (WalkDistances on a grid round the obstacles) and the F3
## labels (DistanceDebug). In open ground a 6 m walk, straight or diagonal,
## measures about 6 m; a hedge across the way with its end open makes the
## walk go round its end; a point boxed in by hedges has no path. On the
## greybox board, F3 puts a label over each of the layout's homes whose
## time is the distance at the elf's carrying speed and a line in its roof
## colour along the walk, and F3 (or D-pad down) again takes them down. The
## walk round a hedge is a line from start to end as long as the distance,
## round the hedge's open end; a boxed-in point has no line.
## The small worlds are a flat floor (top at y 0) and hedges, measured over
## BOUNDS.

const HEDGE_SCENE := "res://world/neighbourhood/hedge.tscn"
const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const BOUNDS := Rect2(-8, -8, 16, 16)
const ELF_RADIUS := 0.32  # the elf's capsule (elf.tscn)
## A carrying scale that isn't the elf's default, so a hard-coded speed fails.
const TEST_CARRY_SCALE := 0.4

var world: Node3D


func run() -> void:
	await _open_ground()
	await _round_a_hedge()
	await _boxed_in()
	await _f3_labels()


## 6 m along an axis and 6 m on a diagonal both measure about 6 m.
func _open_ground() -> void:
	await _build_world()
	var from := Vector3(-2, 0, -2)
	var targets := PackedVector3Array([Vector3(4, 0, -2), Vector3(2.25, 0, 2.25)])
	var got := _measure(from, targets)
	for i in targets.size():
		var straight := Vector2(targets[i].x - from.x, targets[i].z - from.z).length()
		check("open ground: %s is about its straight %.2f m" % ["axis" if i == 0 else "diagonal", straight],
				got[i] > 0.0 and absf(got[i] - straight) <= straight * 0.05,
				"measured %.2f m" % got[i])


## A hedge across the straight line, open at one end: the walk goes round
## that end, past its corners at the walker's radius.
func _round_a_hedge() -> void:
	await _build_world()
	# From x -8 (the bounds' edge, so the only way round is the +x end) to 0.
	var hedge := _add_hedge(Vector3(-4, 0, 0), 8.0, 0.0)
	await wait_frames(2)
	var from := Vector3(-3, 0, 3.5)
	var to := Vector3(-3, 0, -3.5)
	var got := _measure(from, PackedVector3Array([to]))[0]
	var straight := from.distance_to(to)
	var end_x := hedge.position.x + hedge.length * 0.5 + ELF_RADIUS
	var side := hedge.thickness * 0.5 + ELF_RADIUS
	var corner_a := Vector3(end_x, 0, side)
	var corner_b := Vector3(end_x, 0, -side)
	var detour := from.distance_to(corner_a) + corner_a.distance_to(corner_b) + corner_b.distance_to(to)
	check("a hedge across the way makes the walk longer than straight", got > straight + 1.0,
			"%.2f m against %.2f m straight" % [got, straight])
	check("it matches the walk round the hedge's end", absf(got - detour) <= detour * 0.1,
			"measured %.2f m, detour %.2f m" % [got, detour])
	var route: Dictionary = WalkDistances.routes(world.get_world_3d().direct_space_state, from,
			PackedVector3Array([to]), BOUNDS, ELF_RADIUS)[0]
	var points: PackedVector3Array = route.points
	check("the route's distance is measure()'s", is_equal_approx(route.distance, got),
			"%.2f against %.2f" % [route.distance, got])
	check("the route runs from start to end", points.size() >= 3
			and _flat(points[0]).distance_to(_flat(from)) < 0.01
			and _flat(points[points.size() - 1]).distance_to(_flat(to)) < 0.01,
			"%d points" % points.size())
	var walked := 0.0
	var max_x := -INF
	for i in points.size():
		max_x = maxf(max_x, points[i].x)
		if i > 0:
			walked += points[i - 1].distance_to(points[i])
	check("the route is as long as the distance", absf(walked - got) < 0.01,
			"line %.2f m, distance %.2f m" % [walked, got])
	check("the route goes round the hedge's open end", max_x >= end_x - 0.3,
			"reaches x %.2f, end at %.2f" % [max_x, end_x])


## A point boxed in by four hedges can't be reached; one outside can.
func _boxed_in() -> void:
	await _build_world()
	var half := 1.5
	var length := half * 2.0 + 0.6
	_add_hedge(Vector3(0, 0, -half), length, 0.0)
	_add_hedge(Vector3(0, 0, half), length, 0.0)
	_add_hedge(Vector3(-half, 0, 0), length, PI * 0.5)
	_add_hedge(Vector3(half, 0, 0), length, PI * 0.5)
	await wait_frames(2)
	var got := _measure(Vector3(-5, 0, -5), PackedVector3Array([Vector3.ZERO, Vector3(5, 0, 5)]))
	check("a point outside the box is reached", got[1] > 0.0, "%.2f m" % got[1])
	check("a point boxed in by hedges has no path", got[0] == WalkDistances.NO_PATH, "%.2f m" % got[0])
	var boxed: Array[Dictionary] = WalkDistances.routes(world.get_world_3d().direct_space_state,
			Vector3(-5, 0, -5), PackedVector3Array([Vector3.ZERO, Vector3(5, 0, 5)]), BOUNDS, ELF_RADIUS)
	check("no path has no line, a reached point has one",
			(boxed[0].points as PackedVector3Array).is_empty() and (boxed[1].points as PackedVector3Array).size() >= 2,
			"%d and %d points" % [(boxed[0].points as PackedVector3Array).size(), (boxed[1].points as PackedVector3Array).size()])


## F3 on the greybox board: a label per home, time = distance at carrying
## speed; F3 again hides them.
func _f3_labels() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()
	var level := load_level(LEVEL)
	var debug := DistanceDebug.new()
	debug.name = "DistanceDebug"
	level.add_child(debug)
	await wait_frames(3)
	var elf := debug._first_in_group(&"players") as Elf
	check("the board has an elf", elf != null)
	if elf == null:
		return
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			(node as Elf).carry_speed_scale = TEST_CARRY_SCALE
	var speed := elf.walk_speed * elf.carry_speed_scale
	var homes := debug.find_homes()
	var board_homes := level.find_children("*", "Home", true, false).size()

	_press_f3()
	await wait_frames(3)
	var labels := debug.get_labels()
	check("F3 shows a label over each home", debug.is_shown() and labels.size() == homes.size()
			and homes.size() > 0 and homes.size() == board_homes,
			"%d labels, %d homes found, %d on the board" % [labels.size(), homes.size(), board_homes])
	for i in debug.results.size():
		var result: Dictionary = debug.results[i]
		var home := result.home as Home
		var distance: float = result.distance
		var label := labels[i] if i < labels.size() else null
		var expected := "%.1f m · %.1f s" % [distance, distance / speed]
		check("%s is reachable from the counter" % home.name, distance > 0.0, "%.2f m" % distance)
		check("%s's time is its distance at carrying speed" % home.name,
				distance > 0.0 and is_equal_approx(result.time, distance / speed)
				and label != null and label.text == expected,
				"label '%s', expected '%s' at %.2f m/s" % [label.text if label else "", expected, speed])
		check("%s's label is over the home" % home.name, label != null
				and Vector2(label.global_position.x, label.global_position.z).distance_to(
				Vector2(home.global_position.x, home.global_position.z)) < 0.01
				and label.global_position.y > home.wall_height)

	var paths := debug.get_paths()
	check("F3 draws a line to each home", paths.size() == homes.size(), "%d lines" % paths.size())
	for i in mini(paths.size(), debug.results.size()):
		var home := debug.results[i].home as Home
		var material := paths[i].material_override as StandardMaterial3D
		check("%s's line is its roof colour" % home.name, material != null
				and material.albedo_color.is_equal_approx(home.roof_color),
				str(material.albedo_color if material else null))
		var points: PackedVector3Array = debug.results[i].points
		check("%s's line ends at its gate" % home.name, points.size() >= 2
				and _flat(points[points.size() - 1]).distance_to(_flat(DistanceDebug.gate_point(home))) < 0.01)

	_press_f3()
	await wait_frames(2)
	check("F3 again hides the labels and lines", not debug.is_shown() and debug.get_labels().is_empty()
			and debug.get_paths().is_empty(),
			"%d labels, %d lines" % [debug.get_labels().size(), debug.get_paths().size()])

	_press_pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames(3)
	check("D-pad down shows them", debug.is_shown() and debug.get_labels().size() == homes.size(),
			"%d labels" % debug.get_labels().size())
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames(2)
	check("D-pad down again hides them", not debug.is_shown())


func _press_pad(button: JoyButton) -> void:
	var joy := InputEventJoypadButton.new()
	joy.button_index = button
	joy.device = 0
	joy.pressed = true
	root.push_input(joy)
	var release := joy.duplicate() as InputEventJoypadButton
	release.pressed = false
	root.push_input(release)


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _press_f3() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F3
	key.keycode = KEY_F3
	key.pressed = true
	root.push_input(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)


func _measure(from: Vector3, targets: PackedVector3Array) -> Array[float]:
	return WalkDistances.measure(world.get_world_3d().direct_space_state, from, targets,
			BOUNDS, ELF_RADIUS)


func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	await wait_frames(2)


## A hedge of [param length] centred at [param at], turned [param yaw] about
## Y (0: along X).
func _add_hedge(at: Vector3, length: float, yaw: float) -> LayoutWall:
	var wall: LayoutWall = (load(HEDGE_SCENE) as PackedScene).instantiate()
	wall.length = length
	wall.position = at
	wall.rotation.y = yaw
	world.add_child(wall)
	return wall
