extends GameTest
## Thief: hides unhittable beside the road until the cart is within
## ambush_range before its spot, then pops up and dashes sideways across the
## road towards the cart, no faster than dash_speed. Once the cart has passed
## it, it shouts "Drat!", runs off and is gone after flee_time.

## Metres along the road the thief's spot is (well out of ambush range of the
## cart at the start of the road).
const THIEF_DISTANCE := 30.0
## Metres out from the road edge its spot is.
const EDGE_OFFSET := 1.5

var level: Node3D
var cart: CartController
var chunk: Chunk
var thief: Thief


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	cart = level.get_node("Cart")
	chunk = level.get_node("TestChunk")
	cart.process_mode = Node.PROCESS_MODE_DISABLED
	cart.progress = 0.0
	cart.lateral_offset = 0.0
	cart._place()

	var frame := chunk.global_transform * chunk.frame_at(THIEF_DISTANCE)
	var spot := Transform3D(frame.basis, frame.origin + frame.basis.x * (chunk.half_width() + EDGE_OFFSET))
	thief = (load("res://entities/hazards/thief/thief.tscn") as PackedScene).instantiate()
	level.add_child(thief)
	thief.set_spot(spot, chunk.half_width() * 2.0 + EDGE_OFFSET * 2.0)
	check("cart is out of ambush range at the start", _before() > thief.ambush_range,
			"%.1f m before its spot" % _before())

	# Hidden while the cart is far back.
	await wait_seconds(0.5)
	check("hidden while the cart is far back: inactive", not thief.is_active())
	check("hidden while the cart is far back: not hittable", thief.collision_layer == 0,
			"layer %d" % thief.collision_layer)
	check("stays at its spot while hidden", thief.global_position.distance_to(spot.origin) < 0.01,
			"%.2f m away" % thief.global_position.distance_to(spot.origin))

	# The cart comes within ambush range, on the far side of the road.
	cart.progress = THIEF_DISTANCE - thief.ambush_range * 0.5
	cart.lateral_offset = -cart.max_offset()
	cart._place()
	await wait_frames(3)
	check("pops up when the cart is within ambush_range", thief.is_active(),
			"cart %.1f m before its spot" % _before())
	check("hittable once popped up", thief.collision_layer == 16, "layer %d" % thief.collision_layer)

	# Dashes across towards the cart, no faster than dash_speed.
	var lateral_before := _lateral()
	var cart_lateral := (cart.global_position - spot.origin).dot(spot.basis.x)
	await wait_seconds(0.5)
	var moved := lateral_before - _lateral()
	check("dashes towards the cart's side", moved > 0.2 and cart_lateral < lateral_before,
			"moved %.2f m towards it (cart at %.2f, thief was at %.2f)" % [moved, cart_lateral, lateral_before])
	check("no faster than dash_speed", absf(moved) <= thief.dash_speed * 0.5 + 0.05,
			"%.2f m in 0.5 s (dash_speed %.1f)" % [absf(moved), thief.dash_speed])
	var along := (thief.global_position - spot.origin).dot(-spot.basis.z)
	check("stays at its spot's distance along the road", absf(along) < 0.01, "%.2f m off" % along)

	# The cart passes it: it gives up and runs off.
	var dash_position := thief.global_position
	cart.progress = THIEF_DISTANCE + 1.0
	cart._place()
	await wait_seconds(0.3)
	var left := thief.global_position.distance_to(dash_position)
	check("leaves its dash position once the cart has passed", left > 0.1, "%.2f m from it" % left)
	check("shouts Drat!", _shouted("Drat!"))
	await wait_seconds(thief.flee_time)
	check("gone after flee_time: inactive", not thief.is_active())
	check("gone after flee_time: not hittable", thief.collision_layer == 0,
			"layer %d" % thief.collision_layer)
	check("gone after flee_time: hidden", not thief.visible)


## Metres the cart still has to go along the road to the thief's spot.
func _before() -> float:
	var spot := thief.spot()
	return (spot.origin - cart.global_position).dot(-spot.basis.z)


## The thief's sideways position along its spot's road-right axis.
func _lateral() -> float:
	var spot := thief.spot()
	return (thief.global_position - spot.origin).dot(spot.basis.x)


func _shouted(text: String) -> bool:
	for child in level.get_children():
		if child is Label3D and (child as Label3D).text == text:
			return true
	return false
