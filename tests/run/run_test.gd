extends GameTest
## Run: with no run going it starts one on day 0 and applies day 0's
## DayPlan (the day's length, the spawner's waves and seed, the thief
## spawner's delays and seed, re-seeding RNGs whose _ready already ran). On a
## later day it applies that day's numbers and the money starts at the run
## total, so day_score() is today's money only; the money carries from one
## day to the next. The day's end is recorded in RunState; the end of the last
## day ends the run (is_week_done(), run_ended) and the end of any other
## doesn't. With no minimum (the plan's own days), a clock running out with customers
## unserved changes none of that. With one: each side job won pays star_bonus
## into the run's money, once, and not into deliveries.score; a day below it, the last
## included, ends the run (is_lost(), run_lost) with no stars or bonus, and the next board
## starts a new one. Builds its own worlds like tests/day/board_day_test.gd, with a
## two-day plan made in code; the spawners are added before the Run, so
## their _ready has run when it applies the day.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 2468
## The world's own values, which the plan's must replace.
const WORLD_THIEF_DELAY := 20.0

var world: Node3D
var board_run: Run
var day: Day
var spawner: CustomerSpawner
var thieves: ThiefSpawner
var deliveries: Deliveries
var side_jobs: SideJobs
var plan: RunPlan
## Times run_ended fired in this world.
var ended := 0
## Times run_lost did.
var lost := 0


func run() -> void:
	RunState.reset()
	plan = _make_plan()
	await _test_first_day()
	await _test_second_day()
	await _test_unserved()
	for day_plan in plan.days:
		day_plan.min_served = 2
	await _test_star_bonus()
	await _test_lost(0)
	await _test_lost(1)
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	# Day 0 is short so its clock runs out quickly; neither is the
	# world's own day_length.
	result.days.append(_make_day("Firstday", [0.0, 0.5], [3, 2], 7.0, 9.0, 1.5))
	result.days.append(_make_day("Secondday", [0.0, 40.0], [3, 4], 5.0, 6.0, 250.0))
	return result


func _make_day(day_name: String, times: Array, sizes: Array,
		first: float, interval: float, length: float) -> DayPlan:
	var result := DayPlan.new()
	result.day_name = day_name
	result.day_length = length
	result.wave_times = PackedFloat32Array(times)
	result.wave_sizes = PackedInt32Array(sizes)
	result.thief_first_delay = first
	result.thief_interval = interval
	return result


## No run going: a run starts on day 0 with day 0's numbers; the end of day
## 0 of 2 records the day but doesn't end the run.
func _test_first_day() -> void:
	RunState.reset()
	await _build_world()
	var today: DayPlan = plan.days[0]
	check("no run going: a run starts", RunState.running)
	check("the new run is on day 0", RunState.day_index == 0, "day %d" % RunState.day_index)
	check("the new run uses new_run_seed", RunState.run_seed == board_run.new_run_seed,
			"%d, wanted %d" % [RunState.run_seed, board_run.new_run_seed])
	check("day_name and day_number are day 0's", board_run.day_name() == "Firstday"
			and board_run.day_number() == 1 and board_run.day_count() == 2,
			"%s %d/%d" % [board_run.day_name(), board_run.day_number(), board_run.day_count()])
	check("next_day_name is day 1's", board_run.next_day_name() == "Secondday", board_run.next_day_name())
	check("not the last day", not board_run.is_last_day())
	_check_applied(today, "day 0")
	check("day 0: score starts at 0", deliveries.score == 0 and board_run.day_start_score() == 0,
			"%d" % deliveries.score)

	# A give-up and a serve, then the day ends.
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("day 0: customers came", customers.size() >= 2, "%d waiting" % customers.size())
	if customers.size() < 2:
		return
	spawner.lose_customer(_home_of(customers[0]))
	_serve(customers[1])
	var points := int(deliveries.points.get("mailbox", 0))
	check("day 0: a serve scores its points", board_run.day_score() == points,
			"%d, wanted %d" % [board_run.day_score(), points])
	day.end_day()
	check("the end records the day", RunState.records.size() == 1, "%d records" % RunState.records.size())
	if RunState.records.size() == 1:
		var record: Dictionary = RunState.records[0]
		# One more than the waves': the part customer.
		check("the record has the day's numbers", record.get("name") == "Firstday"
				and record.get("served") == 1 and not record.has("strikes")
				and record.get("score") == points and record.get("customers") == today.customer_count() + 1,
				str(record))
	check("the run total has the day's score", RunState.run_total == points,
			"%d, wanted %d" % [RunState.run_total, points])
	check("the end of day 0 of 2: the run goes on", ended == 0 and not board_run.is_week_done(),
			"run_ended %d times, week done %s" % [ended, board_run.is_week_done()])

	# The next day (as the results screen's button would) starts with the
	# money made so far.
	RunState.advance()
	await _build_world()
	check("the money carries to the next day", deliveries.score == points
			and board_run.day_start_score() == points and board_run.day_score() == 0,
			"%d, start %d, wanted %d" % [deliveries.score, board_run.day_start_score(), points])


