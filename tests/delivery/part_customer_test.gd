extends GameTest
## The part customer (CustomerSpawner.set_part, roll_part) and PartOffers. The order
## and the time are rolled from the seed, inside the window. They come out on time, or
## at the first home that frees, ahead of anyone held over. A hand-over and a throw
## each win the part, once, and pay like any recipe; going inside, giving up and the
## day stopping win nothing. They wait their own time. They count in
## day_customers() and customers_left(), and all_done waits for them. Everyone else
## has the home, order and look the seed gives without them, but for one whose home
## is taken. Run gives the spawner today's part. Each part builds its own small world.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEMS := ["res://data/items/lamp.tres", "res://data/items/spore_jar.tres", "res://data/items/fishbowl.tres"]
const TANK := "res://data/items/glowing_tank.tres"
## The weeks with the spec's times.
const WEEKS := ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
const SEED := 4321
## Slack on every timing check, in seconds.
const SLACK := 0.1
## When the part customer comes out, unless a test says otherwise.
const PART_TIME := 0.5

var world: Node3D
var spawner: CustomerSpawner
var deliveries: Deliveries
var offers: PartOffers
var part: CopterPart
var tank: DeliveryItem
var items: Array[DeliveryItem] = []
## How often part_won and all_done fired, and where the last part was won.
var won := 0
var won_at := Vector3.INF
var done := 0


func run() -> void:
	tank = load(TANK)
	for path: String in ITEMS:
		items.append(load(path) as DeliveryItem)
	part = CopterBook.book().parts[0]
	_test_rolls()
	await _test_comes_out()
	await _test_counts()
	await _test_no_free_home([0.0, 30.0], [3, 1], "between waves")
	await _test_no_free_home([0.0], [3], "after the last wave")
	await _test_hand_over()
	await _test_throw()
	await _test_goes_inside()
	await _test_own_stay()
	await _test_gives_up()
	await _test_stop()
	await _test_others_unchanged()
	await _test_run_sets_it()
	world.free()
	RunState.reset()


func _test_rolls() -> void:
	var times: Array[float] = []
	var orders := {}
	var same := true
	for i in 40:
		var rolled := _roll(SEED + i)
		times.append(rolled._part_time)
		orders[rolled.part_order()] = true
		var again := _roll(SEED + i)
		same = same and again._part_time == rolled._part_time and again.part_order() == rolled.part_order()
		rolled.free()
		again.free()
	check("the time is always inside the window", times.min() >= 80.0 and times.max() <= 140.0,
			"%.1f to %.1f" % [times.min(), times.max()])
	check("and anywhere in it", times.min() < 90.0 and times.max() > 130.0,
			"%.1f to %.1f" % [times.min(), times.max()])
	check("they want a recipe, any of them", orders.size() == RecipeBook.book().recipes.size()
			and orders.keys().all(func(item: DeliveryItem) -> bool: return RecipeBook.book().recipes.has(item)),
			"%d orders" % orders.size())
	check("the same seed rolls the same", same)


func _roll(with_seed: int) -> CustomerSpawner:
	var rolled := CustomerSpawner.new()
	rolled.wave_times = PackedFloat32Array([0.0])
	rolled.wave_sizes = PackedInt32Array([1])
	rolled.set_seed(with_seed)
	rolled.roll_part(part, 80.0, 140.0, 120.0)
	return rolled


func _test_comes_out() -> void:
	await _build([0.0, 9.0], [1, 2], 4, false)
	check("before the day starts: their order is known", spawner.part_state() == CustomerSpawner.PartState.COMING
			and spawner.part_order() == tank and spawner.part_offer() == part
			and spawner.part_customer() == null)
	spawner.start()
	await wait_seconds(PART_TIME - SLACK)
	check("not out before their time", spawner.waiting_customers().size() == 1
			and spawner.part_customer() == null, "%d out" % spawner.waiting_customers().size())
	var upcoming := spawner.upcoming_orders()
	check("the orders ahead don't have theirs", upcoming.size() == 2 and not upcoming.has(tank),
			"%d ahead" % upcoming.size())
	await wait_seconds(SLACK * 2.0)
	var customer := spawner.part_customer()
	check("out at their time, wanting their order", customer != null and customer.wanted_item == tank
			and customer.offer == part and spawner.part_state() == CustomerSpawner.PartState.WAITING
			and spawner.part_order() == tank)
	check("only they offer a part", spawner.waiting_customers().size() == 2
			and spawner.waiting_customers().filter(func(c: Character) -> bool: return c.offer != null) == [customer])
	check("the orders ahead are the same with them out", spawner.upcoming_orders() == upcoming)


