extends GameTest
## Customers lose patience (CustomerSpawner.patience). One nobody serves goes home that
## long after landing outside, counted once in missed and customer_gave_up, and the next
## customer gets their home once they're in (Character.go_home_time). A recipe and the part customer wait longer, firewood
## doesn't. A package for them in the air, or in the arms of an elf close by, holds them
## for door_hold_max at most; the wrong package, one further off and empty arms don't. One
## who's knocked down goes once up again. Nobody goes once the day has stopped, even if
## it's somebody leaving that stops it, or with patience 0. Through a Run and a Day: the
## part customer leaving loses the fine part, a day with everyone served or gone can be
## rung to its end, and passing it still gives the scrap one. Each part builds its own
## world: a floor, homes in a row facing +Z, and a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FIREWOOD := "res://data/items/firewood.tres"
const TANK := "res://data/items/glowing_tank.tres"
const WEEK := "res://data/run/layouts/wild_week.tres"
const SEED := 4321
const PATIENCE := 3.0
## Seconds more for a recipe and for the part customer: shorter than the game's, to be quick.
const RECIPE_PATIENCE := 2.0
const PART_PATIENCE := 4.0
## Slack on every timing check, in seconds.
const SLACK := 0.1

var world: Node3D
var spawner: CustomerSpawner
var customer: Character
## How often customer_gave_up and all_done fired.
var gave_up := 0
var done := 0


func run() -> void:
	RunState.reset()
	await _test_leaves()
	await _test_longer()
	await _test_home_used_again()
	await _test_next_wave()
	await _test_served_late()
	await _test_in_the_air()
	await _test_held()
	await _test_knocked_down()
	await _test_stop()
	await _test_leaving_stops_the_day()
	await _test_never()
	await _test_day()
	_test_week()
	world.free()
	RunState.reset()


func _test_leaves() -> void:
	await _build()
	check("still coming out: all of it is left", customer.is_coming_out()
			and customer.patience_share == 1.0 and spawner.patience_share(customer) == 1.0,
			"%.2f" % customer.patience_share)
	await _land()
	await wait_seconds(PATIENCE * 0.5)
	check("half way: half of it is left", absf(customer.patience_share - 0.5) < SLACK / PATIENCE
			and spawner.patience_share(customer) == customer.patience_share, "%.2f" % customer.patience_share)
	await wait_seconds(PATIENCE * 0.5 - 1.0)
	check("still there 1 s before their time", _is_waiting() and spawner.missed == 0
			and spawner.customers_left() == 1 and done == 0, "%d missed" % spawner.missed)
	var went := await _seconds_until_gone(1.0 + SLACK)
	check("gone at their time", absf(went - 1.0) <= SLACK, "%.2f s after the last second began" % went)
	await wait_frames(3)
	check("missed and customer_gave_up, once", spawner.missed == 1 and gave_up == 1,
			"%d missed, %d gave up" % [spawner.missed, gave_up])
	check("nobody left, and all_done fired once", spawner.customers_left() == 0 and done == 1,
			"%d left, all_done %d times" % [spawner.customers_left(), done])
	check("their home is taken while they go in", is_instance_valid(customer) and spawner._free_homes().is_empty())
	await _go_in()
	check("their home is free", not is_instance_valid(customer) and spawner._free_homes().size() == 1
			and spawner.get_homes()[0].customer == null, "%d free" % spawner._free_homes().size())

	await _build({patience = 0.05})
	await _land()
	check("never while still hopping out", _is_waiting() and spawner.missed == 0)


func _test_longer() -> void:
	var tank := load(TANK) as DeliveryItem
	await _build({recipe = tank})
	check("setup: they want a recipe, and it's worth more time", customer.wanted_item == tank
			and spawner.recipe_patience == RECIPE_PATIENCE)
	await _check_time("a recipe", PATIENCE + spawner.recipe_patience)

	await _build({items = [LAMP, FIREWOOD], bag = [FIREWOOD]})
	check("setup: they want firewood", customer.wanted_item == load(FIREWOOD))
	await _check_time("firewood is a single item", PATIENCE)

	await _build({sizes = [0], part = true})
	check("setup: the part customer is out", customer != null and customer == spawner.part_customer()
			and spawner.part_patience == PART_PATIENCE)
	await _check_time("the part customer, instead of a recipe's", PATIENCE + spawner.part_patience)
	check("the part is lost with them", spawner.part_state() == CustomerSpawner.PartState.GONE
			and spawner.part_order() == null and spawner.missed == 1, "state %d" % spawner.part_state())


