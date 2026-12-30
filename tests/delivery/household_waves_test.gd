extends GameTest
## Waves that come out as households (CustomerSpawner.household_max). Over many seeds every
## split of the spec's table comes up, about as often as the others, and no other does. The
## orders are the same list whatever household_max is. A household with no free home waits
## whole, and comes out as soon as one frees; the gold customer goes ahead of it, alone. A
## called wave counts people, and comes out as it was shown; there's no call with anyone held
## over. upcoming_households() is what comes out next, and flattened it's upcoming_orders().
## Both weeks have the spec's household_max and Run passes it on. On each of Wild's days, rush
## hour and short day too, three homes that are each busy a minute get everyone out in time.
## Builds its own worlds: a floor, three plain homes and a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := preload("res://entities/package/package.tscn")
const ITEMS: Array[String] = ["res://data/items/fishbowl.tres", "res://data/items/lamp.tres",
	"res://data/items/spore_jar.tres"]
const WEEKS: Array[String] = ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
const HOMES := 3
const SEED := 4321
## The spec's: [household_max, a wave's size, the ways it can split].
const TABLE := [
	[1, 3, ["1+1+1"]],
	[2, 1, ["1"]],
	[2, 2, ["2", "1+1"]],
	[2, 3, ["2+1"]],
	[2, 4, ["2+2"]],
	[3, 2, ["2", "1+1"]],
	[3, 3, ["3", "2+1"]],
	[3, 4, ["3+1", "2+2"]],
	[3, 7, ["3+3+1", "3+2+2"]],
]
const SEEDS := 300
## The spec's household_max, Monday to Friday.
const WEEK_MAX: Array[int] = [2, 2, 3, 3, 3]
## The spec's check of a day: seconds from a household coming out to being served, for them to
## be gone after that, and left of the day with everyone out.
const SERVED_AFTER := 60.0
const CLEAR := 4.0
const TIME_LEFT := 40.0
## Friday's own cards leave less, with the gold customer in the middle of the day.
const RUSH_HOUR_LEFT := 35.0
const SHORT_DAY_LEFT := 15.0
## Seconds between the looks at a day played by hand, and the slack that gives in all.
const STEP := 0.25
const SLACK := 1.5

var world: Node3D
var spawner: CustomerSpawner
var items: Array[DeliveryItem] = []
## Each household that came out, in order: the orders of its people.
var came: Array[Array] = []


func run() -> void:
	for path in ITEMS:
		items.append(load(path) as DeliveryItem)
	_test_table()
	await _test_same_orders()
	await _test_held_over()
	await _test_gold_first()
	await _test_called()
	await _test_shown_is_what_comes()
	_test_weeks()
	world.free()
	RunState.reset()


func _test_table() -> void:
	for row: Array in TABLE:
		var seen := {}
		var again := true
		for i in SEEDS:
			var split := _split_shown(row[0], row[1], i + 1)
			seen[split] = seen.get(split, 0) + 1
			if i < 20:
				again = again and _split_shown(row[0], row[1], i + 1) == split
		var label := "%d at most %d together" % [row[1], row[0]]
		var ways: Array = row[2]
		check("%s: every split in the table, and no other" % label, seen.size() == ways.size()
				and seen.has_all(ways), str(seen))
		check("%s: each as likely" % label, seen.values().min() > SEEDS / float(ways.size()) * 0.75, str(seen))
		check("%s: the same seed splits the same" % label, again)
	check("a wave of nobody has no households", _split_shown(3, 0, 1) == "")


## How a first wave of [param size] is shown ahead, as "2+1".
func _split_shown(most: int, size: int, with_seed: int) -> String:
	var bare := CustomerSpawner.new()
	bare.items = items
	bare.household_max = most
	bare.wave_times = PackedFloat32Array([0.0])
	bare.wave_sizes = PackedInt32Array([size])
	bare.set_seed(with_seed)
	var shown := _sizes(bare.upcoming_households())
	bare.free()
	return shown


## The same day with everyone alone and with up to three together, where some are held over.
func _test_same_orders() -> void:
	for i in 4:
		var alone := await _play(1, SEED + i)
		var together := await _play(3, SEED + i)
		var label := "seed %d" % (SEED + i)
		check("%s, setup: some came together" % label, alone.size() == 12 and together.size() < 12,
				"%s, %s" % [_sizes(alone), _sizes(together)])
		check("%s: the same orders, in the same order" % label, _flat(alone) == _flat(together),
				"%s, %s" % [_ids(alone), _ids(together)])


func _play(most: int, with_seed: int) -> Array[Array]:
	await _build(most, [0.0, 0.1, 0.2, 0.3], [2, 4, 3, 3], with_seed, [0, 1, 0, 1])
	spawner.start()
	await wait_seconds(0.4)
	for i in 60:
		for customer in spawner.waiting_customers():
			customer.queue_free()
		await wait_frames(1)
	return came


