extends GameTest
## Bonking the thief: a package that hits an active thief knocks it over (no
## longer active or hittable), it disappears after down_time, mischief rises
## by mischief_per_thief and the package is refunded (and can't be picked up
## again too). A second package at the downed thief passes through and scores
## nothing. A thief carrying a stolen package drops it when bonked, as a
## loose package the cart picks up by riding over it.

## Metres along the road the standing thief's spot is (clear of the birds
## and folk).
const THIEF_DISTANCE := 24.0
## Metres before the spot the (stopped) cart is put: inside ambush_range,
## far outside grab_range.
const CART_BACK := 8.0
## Where the cart starts for the grab, as in thief_grab_test.gd.
const CART_DISTANCE := 14.0
const SPOT_AHEAD := 6.0
const SPOT_SIDE := 0.7
const SPOT_REACH := 0.4

var level: Node3D
var cart: CartController
var chunk: Chunk
var thrower: Thrower
var tracker: DeliveryTracker
var thief_scene: PackedScene


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	remove_thieves()
	cart = level.get_node("Cart")
	chunk = level.get_node("TestChunk")
	thrower = cart.get_node("Thrower")
	tracker = level.get_node("DeliveryTracker")
	thief_scene = load("res://entities/hazards/thief/thief.tscn")
	await _bonk_standing_thief()
	await _bonk_carrying_thief()


## A thief standing still on the road (reach 0) in front of the stopped cart.
func _bonk_standing_thief() -> void:
	cart.process_mode = Node.PROCESS_MODE_DISABLED
	cart.progress = THIEF_DISTANCE - CART_BACK
	cart.lateral_offset = 0.0
	cart._place()
	var frame := chunk.global_transform * chunk.frame_at(THIEF_DISTANCE)
	var thief: Thief = thief_scene.instantiate()
	level.add_child(thief)
	thief.set_spot(frame, 0.0)
	await wait_frames(3)
	check("pops up as the cart is within ambush_range", thief.is_active() and thief.collision_layer == 16,
			"active %s, layer %d" % [thief.is_active(), thief.collision_layer])

	# Thrown from the side across the road, spending a package like a throw.
	var supply := thrower.packages
	var target := thief.global_position + Vector3.UP * 0.45
	var package := _throw_at(target, frame.basis.x * 5.0)
	await _wait_for(func() -> bool: return not thief.is_active(), 1.0)
	check("a package hit knocks it over: inactive", not thief.is_active())
	check("not hittable once down", thief.collision_layer == 0, "layer %d" % thief.collision_layer)
	check("mischief rises by mischief_per_thief", tracker.mischief == tracker.mischief_per_thief,
			"%d (mischief_per_thief %d)" % [tracker.mischief, tracker.mischief_per_thief])
	check("counted as a thief bonk", tracker.thieves_bonked == 1, "%d" % tracker.thieves_bonked)
	check("the package is refunded: supply as before the throw", thrower.packages == supply,
			"%d before, %d after" % [supply, thrower.packages])
	check("the refunded package can't be picked up as well", package.is_spent(),
			"loose_time %.2f" % package.loose_time())
	var bounce_back := package.linear_velocity.dot(frame.basis.x)
	check("the package bounces back off it", bounce_back > 0.5, "%.2f m/s back" % bounce_back)

	# Tips over away from the hit (the throw came from the right, so it falls left).
	await wait_seconds(thief.fall_time + 0.05)
	var visual := thief.get_node("Visual") as Node3D
	var up := visual.global_basis.y.normalized()
	check("falls over", absf(up.dot(Vector3.UP)) < 0.2, "up . UP = %.2f" % up.dot(Vector3.UP))
	check("falls away from the hit", up.dot(-frame.basis.x) > 0.8, "%.2f" % up.dot(-frame.basis.x))

	# A second package at the downed thief passes through it, landing at its
	# feet, and scores nothing.
	var mischief := tracker.mischief
	var again := _throw_at(thief.global_position, frame.basis.x * 2.0 + Vector3.UP * 0.45, 0.2)
	await wait_seconds(0.3)
	check("the second package didn't hit the thief", not again.is_flying() and not again.is_spent(),
			"flying %s, spent %s" % [again.is_flying(), again.is_spent()])
	check("a second hit at the downed thief scores nothing",
			tracker.mischief == mischief and tracker.thieves_bonked == 1,
			"mischief %d -> %d, thieves_bonked %d" % [mischief, tracker.mischief, tracker.thieves_bonked])
	check("bonking it while down returns false", not thief.bonk(null, thief.global_position, Vector3.RIGHT))

	var since_hit := thief.fall_time + 0.05 + 0.3
	await wait_seconds(thief.down_time - 0.1 - since_hit)
	check("still lying there before down_time", thief.visible)
	await wait_seconds(0.2)
	check("hidden after down_time", not thief.visible and not thief.is_active())

	thief.respawn()
	await wait_frames(1)
	var rest := visual.position.y + thief.hide_depth
	check("respawn stands it back up", visual.basis.y.is_equal_approx(Vector3.UP) and absf(rest) < 0.01,
			"Visual up %s, sunk %.2f" % [visual.basis.y, -visual.position.y])
	thief.queue_free()
	cart.process_mode = Node.PROCESS_MODE_INHERIT


