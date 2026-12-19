extends GameTest
## Riding into a mushroom bird: rammed_bird fires once, the cart loses
## bird_slowdown of its speed, the bird squawks and flies up and away (no
## longer active), disappears after flee_time, and no mischief is scored.
## The camera kicks and a puff of cap flecks bursts out (HitFeedback).

## Metres along the road the cart starts.
const CART_START := 20.0
## Metres along the road the bird hovers (in the middle of the road, clear of
## the characters, who stand by the roadside).
const BIRD_DISTANCE := 26.0

var level: Node3D
var cart: CartController
var tracker: DeliveryTracker
var bird: MushroomBird
var hits := 0
var speed_after := -1.0


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	cart = level.get_node("Cart")
	tracker = level.get_node("DeliveryTracker")
	var chunk: Chunk = level.get_node("TestChunk")
	cart.process_mode = Node.PROCESS_MODE_DISABLED
	cart.progress = CART_START
	cart.lateral_offset = 0.0
	cart._place()

	# At its normal hover height, which the cart's hitbox should reach.
	var ground := (chunk.global_transform * chunk.frame_at(BIRD_DISTANCE)).origin
	bird = (load("res://entities/hazards/mushroom_bird/mushroom_bird.tscn") as PackedScene).instantiate()
	level.add_child(bird)
	bird.set_beat(ground, ground)
	cart.rammed_bird.connect(_on_rammed_bird)
	await wait_frames(2)
	check("bird starts active", bird.is_active())
	var mischief_before := tracker.mischief
	var hover_y := bird.global_position.y

	# Drive into it at top speed (so the slowdown isn't hidden by min_speed),
	# noting the speed each frame until the hit.
	cart.process_mode = Node.PROCESS_MODE_INHERIT
	var speed_before := cart.speed
	var frames := 0
	while hits == 0 and frames < 3 * FPS:
		cart.speed = cart.max_speed
		speed_before = cart.speed
		await wait_frames(1)
		frames += 1
	check("the cart runs into the bird", hits == 1, "%d hits after %d frames" % [hits, frames])
	var rig: CameraRig = level.get_node("CameraRig")
	check("the camera kicks", rig._kick > 0.0, "kick %.2f" % rig._kick)
	var feedback: HitFeedback = level.get_node("HitFeedback")
	var flecks := 0
	for c: Node in feedback.get_children():
		if c is CPUParticles3D:
			var mat := ((c as CPUParticles3D).mesh as PrimitiveMesh).material as StandardMaterial3D
			if mat.albedo_color.is_equal_approx(feedback.fleck_color):
				flecks += 1
	check("cap flecks burst out", flecks == 1, "%d fleck bursts" % flecks)
	var expected := maxf(cart.min_speed, speed_before * (1.0 - cart.bird_slowdown))
	check("the cart slows by bird_slowdown", absf(speed_after - expected) < 0.3,
			"%.2f -> %.2f m/s (expected %.2f, bird_slowdown %.2f)"
			% [speed_before, speed_after, expected, cart.bird_slowdown])
	check("the bird is no longer active", not bird.is_active() and bird.is_fleeing(),
			"active %s, fleeing %s" % [bird.is_active(), bird.is_fleeing()])
	check("nothing hits it while it flies off", bird.collision_layer == 0, "layer %d" % bird.collision_layer)

	await wait_frames(3)
	var squawked := false
	for c: Node in level.get_children():
		if c is Label3D and (c as Label3D).text == "SQUAWK!":
			squawked = true
	check("it squawks", squawked)
	check("still visible while flying off", bird.visible)

	await wait_seconds(bird.flee_time)
	var rose := bird.global_position.y - hover_y
	check("it flew up", rose > 0.5, "rose %.2f m" % rose)
	check("hidden after flee_time", not bird.visible and not bird.is_active())
	await wait_seconds(0.5)
	check("rammed_bird fired once", hits == 1, "%d" % hits)
	check("no characters rammed on the way", cart.rams == 0, "%d" % cart.rams)
	check("no mischief scored", tracker.mischief == mischief_before,
			"%d -> %d" % [mischief_before, tracker.mischief])


func _on_rammed_bird(_bird: MushroomBird, _at: Vector3) -> void:
	hits += 1
	if speed_after < 0.0:
		speed_after = cart.speed
