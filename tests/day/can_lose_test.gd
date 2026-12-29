extends GameTest
## How many customers a day can lose (Day.can_lose(), can_still_lose()): its customers, the
## gold one included, less the minimum, right from the countdown on. The one that's too many
## ends the day at once, as lost. Monday: the fourth to go doesn't, the fifth does, whether
## they're lost or run out of patience, and whether or not the gold customer is one of them.
## Two whose time is up in the same frame count once each, and nobody goes after the end. A
## day with its minimum met goes on with everybody else gone, and so does one with no minimum,
## or with no waves. Short at the clock, the day is lost there, not before. Rush hour's extra
## customers can be lost too.
##
## Each builds its own world: a floor, a row of homes, a spawner, a Deliveries and a Day.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const WEEK := "res://data/run/layouts/wild_week.tres"
## The spec's, Monday to Friday, with the gold customer.
const CAN_LOSE := [4, 5, 6, 6, 6]
const HOME_COUNT := 9
const SEED := 1357
const PATIENCE := 1.0

var world: Node3D
var spawner: CustomerSpawner
var deliveries: Deliveries
var day: Day
## What day_ended said, each time.
var ended: Array[bool] = []


func run() -> void:
	_test_week()
	await _test_monday()
	await _test_patience()
	await _test_minimum_met()
	await _test_no_minimum()
	await _test_no_waves()
	await _test_clock()
	world.free()


func _test_week() -> void:
	var week := load(WEEK) as RunPlan
	check("setup: five days", week.days.size() == CAN_LOSE.size())
	for i in CAN_LOSE.size():
		var alone := Day.new()
		alone.spawner = CustomerSpawner.new()
		alone.min_served = week.days[i].min_served
		alone.spawner.wave_times = week.days[i].wave_times
		alone.spawner.wave_sizes = week.days[i].wave_sizes
		check("%s: without a gold customer, one fewer" % week.days[i].day_name, alone.can_lose() == CAN_LOSE[i] - 1,
				"%d" % alone.can_lose())
		alone.spawner.set_part(CopterBook.book().parts[0], null, 1.0)
		check("%s: %d can be lost" % [week.days[i].day_name, CAN_LOSE[i]], alone.can_lose() == CAN_LOSE[i]
				and alone.can_still_lose() == CAN_LOSE[i], "%d" % alone.can_lose())
		alone.spawner.missed = 2
		check("%s: two fewer with two gone" % week.days[i].day_name, alone.can_lose() == CAN_LOSE[i]
				and alone.can_still_lose() == CAN_LOSE[i] - 2, "%d" % alone.can_still_lose())
		alone.spawner.free()
		alone.free()


## Monday's customers, all out at once, lost one by one, with the gold one first or last.
func _test_monday() -> void:
	var monday := (load(WEEK) as RunPlan).days[0]
	for gold_first: bool in [true, false]:
		var label := "Monday, gold %s" % ("first" if gold_first else "last")
		await _build([monday.customer_count()], monday.min_served, true)
		check("%s: four can be lost, in the countdown" % label, day.state == Day.State.COUNTDOWN
				and day.can_lose() == 4 and day.can_still_lose() == 4, "%d" % day.can_lose())
		day.start_now()
		await wait_frames(2)
		var going := spawner.waiting_customers()
		check("%s: setup: all nine are out" % label, going.size() == 9, "%d" % going.size())
		going.erase(spawner.part_customer())
		going.resize(4)
		going.insert(0 if gold_first else 4, spawner.part_customer())
		for i in 4:
			spawner.lose_customer(Home.of_customer(going[i]))
		await wait_frames(5)
		check("%s: the fourth doesn't end it" % label, day.state == Day.State.RUNNING and ended.is_empty()
				and day.can_still_lose() == 0 and not day.too_many_missed(), "%d still can go" % day.can_still_lose())
		spawner.lose_customer(Home.of_customer(going[4]))
		check("%s: the fifth does, at once" % label, day.state == Day.State.OVER and spawner.is_stopped()
				and day.time_left() > day.day_length - 1.0, "state %d, %.1f s left" % [day.state, day.time_left()])
		check("%s: as lost, once" % label, ended == ([false] as Array[bool]) and not day.passed()
				and day.too_many_missed(), str(ended))
		await wait_frames(5)
		check("%s: and it stays so" % label, ended.size() == 1 and spawner.missed == 5, "%d missed" % spawner.missed)


