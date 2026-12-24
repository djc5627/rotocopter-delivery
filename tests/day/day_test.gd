extends GameTest
## Day: during the countdown no customer comes, the thief spawner is off and
## the clock reads the full day_length; after countdown_time the spawner
## starts, the thief spawner is on and day_started fires. The clock counts
## down (time_left()), day_progress() is the time gone over day_length (0.5
## at half time), and customers giving up don't end the day. When the clock
## runs out with a customer still waiting, or still to come, on a day with no
## minimum, the day ends as a pass (day_ended, day_won, then results_due): the spawner stops,
## the thief spawner turns off and the waiting customer stays. Serving everyone
## doesn't end it: with nobody at the bell (day_bell_test) it runs to the clock. Deliveries' results count as served or
## thieves stopped, only while the day runs. results_due fires once,
## results_delay after the end.
##
## With a minimum: one short when the clock runs out loses the day (day_lost instead of
## day_won), exactly the minimum passes it, and so does a package handed over in the
## clock's last frame, whichever node ticks first. A lost customer can lose the day, but
## doesn't end it. The minimum is never more than the day has. The stars' numbers for both
## weeks' five days are the spec's, with and without a part customer. Builds its own worlds: a floor, a row of
## Homes, a CustomerSpawner (auto_start off), a ThiefSpawner, a Deliveries and
## a Day wired to them, with a short day_length.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const WEEKS := ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
## The spec's rule worked out by hand, Monday to Friday: customers served for one, two
## and three stars, with the part customer and without.
const STARS_WITH := [[5, 7, 8], [6, 9, 10], [7, 10, 11], [8, 11, 12], [9, 12, 13]]
const STARS_WITHOUT := [[5, 7, 7], [6, 8, 9], [7, 9, 10], [8, 10, 11], [9, 11, 12]]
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
	await _test_one_short()
	await _test_exactly_enough()
	await _test_customers_lost()
	await _test_last_frame()
	_test_week_stars()
	_test_odd_minimums()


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
	check("time out with one waiting: it ends as a pass", _passed() and Sfx.play_count(&"day_won") == 1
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
	check("time out with one still to come: it ends as a pass", _passed() and Sfx.play_count(&"day_won") == 1
			and Sfx.play_count(&"day_lost") == 0,
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])
	await wait_seconds(day.results_delay + 0.1)
	check("time out with one still to come: the results follow", _count("results_due") == 1,
			"%d times" % _count("results_due"))


## One wave of 3 customers in a 3 s day: with all served it still runs to the clock.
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
	await wait_seconds(DAY_LENGTH * 0.5)
	check("everyone served: the day goes on", day.customers_left() == 0 and day.state == Day.State.RUNNING
			and _count("day_ended") == 0 and day.time_left() > 0.5, "%d left, %.2f s to go" % [
			day.customers_left(), day.time_left()])
	await until(func() -> bool: return day.state == Day.State.OVER, DAY_LENGTH)
	check("everyone served: it ends with the clock, passed, once", _count("day_ended") == 1 and _passed()
			and day.time_left() == 0.0, "%d times, %.2f s left" % [_count("day_ended"), day.time_left()])
	check("everyone served: spawner stopped", spawner.is_stopped())
	check("everyone served: progress 1", day.day_progress() == 1.0, "%.2f" % day.day_progress())
	# A serve after the end doesn't count.
	deliveries.delivered.emit("handed_over", null, Vector3.ZERO)
	check("a serve after the end isn't counted", day.served == 3, "%d served" % day.served)


## 2 of 4 served, and 3 needed, as the clock runs out: lost.
func _test_one_short() -> void:
	await _play_minimum(2)
	check("one short: the clock ran out", day.time_left() == 0.0 and day.served == 2 and day.minimum() == 3,
			"%d served of %d" % [day.served, day.minimum()])
	check("one short: the day is lost, once", _count("day_ended") == 1 and not _passed() and not day.passed(),
			"%d times" % _count("day_ended"))
	check("one short: day_lost and no day_won", Sfx.play_count(&"day_won") == 0
			and Sfx.play_count(&"day_lost") == 1,
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])
	check("one short: no stars", day.star_count() == 0 and day.next_star_at() == 3,
			"%d, next at %d" % [day.star_count(), day.next_star_at()])
	deliveries.delivered.emit("mailbox", null, Vector3.ZERO)
	check("one short: a package after the end changes nothing", day.served == 2 and not day.passed())
	await wait_seconds(day.results_delay + 0.1)
	check("one short: the results follow", _count("results_due") == 1, "%d times" % _count("results_due"))


## 3 of 4 served, and 3 needed: passed.
func _test_exactly_enough() -> void:
	await _play_minimum(3)
	check("exactly the minimum: the clock ran out", day.time_left() == 0.0 and day.served == 3)
	check("exactly the minimum: passed, once", _count("day_ended") == 1 and _passed() and day.passed())
	check("exactly the minimum: day_won and no day_lost", Sfx.play_count(&"day_won") == 1
			and Sfx.play_count(&"day_lost") == 0,
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])


## Plays a day of 3 customers and one who never comes, 3 of whom must be served, until
## the clock runs out with [param count] served.
func _play_minimum(count: int) -> void:
	await _build_world([0.0, 50.0], [3, 1], 1.0)
	day.min_served = 3
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("minimum: three wait", customers.size() == 3, "%d waiting" % customers.size())
	for i in mini(count, customers.size()):
		check("minimum: not enough before the third", not day.passed() and day.star_count() == 0)
		_serve(customers[i])
	check("minimum: passed() follows the count", day.passed() == (count >= 3))
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)


