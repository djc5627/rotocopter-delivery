extends GameTest
## What each day's customers want (DayDemand). Over the seeds, with either place: each
## day's open items, favourite and recipe (the three-part order on the days its card gives
## it), no favourite two days running, and the evening knows tomorrow's but doesn't change
## today's. The bag has exact shares, one of every
## item at least, and a favourite in the first wave. Through Run, both weeks' days have
## the spec's orders of each kind, two of the favourites a surprise once the run has that
## card (new_orders_test has the rest). On the spawner, a bag changes nobody's home, look or
## recipe place, the orders shown ahead are the ones that come out, and with every
## cottage full nobody wants the gold customer's recipe before they're out.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const SPORE_JAR := preload("res://data/items/spore_jar.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const FIREWOOD := preload("res://data/items/firewood.tres")
const FISH_STUMP := preload("res://data/items/fish_stump.tres")
const TANK := preload("res://data/items/glowing_tank.tres")
const MUSHROOM_LOG := preload("res://data/items/mushroom_log.tres")
const MUSHROOM_POND := preload("res://data/items/mushroom_pond.tres")
const MOONLIT_POND := preload("res://data/items/moonlit_pond.tres")
const SURPRISE := preload("res://data/items/surprise.tres")
const WEEKS := ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
const SEEDS := 50
const SEED := 4321
## The spec's orders each day of both weeks, Monday to Friday: the favourite, the other open items, the
## recipe, and surprises (_expected_orders() has those of a run with their card).
const DAY_ORDERS := [
	[[5, [3], 0, 0], [6, [1, 2], 1, 0], [6, [1, 2], 2, 0], [6, [2, 2], 2, 0], [6, [2, 2], 3, 0]],
	[[5, [3], 0, 0], [7, [2, 2], 1, 0], [8, [2, 2], 2, 0], [8, [2, 3], 3, 0], [9, [2, 3], 3, 0]],
]
## Friday's with rush hour, and the customers it brings.
const RUSH_ORDERS := [[8, [2, 3], 3, 0], [11, [3, 3], 3, 0]]
const RUSH := 3
## How much faster than the plan the played day goes.
const SPEED_UP := 100.0

var items: Array[DeliveryItem] = [LAMP, SPORE_JAR, FISHBOWL]


func run() -> void:
	RunState.reset()
	# From here on, nodes are ready as soon as they are added.
	await wait_frames(1)
	# The places the cards pick, not the tests' own.
	RunState.forced_place = &""
	_test_days(&"beetle_rocks", SPORE_JAR, MUSHROOM_LOG, MUSHROOM_POND)
	_test_days(&"firefly_glade", LAMP, TANK, MOONLIT_POND)
	_test_odd_days()
	_test_bag()
	for path: String in WEEKS:
		for place in CardDeck.PLACES:
			_test_week(path, place)
	await _test_played_day()
	for i in 4:
		await _test_gold_first(SEED + i)
	await _test_nothing_else_moves()
	RunState.reset()


## Monday to Friday over the seeds, with either place picked on Monday evening.
func _test_days(place: StringName, item: DeliveryItem, recipe: DeliveryItem, three_part: DeliveryItem) -> void:
	CardDeck.debug_place = place
	var wrong := []
	var repeats := []
	var tomorrow_wrong := []
	var middles := {}
	for i in SEEDS:
		_start_run(SEED + i, 0)
		var days: Array[DeliveryItem] = []
		for day in 5:
			days.append(DayDemand.favourite(day))
			var open := DayDemand.open_items(day)
			if open != (([FISHBOWL, FIREWOOD] if day == 0 else [FISHBOWL, FIREWOOD, item]) as Array[DeliveryItem]) \
					or DayDemand.recipe(day) != _expected_recipe(day, recipe, three_part):
				wrong.append([SEED + i, day, _ids(open), DayDemand.recipe(day).id])
			var todays := DayDemand.recipe(day)
			# The evening's pick, as the results screen sees it.
			CardDeck.auto_pick()
			if DayDemand.favourite(day) != days[day] or DayDemand.open_items(day) != open \
					or DayDemand.recipe(day) != todays \
					or RunState.is_open(item) != (day > 0) or not RunState.is_open(FIREWOOD):
				wrong.append([SEED + i, day, "changed by the evening's card"])
			var tomorrow := DayDemand.favourite(day + 1)
			RunState.advance()
			if DayDemand.favourite(day + 1) != tomorrow:
				tomorrow_wrong.append([SEED + i, day])
		var middle := days.slice(2, 4)
		middles[str(_ids(middle))] = true
		if days[0] != FISHBOWL or days[1] != item or days[4] != item \
				or not (middle.has(FIREWOOD) and middle.has(FISHBOWL)):
			wrong.append([SEED + i, _ids(days)])
		for day in range(1, 5):
			if days[day] == days[day - 1]:
				repeats.append([SEED + i, day])
	check("%s: each day's items, favourite and recipe" % place, wrong.is_empty(), str(wrong.slice(0, 3)))
	check("%s: no favourite two days running" % place, repeats.is_empty(), str(repeats))
	check("%s: the evening knows tomorrow's favourite" % place, tomorrow_wrong.is_empty(), str(tomorrow_wrong))
	check("%s: Wednesday's and Thursday's come in either order" % place, middles.size() == 2, str(middles.keys()))
	# Other random rolls in the level mustn't shift.
	seed(TEST_SEED)
	var roll := randi()
	seed(TEST_SEED)
	DayDemand.favourite(2)
	check("%s: the global generator isn't used" % place, randi() == roll)
	CardDeck.debug_place = &""


