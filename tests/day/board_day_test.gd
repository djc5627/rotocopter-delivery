extends GameTest
## BoardDay: during the countdown no customer comes and the thief spawner is
## off; after countdown_time the spawner starts, the thief spawner is on and
## day_started fires. Each give-up is a strike (strike_added); the third ends
## the day (day_ended(true)): the spawner stops and the thief spawner turns
## off, and later give-ups don't count. Serving everyone rings the bell
## (day_ended(false)). BoardDeliveries' results count as served or thieves
## stopped, only while the day runs. results_due fires once, results_delay
## after the end. Builds its own worlds: a floor, a row of GreyboxHomes, a
## CustomerSpawner (auto_start off), a ThiefSpawner, a BoardDeliveries and a
## BoardDay wired to them.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const RESPAWN := 1.0
const PATIENCE := 300.0

var world: Node3D
var day: BoardDay
var spawner: CustomerSpawner
var thieves: ThiefSpawner
var deliveries: BoardDeliveries
## Signals seen from the day: name → array of argument lists.
var seen := {}


func run() -> void:
	await _test_strikes()
	await _test_bell()


## A day of 6 customers, 3 waiting at once: countdown, strikes, the third
## strike's end, thieves stopped and results_due.
func _test_strikes() -> void:
	await _build_world([6], [3])
	var countdown := day.countdown_time
	await wait_seconds(countdown - 0.2)
	check("countdown: no customers", _wanting().is_empty() and spawner.spawned_count == 0,
			"%d waiting" % _wanting().size())
	check("countdown: thief spawner off", not thieves.enabled)
	check("countdown: state COUNTDOWN", day.state == BoardDay.State.COUNTDOWN, "state %d" % day.state)
	check("countdown: time left counts down", day.countdown_left() > 0.0 and day.countdown_left() < 0.5,
			"%.2f s left" % day.countdown_left())
	check("countdown: day_started not yet", _count("day_started") == 0)
	check("countdown: progress 0", day.day_progress() == 0.0, "%.2f" % day.day_progress())
	await wait_seconds(0.4)
	check("after the countdown: the first phase's customers wait",
			_wanting().size() == spawner.phase_waiting[0], "%d waiting" % _wanting().size())
	check("after the countdown: thief spawner on", thieves.enabled)
	check("after the countdown: state RUNNING", day.state == BoardDay.State.RUNNING, "state %d" % day.state)
	check("after the countdown: day_started fired once", _count("day_started") == 1,
			"%d times" % _count("day_started"))
	check("customers_to_go is the day's total at the start",
			day.customers_to_go() == spawner.day_customers(),
			"%d of %d" % [day.customers_to_go(), spawner.day_customers()])

	# A thief knocked over during the day counts.
	deliveries.delivered.emit("thief", null, Vector3.ZERO)
	check("a thief result adds to thieves_stopped", day.thieves_stopped == 1, "%d" % day.thieves_stopped)
	deliveries.delivered.emit("thief_bonk", null, Vector3.ZERO)
	check("a thief_bonk result adds to thieves_stopped too", day.thieves_stopped == 2,
			"%d" % day.thieves_stopped)

	# First strike.
	var to_go := day.customers_to_go()
	var customers := _wanting()
	check("lose_customer works", spawner.lose_customer(_home_of(customers[0])))
	check("a give-up adds a strike", day.strikes == 1, "%d strikes" % day.strikes)
	check("strike_added(1) fired", seen.get("strike_added", []) == [[1]], "%s" % [seen.get("strike_added")])
	check("customers_to_go goes down by one for a strike", day.customers_to_go() == to_go - 1,
			"%d, was %d" % [day.customers_to_go(), to_go])
	check("one strike doesn't end the day", day.state == BoardDay.State.RUNNING)

	# Second and third: the day ends at once.
	spawner.lose_customer(_home_of(customers[1]))
	check("two strikes: still running", day.state == BoardDay.State.RUNNING and _count("day_ended") == 0)
	spawner.lose_customer(_home_of(customers[2]))
	var ended_frame := Engine.get_physics_frames()
	check("the third strike ends the day: day_ended(true)", seen.get("day_ended", []) == [[true]],
			"%s" % [seen.get("day_ended")])
	check("the third strike: state OVER", day.state == BoardDay.State.OVER, "state %d" % day.state)
	check("the third strike: spawner stopped", spawner.is_stopped())
	check("the third strike: thief spawner off", not thieves.enabled)
	var spawned := spawner.spawned_count
	await wait_seconds(spawner.respawn_delay + 0.5)
	check("after the end: no new customer after respawn_delay", spawner.spawned_count == spawned
			and _wanting().is_empty(), "%d spawned, was %d" % [spawner.spawned_count, spawned])

	# Nothing counts after the end: a fourth give-up (by hand, since the
	# stopped spawner refuses lose_customer) and a thief.
	spawner.customer_gave_up.emit(null, null)
	check("a fourth give-up adds no strike", day.strikes == 3 and seen.get("strike_added", []).size() == 3,
			"%d strikes" % day.strikes)
	deliveries.delivered.emit("thief", null, Vector3.ZERO)
	deliveries.delivered.emit("thief_bonk", null, Vector3.ZERO)
	check("a thief after the end isn't counted", day.thieves_stopped == 2, "%d" % day.thieves_stopped)
	check("the day ends only once", _count("day_ended") == 1, "%d times" % _count("day_ended"))

	# results_due: results_delay after the end (its frame is recorded).
	var waited := float(Engine.get_physics_frames() - ended_frame) / FPS
	await wait_seconds(maxf(day.results_delay - waited, 0.0) + day.results_delay + 0.5)
	var after := -1.0
	if _count("results_due") > 0:
		after = float(seen["results_due"][0][0] - ended_frame) / FPS
	check("results_due fires results_delay after the end, not before",
			absf(after - day.results_delay) <= 2.0 / FPS,
			"%.3f s after, results_delay %.2f s" % [after, day.results_delay])
	check("results_due fires only once", _count("results_due") == 1, "%d times" % _count("results_due"))