func _test_counts() -> void:
	await _build([0.0], [2], 4, false)
	check("they count from before the day starts", spawner.day_customers() == 3 and spawner.customers_left() == 3,
			"%d, %d left" % [spawner.day_customers(), spawner.customers_left()])
	spawner.start()
	await wait_frames(1)
	for customer in spawner.waiting_customers():
		_serve(customer)
	await wait_frames(3)
	check("everyone else served: they're left, and the day waits for them", spawner.waiting_customers().is_empty()
			and spawner.customers_left() == 1 and done == 0,
			"%d left, all_done %d times" % [spawner.customers_left(), done])
	await wait_seconds(PART_TIME)
	check("still while they're out", spawner.part_customer() != null and spawner.customers_left() == 1
			and done == 0, "%d left, all_done %d times" % [spawner.customers_left(), done])
	_serve(spawner.part_customer())
	await wait_frames(3)
	check("served: nobody's left and the day is done", spawner.customers_left() == 0 and done == 1
			and spawner.day_customers() == 3, "%d left, all_done %d times" % [spawner.customers_left(), done])


## Two homes, both taken by the first wave, which holds one over.
func _test_no_free_home(times: Array, sizes: Array, label: String) -> void:
	await _build(times, sizes, 2)
	await wait_seconds(PART_TIME + SLACK * 2.0)
	check("%s, no free home: still to come" % label, spawner.part_state() == CustomerSpawner.PartState.COMING
			and spawner.waiting_customers().size() == 2 and spawner.held_over() == 1
			and spawner.customers_left() == spawner.day_customers(),
			"%d out, %d held" % [spawner.waiting_customers().size(), spawner.held_over()])
	var home := Home.of_customer(spawner.waiting_customers()[0])
	home.customer.queue_free()
	await wait_frames(4)
	check("%s: they get the first home that frees, not the one held over" % label,
			spawner.part_customer() != null and home.customer == spawner.part_customer()
			and spawner.held_over() == 1 and spawner.spawned_count == 2,
			"%d held, %d others out" % [spawner.held_over(), spawner.spawned_count])


func _test_hand_over() -> void:
	var customer := await _build_out()
	var elf := add_scene(ELF_SCENE, customer.global_position + Vector3.BACK, world) as Elf
	elf._pick_up(_package())
	await wait_frames(2)
	Input.action_press("p1_grab")
	await wait_frames(4)
	Input.action_release("p1_grab")
	check("handed over: the part is won", customer.has_package and won == 1
			and RunState.part_level(part.id) == RunState.PART_FINE, "won %d times" % won)
	check("from where they stand", won_at.distance_to(customer.global_position) < 0.5, str(won_at))
	_check_won("handed over", deliveries.points.handed_over)
	await wait_seconds(1.0)
	check("handed over: only once", won == 1, "%d times" % won)


func _test_throw() -> void:
	var customer := await _build_out()
	var elf := add_scene(ELF_SCENE, customer.global_position, world) as Elf
	elf.global_position += Vector3.BACK * elf.free_throw_distance
	elf._pick_up(_package())
	await wait_frames(2)
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await until(func() -> bool: return won > 0, 3.0)
	check("thrown: the part is won", not elf.is_carrying() and customer.has_package and won == 1
			and RunState.part_level(part.id) == RunState.PART_FINE, "won %d times" % won)
	_check_won("thrown", deliveries.points.lawn)
	await wait_seconds(1.0)
	check("thrown: only once", won == 1, "%d times" % won)


func _check_won(label: String, points: int) -> void:
	check("%s: it pays like any recipe" % label, tank.pay_bonus > 0
			and deliveries.score == points + tank.pay_bonus, "$%d" % deliveries.score)
	check("%s: WON, with no order left" % label, spawner.part_state() == CustomerSpawner.PartState.WON
			and spawner.part_order() == null and spawner.part_customer() == null
			and spawner.part_offer() == part, "state %d" % spawner.part_state())
	spawner.stop()
	check("%s: still WON once the day stops" % label, spawner.part_state() == CustomerSpawner.PartState.WON)


