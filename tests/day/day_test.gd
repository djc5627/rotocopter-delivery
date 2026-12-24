extends GameTest
## Day: during the countdown no customer comes, the thief spawner is off and
## the clock reads the full day_length; after countdown_time the spawner
## starts, the thief spawner is on and day_started fires. The clock counts
## down (time_left()), day_progress() is the time gone over day_length (0.5
## at half time), and customers giving up don't end the day. When the clock
## runs out with a customer still waiting, or still to come, the day ends as
## any other does (day_ended, day_won, then results_due): the spawner stops,
## the thief spawner turns off and the waiting customer stays. Serving everyone
## ends it early, with progress 1. Deliveries' results count as served or
## thieves stopped, only while the day runs. results_due fires once,
## results_delay after the end. Builds its own worlds: a floor, a row of
## Homes, a CustomerSpawner (auto_start off), a ThiefSpawner, a Deliveries and
## a Day wired to them, with a short day_length.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const RESPAWN := 1.0
## A short day for the tests (s).
const DAY_LENGTH := 3.0

var world: Node3D
var day: Day
var spawner: CustomerSpawner
var thieves: ThiefSpawner
var deliveries: Deliveries
## Signals seen from the day: name → array of argument lists.
var seen := {}


func run() -> void:
	await _test_clock_runs_out()
	await _test_still_to_come()
	await _test_everyone_served()


## Two waves (3 at 0 s, 1 at 1 s) in a 3 s day: the countdown, the clock,
## three give-ups that don't end it, and the clock running out on the last
## customer.
func _test_clock_runs_out() -> void:
	await _build_world([0.0, 1.0], [3, 1], DAY_LENGTH)
	var countdown := day.countdown_time
	await wait_seconds(countdown - 0.2)
	check("countdown: no customers", _wanting().is_empty() and spawner.spawned_count == 0,
			"%d waiting" % _wanting().size())
	check("countdown: thief spawner off", not thieves.enabled)
	check("countdown: state COUNTDOWN", day.state == Day.State.COUNTDOWN, "state %d" % day.state)
	check("countdown: countdown left counts down", day.countdown_left() > 0.0 and day.countdown_left() < 0.5,
			"%.2f s left" % day.countdown_left())
	check("countdown: the clock reads the whole day", day.time_left() == day.day_length,
			"%.2f s, day_length %.2f" % [day.time_left(), day.day_length])
	check("countdown: day_started not yet", _count("day_started") == 0)
	check("countdown: progress 0", day.day_progress() == 0.0, "%.2f" % day.day_progress())
	await until(func() -> bool: return day.state == Day.State.RUNNING, 1.0)
	var started_frame := Engine.get_physics_frames()
	check("after the countdown: the first wave's customers wait",
			_wanting().size() == spawner.wave_sizes[0], "%d waiting" % _wanting().size())
	check("after the countdown: thief spawner on", thieves.enabled)
	check("after the countdown: day_started fired once", _count("day_started") == 1,
			"%d times" % _count("day_started"))

	# A thief knocked over during the day counts.
	deliveries.delivered.emit("thief", null, Vector3.ZERO)
	check("a thief result adds to thieves_stopped", day.thieves_stopped == 1, "%d" % day.thieves_stopped)
	deliveries.delivered.emit("thief_bonk", null, Vector3.ZERO)
	check("a thief_bonk result adds to thieves_stopped too", day.thieves_stopped == 2,
			"%d" % day.thieves_stopped)

	# Three give-ups (the old strikes) don't end the day.
	for customer in _wanting():
		spawner.lose_customer(_home_of(customer))
	await wait_frames(2)
	check("customers giving up don't end the day", day.state == Day.State.RUNNING
			and _count("day_ended") == 0, "state %d" % day.state)

	# The clock: half the day gone, progress 0.5.
	var half := day.day_length * 0.5
	await wait_seconds(half - float(Engine.get_physics_frames() - started_frame) / FPS)
	var gone := float(Engine.get_physics_frames() - started_frame) / FPS
	check("time_left counts down", absf(day.time_left() - (day.day_length - gone)) <= 2.0 / FPS
			and day.time_left() < day.day_length,
			"%.3f s left after %.3f s of %.2f" % [day.time_left(), gone, day.day_length])
	check("day_progress is 0.5 at half time", absf(day.day_progress() - 0.5) <= 2.0 / FPS / day.day_length,
			"%.3f" % day.day_progress())
	check("the second wave's customer waits", _wanting().size() == 1, "%d waiting" % _wanting().size())
	var waiting := _wanting()
	check("still running before time out", day.state == Day.State.RUNNING, "state %d" % day.state)

	# Time out with one customer waiting: the day still ends as a pass.
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length)
	var ended_frame := Engine.get_physics_frames()
	var ended_after := float(ended_frame - started_frame) / FPS
	check("the day ends when the clock runs out", absf(ended_after - day.day_length) <= 3.0 / FPS,
			"%.3f s after Go!, day_length %.2f" % [ended_after, day.day_length])
	check("time out: one is still unserved", day.customers_left() == 1, "%d left" % day.customers_left())
	check("time out with one waiting: day_ended once", _count("day_ended") == 1,
			"%d times" % _count("day_ended"))
	check("time out with one waiting: it ends as a pass", Sfx.play_count(&"day_won") == 1
			and Sfx.play_count(&"day_lost") == 0,
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])
	check("time out: no time left, progress 1", day.time_left() == 0.0 and day.day_progress() == 1.0,
			"%.2f s, %.2f" % [day.time_left(), day.day_progress()])
	check("time out: spawner stopped", spawner.is_stopped())
	check("time out: thief spawner off", not thieves.enabled)
	check("time out: the waiting customer stays", waiting.size() == 1 and is_instance_valid(waiting[0])
			and spawner.waiting_customers().has(waiting[0]))

	# Nothing counts after the end.
	deliveries.delivered.emit("thief", null, Vector3.ZERO)
	deliveries.delivered.emit("mailbox", null, Vector3.ZERO)
	check("a thief after the end isn't counted", day.thieves_stopped == 2, "%d" % day.thieves_stopped)
	check("a serve after the end isn't counted", day.served == 0, "%d" % day.served)
	check("the day ends only once", _count("day_ended") == 1, "%d times" % _count("day_ended"))

	# results_due: results_delay after the end (its frame is recorded).
	await wait_seconds(day.results_delay + 0.3)
	var after := -1.0
	if _count("results_due") > 0:
		after = float(seen["results_due"][0][0] - ended_frame) / FPS
	check("results_due fires results_delay after the end, not before",
			absf(after - day.results_delay) <= 2.0 / FPS,
			"%.3f s after, results_delay %.2f s" % [after, day.results_delay])
	check("results_due fires only once", _count("results_due") == 1, "%d times" % _count("results_due"))