func _test_odd_days() -> void:
	RunState.start_new_run(SEED)
	check("nothing before day 0", DayDemand.favourite(-1) == null and DayDemand.recipe(-1) == null)
	check("with no place picked, a place's day is like Monday", DayDemand.favourite(1) == FISHBOWL
			and DayDemand.recipe(1) == FISH_STUMP and DayDemand.open_items(1).size() == 2)
	RunState.forced_place = &"firefly_glade"
	check("the tests' place is there on Monday", DayDemand.open_items(0).has(LAMP)
			and DayDemand.favourite(0) == FISHBOWL)
	RunState.forced_place = &""


## Every size up to 40, with whole-number sums, so a share that's a hair off shows.
func _test_bag() -> void:
	var wrong := []
	var no_favourite_first := []
	var orders := {}
	var odd_ones := {}
	var others: Array[DeliveryItem] = [FIREWOOD, SPORE_JAR]
	for i in SEEDS:
		for size in 41:
			var bag := DayDemand.bag(FISHBOWL, others, size, 1, SEED + i)
			var up := ceili((size * 6) / 10.0)
			if size in [2, 3, 4]:
				# Each of the others has at least one.
				up = maxi(size - 2, 1)
			var rest := [bag.count(FIREWOOD), bag.count(SPORE_JAR)]
			if bag.size() != size or bag.count(FISHBOWL) != up or rest[0] + rest[1] != size - up \
					or absi(rest[0] - rest[1]) > 1 or (size >= 3 and rest.min() < 1):
				wrong.append([size, _ids(bag)])
			if size > 0 and bag[0] != FISHBOWL:
				no_favourite_first.append([SEED + i, size])
		var ten := DayDemand.bag(FISHBOWL, others, 9, 2, SEED + i)
		orders[str(_ids(ten))] = true
		odd_ones[ten.count(FIREWOOD)] = true
	check("the shares are exact at every size, and nobody's left out", wrong.is_empty(), str(wrong.slice(0, 3)))
	check("a first wave of 1 always has a favourite", no_favourite_first.is_empty(),
			str(no_favourite_first.slice(0, 3)))
	check("the bag is shuffled", orders.size() > SEEDS / 2.0, "%d orders" % orders.size())
	check("either of the others can have the odd one", odd_ones.size() == 2, str(odd_ones.keys()))
	check("the same seed deals the same", DayDemand.bag(FISHBOWL, others, 10, 2, SEED)
			== DayDemand.bag(FISHBOWL, others, 10, 2, SEED))
	check("the others' own list stays in order", others == ([FIREWOOD, SPORE_JAR] as Array[DeliveryItem]))
	var none: Array[DeliveryItem] = []
	check("nothing beside the favourite: it's all of it", DayDemand.bag(LAMP, none, 5, 2, SEED).count(LAMP) == 5)
	check("no favourite: an empty bag", DayDemand.bag(null, others, 5, 2, SEED).is_empty())