## One home, one wave of 2: the second gets the home once the first has gone.
func _test_home_used_again() -> void:
	await _build({sizes = [2]})
	var first := customer
	await _land()
	await wait_seconds(PATIENCE - SLACK)
	check("the second is held over while the first waits", spawner.held_over() == 1 and _is_waiting())
	await wait_seconds(SLACK * 2.0)
	check("and while the first goes in", spawner.held_over() == 1 and spawner.missed == 1)
	await _go_in()
	var out := spawner.waiting_customers()
	check("the second comes out at the same home", not is_instance_valid(first) and out.size() == 1
			and spawner.spawned_count == 2 and spawner.held_over() == 0 and done == 0,
			"%d out, %d spawned" % [out.size(), spawner.spawned_count])
	check("with all their own patience", out.size() == 1 and out[0].patience_share == 1.0)


func _test_next_wave() -> void:
	await _build({times = [0.0, 5.0], sizes = [1, 1]})
	await _land()
	await wait_seconds(PATIENCE + SLACK)
	check("between the waves the home is empty", spawner.waiting_customers().is_empty()
			and spawner.customers_left() == 1 and done == 0)
	await wait_seconds(2.0)
	check("the next wave uses it", spawner.waiting_customers().size() == 1 and spawner.spawned_count == 2
			and spawner.held_over() == 0, "%d spawned" % spawner.spawned_count)


func _test_served_late() -> void:
	await _build()
	await _land()
	await wait_seconds(PATIENCE - SLACK)
	customer.serve_by_mailbox(_package(LAMP))
	await wait_seconds(spawner.door_hold_max + 1.0)
	check("served at the last moment: not missed", spawner.missed == 0 and gave_up == 0 and done == 1,
			"%d missed" % spawner.missed)


func _test_in_the_air() -> void:
	await _build()
	await _land()
	await wait_seconds(PATIENCE - 0.5)
	var package := _throw_up(LAMP)
	var went := await _seconds_until_gone(20.0)
	check("a package for them in the air holds them, for door_hold_max", package.is_flying()
			and absf(went - 0.5 - spawner.door_hold_max) <= SLACK, "%.2f s over" % (went - 0.5))

	await _build()
	await _land()
	await wait_seconds(PATIENCE - 0.5)
	package = _throw_up(SPORE_JAR)
	went = await _seconds_until_gone(20.0)
	check("the wrong one in the air doesn't", package.is_flying() and absf(went - 0.5) <= SLACK,
			"%.2f s over" % (went - 0.5))


func _test_held() -> void:
	await _build()
	var elf := _add_elf(2.0, LAMP)
	await _check_time("an elf with their package 2 m away", PATIENCE + spawner.door_hold_max)
	check("setup: it still had it", elf.is_carrying())

	await _build()
	_add_elf(6.0, LAMP)
	await _check_time("an elf with it 6 m away doesn't hold them", PATIENCE)

	await _build()
	_add_elf(2.0, SPORE_JAR)
	await _check_time("nor one with the wrong package", PATIENCE)

	await _build()
	_add_elf(2.0, "")
	await _check_time("nor one with nothing", PATIENCE)

	await _build()
	elf = _add_elf(2.0, LAMP)
	await _land()
	await wait_seconds(PATIENCE + 2.0)
	var held := _is_waiting()
	elf.global_position += Vector3.BACK * 4.0
	await wait_seconds(SLACK)
	check("the elf goes off with it: so do they, at once", held and spawner.missed == 1, "held %s" % held)


func _test_knocked_down() -> void:
	await _build()
	await _land()
	await wait_seconds(PATIENCE - SLACK)
	customer.bonk(null, customer.global_position, Vector3.BACK)
	await wait_seconds(SLACK * 3.0)
	check("knocked down as their time runs out: still there", _is_waiting()
			and customer.state == Character.State.DOWN and spawner.missed == 0, "%d missed" % spawner.missed)
	check("setup: their time is up", customer.patience_share == 0.0, "%.2f" % customer.patience_share)
	var states := {}
	for i in 20 * FPS:
		if not _is_waiting():
			break
		states[customer.state] = true
		await physics_frame
	check("they go once they're up again", spawner.missed == 1 and states.has(Character.State.GETTING_UP),
			"%d missed" % spawner.missed)


