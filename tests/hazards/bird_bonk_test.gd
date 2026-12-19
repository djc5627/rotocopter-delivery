extends GameTest
## Bonking a mushroom bird: a package that hits it knocks it tumbling (no
## longer active), it disappears after tumble_time, the package bounces off,
## and mischief rises by mischief_per_bird. A bird in front of a waiting
## customer blocks the throw. respawn() brings it back at its beat start.

## Metres along the road the first bird hovers (away from the characters).
const BIRD_DISTANCE := 24.0
## How far in front of the customer (towards the thrower) the second bird is.
const SHIELD_GAP := 2.0

var level: Node3D
var cart: CartController
var chunk: Chunk
var thrower: Thrower
var tracker: DeliveryTracker
var bird_scene: PackedScene


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(5)
	cart = level.get_node("Cart")
	chunk = level.get_node("TestChunk")
	thrower = level.get_node("Cart/Thrower")
	tracker = level.get_node("DeliveryTracker")
	cart.process_mode = Node.PROCESS_MODE_DISABLED
	bird_scene = load("res://entities/hazards/mushroom_bird/mushroom_bird.tscn")
	var per_bird := tracker.mischief_per_bird

	# A bird hovering in place over the middle of the road.
	var frame := chunk.global_transform * chunk.frame_at(BIRD_DISTANCE)
	var ground := frame.origin
	var bird := _add_bird(ground)
	await wait_frames(2)
	var hover := ground + Vector3.UP * bird.hover_height
	check("starts active and visible", bird.is_active() and bird.visible)

	# Thrown along the road from behind it, where nobody stands in the way.
	var throw_offset := frame.basis.z * 6.0
	var package := _throw_at(bird.global_position, throw_offset)
	await _wait_for(func() -> bool: return not bird.is_active(), 1.0)
	check("a package hit knocks it out of the air", not bird.is_active() and bird.is_tumbling(),
			"active %s, tumbling %s" % [bird.is_active(), bird.is_tumbling()])
	check("nothing hits it while it tumbles", bird.collision_layer == 0, "layer %d" % bird.collision_layer)
	# Bounced like off a character: bonk_rebound back the way it came, bonk_pop up
	# (less one physics step of gravity).
	var back := package.linear_velocity.dot(throw_offset.normalized())
	var up := package.linear_velocity.y
	var expected_up := package.bonk_pop - ThrowArc.default_gravity() / FPS
	check("the package bounces back off it",
			absf(back - package.bonk_rebound) < 0.5 and absf(up - expected_up) < 0.5,
			"%.2f m/s back (bonk_rebound %.2f), %.2f m/s up (expected %.2f)"
			% [back, package.bonk_rebound, up, expected_up])
	check("mischief rises by mischief_per_bird", tracker.mischief == per_bird,
			"%d (mischief_per_bird %d)" % [tracker.mischief, per_bird])
	check("counted as a bird bonk", tracker.birds_bonked == 1, "%d" % tracker.birds_bonked)
	check("still visible mid-tumble", bird.visible)
	await wait_seconds(bird.tumble_time)
	var fallen := hover.y - bird.global_position.y
	check("tumbles down out of the air", fallen > 0.5, "fell %.2f m" % fallen)
	check("hidden after tumble_time", not bird.visible)
	check("bonking it again scores nothing", not bird.bonk(null, bird.global_position, Vector3.RIGHT))

	# Respawn: back at its beat start, active and visible. Give it a real beat
	# and knock it down partway along, so start and end can be told apart.
	var beat_end := ground + frame.basis.x * 2.5
	bird.respawn()
	bird.set_beat(ground, beat_end)
	await wait_seconds(1.0)
	var off_start := bird.global_position.distance_to(hover)
	check("wandered off its beat start", off_start > 0.5, "%.2f m" % off_start)
	bird.bonk(null, bird.global_position, frame.basis.x)
	await wait_seconds(bird.tumble_time + 0.1)
	check("gone again", not bird.visible and not bird.is_active())
	bird.respawn()
	await wait_frames(1)
	check("respawn makes it active and visible", bird.is_active() and bird.visible and bird.collision_layer != 0,
			"active %s, visible %s, layer %d" % [bird.is_active(), bird.visible, bird.collision_layer])
	check("respawn puts it back at its beat start", bird.global_position.distance_to(hover) < 0.05,
			"%.2f m away" % bird.global_position.distance_to(hover))
	bird.queue_free()

	# A bird right in front of a waiting customer blocks the throw.
	var folk: Character = level.get_node("TestChunk/Characters/Folk1")
	check("customer is waiting for a package", folk.wants_package())
	var target := folk.global_position + Vector3.UP * 1.0
	var from_offset := Vector3(-6, 0, 0)
	var shield_at := target + from_offset.normalized() * SHIELD_GAP
	var shield := _add_bird(shield_at, true)
	await wait_frames(2)
	var mischief_before := tracker.mischief
	_throw_at(target, from_offset)
	await wait_seconds(1.5)
	check("the bird in front was hit", not shield.is_active() and tracker.birds_bonked == 2,
			"active %s, birds_bonked %d" % [shield.is_active(), tracker.birds_bonked])
	check("the customer behind it still wants their package", folk.wants_package() and not folk.has_package)
	check("blocking bird scores mischief_per_bird", tracker.mischief - mischief_before == per_bird,
			"%d" % (tracker.mischief - mischief_before))


## Adds a bird hovering in place above [param point] (or at it, if
## [param at_hover] is true).
func _add_bird(point: Vector3, at_hover: bool = false) -> MushroomBird:
	var bird: MushroomBird = bird_scene.instantiate()
	level.add_child(bird)
	var ground := point - Vector3.UP * bird.hover_height if at_hover else point
	bird.set_beat(ground, ground)
	return bird


func _throw_at(target: Vector3, from_offset: Vector3, flight: float = 0.4) -> Package:
	var package: Package = thrower.package_scene.instantiate()
	level.add_child(package)
	thrower.thrown.emit(package)
	var origin := target + from_offset
	var g := ThrowArc.default_gravity()
	var v := (target - origin) / flight + Vector3.UP * 0.5 * g * flight
	package.launch(origin, v)
	return package


## Waits until [param condition] is true, or [param seconds] pass.
func _wait_for(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1
