extends GameTest
## A shift: the clock counts down from the shift length, the road loops
## (fading out before the wrap and back in after, with a "Lap N" banner and
## bundles back on the road), the clock warns near the end, and the bell
## ends the shift once: the cart rolls to a stop, throwing stops, customers
## still waiting give up and count as missed, and the results screen shows
## (fired: nothing was delivered). Ride again only counts once the screen has
## armed.

var level: Node
var route: RouteRun
var cart: CartController
var thrower: Thrower
var tracker: DeliveryTracker
var results: ResultsScreen
var hud: Hud
var banner: RouteBanner
var finishes := 0
var restarts := 0
var thrown := 0
var events: Array[String] = []
var fade_at_wrap := -1.0


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	route = level.get_node("RouteRun")
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	tracker = level.get_node("DeliveryTracker")
	results = level.get_node("ResultsScreen")
	hud = level.get_node("Hud")
	banner = level.get_node("RouteBanner")
	route.finished.connect(func() -> void: finishes += 1)
	route.restart_requested.connect(func() -> void: restarts += 1)
	route.lap_ending.connect(func() -> void: events.append("ending"))
	route.lap_started.connect(func(lap: int) -> void:
		events.append("lap %d" % lap)
		fade_at_wrap = banner.fade_amount())
	thrower.thrown.connect(func(_p: Package) -> void: thrown += 1)

	check("shift running at the start", not route.is_over() and not results.is_showing() and route.lap == 1)
	var full := ceili(route.shift_length)
	check("clock shows the shift length", hud.clock_text() == "%d:%02d" % [full / 60, full % 60], hud.clock_text())
	check("clock isn't warning yet", not hud.clock_warning())

	# Collect a bundle, then ride to the end of the road.
	var bundle: PackageBundle = level.get_node("TestChunk/Pickups").get_child(0)
	bundle._on_area_entered(cart.get_node("Hitbox"))
	check("bundle taken", bundle.is_taken())
	cart.progress = cart.chunk.get_length() - 4.0
	await _wait_for(func() -> bool: return route.lap == 2, 3.0)
	check("the road loops into lap 2", route.lap == 2 and not route.is_over(), "lap %d" % route.lap)
	check("fades out before the wrap", events == ["ending", "lap 2"], "%s" % [events])
	check("screen is dark at the wrap", fade_at_wrap > 0.8, "%.2f" % fade_at_wrap)
	check("cart is back near the start", cart.progress < 5.0, "%.1f m" % cart.progress)
	check("bundles come back each lap", not bundle.is_taken())
	await wait_frames(2)
	check("lap banner shows", banner.banner_text() == "Lap 2", banner.banner_text())
	await wait_seconds(route.fade_time + 0.2)
	check("fades back in", banner.fade_amount() < 0.05, "%.2f" % banner.fade_amount())

	# The last seconds.
	route.time_left = route.warning_time - 0.5
	await wait_frames(2)
	check("clock warns near the end", hud.clock_warning() and route.is_warning())

	# The bell.
	var waiting: Array = []
	for node: Node in get_nodes_in_group(&"characters"):
		if (node as Character).wants_package():
			waiting.append(node)
	var waiting_homes := 0
	for node: Node in get_nodes_in_group(&"homes"):
		if (node as Home).wants_package():
			waiting_homes += 1
	check("customers are waiting before the bell", not waiting.is_empty() and waiting_homes > 0,
			"%d people, %d mailboxes" % [waiting.size(), waiting_homes])
	route.time_left = 0.5
	await _wait_for(route.is_over, 2.0)
	check("the bell ends the shift", route.is_over())
	check("cart is halted and throwing stops", cart.is_halted() and not thrower.enabled)
	await wait_frames(2)
	check("DING!", banner.banner_text() == "DING!", banner.banner_text())
	check("clock shows 0:00", hud.clock_text() == "0:00", hud.clock_text())
	check("waiting customers are missed", route.missed == waiting.size() + waiting_homes,
			"%d missed" % route.missed)
	check("and give up waiting", waiting.all(func(c: Character) -> bool:
			return c.gave_up and not c.wants_package()))

	# No throws once it's over.
	Input.action_press("throw_left")
	await wait_seconds(0.4)
	Input.action_release("throw_left")
	await wait_frames(2)
	check("no throws after the bell", thrown == 0 and not thrower.is_charging(), "%d thrown" % thrown)

	await wait_seconds(results.show_delay + 1.0)
	check("cart rolled to a stop", is_zero_approx(cart.speed), "%.2f m/s" % cart.speed)
	check("finished only once", finishes == 1, "%d" % finishes)

	check("results screen shows", results.is_showing())
	check("nothing delivered: fired", route.is_fired() and results.title_text() == "Fired!", results.title_text())
	check("shows missed", results.stat_text("Missed") == str(route.missed), results.stat_text("Missed"))
	check("shows the quota", results.stat_text("Needed") == str(route.minimum_deliveries), results.stat_text("Needed"))
	check("shows mischief", results.stat_text("Mischief") == str(tracker.mischief), results.stat_text("Mischief"))
	check("shows packages left", results.stat_text("Packages left") == str(thrower.packages), results.stat_text("Packages left"))
	check("shows laps", results.stat_text("Laps") == "2", results.stat_text("Laps"))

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