## Day 1 with a run total of 500: day 1's numbers apply, the score starts at
## 500, a serve makes day_score() its points only, and the end of the last
## day ends the run.
func _test_second_day() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 500
	RunState.advance()
	await _build_world()
	var today: DayPlan = plan.days[1]
	check("a run going isn't restarted", RunState.running and RunState.day_index == 1
			and RunState.run_seed == SEED, "day %d, seed %d" % [RunState.day_index, RunState.run_seed])
	check("day_name is day 1's", board_run.day_name() == "Secondday" and board_run.day_number() == 2,
			"%s %d" % [board_run.day_name(), board_run.day_number()])
	check("next_day_name on the last day is empty", board_run.next_day_name() == "",
			board_run.next_day_name())
	check("day 1 is the last day", board_run.is_last_day())
	_check_applied(today, "day 1")
	check("day 1: score starts at the run total", deliveries.score == 500
			and board_run.day_start_score() == 500, "%d" % deliveries.score)
	check("day 1: day_score is 0 at the start", board_run.day_score() == 0, "%d" % board_run.day_score())

	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("day 1: customers came", not customers.is_empty())
	if customers.is_empty():
		return
	_serve(customers[0])
	var points := int(deliveries.points.get("mailbox", 0))
	check("day 1: day_score is the serve's points only", board_run.day_score() == points,
			"%d, wanted %d" % [board_run.day_score(), points])
	check("day 1: the team score is the run total", deliveries.score == 500 + points, "%d" % deliveries.score)
	day.end_day()
	check("the end of the last day: week done", board_run.is_week_done())
	check("the end of the last day: run_ended once", ended == 1, "%d times" % ended)
	check("the run total adds the day", RunState.run_total == 500 + points, "%d" % RunState.run_total)
	check("the day is recorded", RunState.records.size() == 1
			and RunState.records[0].get("score") == points, str(RunState.records))


## The clock runs out on day 0 of 2 with customers unserved: the day is recorded
## and day 1 follows with its money. Day 1 ends the same way: the week is done.
func _test_unserved() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("unserved: customers came", customers.size() >= 2, "%d waiting" % customers.size())
	if customers.size() < 2:
		return
	_serve(customers[0])
	var points := int(deliveries.points.get("mailbox", 0))
	await _run_clock_out("day 0 unserved")
	check("day 0 unserved: the run goes on", ended == 0 and not board_run.is_week_done(),
			"run_ended %d times, week done %s" % [ended, board_run.is_week_done()])
	check("day 0 unserved: the day is recorded", RunState.records.size() == 1
			and RunState.records[0].get("name") == "Firstday"
			and RunState.records[0].get("served") == 1, str(RunState.records))

	RunState.advance()
	await _build_world()
	check("day 0 unserved: day 1 follows in the same run", board_run.day_name() == "Secondday"
			and RunState.run_seed == SEED and day.state == Day.State.COUNTDOWN,
			"%s, seed %d, state %d" % [board_run.day_name(), RunState.run_seed, day.state])
	check("day 0 unserved: its money carries", points > 0 and deliveries.score == points,
			"%d, wanted %d" % [deliveries.score, points])

	day.day_length = 1.0
	day.start_now()
	await _run_clock_out("last day unserved")
	check("last day unserved: week done, run_ended once", board_run.is_week_done() and ended == 1,
			"week done %s, run_ended %d times" % [board_run.is_week_done(), ended])
	check("last day unserved: both days are recorded", RunState.records.size() == 2, str(RunState.records))