## Four customers, three needed, whose patience all runs out in the same frame.
func _test_patience() -> void:
	await _build([4], 3)
	spawner.patience = PATIENCE
	day.start_now()
	await wait_frames(2)
	check("patience: setup: four are out", spawner.waiting_customers().size() == 4)
	check("patience: it ends the day", await until(func() -> bool: return day.state == Day.State.OVER, PATIENCE + 3.0))
	check("patience: as lost, once, with time left", ended == ([false] as Array[bool]) and day.time_left() > 1.0,
			"%s, %.1f s left" % [ended, day.time_left()])
	await wait_seconds(1.0)
	check("patience: nobody goes after the one too many", spawner.missed == day.can_lose() + 1,
			"%d missed" % spawner.missed)


## Two of five needed, and served: the other three can all go.
func _test_minimum_met() -> void:
	await _build([5], 2)
	day.start_now()
	await wait_frames(2)
	for i in 2:
		_serve(_wanting()[0])
	for customer in _wanting():
		spawner.lose_customer(Home.of_customer(customer))
	await wait_frames(5)
	check("minimum met: everyone else gone doesn't end it", spawner.missed == 3 and day.customers_left() == 0
			and day.state == Day.State.RUNNING and day.passed(), "%d missed, state %d" % [spawner.missed, day.state])
	day._elapsed = day.day_length
	await wait_frames(2)
	check("minimum met: it's passed at the clock", ended == ([true] as Array[bool]), str(ended))


func _test_no_minimum() -> void:
	await _build([3], 0)
	day.start_now()
	await wait_frames(2)
	for customer in _wanting():
		spawner.lose_customer(Home.of_customer(customer))
	await wait_frames(5)
	check("no minimum: everyone gone doesn't end it", spawner.missed == 3 and day.state == Day.State.RUNNING
			and not day.too_many_missed(), "%d missed, state %d" % [spawner.missed, day.state])


## Endless customers, so the day has no number of them and its minimum is 0.
func _test_no_waves() -> void:
	await _build([], 2)
	day.start_now()
	await wait_frames(2)
	spawner.lose_customer(Home.of_customer(_wanting()[0]))
	await wait_frames(5)
	check("no waves: one gone doesn't end it", spawner.missed == 1 and day.can_still_lose() < 0
			and day.state == Day.State.RUNNING, "%d missed, state %d" % [spawner.missed, day.state])


## One gone of the one that can be, and one short as the clock runs out.
func _test_clock() -> void:
	await _build([3], 2)
	day.start_now()
	await wait_frames(2)
	_serve(_wanting()[0])
	spawner.lose_customer(Home.of_customer(_wanting()[0]))
	await wait_frames(5)
	check("the clock: it goes on till then", day.state == Day.State.RUNNING)
	day._elapsed = day.day_length
	await wait_frames(2)
	check("the clock: lost, but not for too many gone", ended == ([false] as Array[bool]) and day.time_left() == 0.0
			and not day.too_many_missed(), str(ended))


## Serves [param customer] by mailbox and reports it through Deliveries.
func _serve(customer: Character) -> void:
	var home := Home.of_customer(customer)
	customer.serve_by_mailbox(null)
	deliveries.delivered.emit("mailbox", home, customer.global_position)


## The customers still waiting for a package.
func _wanting() -> Array[Character]:
	return spawner.waiting_customers().filter(func(each: Character) -> bool: return each.wants_package())


## A new world whose day has waves of [param sizes], all due at once (none: endless), and
## needs [param minimum] served, with a gold customer due at once too for [param gold].
func _build(sizes: Array, minimum: int, gold := false) -> void:
	if is_instance_valid(world):
		world.free()
	ended.clear()
	world = make_world(Vector3(120, 1, 40))
	for i in HOME_COUNT:
		add_scene(HOME_SCENE, Vector3(i * 10.0 - 40.0, 0, 0), world)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	for size: int in sizes:
		spawner.wave_times.append(0.0)
		spawner.wave_sizes.append(size)
	if gold:
		spawner.set_part(CopterBook.book().parts[0], null, 0.0)
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.min_served = minimum
	day.day_ended.connect(func(passed: bool) -> void: ended.append(passed))
	world.add_child(day)
	await wait_frames(2)
