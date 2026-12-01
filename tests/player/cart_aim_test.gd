extends GameTest
## Cart-angle aim: the throw follows the body swing (forward as the drift
## builds, the stick only changes the drift), aim_gain scales it, and the
## package really flies that way. Stick aim mode still works when toggled.

var cart: CartController
var thrower: Thrower




func _wait(seconds: float) -> void:
	for _i in ceili(float(int(seconds * 1000.0)) / 1000.0 * FPS):
		cart.lateral_offset = 0.0
		await process_frame


## Angle of the launch's flat direction forward of straight out to the side.
func _launch_forward_angle() -> float:
	var v: Vector3 = thrower.launch_state().velocity - (-cart.global_basis.z * cart.speed)
	var out := v.dot(cart.global_basis.x * thrower.charging_side)
	var ahead := v.dot(-cart.global_basis.z)
	return rad_to_deg(atan2(ahead, out))


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	root.add_child(level)
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	check("defaults to cart-angle aim", thrower.aim_mode == Thrower.AimMode.CART_ANGLE)
	await _wait(0.4)

	Input.action_press("throw_right")
	await _wait(0.1)
	check("drift start: aims about straight out", absf(thrower.aim_angle) < 5.0)
	await _wait(0.8)
	var early := thrower.aim_angle
	check("centred: aim swings forward as the drift builds", early > 5.0)
	Input.action_press("steer_left")
	await _wait(0.8)
	Input.action_release("steer_left")
	var full := thrower.aim_angle
	check("full drift: further forward", full > early + 10.0)
	check("aim matches the body swing x gain", absf(full - minf(90.0, thrower.mount_angle + rad_to_deg(cart.body_yaw()) * thrower.aim_gain)) < 0.5)
	check("package launches along the aim", absf(_launch_forward_angle() - full) < 0.5)
	Input.action_press("steer_right")
	await _wait(0.5)
	check("pushed against: aim swings back as the drift is fought", thrower.aim_angle < full - 5.0)
	Input.action_release("steer_right")

	var gain := thrower.aim_gain
	thrower.aim_gain = 1.0
	await _wait(0.1)
	check("aim gain 1 follows the body exactly", absf(thrower.aim_angle - rad_to_deg(cart.body_yaw())) < 0.5)
	thrower.aim_gain = gain
	Input.action_release("throw_right")
	await _wait(1.2)

	thrower.aim_mode = Thrower.AimMode.STICK
	Input.action_press("steer_right")
	await _wait(0.1)
	Input.action_press("throw_left")
	await _wait(0.1)
	check("stick mode: left throw with stick right aims at max", absf(thrower.aim_angle - thrower.max_forward_angle) < 1.0)
	Input.action_release("throw_left")
	Input.action_release("steer_right")

