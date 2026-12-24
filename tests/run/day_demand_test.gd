extends GameTest
## What each day's customers want. RunState.favourite(): the first three days have all
## three items, no day repeats the one before, and the answer doesn't depend on what
## was asked before. DayDemand: the recipe, the second and the quiet item, and the bag's
## exact shares with a favourite in the first wave. Through Run, both weeks' days have
## the spec's orders of each kind. On the spawner, a bag changes nobody's home, look or
## recipe place, the orders shown ahead are the ones that come out, and with every
## cottage full nobody wants the gold customer's recipe before they're out.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const SPORE_JAR := preload("res://data/items/spore_jar.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const TANK := preload("res://data/items/glowing_tank.tres")
const MUSHROOM_LOG := preload("res://data/items/mushroom_log.tres")
const WEEKS := ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
const SEEDS := 50
const SEED := 4321
## The spec's orders each day, Monday to Friday: the favourite, the second, the quiet
## item and the recipe.
const DAY_ORDERS := [[5, 3, 0, 0], [6, 3, 0, 1], [6, 3, 0, 2], [6, 3, 1, 2], [6, 3, 1, 3]]
## How much faster than the plan the played day goes.
const SPEED_UP := 100.0

var items: Array[DeliveryItem] = [LAMP, SPORE_JAR, FISHBOWL]


func run() -> void:
	RunState.reset()
	# From here on, nodes are ready as soon as they are added.
	await wait_frames(1)
	_test_favourites()
	_test_fewer_items()
	_test_recipes()
	_test_bag()
	for path: String in WEEKS:
		_test_week(path)
	await _test_played_day()
	for i in 4:
		await _test_gold_first(SEED + i)
	await _test_nothing_else_moves()
	RunState.reset()


func _test_favourites() -> void:
	var opening_wrong := []
	var repeats := []
	var differs := []
	var lasts := {}
	var openings := {}
	for i in SEEDS:
		RunState.start_new_run(SEED + i)
		var days := _favourites(range(12))
		var opening := days.slice(0, 3)
		openings[str(_ids(opening))] = true
		lasts[str(_ids(days.slice(2, 4)))] = true
		if not items.all(func(item: DeliveryItem) -> bool: return opening.has(item)):
			opening_wrong.append(SEED + i)
		for day in range(1, days.size()):
			if days[day] == days[day - 1]:
				repeats.append([SEED + i, day])
		# Backwards, and from the middle of the week.
		RunState.day_index = 3
		var backwards := _favourites(range(11, -1, -1))
		backwards.reverse()
		if backwards != days:
			differs.append(SEED + i)
	check("the first three days have all three items", opening_wrong.is_empty(), str(opening_wrong))
	check("no favourite two days running", repeats.is_empty(), str(repeats))
	check("the same whichever day is asked first, or from", differs.is_empty(), str(differs))
	check("every order of the first three comes up", openings.size() == 6, str(openings.keys()))
	check("and either of the others after the third", lasts.size() == 6, "%d" % lasts.size())
	check("none before day 0", RunState.favourite(-1, items) == null)
	# Other random rolls in the level mustn't shift, nor the caller's list.
	seed(TEST_SEED)
	var roll := randi()
	seed(TEST_SEED)
	RunState.favourite(4, items)
	check("the global generator isn't used", randi() == roll)
	check("the items stay in order", items == [LAMP, SPORE_JAR, FISHBOWL], str(_ids(items)))


func _test_fewer_items() -> void:
	RunState.start_new_run(SEED)
	var none: Array[DeliveryItem] = []
	var one: Array[DeliveryItem] = [LAMP]
	var two: Array[DeliveryItem] = [LAMP, FISHBOWL]
	check("no items: no favourite", RunState.favourite(0, none) == null and RunState.favourite(4, none) == null)
	check("one item: always it", RunState.favourite(0, one) == LAMP and RunState.favourite(4, one) == LAMP)
	var days: Array[DeliveryItem] = []
	for day in 6:
		days.append(RunState.favourite(day, two))
	check("two items: in turn", days[0] != days[1] and days.slice(0, 2) == days.slice(2, 4)
			and days.slice(0, 2) == days.slice(4, 6), str(_ids(days)))
	check("one item: nothing beside it", DayDemand.second_item(LAMP, one, SEED) == null
			and DayDemand.quiet_item(LAMP, null, one) == null)
	var bag := DayDemand.bag(LAMP, null, null, 5, 2, SEED)
	check("and the bag is all of it", bag.size() == 5 and bag.count(LAMP) == 5, str(_ids(bag)))
	bag = DayDemand.bag(LAMP, FISHBOWL, null, 10, 2, SEED)
	check("no quiet item: the second gets its share", bag.count(LAMP) == 6 and bag.count(FISHBOWL) == 4,
			str(_ids(bag)))
	check("no favourite: an empty bag", DayDemand.bag(null, null, null, 5, 2, SEED).is_empty()
			and DayDemand.recipe(null) == null)


