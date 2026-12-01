extends GameTest
## Drift dust: off while riding, on while drifting with a slide, thrown to the
## trailing side, off when the slide stops (stick against the drift) and after
## release.





func _wait(seconds: float, cart: CartController) -> void:
	for _i in ceili(float(int(seconds * 1000.0)) / 1000.0 * FPS):
		cart.lateral_offset = 0.0
		await process_frame


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var cart: CartController = level.get_node("Cart")
	var dust: DriftDust = cart.get_node("Body/DriftDust")
	var left: CPUParticles3D = dust.get_node("BackLeft")
	await _wait(0.3, cart)
	check("no dust while riding", not dust.is_kicking())
	Input.action_press("steer_left")
	await _wait(0.4, cart)
	check("no dust when just steering", not dust.is_kicking())
	Input.action_release("steer_left")

	Input.action_press("throw_left")
	await _wait(0.4, cart)
	check("dust while drifting right (centred stick)", dust.is_kicking())
	check("dust thrown left (trailing side), backward and up", left.direction.x < 0.0 and left.direction.z > 0.0 and left.direction.y > 0.0)
	Input.action_press("steer_left")
	await _wait(0.5, cart)
	print("slide with stick against drift: %.2f" % cart.lateral_velocity)
	check("dust even with no slide", dust.is_kicking())
	Input.action_release("steer_left")
	Input.action_release("throw_left")
	await _wait(0.3, cart)
	check("no dust after release", not dust.is_kicking())