func _test_stop() -> void:
	await _build()
	await _land()
	await wait_seconds(PATIENCE - 1.0)
	spawner.stop()
	var before := customer.patience_share
	await wait_seconds(1.0 + spawner.door_hold_max + 1.0)
	check("the day is over: nobody's time runs and nobody leaves", _is_waiting() and spawner.missed == 0
			and before > 0.0 and customer.patience_share == before and spawner.patience_share(customer) == before,
			"%d missed" % spawner.missed)


## Two whose time is up in the same frame, and the first to go ends the day.
func _test_leaving_stops_the_day() -> void:
	await _build({sizes = [2]}, 2)
	spawner.customer_gave_up.connect(func(_c: Character, _h: Home) -> void: spawner.stop())
	await _land()
	await wait_seconds(PATIENCE + 1.0)
	check("one leaving ends the day: the other stays", spawner.missed == 1 and spawner.is_stopped()
			and spawner.waiting_customers().size() == 1, "%d missed" % spawner.missed)


func _test_never() -> void:
	var plain := CustomerSpawner.new()
	check("a spawner and a day on their own have no patience set", plain.patience == 0.0
			and DayPlan.new().patience == 0.0)
	plain.free()
	await _build({patience = 0.0, sizes = [2], recipes = [1], recipe = load(TANK), part = true}, 3)
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	await wait_seconds(spawner.part_patience + spawner.door_hold_max + 5.0)
	var out := spawner.waiting_customers()
	check("patience 0: nobody leaves, whatever they want", out.size() == 3 and spawner.missed == 0
			and out.all(func(each: Character) -> bool: return each.wants_package() and each.patience_share == 1.0),
			"%d still there, %d missed" % [out.size(), spawner.missed])


## A two-day Run's first day: one is served and the part customer isn't.
func _test_day() -> void:
	RunState.reset()
	var plan := RunPlan.new()
	for i in 2:
		var today := DayPlan.new()
		today.min_served = 1
		today.patience = PATIENCE
		today.wave_times = PackedFloat32Array([0.0])
		today.wave_sizes = PackedInt32Array([1])
		today.part_from = 0.5
		today.part_to = 0.5
		plan.days.append(today)
	_make_homes(2)
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.items = [load(LAMP) as DeliveryItem]
	spawner.part_patience = PART_PATIENCE
	world.add_child(spawner)
	var deliveries := Deliveries.new()
	world.add_child(deliveries)
	world.add_child(PartOffers.new())
	var bell := DayBell.new()
	bell.add_to_group(&"day_bells")
	var swing := Node3D.new()
	swing.name = "Swing"
	bell.add_child(swing)
	world.add_child(bell)
	var day := Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	var board_run := Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	board_run.new_run_seed = SEED
	world.add_child(board_run)
	await wait_frames(3)
	check("Run gives the spawner the day's patience", spawner.patience == PATIENCE, "%.1f s" % spawner.patience)
	day.start_now()
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	customer = spawner.part_customer()
	var part := spawner.part_offer()
	var other := spawner.waiting_customers().filter(func(each: Character) -> bool: return each != customer)[0] as Character
	var home := Home.of_customer(other)
	other.serve_by_mailbox(_package(LAMP))
	deliveries._result("mailbox", home, other.global_position)
	await _land()
	await wait_seconds(PATIENCE + spawner.part_patience - SLACK)
	bell.rung.emit()
	check("the part customer still waits: the bell ends nothing", _is_waiting() and day.customers_left() == 1
			and day.state == Day.State.RUNNING, "%d left" % day.customers_left())
	await wait_seconds(SLACK * 2.0)
	check("they leave: nobody is left, and the day goes on", spawner.missed == 1 and day.customers_left() == 0
			and day.served == 1 and day.state == Day.State.RUNNING,
			"%d missed, %d left" % [spawner.missed, day.customers_left()])
	check("the fine part is lost", part != null and spawner.part_state() == CustomerSpawner.PartState.GONE
			and RunState.part_level(part.id) == RunState.PART_NONE, "state %d" % spawner.part_state())
	bell.rung.emit()
	check("the bell ends the day, passed", day.state == Day.State.OVER and day.passed())
	check("which still gives the scrap one", RunState.part_level(part.id) == RunState.PART_SCRAP
			and board_run.scrap_earned() == part, "level %d" % RunState.part_level(part.id))