func _test_recipes() -> void:
	check("lamp and fishbowl days: the Glowing Tank", DayDemand.recipe(LAMP) == TANK
			and DayDemand.recipe(FISHBOWL) == TANK)
	check("spore jar days: the Mushroom Log", DayDemand.recipe(SPORE_JAR) == MUSHROOM_LOG)
	check("nothing's made with a tank", DayDemand.recipe(TANK) == null)
	var together := true
	var seconds := {}
	for i in SEEDS:
		together = together and DayDemand.second_item(LAMP, items, SEED + i) == FISHBOWL \
				and DayDemand.second_item(FISHBOWL, items, SEED + i) == LAMP
		var second := DayDemand.second_item(SPORE_JAR, items, SEED + i)
		seconds[second.id] = seconds.get(second.id, 0) + 1
	check("lamps and fishbowls go together, whatever the seed", together)
	check("with spore jars it's either of the others", seconds.size() == 2 and not seconds.has(SPORE_JAR.id),
			str(seconds))
	check("the quiet one is the one left", DayDemand.quiet_item(LAMP, FISHBOWL, items) == SPORE_JAR
			and DayDemand.quiet_item(SPORE_JAR, FISHBOWL, items) == LAMP)


## Every size up to 40, with whole-number sums, so a share that's a hair off shows.
func _test_bag() -> void:
	var wrong := []
	var no_favourite_first := []
	var orders := {}
	for i in SEEDS:
		for size in 41:
			var bag := DayDemand.bag(LAMP, FISHBOWL, SPORE_JAR, size, 1, SEED + i)
			var up := ceili((size * 6) / 10.0)
			var down := floori(size / 10.0)
			if bag.size() != size or bag.count(LAMP) != up or bag.count(SPORE_JAR) != down \
					or bag.count(FISHBOWL) != size - up - down:
				wrong.append([size, _ids(bag)])
			if size > 0 and bag[0] != LAMP:
				no_favourite_first.append([SEED + i, size])
		orders[str(_ids(DayDemand.bag(LAMP, FISHBOWL, SPORE_JAR, 10, 2, SEED + i)))] = true
	check("the shares are exact at every size", wrong.is_empty(), str(wrong.slice(0, 3)))
	check("a first wave of 1 always has a favourite", no_favourite_first.is_empty(),
			str(no_favourite_first.slice(0, 3)))
	check("the bag is shuffled", orders.size() > SEEDS / 2.0, "%d orders" % orders.size())
	check("the same seed deals the same", DayDemand.bag(LAMP, FISHBOWL, SPORE_JAR, 10, 2, SEED)
			== DayDemand.bag(LAMP, FISHBOWL, SPORE_JAR, 10, 2, SEED))


## Every day of the week at [param path] over the seeds, as Run sets the spawner up,
## with the spawner's _ready before Run's and after it.
func _test_week(path: String) -> void:
	var week := load(path) as RunPlan
	var label := path.get_file()
	for day_index in week.days.size():
		var today := week.days[day_index]
		var wrong := []
		var no_favourite := []
		var gold_wrong := []
		for i in SEEDS:
			var world := _run_world(week, SEED + i, day_index, i % 2 == 0)
			var spawner := world.get_node(^"Spawner") as CustomerSpawner
			var orders := _day_orders(spawner)
			var favourite := RunState.favourite(day_index, items)
			if _count_kinds(orders, favourite) != DAY_ORDERS[day_index]:
				wrong.append([SEED + i, _ids(orders)])
			if not orders.slice(0, today.wave_sizes[0]).has(favourite):
				no_favourite.append(SEED + i)
			if spawner.part_order() != DayDemand.recipe(favourite) or spawner._part_time >= today.wave_times[1]:
				gold_wrong.append([SEED + i, spawner._part_time])
			world.free()
		check("%s %s: the spec's orders of each kind" % [label, today.day_name], wrong.is_empty(),
				"%d wrong: %s" % [wrong.size(), wrong.slice(0, 2)])
		check("%s %s: a favourite in the first wave" % [label, today.day_name], no_favourite.is_empty(),
				str(no_favourite))
		check("%s %s: the gold customer wants the day's recipe, before the second wave" % [label, today.day_name],
				gold_wrong.is_empty(), str(gold_wrong.slice(0, 3)))