## Lets a thief grab a package (as in thief_grab_test.gd), waits for the elf
## to climb back on, then bonks it: it drops the package, which the cart
## picks up by riding over it.
func _bonk_carrying_thief() -> void:
	cart.progress = CART_DISTANCE
	cart.lateral_offset = -cart.max_offset()
	cart._place()
	await wait_frames(1)
	var thief: Thief = thief_scene.instantiate()
	level.add_child(thief)
	var frame := chunk.global_transform * chunk.frame_at(cart.progress + SPOT_AHEAD)
	thief.set_spot(Transform3D(frame.basis, frame.origin + frame.basis.x * (cart.lateral_offset + SPOT_SIDE)),
			SPOT_REACH)
	var forward := -frame.basis.z
	if not await _wait_for(cart.is_knocked_off, 3.0):
		check("grabs when the cart reaches it", false, "no knock_off within 3 s")
		return
	check("carrying after the grab", thief.is_carrying())
	await _wait_for(func() -> bool: return not cart.is_knocked_off(), cart.knock_off_time + 1.0)
	check("the elf is back on before the throw", not cart.is_knocked_off() and thief.is_fleeing())

	# Thrown from behind it, leading it by its flee velocity.
	var flight := 0.3
	var supply := thrower.packages
	var before := thrower._loose.duplicate()
	var target := thief.global_position + thief._flee_velocity * flight + Vector3.UP * 0.45
	_throw_at(target, -forward * 3.0 + Vector3.UP * 0.5, flight)
	await _wait_for(func() -> bool: return not thief.is_active(), 1.0)
	check("a carrying thief is knocked over", not thief.is_active())
	check("it no longer carries the package", not thief.is_carrying())
	check("HeldPackage hidden once dropped", not (thief.get_node("Visual/HeldPackage") as Node3D).visible)
	check("refunded: supply as before the throw", thrower.packages == supply,
			"%d before, %d after" % [supply, thrower.packages])
	var dropped: Package = null
	for item: Variant in thrower._loose:
		if is_instance_valid(item) and not before.has(item) and not (item as Package).is_spent():
			dropped = item
	check("drops a loose package", dropped != null)
	if dropped == null:
		return
	var drop_gap := dropped.global_position - thief.global_position
	var flat_gap := Vector2(drop_gap.x, drop_gap.z).length()
	check("the dropped package starts above the thief", flat_gap < 1.0 and drop_gap.y > 0.0,
			"%.2f m off to the side, %.2f m up" % [flat_gap, drop_gap.y])
	await _wait_for(func() -> bool: return dropped.loose_time() >= thrower.pickup_delay, 2.0)
	check("it lands loose", dropped.loose_time() >= thrower.pickup_delay, "loose_time %.2f" % dropped.loose_time())
	check("it isn't picked up before the cart gets there", is_instance_valid(dropped) and not dropped.is_spent())
	var road_lateral := cart.lateral_offset + (dropped.global_position - cart.global_position).dot(cart.global_basis.x)
	check("it lands in the cart's lane, where the cart can reach it",
			absf((dropped.global_position - cart.global_position).dot(cart.global_basis.x)) < thrower.pickup_radius
			and absf(road_lateral) <= cart.max_offset() + thrower.pickup_radius,
			"%.2f m across the road (cart can reach %.2f)" % [road_lateral, cart.max_offset()])

	# Drive the cart over it.
	var supply_before_pickup := thrower.packages
	var gap := dropped.global_position - cart.global_position
	cart.lateral_offset = clampf(cart.lateral_offset + gap.dot(cart.global_basis.x), -cart.max_offset(), cart.max_offset())
	cart.progress += gap.dot(-cart.global_basis.z) - 2.0
	cart._place()
	await _wait_for(func() -> bool: return thrower.packages > supply_before_pickup, 1.5)
	check("the cart picks the dropped package up", thrower.packages == supply_before_pickup + 1,
			"%d -> %d" % [supply_before_pickup, thrower.packages])


## Throws a package at [param target] from [param from_offset] away, landing
## after [param flight] seconds. Spends a package and lets it be picked up
## like a real throw.
func _throw_at(target: Vector3, from_offset: Vector3, flight: float = 0.4) -> Package:
	thrower.add_packages(-1)
	var package: Package = thrower.package_scene.instantiate()
	level.add_child(package)
	thrower._loose.append(package)
	thrower.thrown.emit(package)
	var origin := target + from_offset
	var g := ThrowArc.default_gravity()
	var v := (target - origin) / flight + Vector3.UP * 0.5 * g * flight
	package.launch(origin, v)
	return package


## Waits until [param condition] is true, or [param seconds] pass. Returns
## whether it came true.
func _wait_for(condition: Callable, seconds: float) -> bool:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1
	return condition.call()