func _test_goes_inside() -> void:
	var customer := await _build_out(1.0)
	var lands_in := customer.come_out_time
	await wait_seconds(lands_in + 1.0 - SLACK * 2.0)
	check("still waiting just before their time is up", spawner.part_customer() == customer)
	await wait_seconds(SLACK * 4.0)
	check("their time up: GONE, and no order", spawner.part_state() == CustomerSpawner.PartState.GONE
			and spawner.part_order() == null and spawner.part_customer() == null,
			"state %d" % spawner.part_state())
	await wait_seconds(1.0)
	check("going inside wins nothing", won == 0 and RunState.part_level(part.id) == RunState.PART_NONE
			and done == 1, "won %d times, all_done %d" % [won, done])


## Their wait is their own, whatever stay_time is; stay_bonus adds to it.
func _test_own_stay() -> void:
	var customer := await _build_out(5.0)
	spawner.stay_time = 1.0
	check("they wait their own time", spawner.stay_left(customer) == 5.0, "%.1f s" % spawner.stay_left(customer))
	spawner.stay_bonus = 2.0
	check("plus stay_bonus", spawner.stay_left(customer) == 7.0, "%.1f s" % spawner.stay_left(customer))

	customer = await _build_out(0.0)
	spawner.stay_time = 0.5
	spawner.stay_bonus = 0.1
	await wait_seconds(customer.come_out_time + 1.0)
	check("a stay of 0: they never leave", spawner.part_customer() == customer
			and spawner.stay_left(customer) == INF, "%.1f s" % spawner.stay_left(customer))


func _test_gives_up() -> void:
	var customer := await _build_out()
	var lost := spawner.lose_customer(Home.of_customer(customer))
	check("their package stolen: no order at once", lost and spawner.part_order() == null
			and spawner.part_state() == CustomerSpawner.PartState.GONE, "state %d" % spawner.part_state())
	await wait_frames(5)
	check("and the part is lost", won == 0 and RunState.part_level(part.id) == RunState.PART_NONE
			and done == 1, "won %d times, all_done %d" % [won, done])


func _test_stop() -> void:
	await _build([0.0], [0], 2)
	spawner.stop()
	check("stopped before they're out: GONE, but still one of the day's",
			spawner.part_state() == CustomerSpawner.PartState.GONE and spawner.part_order() == null
			and spawner.day_customers() == 1 and spawner.customers_left() == 1,
			"state %d, %d in all" % [spawner.part_state(), spawner.day_customers()])
	await wait_seconds(PART_TIME + SLACK * 2.0)
	check("and they never come", spawner.waiting_customers().is_empty())

	var customer := await _build_out()
	spawner.stop()
	check("stopped while they wait: GONE", spawner.part_state() == CustomerSpawner.PartState.GONE
			and spawner.part_order() == null, "state %d" % spawner.part_state())
	_serve(customer)
	await wait_frames(5)
	check("a catch after the day wins nothing", customer.has_package and won == 0
			and RunState.part_level(part.id) == RunState.PART_NONE
			and spawner.part_state() == CustomerSpawner.PartState.GONE, "won %d times" % won)

	customer = await _build_out()
	_serve(customer)
	spawner.stop()
	check("a catch in the frame the day stops still wins", won == 1
			and spawner.part_state() == CustomerSpawner.PartState.WON, "won %d times" % won)


## Days with a part customer against the same days without, over some seeds. One
## customer goes half way, so homes are used again.
func _test_others_unchanged() -> void:
	var moved := 0
	var after_a_move := 0
	for i in 12:
		var without := await _play(SEED + i, false)
		var with := await _play(SEED + i, true)
		var label := "seed %d" % (SEED + i)
		check("%s: the same orders and looks" % label, with.orders == without.orders
				and with.looks == without.looks and with.orders.size() == 7, "%d out" % with.orders.size())
		# Homes someone is in only because of the part customer.
		var taken := [with.part_home]
		var fine: bool = with.part_home != ""
		var moved_here := false
		for n in mini(with.homes.size(), without.homes.size()):
			if moved_here:
				after_a_move += 1
			if with.homes[n] == without.homes[n]:
				continue
			fine = fine and without.homes[n] in taken
			taken.append(with.homes[n])
			moved_here = true
			moved += 1
		check("%s: the same homes, but for one that's taken" % label, fine,
				"%s, without %s, the part customer at %s" % [with.homes, without.homes, with.part_home])
	check("setup: some had their home taken, with others after them", moved > 0 and after_a_move > 0,
			"%d moved, %d after one" % [moved, after_a_move])


