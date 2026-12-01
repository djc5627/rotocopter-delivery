extends GameTest
## Right throw drifts left: centred builds slowly, pushed left builds fast,
## and at the road edge
## the cart keeps its drift angle while scraping.

var cart: CartController




## Waits [param seconds], keeping the cart mid-road unless [param edge].
func _wait(seconds: float, edge := false) -> void:
	for _i in ceili(float(int(seconds * 1000.0)) / 1000.0 * FPS):
		if not edge:
			cart.lateral_offset = 0.0
		await process_frame


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	root.add_child(level)
	cart = level.get_node("Cart")
	await _wait(0.3)

	Input.action_press("throw_right")
	await _wait(0.1)
	check("right throw drifts left", cart.drift_side == -1)
	check("starts nearly straight", absf(cart.drift) < 0.1 and absf(cart.lateral_velocity) < 0.5)
	await _wait(0.6)
	check("centred: still building slowly after 0.7 s", absf(cart.drift) > 0.15 and absf(cart.drift) < 0.45)
	check("slides left, not right", cart.lateral_velocity < 0.0)

	Input.action_press("steer_left")
	await _wait(cart.drift_build_time_pushed)
	Input.action_release("steer_left")
	check("pushed left: built fully within drift_build_time_pushed", absf(cart.drift) > 0.95)

	Input.action_press("steer_left")
	await _wait(1.5, true)
	Input.action_release("steer_left")
	check("at the left edge", is_equal_approx(cart.lateral_offset, -cart.max_offset()))
	check("scraping: keeps full drift angle", absf(cart.drift) > 0.95 and cart.get_node("Body").rotation.y > deg_to_rad(15.0))
	check("scraping: dust still going", (cart.get_node("Body/DriftDust") as DriftDust).is_kicking())

	Input.action_release("throw_right")
	await _wait(1.6)
	check("released: drift eased out, body straight", not cart.is_drifting() and absf(cart.drift) == 0.0 and absf(cart.get_node("Body").rotation.y) < deg_to_rad(5.0))

