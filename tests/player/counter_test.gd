extends GameTest
## Fighting a drift (stick toward the throw side) turns it back slowly at
## drift_counter_time, up to drift_counter_limit past straight; letting go of
## the stick builds it again slowly (no fast snap back). A switch still
## unwinds fast.

var cart: CartController
var thrower: Thrower




func _wait(seconds: float) -> void:
	for _i in ceili(float(int(seconds * 1000.0)) / 1000.0 * FPS):
		cart.lateral_offset = 0.0
		await process_frame


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	root.add_child(level)
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	await _wait(0.3)
	var counter_time := cart.drift_counter_time
	var limit := cart.drift_counter_limit

	# Right throw: full drift left.
	Input.action_press("throw_right")
	Input.action_press("steer_left")
	await _wait(0.8)
	Input.action_release("steer_left")
	check("full left drift", cart.drift < -0.95)

	# Fight it: stick right (toward the throw side).
	Input.action_press("steer_right")
	await _wait(counter_time * 0.5)
	check("fighting: half unwound after half the counter time", cart.drift > -0.62 and cart.drift < -0.38)
	await _wait(counter_time * 0.75)
	check("fighting: past straight toward the throw side", cart.drift > 0.0)
	check("fighting: capped at the counter limit", cart.drift <= limit + 0.001)
	check("past straight: aim clamped straight out", thrower.aim_angle == 0.0)
	await _wait(0.4)
	check("fighting: stays at the limit", is_equal_approx(cart.drift, limit))
	Input.action_release("steer_right")

	# Let go of the stick: builds back slowly, no fast snap.
	var at_limit := cart.drift
	await _wait(0.2)
	check("stick released: drifts back slowly, not snapped", cart.drift > at_limit - 0.15 and cart.drift < at_limit)

	# A switch still unwinds fast.
	Input.action_press("steer_left")
	await _wait(1.0)
	Input.action_release("steer_left")
	Input.action_press("throw_left")
	await _wait(0.35)
	check("switch: still unwinds fast to straight", absf(cart.drift) < 0.1)
	Input.action_release("throw_left")
	Input.action_release("throw_right")