## The homes, orders and looks of the usual customers, in the order they came out.
func _play(with_seed: int, with_part: bool) -> Dictionary:
	await _build([0.0, 0.3, 0.6, 0.9], [2, 2, 2, 1], 8, false, 0.0, with_seed)
	if with_part:
		spawner.set_part(part, tank, 0.1, 0.0)
	else:
		spawner.set_part(null, null, 0.0, 0.0)
	var played := {homes = [], orders = [], looks = [], part_home = ""}
	var first: Array[Character] = []
	spawner.customer_spawned.connect(func(customer: Character, home: Home) -> void:
		if customer.offer:
			played.part_home = String(home.name)
			return
		first.append(customer)
		played.homes.append(String(home.name))
		played.orders.append(customer.wanted_item.id)
		played.looks.append(customer.look))
	spawner.start()
	await wait_seconds(0.45)
	first[0].queue_free()
	await wait_seconds(0.6)
	return played


func _test_run_sets_it() -> void:
	for path: String in WEEKS:
		var week := load(path) as RunPlan
		check("%s: the spec's times every day" % path.get_file(), week.days.all(func(day: DayPlan) -> bool:
			return day.part_from == 80.0 and day.part_to == 140.0 and day.part_stay_time == 120.0))
	var plan := load(WEEKS[0]) as RunPlan
	var today: DayPlan = plan.days[0]
	await _start_run(plan)
	var time := spawner._part_time
	check("Run gives the spawner today's part", spawner.part_offer() == RunState.todays_offer(plan)
			and spawner.part_offer() != null and RecipeBook.book().recipes.has(spawner.part_order()))
	check("in today's window, for today's stay", time >= today.part_from and time <= today.part_to
			and spawner._part_stay == today.part_stay_time, "%.1f s, for %.1f s" % [time, spawner._part_stay])
	check("one more than the day's waves", spawner.day_customers() == today.customer_count() + 1,
			"%d" % spawner.day_customers())
	# Friday, with every part won already.
	RunState.day_index = plan.days.size() - 1
	for each in CopterBook.book().parts:
		RunState.win_part(each.id)
	await _start_run(plan)
	check("no part left to offer: no part customer", spawner.part_state() == CustomerSpawner.PartState.NONE
			and spawner.part_offer() == null and spawner.part_order() == null
			and spawner.day_customers() == plan.days[-1].customer_count(), "%d" % spawner.day_customers())


## A fresh world with a Run playing today of [param plan] (a new run if none is going).
func _start_run(plan: RunPlan) -> void:
	var going := RunState.running
	var day_index := RunState.day_index
	var parts := RunState.parts.duplicate()
	await _build([0.0], [1], 2, false)
	spawner.set_part(null, null, 0.0, 0.0)
	if going:
		RunState.start_new_run(SEED)
		RunState.day_index = day_index
		RunState.parts = parts
	var board_run := Run.new()
	board_run.plan = plan
	board_run.spawner = spawner
	board_run.new_run_seed = SEED
	world.add_child(board_run)


## A fresh world with only the part customer in it, just out, who waits
## [param stay] seconds. Returns them.
func _build_out(stay := 60.0) -> Character:
	await _build([0.0], [0], 1, true, stay)
	await until(func() -> bool: return spawner.part_customer() != null, PART_TIME + 1.0)
	return spawner.part_customer()


## A fresh world: a floor, homes in a row facing +Z, Deliveries, PartOffers and a
## spawner with these waves and a part customer who wants a tank. No run is going.
func _build(times: Array, sizes: Array, home_count: int, started := true, stay := 60.0,
		with_seed := SEED) -> void:
	if is_instance_valid(world):
		world.free()
	RunState.reset()
	won = 0
	won_at = Vector3.INF
	done = 0
	world = make_world()
	for i in home_count:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.name = "Home%d" % i
		home.position = Vector3(i * 6.0 - home_count * 3.0, 0, 0)
		world.add_child(home)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	offers = PartOffers.new()
	offers.part_won.connect(func(which: CopterPart, from: Vector3) -> void:
		won += 1 if which == part else 100
		won_at = from)
	world.add_child(offers)
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.spawn_seed = with_seed
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	spawner.items = items
	spawner.set_part(part, tank, PART_TIME, stay)
	spawner.all_done.connect(func() -> void: done += 1)
	world.add_child(spawner)
	await wait_frames(2)
	if started:
		spawner.start()


## Gives [param customer] what they want, by mailbox.
func _serve(customer: Character) -> void:
	customer.serve_by_mailbox(_package())


## A sealed tank, not in the tree yet.
func _package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = tank
	package.packed = true
	return package