## None, one, then both of two side jobs won on day 0 of 2, always with the same served.
func _test_star_bonus() -> void:
	RunState.forced_jobs = [SideJob.GUARD, SideJob.RAIDER]
	for stars: int in [0, 1, 2]:
		var label := "%d stars" % stars
		RunState.reset()
		RunState.start_new_run(SEED)
		RunState.run_total = 100
		await _build_world()
		_check_applied(plan.days[0], label)
		day.start_now()
		deliveries.score += 30
		day.served = 5
		for id: StringName in side_jobs.jobs().slice(0, stars):
			side_jobs.win(id, Vector3.ZERO)
		check("%s: that many" % label, side_jobs.won().size() == stars, str(side_jobs.won()))
		await _run_clock_out(label)
		var bonus := stars * board_run.star_bonus
		check("%s: the bonus is in the run's money" % label, board_run.star_bonus > 0
				and RunState.run_total == 130 + bonus, "$%d, bonus %d" % [RunState.run_total, bonus])
		check("%s: and not in the deliveries'" % label, deliveries.score == 130 and board_run.day_score() == 30,
				"$%d" % deliveries.score)
		check("%s: the run and the day's record have them" % label, RunState.stars == ([stars] as Array[int])
				and RunState.records.size() == 1 and RunState.records[0].get("stars") == stars
				and RunState.records[0].get("star_bonus") == bonus and RunState.records[0].get("score") == 30,
				"%s, %s" % [RunState.stars, RunState.records])
		check("%s: the run goes on" % label, RunState.running and not board_run.is_lost() and lost == 0)
		day.end_day()
		await wait_seconds(day.results_delay + 0.2)
		check("%s: paid once" % label, RunState.run_total == 130 + bonus and RunState.stars.size() == 1,
				"$%d" % RunState.run_total)
		RunState.advance()
		await _build_world()
		check("%s: tomorrow starts with it" % label, deliveries.score == 130 + bonus
				and board_run.day_score() == 0, "$%d" % deliveries.score)
		check("%s: with its own jobs still to do" % label, side_jobs.jobs().size() == 2 and side_jobs.won().is_empty())
	RunState.forced_jobs = []


## One of the two served on day [param index] of 2 as the clock runs out: the run is
## lost, and the board built again without a press starts a new one.
func _test_lost(index: int) -> void:
	var label := "day %d lost" % index
	RunState.reset()
	RunState.start_new_run(SEED + 1)
	RunState.day_index = index
	RunState.run_total = 100
	RunState.stars.assign([3])
	RunState.boxes.append({"position": Vector3.ZERO, "turn": 0.0})
	RunState.win_part(&"horn")
	await _build_world()
	check("%s: still the same run before it" % label, RunState.run_seed == SEED + 1)
	day.day_length = 1.0
	day.start_now()
	await wait_frames(2)
	_serve(_wanting()[0])
	check("%s: setup: a side job is won" % label, side_jobs.win(side_jobs.jobs()[-1], Vector3.ZERO))
	var points := int(deliveries.points.get("mailbox", 0))
	await _run_clock_out(label)
	check("%s: run_lost once, and no run_ended" % label, lost == 1 and board_run.is_lost() and ended == 0
			and not board_run.is_week_done(), "lost %d times, ended %d" % [lost, ended])
	check("%s: no run going" % label, not RunState.running)
	check("%s: no stars and no bonus" % label, RunState.stars == ([3] as Array[int])
			and RunState.run_total == 100 + points and RunState.records.size() == 1
			and RunState.records[0].get("stars") == 0 and RunState.records[0].get("star_bonus") == 0,
			"%s, $%d, %s" % [RunState.stars, RunState.run_total, RunState.records])
	await _build_world()
	check("%s: the next board starts a new run" % label, RunState.running and RunState.day_index == 0
			and RunState.run_seed == board_run.new_run_seed and RunState.run_total == 0
			and deliveries.score == 0 and RunState.stars.is_empty() and RunState.boxes.is_empty()
			and RunState.parts.is_empty() and RunState.records.is_empty(),
			"day %d, $%d, %s, %s" % [RunState.day_index, RunState.run_total, RunState.stars, RunState.parts])


