extends GameTest
## Package bundles: the chunk places them on the road, riding through one
## adds its packages, and one the cart passes beside stays put. Also: ramming
## a folk with the cart scores mischief_per_ram.

var level: Node3D
var cart: CartController
var thrower: Thrower
var tracker: DeliveryTracker
var chunk: Chunk
var gained: Array[int] = []


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(5)
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	tracker = level.get_node("DeliveryTracker")
	chunk = level.get_node("TestChunk")
	thrower.packages_gained.connect(func(count: int, _at: Vector3) -> void: gained.append(count))
	var near: PackageBundle = level.get_node("TestChunk/Pickups/Bundle1")
	var beside: PackageBundle = level.get_node("TestChunk/Pickups/Bundle2")
	var bundle_size := near.count

	var spot := chunk.global_transform * chunk.frame_at(near.road_distance)
	var expected := spot.origin + spot.basis.x * near.lateral
	check("chunk places bundles on the road", near.global_position.distance_to(expected) < 0.05,
			"%.2f m off" % near.global_position.distance_to(expected))

	# Run out, then ride straight through one bundle and past the other's side.
	thrower.add_packages(-99)
	_ride_to(near.road_distance - 6.0, near.lateral)
	await _wait_for(func() -> bool: return not gained.is_empty(), 4.0)
	check("riding through a bundle collects it", gained == [bundle_size], "%s" % [gained])
	check("its packages go in the supply", thrower.packages == bundle_size, "%d" % thrower.packages)
	await wait_seconds(0.5)
	check("collected bundle is hidden", near.is_taken() and not near.get_node("Visual").visible)

	_ride_to(beside.road_distance - 6.0, -beside.lateral)
	await wait_seconds(3.0)
	check("a bundle on the other side of the road stays", not beside.is_taken())
	check("and adds nothing", thrower.packages == bundle_size, "%d" % thrower.packages)

	# A new lap puts it back (the cart is well past it now).
	near.respawn()
	await wait_frames(2)
	check("respawn puts it back", not near.is_taken() and near.get_node("Visual").visible and near.monitoring)

	# Ram a folk standing in the road.
	var folk: Character = level.get_node("TestChunk/Characters/Folk2")
	var at := chunk.global_transform * chunk.frame_at(cart.progress + 10.0)
	folk.set_beat(Transform3D(at.basis, at.origin), Vector3.ZERO, -at.basis.z)
	_ride_to(cart.progress, 0.0)
	var before := tracker.mischief
	await _wait_for(func() -> bool: return cart.rams > 0, 5.0)
	await wait_frames(2)
	check("rammed the folk", cart.rams == 1, "%d" % cart.rams)
	check("a ram scores mischief_per_ram", tracker.mischief - before == tracker.mischief_per_ram,
			"+%d" % (tracker.mischief - before))


## Puts the cart [param distance] along the road, [param lateral] metres right.
func _ride_to(distance: float, lateral: float) -> void:
	cart.progress = distance
	cart.lateral_offset = lateral
	cart._place()


## Waits until [param condition] is true, or [param seconds] pass.
func _wait_for(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1
