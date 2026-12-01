extends GameTest
## A drift starts from the current steering: steering the drift's way keeps
## the slide and builds on; steering against it unwinds fast, then builds the
## other way, with the aim never backward.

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

	# Steering full right, then a left throw (drifts right): keeps going.
	Input.action_press("steer_right")
	await _wait(0.5)
	var before := cart.lateral_velocity
	Input.action_release("steer_right")
	Input.action_press("throw_left")
	await _wait(0.05)
	check("same way: drift starts from the current slide", cart.drift > 0.6 and cart.lateral_velocity > before * 0.9)
	await _wait(0.3)
	check("same way: never dipped toward straight, keeps building", cart.drift > 0.7)
	Input.action_release("throw_left")
	await _wait(1.5)

	# Steering full right, then a right throw (drifts left): unwinds first.
	Input.action_press("steer_right")
	await _wait(0.5)
	Input.action_release("steer_right")
	Input.action_press("throw_right")
	await _wait(0.05)
	check("against: starts swung right, aim clamped straight out", cart.drift > 0.5 and thrower.aim_angle == 0.0)
	await _wait(0.35)
	check("against: unwound to straight quickly", absf(cart.drift) < 0.1)
	await _wait(0.8)
	check("against: now building left", cart.drift < -0.2)
	Input.action_release("throw_right")

