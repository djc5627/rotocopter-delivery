extends GameTest
## Placing mushroom birds: a bird under the chunk's Troublemakers node starts
## its beat on its side of the road, edge_offset past the road edge at its
## road_distance, and wanders across to the same spot on the other side.
## Birds knocked out of the air come back when the next lap starts.

## Metres along the road for each bird (away from the cart's start).
const LEFT_DISTANCE := 24.0
const RIGHT_DISTANCE := 50.0

var level: Node3D
var cart: CartController
var chunk: Chunk
var route: RouteRun


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	cart = level.get_node("Cart")
	chunk = level.get_node("TestChunk")
	route = level.get_node("RouteRun")
	cart.process_mode = Node.PROCESS_MODE_DISABLED

	# Exports are set before placing, so setting them doesn't rebuild the chunk.
	var group: Node3D = chunk.get_node("Troublemakers")
	var scene: PackedScene = load("res://entities/hazards/mushroom_bird/mushroom_bird.tscn")
	var left: MushroomBird = scene.instantiate()
	left.road_distance = LEFT_DISTANCE
	left.side = MushroomBird.Side.LEFT
	group.add_child(left)
	var right: MushroomBird = scene.instantiate()
	right.road_distance = RIGHT_DISTANCE
	right.side = MushroomBird.Side.RIGHT
	group.add_child(right)
	chunk.place_troublemakers()
	await wait_frames(1)

	for bird: MushroomBird in [left, right]:
		var tag := "left" if bird.side == MushroomBird.Side.LEFT else "right"
		var frame := chunk.global_transform * chunk.frame_at(bird.road_distance)
		var expected := float(bird.side) * (chunk.half_width() + bird.edge_offset)
		var start_lateral := _lateral(bird.beat_start(), frame)
		var end_lateral := _lateral(bird.beat_end(), frame)
		var along := _along(bird.beat_start(), frame)
		check("%s bird starts on its side, edge_offset past the edge" % tag,
				absf(start_lateral - expected) < 0.05,
				"%.2f m right of centre (expected %.2f)" % [start_lateral, expected])
		check("%s bird starts at its road_distance" % tag, absf(along) < 0.05,
				"%.2f m off along the road" % along)
		check("%s bird's beat ends on the other side" % tag, absf(end_lateral + expected) < 0.05,
				"%.2f m right of centre (expected %.2f)" % [end_lateral, -expected])
		var height := bird.global_position.y - bird.beat_start().y
		check("%s bird hovers at its beat start" % tag,
				bird.global_position.distance_to(bird.beat_start() + Vector3.UP * bird.hover_height) < 0.05,
				"%.2f m up" % height)

	# It wanders across the road to the other side.
	var left_frame := chunk.global_transform * chunk.frame_at(left.road_distance)
	var cross_time := left.beat_start().distance_to(left.beat_end()) / left.wander_speed + 1.0
	await _wait_for(func() -> bool: return _lateral(left.global_position, left_frame) > 0.0, cross_time)
	var lateral := _lateral(left.global_position, left_frame)
	check("left bird wanders across the road", lateral > 0.0, "%.2f m right of centre" % lateral)

	# Knock both out of the air, then start the next lap.
	left.bonk(null, left.global_position, Vector3.RIGHT)
	right.bonk(null, right.global_position, Vector3.RIGHT)
	await wait_seconds(left.tumble_time + 0.1)
	check("both birds gone before the lap", not left.is_active() and not right.is_active()
			and not left.visible and not right.visible)
	cart.process_mode = Node.PROCESS_MODE_INHERIT
	cart.progress = cart.chunk.get_length() - 4.0
	await _wait_for(func() -> bool: return route.lap == 2, 3.0)
	check("the road loops into lap 2", route.lap == 2, "lap %d" % route.lap)
	for bird: MushroomBird in [left, right]:
		var tag := "left" if bird.side == MushroomBird.Side.LEFT else "right"
		var hover := bird.beat_start() + Vector3.UP * bird.hover_height
		check("%s bird is back for the new lap" % tag, bird.is_active() and bird.visible,
				"active %s, visible %s" % [bird.is_active(), bird.visible])
		check("%s bird is back at its beat start" % tag, bird.global_position.distance_to(hover) < 0.1,
				"%.2f m away" % bird.global_position.distance_to(hover))


## Metres right of the road's centre line at [param frame] (world space).
func _lateral(point: Vector3, frame: Transform3D) -> float:
	return (point - frame.origin).dot(frame.basis.x.normalized())


## Metres ahead of [param frame] along the road (world space).
func _along(point: Vector3, frame: Transform3D) -> float:
	return (point - frame.origin).dot(-frame.basis.z.normalized())


## Waits until [param condition] is true, or [param seconds] pass.
func _wait_for(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1
