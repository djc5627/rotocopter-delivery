extends GameTest
## Mushroom bird: hovers hover_height above its beat, bobs and flaps, wanders
## to the end of its beat and back, stops to stare at an oncoming cart, and
## wanders again once the cart has passed it.

## Metres along the road the bird is put (well out of stare range of the
## cart at the start of the road).
const BIRD_DISTANCE := 30.0
## Half the beat's length, across the road.
const HALF_BEAT := 1.5

var level: Node3D
var cart: CartController
var chunk: Chunk
var bird: MushroomBird
var start := Vector3.ZERO
var end := Vector3.ZERO


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	cart = level.get_node("Cart")
	chunk = level.get_node("TestChunk")
	cart.process_mode = Node.PROCESS_MODE_DISABLED
	cart.progress = 0.0
	cart._place()

	var frame := chunk.global_transform * chunk.frame_at(BIRD_DISTANCE)
	start = frame.origin - frame.basis.x * HALF_BEAT
	end = frame.origin + frame.basis.x * HALF_BEAT
	bird = (load("res://entities/hazards/mushroom_bird/mushroom_bird.tscn") as PackedScene).instantiate()
	level.add_child(bird)
	bird.set_beat(start, end)
	var hover := Vector3.UP * bird.hover_height
	check("cart is out of stare range at the start",
			_flat(bird.global_position - cart.global_position).length() > bird.stare_range,
			"%.1f m" % _flat(bird.global_position - cart.global_position).length())

	# Hovering, bobbing, flapping.
	await wait_frames(2)
	var height := bird.global_position.y - start.y
	check("hovers at hover_height above its beat", absf(height - bird.hover_height) < 0.05,
			"%.2f m (hover_height %.2f)" % [height, bird.hover_height])
	var visual := bird.get_node("Visual") as Node3D
	var wing := bird.get_node("Visual/WingLeft") as Node3D
	var low := INF
	var high := -INF
	var flaps: Array[float] = []
	for i in 30:
		await wait_frames(1)
		low = minf(low, visual.position.y)
		high = maxf(high, visual.position.y)
		flaps.append(wing.rotation.z)
	check("bobs", high - low > bird.bob_height, "%.3f m range" % (high - low))
	check("flaps", flaps.max() - flaps.min() > 0.3, "%.2f rad range" % (flaps.max() - flaps.min()))

	# Wanders to the end of its beat...
	var leg := (end - start).length() / bird.wander_speed
	var reached := await _wait_for(func() -> bool: return bird.global_position.distance_to(end + hover) < 0.05, leg + 1.0)
	check("reaches the end of its beat", reached,
			"%.2f m from it" % bird.global_position.distance_to(end + hover))
	# ...pauses, then heads back.
	await wait_seconds(bird.pause_time + 0.5)
	var back := bird.global_position.distance_to(end + hover)
	check("comes back towards the start", back > 0.2, "%.2f m from the end" % back)
	check("faces where it's going", _facing_angle(start + hover) < 20.0,
			"%.0f deg off" % _facing_angle(start + hover))

	# The cart comes up the road towards it, mid-travel.
	var before := bird.global_position
	await wait_frames(2)
	check("still wandering before the cart comes", bird.global_position.distance_to(before) > 0.01)
	cart.progress = BIRD_DISTANCE - bird.stare_range * 0.5
	cart._place()
	await wait_seconds(0.3)
	var stopped_at := bird.global_position
	await wait_seconds(0.5)
	var drift := bird.global_position.distance_to(stopped_at)
	check("stops when the cart comes close", drift < 0.01, "moved %.2f m" % drift)
	check("faces the cart", _facing_angle(cart.global_position) < 20.0,
			"%.0f deg off" % _facing_angle(cart.global_position))

	# The cart passes it: back to wandering.
	cart.progress = BIRD_DISTANCE + 3.0
	cart._place()
	var resumed_from := bird.global_position
	var moved := await _wait_for(func() -> bool: return bird.global_position.distance_to(resumed_from) > 0.2,
			bird.pause_time + 1.0)
	check("wanders again once the cart has passed", moved,
			"moved %.2f m" % bird.global_position.distance_to(resumed_from))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Degrees between the bird's flat forward and the flat direction to [param point].
func _facing_angle(point: Vector3) -> float:
	var forward := _flat(-bird.global_basis.z).normalized()
	var to_point := _flat(point - bird.global_position).normalized()
	return rad_to_deg(forward.angle_to(to_point))


func _wait_for(condition: Callable, timeout: float) -> bool:
	var frames := ceili(timeout * FPS)
	for i in frames:
		if condition.call():
			return true
		await wait_frames(1)
	return condition.call()