## Every day of the week at [param path] over the seeds, as Run sets the spawner up,
## with the spawner's _ready before Run's and after it.
func _test_week(path: String, place: StringName) -> void:
	CardDeck.debug_place = place
	var week := load(path) as RunPlan
	for day_index in week.days.size():
		var today := week.days[day_index]
		var label := "%s, %s, %s" % [path.get_file(), place, today.day_name]
		var wrong := []
		var no_favourite := []
		var gold_wrong := []
		# A short day has it sooner.
		var soonest := today.part_from * (0.8 if day_index == week.days.size() - 1 else 1.0)
		for i in SEEDS:
			var world := _run_world(week, SEED + i, day_index, i % 2 == 0)
			var spawner := world.get_node(^"Spawner") as CustomerSpawner
			var orders := _day_orders(spawner)
			if _count_kinds(orders) != _expected_orders(WEEKS.find(path), day_index):
				wrong.append([SEED + i, _ids(orders)])
			if not orders.slice(0, today.wave_sizes[0]).has(DayDemand.favourite(day_index)):
				no_favourite.append(SEED + i)
			if spawner.part_order() != DayDemand.recipe(day_index) or spawner._part_time < soonest \
					or spawner._part_time > today.part_to:
				gold_wrong.append([SEED + i, spawner._part_time])
			world.free()
		check("%s: the spec's orders of each kind, and nothing else" % label, wrong.is_empty(),
				"%d wrong: %s" % [wrong.size(), wrong.slice(0, 2)])
		check("%s: a favourite in the first wave" % label, no_favourite.is_empty(), str(no_favourite))
		check("%s: the gold customer wants the day's recipe, in the day's window" % label,
				gold_wrong.is_empty(), str(gold_wrong.slice(0, 3)))
	CardDeck.debug_place = &""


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
	check("Friday: everyone came", came.orders.size() == week.days[friday].customer_count()
			+ (RUSH if _is_rush(friday) else 0) and came.gold_at >= 0,
			"%d, gold at %d" % [came.orders.size(), came.gold_at])
	check("Friday: the spec's orders came out", _count_kinds(came.orders)
			== _expected_orders(1, friday), str(_ids(came.orders)))
	check("Friday: they're the ones shown ahead", came.orders == ahead)
	check("Friday: the gold customer came right after the third wave",
			came.gold_at == week.days[friday].wave_sizes[0] + week.days[friday].wave_sizes[1]
			+ week.days[friday].wave_sizes[2], "after %d" % came.gold_at)
	world.free()


## Two homes, taken by the first wave until the second, all recipes, is due as well.
func _test_gold_first(with_seed: int) -> void:
	var label := "seed %d" % with_seed
	var world := _world([0.0, 1.0, 1.2], [2, 3, 2], [0, 3, 1], 2, with_seed)
	var spawner := world.get_node(^"Spawner") as CustomerSpawner
	spawner.set_orders(DayDemand.bag(LAMP, [FISHBOWL, SPORE_JAR], 3, 2, with_seed), TANK)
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
	check("without orders, the gold customer wants any recipe", recipes.size() == RecipeBook.book().recipes.size(), str(recipes.keys()))


func _play_rolled(with_bag: bool) -> Dictionary:
	var world := _world([0.0, 0.3, 0.6], [3, 3, 3], [0, 1, 2], 6, SEED)
	var spawner := world.get_node(^"Spawner") as CustomerSpawner
	if with_bag:
		spawner.set_orders(DayDemand.bag(SPORE_JAR, [LAMP, FISHBOWL], 6, 3, SEED), MUSHROOM_LOG)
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
	_start_run(run_seed, day_index)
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


## How many of [param orders] are for today's favourite, each of the other open items
## (fewest first) and the day's recipe, and how many are a surprise. -1 in place of that if
## there's anything else.
func _count_kinds(orders: Array[DeliveryItem]) -> Array:
	var day := RunState.day_index
	var favourite := DayDemand.favourite(day)
	var others := []
	for item in DayDemand.open_items(day):
		if item != favourite:
			others.append(orders.count(item))
	others.sort()
	var counts := [orders.count(favourite), others, orders.count(DayDemand.recipe(day))]
	var surprises := orders.count(SURPRISE)
	var rest: int = orders.size() - counts[0] - counts[2] - others.reduce(func(a: int, b: int) -> int: return a + b)
	counts.append(surprises if surprises == rest else -1)
	return counts


## DAY_ORDERS for day [param day] of WEEKS' [param week], as _count_kinds() has them, with the run's cards.
func _expected_orders(week: int, day: int) -> Array:
	var counts: Array = RUSH_ORDERS[week].duplicate(true) if _is_rush(day) else DAY_ORDERS[week][day].duplicate(true)
	if &"surprise" in RunState.cards.slice(0, day):
		counts[0] -= 2
		counts[3] = 2
	return counts


func _is_rush(day: int) -> bool:
	return &"rush_hour" in RunState.cards.slice(0, day)


## The spec's recipe on day [param day] with the run's cards: on Wednesday and Thursday the
## three-part order counts if it was picked the evening before, on Friday if it ever was.
func _expected_recipe(day: int, place_recipe: DeliveryItem, three_part: DeliveryItem) -> DeliveryItem:
	match day:
		1:
			return place_recipe
		2, 3:
			return three_part if RunState.cards[day - 1] == &"three_part" else FISH_STUMP
		4:
			return three_part if &"three_part" in RunState.cards else place_recipe
	return FISH_STUMP


## A new run on day [param day_index], with every evening before it picked.
func _start_run(run_seed: int, day_index: int) -> void:
	RunState.start_new_run(run_seed)
	for i in day_index:
		CardDeck.auto_pick()
		RunState.advance()


func _is_recipe(item: DeliveryItem) -> bool:
	return not item.ingredients.is_empty()


func _ids(orders: Array) -> Array:
	return orders.map(func(item: DeliveryItem) -> StringName: return item.id)