## The week's numbers are tuned, so only that they're there and never grow.
func _test_week() -> void:
	var days := (load(WEEK) as RunPlan).days
	var all: Array[float] = []
	for each in days:
		all.append(each.patience)
	var fine: bool = all.size() == 5 and all.min() > 0.0
	for i in range(1, all.size()):
		fine = fine and all[i] <= all[i - 1]
	check("every day of the week has its patience, never more than the day before", fine, str(all))


## Checks that the customer goes [param seconds] after landing.
func _check_time(label: String, seconds: float) -> void:
	await _land()
	var went := await _seconds_until_gone(seconds + 10.0)
	check("%s: gone after %.0f s" % [label, seconds], absf(went - seconds) <= SLACK and spawner.missed == 1,
			"%.2f s, %d missed" % [went, spawner.missed])


## Waits until the customer has landed outside.
func _land() -> void:
	await until(func() -> bool: return not is_instance_valid(customer) or not customer.is_coming_out(), 5.0)


## Waits until the customer, who is on their way in, is in and their home is free.
func _go_in() -> void:
	await wait_seconds(customer.go_home_time + SLACK)


## Waits until the customer has gone, at most [param timeout] seconds, and returns how
## long that took.
func _seconds_until_gone(timeout: float) -> float:
	var frames := 0
	while _is_waiting() and frames < timeout * FPS:
		await physics_frame
		frames += 1
	return frames / float(FPS)


func _is_waiting() -> bool:
	return is_instance_valid(customer) and customer.wants_package()


## A fresh world with [param count] homes.
func _make_homes(count: int) -> void:
	if is_instance_valid(world):
		world.free()
	gave_up = 0
	done = 0
	world = make_world()
	for i in count:
		add_scene(HOME_SCENE, Vector3(i * 10.0, 0, 0), world)


## A fresh world with its first customer just out. [param with] can have patience, times,
## sizes, items and bag (paths), recipe (everyone wants it, or as many as recipes says)
## and part (a part customer comes out at once).
func _build(with := {}, home_count := 1) -> void:
	_make_homes(home_count)
	var recipe: DeliveryItem = with.get("recipe")
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.patience = with.get("patience", PATIENCE)
	spawner.recipe_patience = RECIPE_PATIENCE
	spawner.part_patience = PART_PATIENCE
	spawner.wave_times = PackedFloat32Array(with.get("times", [0.0]))
	spawner.wave_sizes = PackedInt32Array(with.get("sizes", [1]))
	spawner.recipe_counts = PackedInt32Array(with.get("recipes", [1] if recipe else []))
	spawner.items = _items(with.get("items", [LAMP]))
	spawner.set_orders(_items(with.get("bag", [])), recipe)
	if with.get("part", false):
		spawner.set_part(CopterBook.book().parts[0], load(TANK) as DeliveryItem, 0.0)
	spawner.customer_gave_up.connect(func(_c: Character, _h: Home) -> void: gave_up += 1)
	spawner.all_done.connect(func() -> void: done += 1)
	world.add_child(spawner)
	await wait_frames(2)
	spawner.start()
	customer = spawner.waiting_customers()[0]


func _items(paths: Array) -> Array[DeliveryItem]:
	var items: Array[DeliveryItem] = []
	for path: String in paths:
		items.append(load(path) as DeliveryItem)
	return items


## A sealed package of the item at [param path], not in the tree yet.
func _package(path: String) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = load(path) as DeliveryItem
	package.packed = true
	return package


## An elf [param distance] m in front of the customer, holding the item at [param path]
## sealed (nothing with "").
func _add_elf(distance: float, path: String) -> Elf:
	var elf := add_scene(ELF_SCENE, customer.global_position + Vector3.BACK * distance, world) as Elf
	if path != "":
		elf._pick_up(_package(path))
	return elf


## Throws the item at [param path], sealed, straight up far from the customer: in the air
## until its max_flight_time, 6 s.
func _throw_up(path: String) -> Package:
	var package := _package(path)
	world.add_child(package)
	package.launch(Vector3(30, 1, 10), Vector3.UP * 40.0)
	return package