## Rush hour's seven take all three homes; the next wave waits for one.
func _test_held_over() -> void:
	# Seeds that hold a household of three over, and one of two and one alone.
	for wanted: String in ["3", "2+1"]:
		var with_seed := 1
		while true:
			await _build(3, [0.0, 0.1, 60.0], [7, 3, 2], with_seed)
			if _sizes_of(1) == wanted:
				break
			with_seed += 1
		var label := "%s held over" % wanted
		var next := _sizes_of(2)
		spawner.start()
		await wait_seconds(0.3)
		var homes := spawner.get_homes()
		check("%s: seven take the three homes" % label, spawner.spawned_count == 7 and came.size() == HOMES
				and homes.all(func(home: Home) -> bool: return home.customers.size() in [1, 2, 3]), _sizes(came))
		check("%s: the next three wait, as people" % label, spawner.held_over() == 3 and spawner.customers_left() == 12,
				"%d held, %d left" % [spawner.held_over(), spawner.customers_left()])
		var shown := spawner.upcoming_households()
		check("%s: they're shown first, then the next wave" % label, _sizes(shown) == wanted + "+" + next
				and _flat(shown) == spawner.upcoming_orders(), _sizes(shown))

		# Everyone served, and still floating off.
		var out := spawner.waiting_customers()
		for customer in out:
			_serve(customer)
		await wait_frames(3)
		check("%s: no call, though nobody waits" % label, spawner.waiting_customers().is_empty()
				and not spawner.can_call_wave() and spawner.call_wave() == 0 and spawner.held_over() == 3)
		var home := homes[0]
		for customer in out:
			if customer.household.home != home:
				continue
			check("%s: none while one of the home is there" % label, came.size() == HOMES)
			customer.queue_free()
			await wait_frames(4)
		check("%s: the first comes out whole as a home frees" % label, came.size() == HOMES + 1
				and came[-1] == shown[0] and home.customers.size() == shown[0].size()
				and spawner.held_over() == 3 - shown[0].size() and spawner._elapsed < 5.0,
				"%s, %d held at %.1f s" % [_sizes(came), spawner.held_over(), spawner._elapsed])
		shown.pop_front()
		check("%s: and the rest are still to come" % label, spawner.upcoming_households() == shown,
				_sizes(spawner.upcoming_households()))


func _test_gold_first() -> void:
	await _build(3, [0.0, 0.1], [7, 3])
	var part := CopterBook.book().parts[0]
	spawner.set_part(part, items[0], 0.2)
	spawner.start()
	await wait_seconds(0.4)
	var homes := spawner.get_homes()
	check("setup: gold is due, behind full homes and a household held over", spawner.held_over() == 3
			and spawner.part_state() == CustomerSpawner.PartState.COMING)
	_empty(homes[1])
	await wait_frames(4)
	var gold := spawner.part_customer()
	check("the gold customer goes ahead of those held over", gold != null and Home.of_customer(gold) == homes[1]
			and spawner.held_over() == 3 and spawner.spawned_count == 7, "%d held" % spawner.held_over())
	check("alone", gold != null and gold.household.customers == ([gold] as Array[Character])
			and homes[1].customers.size() == 1)
	_empty(homes[2])
	await wait_frames(4)
	check("and then the next household comes out", spawner.held_over() < 3 and homes[2].customers.size() == came[-1].size()
			and came.size() == HOMES + 2, _sizes(came))


func _test_called() -> void:
	await _build(3, [0.0, 60.0, 90.0], [1, 4, 3])
	var next := _sizes_of(1)
	spawner.start()
	await wait_frames(2)
	_empty(spawner.waiting_customers()[0].household.home)
	await wait_frames(4)
	var shown := spawner.upcoming_households()
	var size := spawner.call_wave()
	check("a called wave counts people", size == 4 and spawner.spawned_count == 5 and came.size() == 1 + 2,
			"%d called, %s" % [size, _sizes(came)])
	check("and comes out as shown, split as at its own time", came.slice(1) == shown and _sizes(shown) == next,
			"%s, shown %s" % [_sizes(came.slice(1)), _sizes(shown)])


## Each wave, over some seeds, is what was shown just before it came.
func _test_shown_is_what_comes() -> void:
	for i in 6:
		await _build(3, [0.1, 0.4, 0.7], [3, 4, 2], SEED + i, [0, 1])
		spawner.start()
		var fine := true
		for wave in 3:
			var shown := spawner.upcoming_households()
			fine = fine and not shown.is_empty() and _flat(shown) == spawner.upcoming_orders()
			came.clear()
			await until(func() -> bool: return spawner._waves_out > wave, 1.0)
			fine = fine and came == shown
			for home in spawner.get_homes():
				_empty(home)
			await wait_frames(3)
		check("seed %d: every wave comes out as it was shown" % (SEED + i), fine)
		check("seed %d: nothing is shown after the last" % (SEED + i), spawner.upcoming_households().is_empty())