## Both customers must be served, but one's package is stolen: the day goes on to the
## clock, and is lost.
func _test_customers_lost() -> void:
	await _build_world([0.0], [2], DAY_LENGTH)
	day.min_served = 2
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	_serve(customers[0])
	spawner.lose_customer(_home_of(customers[1]))
	await wait_frames(5)
	check("a customer lost: nobody is left, and the day goes on", day.customers_left() == 0
			and day.state == Day.State.RUNNING, "%d left, state %d" % [day.customers_left(), day.state])
	await until(func() -> bool: return day.state == Day.State.OVER, DAY_LENGTH + 0.5)
	check("a customer lost: below the minimum, so it's lost", day.served == 1 and _count("day_ended") == 1
			and not _passed(), "%d served of %d" % [day.served, day.minimum()])


## The package that makes the minimum is handed over in the very frame the clock runs
## out, by a node that ticks before the spawner and the Day, or after both.
func _test_last_frame() -> void:
	for first: bool in [true, false]:
		var label := "last frame, %s" % ("before the Day" if first else "after it")
		await _build_world([0.0, 50.0], [1, 1], DAY_LENGTH)
		day.min_served = 1
		var won: Array[Character] = []
		spawner.customer_served.connect(func(customer: Character, _home: Home) -> void: won.append(customer))
		var ended_in := [-1]
		day.day_ended.connect(func(_was_passed: bool) -> void: ended_in[0] = Engine.get_physics_frames())
		day.start_now()
		await wait_frames(2)
		var server := LastFrameServer.new()
		server.serve = _serve.bind(_wanting()[0])
		world.add_child(server)
		if first:
			world.move_child(server, 0)
		day._elapsed = day.day_length
		await wait_frames(1)
		await until(func() -> bool: return day.state == Day.State.OVER, 0.1)
		check("%s: the clock ran out as it was handed over" % label, day.state == Day.State.OVER
				and day.time_left() == 0.0 and server.frame == ended_in[0],
				"handed over in frame %d, ended in %d" % [server.frame, ended_in[0]])
		check("%s: the Day and the spawner both count it" % label, day.served == 1 and won.size() == 1,
				"%d served, %d for the spawner" % [day.served, won.size()])
		check("%s: so the day is passed" % label, _count("day_ended") == 1 and _passed())


## What each day of both weeks asks for one, two and three stars.
func _test_week_stars() -> void:
	for path: String in WEEKS:
		var week := load(path) as RunPlan
		for with_part: bool in [true, false]:
			var wanted: Array = STARS_WITH if with_part else STARS_WITHOUT
			check("%s: five days" % path.get_file(), week.days.size() == wanted.size())
			for i in mini(week.days.size(), wanted.size()):
				_check_stars(week.days[i], with_part, wanted[i],
						"%s %s, %s gold" % [path.get_file(), week.days[i].day_name, "with" if with_part else "no"])


## Serves one after another, looking at the stars each time.
func _check_stars(plan: DayPlan, with_part: bool, wanted: Array, label: String) -> void:
	var alone := _day_alone(plan.wave_sizes, plan.min_served, with_part)
	var got := [alone.stars_at(1), alone.stars_at(2), alone.stars_at(3)]
	check("%s: stars at %s" % [label, wanted], got == wanted, str(got))
	var right := true
	for count in alone.day_customers() + 1:
		alone.served = count
		var stars := wanted.filter(func(at: int) -> bool: return count >= at).size()
		var next: int = wanted[stars] if stars < 3 else 0
		if alone.star_count() != stars or alone.next_star_at() != next or alone.passed() != (stars > 0):
			right = false
			check("%s: %d served" % [label, count], false, "%d stars, next at %d; wanted %d, %d"
					% [alone.star_count(), alone.next_star_at(), stars, next])
	check("%s: the stars and the next one follow the count" % label, right)
	alone.spawner.free()
	alone.free()


## Minimums that don't fit the day.
func _test_odd_minimums() -> void:
	var small := _day_alone(PackedInt32Array([2]), 5, false)
	small.served = 1
	check("a minimum above the day's customers: not passed with one missing", small.minimum() == 2
			and not small.passed(), "minimum %d" % small.minimum())
	small.served = 2
	check("a minimum above the day's customers: everyone passes it", small.passed() and small.star_count() == 3
			and small.next_star_at() == 0, "%d stars" % small.star_count())
	small.min_served = 0
	small.served = 0
	check("no minimum: passed with nobody served, and no stars", small.passed() and small.star_count() == 0
			and small.next_star_at() == 0)
	small.served = 2
	check("no minimum: no stars however many", small.star_count() == 0, "%d" % small.star_count())
	small.spawner.free()
	small.free()


## A Day that isn't in the tree, with waves of [param sizes] and maybe a part customer.
func _day_alone(sizes: PackedInt32Array, minimum: int, with_part: bool) -> Day:
	var alone := Day.new()
	alone.min_served = minimum
	alone.spawner = CustomerSpawner.new()
	alone.spawner.wave_sizes = sizes
	for i in sizes.size():
		alone.spawner.wave_times.append(i * 10.0)
	if with_part:
		alone.spawner.set_part(CopterBook.book().parts[0], null, 1.0)
	return alone


## What the last day_ended said.
func _passed() -> bool:
	return _count("day_ended") > 0 and seen["day_ended"][-1][0]


## Calls serve in its first physics frame, as an elf handing over would.
class LastFrameServer extends Node:
	var serve: Callable
	## The physics frame it did (-1 before).
	var frame := -1

	func _physics_process(_delta: float) -> void:
		if frame < 0:
			frame = Engine.get_physics_frames()
			serve.call()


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
	day.day_ended.connect(func(passed: bool) -> void: _record("day_ended", [passed]))
	day.results_due.connect(func() -> void: _record("results_due", [Engine.get_physics_frames()]))
	world.add_child(day)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
