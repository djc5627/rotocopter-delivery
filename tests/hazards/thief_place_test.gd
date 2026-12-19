extends GameTest
## Placing thieves: a thief under the chunk's Troublemakers node hides on its
## side of the road, edge_offset past the road edge at its road_distance, its
## spot in the road frame, with a reach that covers the far side of the road.
## Thieves that were bonked or ran off with a package are back in hiding,
## holding nothing, when the next lap starts.

## Metres along the road for each thief (away from the cart's start).
const LEFT_DISTANCE := 24.0
const RIGHT_DISTANCE := 50.0
## Long enough that the right thief still holds its package when the lap starts.
const LONG_FLEE_TIME := 60.0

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
	var group := chunk.get_node_or_null("Troublemakers") as Node3D
	if group == null:
		group = Node3D.new()
		group.name = "Troublemakers"
		chunk.add_child(group)
	var scene: PackedScene = load("res://entities/hazards/thief/thief.tscn")
	var left: Thief = scene.instantiate()
	left.road_distance = LEFT_DISTANCE
	left.side = Thief.Side.LEFT
	group.add_child(left)
	var right: Thief = scene.instantiate()
	right.road_distance = RIGHT_DISTANCE
	right.side = Thief.Side.RIGHT
	group.add_child(right)
	chunk.place_troublemakers()
	await wait_frames(1)

	for thief: Thief in [left, right]:
		var tag := _tag(thief)
		var frame := chunk.global_transform * chunk.frame_at(thief.road_distance)
		var spot := thief.spot()
		var expected := float(thief.side) * (chunk.half_width() + thief.edge_offset)
		var lateral := _lateral(spot.origin, frame)
		var along := _along(spot.origin, frame)
		check("%s thief hides on its side, edge_offset past the edge" % tag,
				absf(lateral - expected) < 0.05,
				"%.2f m right of centre (expected %.2f)" % [lateral, expected])
		check("%s thief hides at its road_distance" % tag, absf(along) < 0.05,
				"%.2f m off along the road" % along)
		check("%s thief's spot is on the ground" % tag, absf(spot.origin.y - frame.origin.y) < 0.05,
				"%.2f m above the road" % (spot.origin.y - frame.origin.y))
		var right_dot := spot.basis.x.normalized().dot(frame.basis.x.normalized())
		var forward_dot := (-spot.basis.z).normalized().dot(-frame.basis.z.normalized())
		check("%s thief's spot is in the road frame" % tag, right_dot > 0.99 and forward_dot > 0.99,
				"right %.3f, forward %.3f" % [right_dot, forward_dot])
		# From its spot to edge_offset past the far edge.
		var needed := 2.0 * (chunk.half_width() + thief.edge_offset)
		check("%s thief's reach covers the far side of the road" % tag, thief.reach() >= needed - 0.01,
				"reach %.2f m, needs %.2f" % [thief.reach(), needed])
		check("%s thief starts hidden at its spot" % tag,
				thief.is_hiding() and thief.collision_layer == 0
				and thief.global_position.distance_to(spot.origin) < 0.05,
				"hiding %s, layer %d, %.2f m from spot" % [thief.is_hiding(), thief.collision_layer,
						thief.global_position.distance_to(spot.origin)])

	# Left: ambush it with the cart in the middle of the road, then bonk it.
	var left_spot := left.spot()
	var left_frame := chunk.global_transform * chunk.frame_at(left.road_distance)
	cart.global_position = left_frame.origin + left_frame.basis.z.normalized() * left.ambush_range * 0.5
	await _wait_for(func() -> bool: return left.is_active(), 1.0)
	await wait_seconds(0.2)
	check("left thief ambushes", left.is_active(), "hiding %s" % left.is_hiding())
	check("left thief has left its spot", left.global_position.distance_to(left_spot.origin) > 0.1,
			"%.2f m from its spot" % left.global_position.distance_to(left_spot.origin))
	check("left thief bonked", left.bonk(null, left.global_position, Vector3.RIGHT))
	await wait_seconds(left.down_time + 0.1)
	check("left thief gone before the lap", not left.visible and not left.is_active())

	# Right: put the cart right in front of it so it grabs and runs off carrying.
	right.flee_time = LONG_FLEE_TIME
	var right_spot := right.spot()
	cart.global_position = right_spot.origin + right_spot.basis.z.normalized() * 0.3
	await _wait_for(func() -> bool: return right.is_carrying(), 1.0)
	check("right thief grabs a package before the lap", right.is_carrying() and right.is_fleeing(),
			"carrying %s, fleeing %s" % [right.is_carrying(), right.is_fleeing()])

	# Let the elf climb back on, then ride into lap 2.
	cart.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait_for(func() -> bool: return not cart.is_knocked_off(), cart.knock_off_time + 2.0)
	check("the elf climbs back on", not cart.is_knocked_off())
	check("right thief still carrying before the lap", right.is_carrying() and right.visible)
	cart.progress = cart.chunk.get_length() - 4.0
	await _wait_for(func() -> bool: return route.lap == 2, 8.0)
	check("the road loops into lap 2", route.lap == 2, "lap %d" % route.lap)

	for thief: Thief in [left, right]:
		var tag := _tag(thief)
		var spot := thief.spot()
		var held: Node3D = thief.get_node("Visual/HeldPackage")
		check("%s thief is hiding again for the new lap" % tag,
				thief.is_hiding() and thief.visible and not thief.is_active() and thief.collision_layer == 0,
				"hiding %s, visible %s, active %s, layer %d" % [thief.is_hiding(), thief.visible,
						thief.is_active(), thief.collision_layer])
		check("%s thief is back at its spot" % tag, thief.global_position.distance_to(spot.origin) < 0.05,
				"%.2f m away" % thief.global_position.distance_to(spot.origin))
		check("%s thief holds nothing" % tag, not thief.is_carrying() and not held.visible,
				"carrying %s, HeldPackage visible %s" % [thief.is_carrying(), held.visible])


func _tag(thief: Thief) -> String:
	return "left" if thief.side == Thief.Side.LEFT else "right"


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