## One served, one still to come (its wave is after the clock runs out): a pass
## too, and the results follow.
func _test_still_to_come() -> void:
	await _build_world([0.0, 50.0], [1, 1], 1.0)
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("still to come: one waits", customers.size() == 1, "%d waiting" % customers.size())
	if customers.size() == 1:
		_serve(customers[0])
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)
	check("time out with one still to come: day_ended once", _count("day_ended") == 1
			and day.served == 1 and day.customers_left() == 1,
			"%d times, %d served, %d left" % [_count("day_ended"), day.served, day.customers_left()])
	check("time out with one still to come: it ends as a pass", Sfx.play_count(&"day_won") == 1
			and Sfx.play_count(&"day_lost") == 0,
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])
	await wait_seconds(day.results_delay + 0.1)
	check("time out with one still to come: the results follow", _count("results_due") == 1,
			"%d times" % _count("results_due"))


## One wave of 3 customers in a 3 s day: all served ends it early.
func _test_everyone_served() -> void:
	await _build_world([0.0], [3], DAY_LENGTH)
	day.start_now()
	await wait_frames(2)
	check("start_now: running with the customers out", day.state == Day.State.RUNNING
			and _wanting().size() == 3 and _count("day_started") == 1, "%d waiting" % _wanting().size())
	var customers := _wanting()
	_serve(customers[0])
	_serve(customers[1])
	check("serves count", day.served == 2, "%d served" % day.served)
	await wait_frames(5)
	check("not over with one still waiting", day.state == Day.State.RUNNING and _count("day_ended") == 0)
	_serve(customers[2])
	await wait_frames(5)
	check("serving everyone early: day_ended once", _count("day_ended") == 1,
			"%d times" % _count("day_ended"))
	check("everyone served: state OVER, spawner stopped", day.state == Day.State.OVER and spawner.is_stopped())
	check("everyone served: time was left", day.time_left() > day.day_length * 0.5,
			"%.2f s left" % day.time_left())
	check("everyone served: progress 1", day.day_progress() == 1.0, "%.2f" % day.day_progress())
	# A serve after the end doesn't count.
	deliveries.delivered.emit("handed_over", null, Vector3.ZERO)
	check("a serve after the end isn't counted", day.served == 3, "%d served" % day.served)


## Serves [param customer] by mailbox and reports it through Deliveries,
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


func _home_of(customer: Character) -> Home:
	for node in world.get_children():
		var home := node as Home
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner with the given waves, a thief spawner, deliveries and the day of
## [param length] seconds.
func _build_world(times: Array, sizes: Array, length: float) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	seen = {}
	Sfx.reset()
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
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.respawn_delay = RESPAWN
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	world.add_child(spawner)
	thieves = ThiefSpawner.new()
	thieves.spawn_seed = SEED
	thieves.position = Vector3(0, 0, 15)
	world.add_child(thieves)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.thief_spawner = thieves
	day.deliveries = deliveries
	day.day_length = length
	day.day_started.connect(func() -> void: _record("day_started", []))
	day.day_ended.connect(func() -> void: _record("day_ended", []))
	day.results_due.connect(func() -> void: _record("results_due", [Engine.get_physics_frames()]))
	world.add_child(day)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
