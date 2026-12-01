extends GameTest
## Switching throw sides mid-charge keeps the charge, doesn't throw, and winds
## the drift back the other way through straight (aim may point backward
## meanwhile). After release the drift eases out over drift_recovery_time
## with the stick centred, and steering takes over at once.

var cart: CartController
var thrower: Thrower
var thrown := 0




func _wait(seconds: float) -> void:
	for _i in ceili(float(int(seconds * 1000.0)) / 1000.0 * FPS):
		cart.lateral_offset = 0.0
		await process_frame


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	root.add_child(level)
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	thrower.thrown.connect(func(_p: Package) -> void: thrown += 1)
	await _wait(0.4)

	# Right throw, drift left fully.
	Input.action_press("throw_right")
	Input.action_press("steer_left")
	await _wait(0.7)
	Input.action_release("steer_left")
	check("right throw: full left drift", cart.drift < -0.95)
	var charge_before := thrower.charge

	# Switch to left while still holding right.
	Input.action_press("throw_left")
	await _wait(0.05)
	check("switched to left, no throw", thrower.charging_side == -1 and thrown == 0)
	check("charge kept", thrower.charge >= charge_before)
	check("drift now winds right", cart.drift_side == 1)
	check("aim clamped at straight sideways right after the switch", is_zero_approx(thrower.aim_angle))
	Input.action_release("throw_right")
	await _wait(0.05)
	check("letting go of the old button doesn't throw", thrown == 0 and thrower.is_charging())
	# Even holding against the new drift, it unwinds fast to straight.
	Input.action_press("steer_left")
	await _wait(0.3)
	Input.action_release("steer_left")
	check("unwound to straight within ~0.35 s despite holding against", absf(cart.drift) < 0.15)
	await _wait(0.2)
	check("aim never backward", thrower.aim_angle >= 0.0)
	Input.action_press("steer_right")
	await _wait(cart.drift_build_time_pushed + 0.2)
	Input.action_release("steer_right")
	check("pushed: wound through straight to the right", cart.drift > 0.95)
	check("aim now forward", thrower.aim_angle > 30.0)
	Input.action_release("throw_left")
	await _wait(0.05)
	check("released: one throw", thrown == 1 and not thrower.is_charging())

	# Recovery with the stick centred.
	await _wait(cart.drift_recovery_time * 0.4)
	check("easing out: still partly drifting partway through recovery", cart.drift > 0.2 and cart.drift < 0.8)
	await _wait(cart.drift_recovery_time + 0.3)
	check("eased out after recovery time", cart.drift == 0.0)

	# Recovery cut short by steering.
	await _wait(0.4)
	Input.action_press("throw_right")
	Input.action_press("steer_left")
	await _wait(0.7)
	Input.action_release("throw_right")
	await _wait(0.05)
	check("released with stick held: steering takes over at once", cart.drift == 0.0)
	Input.action_release("steer_left")