## Friday played on the spawner, sped up: who really comes out.
func _test_played_day() -> void:
	var week := load(WEEKS[1]) as RunPlan
	var friday := week.days.size() - 1
	var world := _run_world(week, SEED, friday, true, 6)
	var spawner := world.get_node(^"Spawner") as CustomerSpawner
	var ahead := _day_orders(spawner)
	spawner._held = 0
	for i in spawner.wave_times.size():
		spawner.wave_times[i] /= SPEED_UP
	spawner._part_time /= SPEED_UP
	var came := _record(spawner)
	await wait_frames(2)
	spawner.start()
	await _send_off(spawner, 2.5)
	check("Friday: everyone came", came.orders.size() == week.days[friday].customer_count() and came.gold_at >= 0,
			"%d, gold at %d" % [came.orders.size(), came.gold_at])
	check("Friday: the spec's orders came out", _count_kinds(came.orders, RunState.favourite(friday, items))
			== DAY_ORDERS[friday], str(_ids(came.orders)))
	check("Friday: they're the ones shown ahead", came.orders == ahead)
	check("Friday: the gold customer came right after the first wave",
			came.gold_at == week.days[friday].wave_sizes[0], "after %d" % came.gold_at)
	world.free()


## Two homes, taken by the first wave until the second, all recipes, is due as well.
func _test_gold_first(with_seed: int) -> void:
	var label := "seed %d" % with_seed
	var world := _world([0.0, 1.0, 1.2], [2, 3, 2], [0, 3, 1], 2, with_seed)
	var spawner := world.get_node(^"Spawner") as CustomerSpawner
	spawner.set_orders(DayDemand.bag(LAMP, FISHBOWL, SPORE_JAR, 3, 2, with_seed), TANK)
	spawner.roll_part(CopterBook.book().parts[0], 0.4, 0.8)
	var came := _record(spawner)
	var first := spawner.upcoming_orders()
	await wait_frames(2)
	spawner.start()
	await wait_seconds(1.1)
	check("%s, setup: gold due, and recipes held over behind full homes" % label,
			spawner.part_state() == CustomerSpawner.PartState.COMING and spawner._elapsed > spawner._part_time
			and spawner.held_over() == 3 and came.orders.size() == 2 and spawner.part_order() == TANK)
	var ahead := spawner.upcoming_orders()
	check("%s: nobody wants the gold recipe yet" % label, not came.orders.has(TANK), str(_ids(came.orders)))
	await _send_off(spawner, 1.5)
	check("%s: everyone came" % label, came.orders.size() == 7, "%d" % came.orders.size())
	check("%s: the gold customer before anyone wanting their recipe" % label, came.gold_at >= 0
			and came.orders.find(TANK) >= came.gold_at,
			"gold after %d, first recipe after %d" % [came.gold_at, came.orders.find(TANK)])
	check("%s: the orders shown ahead are the ones that came" % label, first.size() == 2 and ahead.size() == 5
			and came.orders == first + ahead, "%s then %s, came %s" % [_ids(first), _ids(ahead), _ids(came.orders)])
	world.free()


## The same day with a bag and without: the same homes, looks and recipe places, and
## the gold customer's time.
func _test_nothing_else_moves() -> void:
	var with := await _play_rolled(true)
	var without := await _play_rolled(false)
	check("setup: the orders themselves differ", with.orders.size() == 9 and with.orders != without.orders,
			"%s vs %s" % [_ids(with.orders), _ids(without.orders)])
	check("a bag moves nobody's home", with.homes == without.homes, "%s vs %s" % [with.homes, without.homes])
	check("nor their looks", with.looks == without.looks)
	check("nor where the recipes are", with.orders.map(_is_recipe) == without.orders.map(_is_recipe)
			and with.orders.any(_is_recipe))
	check("nor when the gold customer comes", with.gold_time == without.gold_time and with.gold_at >= 0,
			"%.2f s, %.2f s" % [with.gold_time, without.gold_time])
	# Without set_orders a spawner still wants any recipe.
	var recipes := {}
	for i in SEEDS:
		var spawner := CustomerSpawner.new()
		spawner.wave_times = PackedFloat32Array([0.0])
		spawner.set_seed(SEED + i)
		spawner.roll_part(CopterBook.book().parts[0], 1.0, 2.0)
		recipes[spawner.part_order().id] = true
		spawner.free()
	check("without orders, the gold customer wants any recipe", recipes.size() == 2, str(recipes.keys()))


