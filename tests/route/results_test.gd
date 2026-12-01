extends GameTest
## End of a route: crossing the finish line ends it (once), the cart rolls
## to a stop before the road runs out, throwing stops, and the results
## screen shows the route's stats. Ride again only counts once the screen
## has armed.

var level: Node
var route: RouteRun
var cart: CartController
var thrower: Thrower
var tracker: DeliveryTracker
var results: ResultsScreen
var finishes := 0
var restarts := 0
var thrown := 0


func run() -> void:
	level = load_level()
	await wait_frames(3)
	route = level.get_node("RouteRun")
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	tracker = level.get_node("DeliveryTracker")
	results = level.get_node("ResultsScreen")
	route.finished.connect(func(_r: RouteRun.EndReason) -> void: finishes += 1)
	route.restart_requested.connect(func() -> void: restarts += 1)
	thrower.thrown.connect(func(_p: Package) -> void: thrown += 1)

	check("route running at the start", not route.is_over() and not results.is_showing())

	# Skip to just before the finish line.
	cart.progress = route.finish_distance() - 3.0
	await _wait_for(route.is_over, 3.0)
	check("crossing the finish line ends the route", route.is_over() and route.reason == RouteRun.EndReason.COMPLETED)
	check("cart is halted and throwing stops", cart.is_halted() and not thrower.enabled)

	# No throws once it's over.
	Input.action_press("throw_left")
	await wait_seconds(0.4)
	Input.action_release("throw_left")
	await wait_frames(2)
	check("no throws after the finish", thrown == 0 and not thrower.is_charging(), "%d thrown" % thrown)

	await wait_seconds(results.show_delay + 1.0)
	check("cart rolled to a stop", is_zero_approx(cart.speed), "%.2f m/s" % cart.speed)
	check("stopped before the road ran out", cart.progress < cart.chunk.get_length(),
			"%.1f of %.1f m" % [cart.progress, cart.chunk.get_length()])
	check("finished only once", finishes == 1, "%d" % finishes)

	check("results screen shows", results.is_showing())
	check("title says the route's done", results.title_text() == "Route done!", results.title_text())
	check("shows mischief", results.stat_text("Mischief") == str(tracker.mischief), results.stat_text("Mischief"))
	check("shows packages left", results.stat_text("Packages left") == str(thrower.packages), results.stat_text("Packages left"))
	check("shows the time", results.stat_text("Time").begins_with("0:"), results.stat_text("Time"))

	# Ride again: a throw button does it, once.
	Input.action_press("throw_right")
	await wait_frames(2)
	Input.action_release("throw_right")
	Input.action_press("throw_right")
	await wait_frames(2)
	Input.action_release("throw_right")
	await wait_frames(2)
	check("a throw button rides again, once", restarts == 1, "%d" % restarts)


## Waits until [param condition] is true, or [param seconds] pass.
func _wait_for(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1