## Waits for the running day's clock to run out, with somebody still unserved.
func _run_clock_out(label: String) -> void:
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)
	check("%s: the clock ran out on somebody" % label, day.state == Day.State.OVER
			and day.time_left() == 0.0 and day.customers_left() > 0,
			"state %d, %.2f s left, %d customers left" % [day.state, day.time_left(), day.customers_left()])


## The spawners have [param today]'s numbers and today's seeds (RNGs too).
func _check_applied(today: DayPlan, label: String) -> void:
	check("%s: day length" % label, day.day_length == today.day_length,
			"%.1f, wanted %.1f" % [day.day_length, today.day_length])
	check("%s: minimum" % label, day.min_served == today.min_served,
			"%d, wanted %d" % [day.min_served, today.min_served])
	check("%s: spawner waves" % label, spawner.wave_times == today.wave_times
			and spawner.wave_sizes == today.wave_sizes,
			"%s / %s" % [spawner.wave_times, spawner.wave_sizes])
	var today_seed := RunState.day_seed()
	check("%s: spawner seed is today's, non-zero" % label, today_seed != 0
			and spawner.spawn_seed == today_seed and spawner._rng.seed == today_seed,
			"%d / rng %d, wanted %d" % [spawner.spawn_seed, spawner._rng.seed, today_seed])
	check("%s: thief spawner seed is today's + 1" % label, thieves.spawn_seed == today_seed + 1
			and thieves._rng.seed == today_seed + 1,
			"%d / rng %d, wanted %d" % [thieves.spawn_seed, thieves._rng.seed, today_seed + 1])
	check("%s: thief delays" % label, thieves.first_delay == today.thief_first_delay
			and thieves.interval == today.thief_interval,
			"%.1f / %.1f" % [thieves.first_delay, thieves.interval])
	check("%s: the first thief is due at first_delay" % label,
			is_equal_approx(thieves.time_until_due(), today.thief_first_delay),
			"%.2f s, wanted %.2f" % [thieves.time_until_due(), today.thief_first_delay])


## Serves [param customer] by mailbox and scores it through Deliveries,
## as an elf's posting would.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries._result("mailbox", home, customer.global_position)


func _home_of(customer: Character) -> Home:
	for node in world.get_children():
		var home := node as Home
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner, a thief spawner, deliveries, the day, then the Run.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	ended = 0
	lost = 0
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
	spawner.respawn_delay = 1.0
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([6])
	world.add_child(spawner)
	thieves = ThiefSpawner.new()
	thieves.spawn_seed = SEED
	thieves.first_delay = WORLD_THIEF_DELAY
	thieves.interval = WORLD_THIEF_DELAY
	thieves.position = Vector3(0, 0, 15)
	world.add_child(thieves)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.thief_spawner = thieves
	day.deliveries = deliveries
	world.add_child(day)
	side_jobs = SideJobs.new()
	side_jobs.day = day
	world.add_child(side_jobs)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.thief_spawner = thieves
	board_run.deliveries = deliveries
	board_run.new_run_seed = SEED
	board_run.run_ended.connect(func() -> void: ended += 1)
	board_run.run_lost.connect(func() -> void: lost += 1)
	world.add_child(board_run)
	await wait_frames(3)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