## A day of 3 customers, all waiting at once: one gives up, two are served,
## and the bell ends it.
func _test_bell() -> void:
	await _build_world([3], [3])
	day.start_now()
	await wait_frames(2)
	check("start_now: running with the customers out", day.state == BoardDay.State.RUNNING
			and _wanting().size() == 3 and _count("day_started") == 1, "%d waiting" % _wanting().size())
	var customers := _wanting()
	spawner.lose_customer(_home_of(customers[0]))
	var to_go := day.customers_to_go()
	_serve(customers[1])
	check("a serve counts", day.served == 1, "%d served" % day.served)
	check("customers_to_go goes down by one for a serve", day.customers_to_go() == to_go - 1,
			"%d, was %d" % [day.customers_to_go(), to_go])
	await wait_frames(5)
	check("not over with one still waiting", day.state == BoardDay.State.RUNNING and _count("day_ended") == 0)
	_serve(customers[2])
	await wait_frames(5)
	check("the bell ends the day: day_ended(false)", seen.get("day_ended", []) == [[false]],
			"%s" % [seen.get("day_ended")])
	check("the bell: state OVER, spawner stopped", day.state == BoardDay.State.OVER and spawner.is_stopped())
	check("served counts both", day.served == 2 and day.strikes == 1,
			"%d served, %d strikes" % [day.served, day.strikes])
	check("at the bell: none to go, progress 1", day.customers_to_go() == 0 and day.day_progress() == 1.0,
			"%d to go, %.2f" % [day.customers_to_go(), day.day_progress()])
	# A serve after the end doesn't count.
	deliveries.delivered.emit("handed_over", null, Vector3.ZERO)
	check("a serve after the end isn't counted", day.served == 2, "%d served" % day.served)


## Serves [param customer] by mailbox and reports it through BoardDeliveries,
## as an elf's posting would.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries.delivered.emit("mailbox", home, customer.global_position)


func _count(signal_name: String) -> int:
	return (seen.get(signal_name, []) as Array).size()


func _record(signal_name: String, args: Array) -> void:
	if not seen.has(signal_name):
		seen[signal_name] = []
	seen[signal_name].append(args)


func _home_of(customer: Character) -> GreyboxHome:
	for node in world.get_children():
		var home := node as GreyboxHome
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner with the given phases, a thief spawner, deliveries and the day.
func _build_world(customers: Array, waiting: Array) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	seen = {}
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in HOME_COUNT:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.respawn_delay = RESPAWN
	spawner.patience_time = PATIENCE
	spawner.phase_customers = PackedInt32Array(customers)
	spawner.phase_waiting = PackedInt32Array(waiting)
	world.add_child(spawner)
	thieves = ThiefSpawner.new()
	thieves.spawn_seed = SEED
	thieves.position = Vector3(0, 0, 15)
	world.add_child(thieves)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.thief_spawner = thieves
	day.deliveries = deliveries
	day.day_started.connect(func() -> void: _record("day_started", []))
	day.strike_added.connect(func(n: int) -> void: _record("strike_added", [n]))
	day.day_ended.connect(func(out: bool) -> void: _record("day_ended", [out]))
	day.results_due.connect(func() -> void: _record("results_due", [Engine.get_physics_frames()]))
	world.add_child(day)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