## Every day played by hand: nobody moves, so only the spawner's own time counts.
func _test_weeks() -> void:
	for path in WEEKS:
		var most: Array[int] = []
		for day in (load(path) as RunPlan).days:
			most.append(day.household_max)
		check("%s has the spec's household_max" % path.get_file(), most == WEEK_MAX, str(most))
	var week := load(WEEKS[1]) as RunPlan
	for i in week.days.size():
		_play_day(week, i, &"")
	_play_day(week, 4, &"rush_hour", RUSH_HOUR_LEFT)
	_play_day(week, 4, &"short_day", SHORT_DAY_LEFT)


func _play_day(week: RunPlan, index: int, card: StringName, time_left := TIME_LEFT) -> void:
	var label := week.days[index].day_name + (", %s" % card if card != &"" else "")
	var least_left := INF
	var all_out := true
	var most_together := 0
	var as_shown := true
	var passed_on := true
	for i in 5:
		RunState.start_new_run(SEED + i)
		RunState.cards.assign([&"beetle_rocks", &"three_part", &"surprise"])
		if card != &"":
			RunState.cards.append(card)
		RunState.day_index = index
		_make_world()
		var day := Day.new()
		var board_run := Run.new()
		board_run.plan = week
		board_run.spawner = spawner
		board_run.new_run_seed = SEED + i
		board_run.day = day
		world.add_child(board_run)
		passed_on = passed_on and spawner.household_max == WEEK_MAX[index]
		spawner.patience = 0.0
		spawner.set_physics_process(false)
		spawner._find_homes()
		spawner.start()
		# Household -> when it came out.
		var since := {}
		var last_out := 0.0
		while spawner._elapsed < day.day_length:
			spawner._physics_process(STEP)
			for customer in spawner.waiting_customers():
				if not since.has(customer.household):
					since[customer.household] = spawner._elapsed
					last_out = spawner._elapsed
					most_together = maxi(most_together, customer.household.customers.size())
			for household: Household in since.keys():
				if spawner._elapsed - since[household] >= SERVED_AFTER + CLEAR:
					since.erase(household)
					for customer: Character in household.customers.duplicate():
						customer.free()
			as_shown = as_shown and _flat(spawner.upcoming_households()) == spawner.upcoming_orders()
		all_out = all_out and spawner.spawned_count + 1 == spawner.day_customers() \
				and spawner.customers_left() == spawner.waiting_customers().size()
		least_left = minf(least_left, day.day_length - last_out)
		day.free()
	check("%s: Run passes household_max on" % label, passed_on)
	check("%s: some come together, never more than that" % label, most_together == WEEK_MAX[index], "%d" % most_together)
	check("%s: everyone comes out" % label, all_out)
	check("%s: with time left to serve them" % label, least_left >= time_left - SLACK, "%.1f s" % least_left)
	check("%s: the households shown are the orders shown" % label, as_shown)


## A fresh world with these waves, not started.
func _build(most: int, times: Array, sizes: Array, with_seed := SEED, recipes: Array = []) -> void:
	RunState.reset()
	_make_world()
	spawner.household_max = most
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	spawner.recipe_counts = PackedInt32Array(recipes)
	spawner.set_seed(with_seed)
	await wait_frames(2)


## A fresh world: a floor, three plain homes and a spawner with no waves yet.
func _make_world() -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	for i in HOMES:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.has_mailbox = false
		home.has_yard = false
		home.customer_distance = 1.0
		home.position = Vector3(i * 10.0 - 10.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.items = items.duplicate()
	came = []
	var out: Array[Array] = came
	var last: Array[Household] = [null]
	spawner.customer_spawned.connect(func(customer: Character, _home: Home) -> void:
		if customer.household != last[0]:
			last[0] = customer.household
			var orders: Array[DeliveryItem] = []
			out.append(orders)
		out[-1].append(customer.wanted_item))
	world.add_child(spawner)


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox(PACKAGE_SCENE.instantiate() as Package)


## Everyone at [param home] is gone at once.
func _empty(home: Home) -> void:
	for customer in home.customers:
		customer.queue_free()


## How wave [param index] splits.
func _sizes_of(index: int) -> String:
	return "+".join(Array(spawner._wave_split(index)).map(func(size: int) -> String: return str(size)))


func _sizes(households: Array[Array]) -> String:
	return "+".join(households.map(func(orders: Array) -> String: return str(orders.size())))


func _flat(households: Array[Array]) -> Array[DeliveryItem]:
	var orders: Array[DeliveryItem] = []
	for household in households:
		orders.append_array(household)
	return orders


func _ids(households: Array[Array]) -> Array:
	return _flat(households).map(func(item: DeliveryItem) -> StringName: return item.id)
