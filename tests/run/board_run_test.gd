extends GameTest
## BoardRun: with no run going it starts one on day 0 and applies day 0's
## DayPlan (the spawner's phases, waiting, patience and seed, the thief
## spawner's delays and seed, re-seeding RNGs whose _ready already ran). On a
## later day it applies that day's numbers and the score starts at the run
## total, so day_score() is today's points only. The day's end is recorded
## in RunState; the bell on the last day wins the run (run_ended(true)), the
## third strike ends it (run_ended(false)), and the bell on another day does
## neither. Builds its own worlds like tests/day/board_day_test.gd, with a
## two-day plan made in code; the spawners are added before the BoardRun, so
## their _ready has run when it applies the day.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 2468
## The world's own values, which the plan's must replace.
const WORLD_PATIENCE := 300.0
const WORLD_THIEF_DELAY := 20.0

var world: Node3D
var board_run: BoardRun
var day: BoardDay
var spawner: CustomerSpawner
var thieves: ThiefSpawner
var deliveries: BoardDeliveries
var plan: RunPlan
## run_ended arguments seen, in order.
var ended: Array = []


func run() -> void:
	RunState.reset()
	plan = _make_plan()
	await _test_first_day()
	await _test_second_day()
	await _test_strikes()
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	result.days.append(_make_day("Firstday", [2, 3], [2, 3], 120.0, 7.0, 9.0))
	result.days.append(_make_day("Secondday", [3, 4], [3, 2], 90.0, 5.0, 6.0))
	return result


func _make_day(day_name: String, customers: Array, waiting: Array, patience: float,
		first: float, interval: float) -> DayPlan:
	var result := DayPlan.new()
	result.day_name = day_name
	result.phase_customers = PackedInt32Array(customers)
	result.phase_waiting = PackedInt32Array(waiting)
	result.patience_time = patience
	result.thief_first_delay = first
	result.thief_interval = interval
	return result


## No run going: a run starts on day 0 with day 0's numbers; the bell on day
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

	# One strike and one serve, then the bell.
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
	day.end_day(false)
	check("the bell records the day", RunState.records.size() == 1, "%d records" % RunState.records.size())
	if RunState.records.size() == 1:
		var record: Dictionary = RunState.records[0]
		check("the record has the day's numbers", record.get("name") == "Firstday"
				and record.get("served") == 1 and record.get("strikes") == 1
				and record.get("score") == points and record.get("customers") == today.customer_count(),
				str(record))
	check("the run total has the day's score", RunState.run_total == points,
			"%d, wanted %d" % [RunState.run_total, points])
	check("the bell on day 0 of 2: run_ended doesn't fire", ended.is_empty(), str(ended))
	check("the bell on day 0 of 2: not week done, not run over",
			not board_run.is_week_done() and not board_run.is_run_over())


## Day 1 with a run total of 500: day 1's numbers apply, the score starts at
## 500, a serve makes day_score() its points only, and the bell on the last
## day wins the run.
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
	day.end_day(false)
	check("the bell on the last day: week done", board_run.is_week_done() and not board_run.is_run_over())
	check("the bell on the last day: run_ended(true)", ended == [true], str(ended))
	check("the run total adds the day", RunState.run_total == 500 + points, "%d" % RunState.run_total)
	check("the day is recorded", RunState.records.size() == 1
			and RunState.records[0].get("score") == points, str(RunState.records))


## Three strikes on day 0 of 2: the run is over (run_ended(false)).
func _test_strikes() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	# Lose them one by one; the next phase may need respawn_delay.
	day.start_now()
	for i in day.max_strikes:
		await wait_frames(2)
		var customers := _wanting()
		if customers.is_empty():
			# The next one comes after respawn_delay.
			await wait_seconds(spawner.respawn_delay + 0.2)
			customers = _wanting()
		if customers.is_empty():
			break
		spawner.lose_customer(_home_of(customers[0]))
	check("three strikes end the day", day.state == BoardDay.State.OVER and day.out_of_strikes,
			"%d strikes" % day.strikes)
	check("three strikes: run over, not week done", board_run.is_run_over() and not board_run.is_week_done())
	check("three strikes: run_ended(false)", ended == [false], str(ended))
	check("three strikes: the day is recorded with its strikes", RunState.records.size() == 1
			and RunState.records[0].get("strikes") == day.max_strikes, str(RunState.records))


## The spawners have [param today]'s numbers and today's seeds (RNGs too).
func _check_applied(today: DayPlan, label: String) -> void:
	check("%s: spawner phases" % label, spawner.phase_customers == today.phase_customers
			and spawner.phase_waiting == today.phase_waiting,
			"%s / %s" % [spawner.phase_customers, spawner.phase_waiting])
	check("%s: spawner patience" % label, spawner.patience_time == today.patience_time,
			"%.1f" % spawner.patience_time)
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


## Serves [param customer] by mailbox and scores it through BoardDeliveries,
## as an elf's posting would.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries._result("mailbox", home, customer.global_position)


func _home_of(customer: Character) -> GreyboxHome:
	for node in world.get_children():
		var home := node as GreyboxHome
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner, a thief spawner, deliveries, the day, then the BoardRun.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	ended = []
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
	spawner.respawn_delay = 1.0
	spawner.patience_time = WORLD_PATIENCE
	spawner.phase_customers = PackedInt32Array([6])
	spawner.phase_waiting = PackedInt32Array([3])
	world.add_child(spawner)
	thieves = ThiefSpawner.new()
	thieves.spawn_seed = SEED
	thieves.first_delay = WORLD_THIEF_DELAY
	thieves.interval = WORLD_THIEF_DELAY
	thieves.position = Vector3(0, 0, 15)
	world.add_child(thieves)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.thief_spawner = thieves
	day.deliveries = deliveries
	world.add_child(day)
	board_run = BoardRun.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.thief_spawner = thieves
	board_run.deliveries = deliveries
	board_run.new_run_seed = SEED
	board_run.run_ended.connect(func(won: bool) -> void: ended.append(won))
	world.add_child(board_run)
	await wait_frames(3)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