func _play_rolled(with_bag: bool) -> Dictionary:
	var world := _world([0.0, 0.3, 0.6], [3, 3, 3], [0, 1, 2], 6, SEED)
	var spawner := world.get_node(^"Spawner") as CustomerSpawner
	if with_bag:
		spawner.set_orders(DayDemand.bag(SPORE_JAR, LAMP, FISHBOWL, 6, 3, SEED), MUSHROOM_LOG)
	spawner.roll_part(CopterBook.book().parts[0], 0.1, 0.2)
	var came := _record(spawner)
	came.gold_time = spawner._part_time
	await wait_frames(2)
	spawner.start()
	await _send_off(spawner, 1.0)
	world.free()
	return came


## Sends whoever has waited longest off every 0.1 s, for [param seconds].
func _send_off(spawner: CustomerSpawner, seconds: float) -> void:
	for i in roundi(seconds / 0.1):
		await wait_seconds(0.1)
		var waiting := spawner.waiting_customers()
		if not waiting.is_empty():
			waiting[0].queue_free()


## Fills in as customers come out: the usual ones' orders, homes and looks, and how many
## of them were out before the gold customer (-1: not out).
func _record(spawner: CustomerSpawner) -> Dictionary:
	var came := {orders = [] as Array[DeliveryItem], homes = [], looks = [], gold_at = -1}
	spawner.customer_spawned.connect(func(customer: Character, home: Home) -> void:
		if customer.offer:
			came.gold_at = came.orders.size()
			return
		came.orders.append(customer.wanted_item)
		came.homes.append(String(home.name))
		came.looks.append(customer.look))
	return came


## Homes in a row and a spawner, "Spawner", not started.
func _world(times: Array, sizes: Array, recipes: Array, home_count: int, with_seed: int) -> Node3D:
	var world := make_world()
	_add_homes(world, home_count)
	var spawner := _new_spawner()
	spawner.spawn_seed = with_seed
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	spawner.recipe_counts = PackedInt32Array(recipes)
	world.add_child(spawner)
	return world


## A spawner, "Spawner", set up by a Run playing day [param day_index] of
## [param week]. Its _ready comes before Run's with [param spawner_first], else after.
func _run_world(week: RunPlan, run_seed: int, day_index: int, spawner_first: bool, home_count := 0) -> Node3D:
	RunState.start_new_run(run_seed)
	RunState.day_index = day_index
	var world := make_world()
	_add_homes(world, home_count)
	var spawner := _new_spawner()
	var board_run := Run.new()
	board_run.plan = week
	board_run.spawner = spawner
	if spawner_first:
		world.add_child(spawner)
	world.add_child(board_run)
	if not spawner_first:
		world.add_child(spawner)
	return world


func _add_homes(world: Node3D, count: int) -> void:
	for i in count:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.name = "Home%d" % i
		home.position = Vector3(i * 6.0 - count * 3.0, 0, 0)
		world.add_child(home)


func _new_spawner() -> CustomerSpawner:
	var spawner := CustomerSpawner.new()
	spawner.name = "Spawner"
	spawner.auto_start = false
	spawner.items = items.duplicate()
	return spawner


## The whole day's orders, as shown ahead if everyone were held over.
func _day_orders(spawner: CustomerSpawner) -> Array[DeliveryItem]:
	spawner._held = spawner.day_customers()
	return spawner.upcoming_orders()


## How many of [param orders] are for the favourite, the second item, the quiet one and
## the day's recipe.
func _count_kinds(orders: Array[DeliveryItem], favourite: DeliveryItem) -> Array:
	var second := DayDemand.second_item(favourite, items, RunState.day_seed())
	var quiet := DayDemand.quiet_item(favourite, second, items)
	return [orders.count(favourite), orders.count(second), orders.count(quiet),
			orders.count(DayDemand.recipe(favourite))]


func _favourites(days: Array) -> Array[DeliveryItem]:
	var found: Array[DeliveryItem] = []
	for day: int in days:
		found.append(RunState.favourite(day, items))
	return found


func _is_recipe(item: DeliveryItem) -> bool:
	return not item.ingredients.is_empty()


func _ids(orders: Array) -> Array:
	return orders.map(func(item: DeliveryItem) -> StringName: return item.id)
