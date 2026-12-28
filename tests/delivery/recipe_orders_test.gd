extends GameTest
## Recipe orders and what they pay. Each day of the week has the spec's number of
## recipe orders per wave. The same seed gives the same orders, and the homes and
## single-item orders are the ones it gives with no recipes, also when customers
## are held over: a wave's recipes stay with its own orders. A missing
## recipe_counts entry is 0, and one above the wave's size is all of it. Run
## passes a day's counts on. A customer who wants a Glowing Tank refuses a lone
## fishbowl; the tank pays its bonus in the money and the popup, handed over,
## thrown and mailed, and nothing at the wrong customer.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const TANK := "res://data/items/glowing_tank.tres"
## The weeks with the spec's recipes.
const WEEKS := ["res://data/run/greybox_week.tres", "res://data/run/layouts/wild_week.tres"]
## The spec's recipes per wave in each, Monday to Friday.
const COUNTS := [
	[[0, 0, 0, 0], [0, 0, 1, 0], [0, 1, 0, 1], [0, 1, 1, 0], [0, 1, 1, 1]],
	[[0, 0, 0, 0], [0, 0, 1, 0, 0], [0, 1, 0, 1, 0], [0, 1, 1, 0, 1], [0, 1, 1, 1, 0]],
]
## The spec's pay for a recipe, handed over and thrown.
const SPEC_HANDED := 20
const SPEC_THROWN := 18
const SEED := 4321

var items: Array[DeliveryItem] = []
var tank: DeliveryItem
var lamp: DeliveryItem
var bowl: DeliveryItem

var world: Node3D
var home: Home
var elf: Elf
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	lamp = load(LAMP)
	bowl = load(FISHBOWL)
	tank = load(TANK)
	items = [lamp, load(SPORE_JAR), bowl]
	for path: String in WEEKS:
		_week(path)
	_odd_counts()
	_random_picks()
	await _held_over()
	await _run_passes_them_on()
	await _pay()


## Every day of the week at [param path]: its counts, per wave, and the other
## orders as they'd be without recipes.
func _week(path: String) -> void:
	var week := load(path) as RunPlan
	var counts: Array = COUNTS[WEEKS.find(path)]
	check("%s has the spec's days" % path.get_file(), week.days.size() == counts.size(), "%d" % week.days.size())
	for i in mini(week.days.size(), counts.size()):
		var day := week.days[i]
		var sizes := day.wave_sizes
		var with := _orders(sizes, day.recipe_counts, SEED + i)
		var without := _orders(sizes, PackedInt32Array(), SEED + i)
		check("%s: recipes per wave" % day.day_name, _per_wave(with, sizes) == counts[i],
				"%s, wanted %s" % [_per_wave(with, sizes), counts[i]])
		check("%s: no recipes without counts" % day.day_name, _per_wave(without, sizes).all(func(count: int) -> bool: return count == 0))
		check("%s: the other orders don't change" % day.day_name, _same_but_recipes(with, without),
				"%s vs %s" % [_ids(with), _ids(without)])
		check("%s: the same seed gives the same orders" % day.day_name,
				with == _orders(sizes, day.recipe_counts, SEED + i))


func _odd_counts() -> void:
	var sizes := PackedInt32Array([2, 3, 1])
	var short := _per_wave(_orders(sizes, PackedInt32Array([1]), SEED), sizes)
	check("missing counts are 0", short == [1, 0, 0], str(short))
	var over := _per_wave(_orders(sizes, PackedInt32Array([0, 9, -1]), SEED), sizes)
	check("a count above the wave's size is the whole wave, below 0 none", over == [0, 3, 0], str(over))


## Over some seeds, every place in the wave and every recipe comes up.
func _random_picks() -> void:
	var places := {}
	var recipes := {}
	for i in 40:
		var orders := _orders(PackedInt32Array([3]), PackedInt32Array([1]), SEED + i)
		for place in orders.size():
			if not orders[place].ingredients.is_empty():
				places[place] = true
				recipes[orders[place].id] = true
	check("any order in the wave can be the recipe", places.size() == 3, str(places.keys()))
	check("every recipe comes up", recipes.size() == RecipeBook.book().recipes.size(), str(recipes.keys()))


## Two homes for waves of 2, 3 and 2: most customers come out after later waves
## are due. The recipe still goes to the second wave, and the homes are the same
## as without one.
func _held_over() -> void:
	var with := await _play([0, 1, 0])
	var without := await _play([])
	var sizes := PackedInt32Array([2, 3, 2])
	check("setup: customers were held over", with.held > 0 and with.orders.size() == 7,
			"%d held, %d came out" % [with.held, with.orders.size()])
	check("held over: the recipe stays in its own wave", _per_wave(with.orders, sizes) == [0, 1, 0],
			str(_ids(with.orders)))
	check("held over: the other orders don't change", _same_but_recipes(with.orders, without.orders),
			"%s vs %s" % [_ids(with.orders), _ids(without.orders)])
	check("held over: the same homes", with.homes == without.homes, "%s vs %s" % [with.homes, without.homes])


## Plays waves of 2, 3 and 2 at two homes, sending customers off once all the
## waves are due. Returns the orders and homes in the order they came out.
func _play(counts: Array) -> Dictionary:
	var w := make_world()
	for i in 2:
		var each := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		each.name = "Home%d" % i
		each.position = Vector3(i * 12.0, 0, 0)
		w.add_child(each)
	var spawner := _spawner(PackedInt32Array([2, 3, 2]), PackedInt32Array(counts), SEED)
	spawner.wave_times = PackedFloat32Array([0.0, 0.1, 0.2])
	var orders: Array[DeliveryItem] = []
	var homes: Array[String] = []
	spawner.customer_spawned.connect(func(customer: Character, at: Home) -> void:
		orders.append(customer.wanted_item)
		homes.append(String(at.name)))
	w.add_child(spawner)
	await wait_seconds(0.3)
	var held := spawner.held_over()
	for i in 60:
		for customer in spawner.waiting_customers():
			customer.queue_free()
		await wait_frames(1)
	w.queue_free()
	await wait_frames(2)
	return {orders = orders, homes = homes, held = held}


func _run_passes_them_on() -> void:
	RunState.reset()
	# Friday: Monday has no recipes.
	RunState.start_new_run(SEED)
	RunState.day_index = COUNTS[0].size() - 1
	var w := Node.new()
	root.add_child(w)
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	w.add_child(spawner)
	var board_run := Run.new()
	board_run.plan = load(WEEKS[0])
	board_run.spawner = spawner
	w.add_child(board_run)
	await wait_frames(1)
	check("Run gives the spawner the day's counts", Array(spawner.recipe_counts) == COUNTS[0][-1],
			str(spawner.recipe_counts))
	w.queue_free()
	RunState.reset()
	await wait_frames(1)


func _pay() -> void:
	_build_world()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))

	# A lone fishbowl for a tank customer: refused by hand and on the lawn.
	var customer := await _new_customer(tank)
	await _hold_beside(customer, _single(bowl))
	check("a lone fishbowl isn't handed over", results.is_empty() and customer.wants_package()
			and elf.is_carrying(), str(results))
	await _throw_at(customer, _single(bowl))
	_check_paid("a lone fishbowl thrown at them", "wrong_item", 0)
	check("they still want their tank", customer.wants_package())

	await _hold_beside(customer, _tank_package())
	_check_paid("a tank handed over", "handed_over", SPEC_HANDED)
	check("and they have it", customer.has_package)

	customer = await _new_customer(tank)
	await _throw_at(customer, _tank_package())
	_check_paid("a tank thrown", "lawn", SPEC_THROWN)

	# Beside them, not at them: it lands on the lawn.
	customer = await _new_customer(tank)
	await _throw_to(home.global_position + Vector3(-1.3, 0, 1.4), _tank_package())
	_check_paid("a tank on the lawn", "lawn", SPEC_THROWN)

	customer = await _new_customer(tank)
	customer.catches_throws = true
	await _throw_at(customer, _tank_package())
	_check_paid("a tank caught", "doorstep", SPEC_THROWN)

	customer = await _new_customer(tank)
	_reset(_tank_package())
	_place(home.get_mailbox().global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await _hold(elf.mailbox_hold_time)
	_check_paid("a tank mailed", "mailbox", deliveries.points.mailbox + tank.pay_bonus)

	# No bonus at a customer who wants something else, and a single item pays its own.
	customer = await _new_customer(lamp)
	await _throw_at(customer, _tank_package())
	_check_paid("a tank thrown at a lamp customer", "wrong_item", 0)
	await _hold_beside(customer, _single(lamp))
	_check_paid("a lamp handed over", "handed_over", deliveries.points.handed_over + lamp.pay_bonus)


## One [param result] since _reset(), which added [param amount] to the money
## and showed it in the popup.
func _check_paid(label: String, result: String, amount: int) -> void:
	check("%s: %s" % [label, result], results == [result], str(results))
	check("%s: adds $%d" % [label, amount], deliveries.score == amount, "$%d" % deliveries.score)
	var text := "+$%d" % amount if amount > 0 else ""
	var shown := ""
	for child in deliveries.get_children():
		if child is Label3D and not child.is_queued_for_deletion():
			shown = (child as Label3D).text
	check("%s: pops \"%s\"" % [label, text], shown == text and deliveries.last_popup_text == text,
			"\"%s\", \"%s\"" % [shown, deliveries.last_popup_text])


## A day's orders in turn, from a spawner that has only its waves.
func _orders(sizes: PackedInt32Array, counts: PackedInt32Array, with_seed: int) -> Array[DeliveryItem]:
	var spawner := _spawner(sizes, counts, with_seed)
	spawner.set_seed(with_seed)
	# As if everyone had been held over: the whole day is shown ahead.
	spawner._held = spawner.day_customers()
	var orders := spawner.upcoming_orders()
	spawner.free()
	return orders


func _spawner(sizes: PackedInt32Array, counts: PackedInt32Array, with_seed: int) -> CustomerSpawner:
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = with_seed
	spawner.items = items
	for i in sizes.size():
		spawner.wave_times.append(i * 10.0)
	spawner.wave_sizes = sizes
	spawner.recipe_counts = counts
	return spawner


## How many of [param orders] are recipes in each wave of [param sizes].
func _per_wave(orders: Array, sizes: PackedInt32Array) -> Array:
	var found := []
	var first := 0
	for size in sizes:
		found.append(orders.slice(first, first + size).filter(
				func(item: DeliveryItem) -> bool: return not item.ingredients.is_empty()).size())
		first += size
	return found


## True if [param with] is [param without] with only recipes in place of some.
func _same_but_recipes(with: Array, without: Array) -> bool:
	if with.size() != without.size() or with.is_empty():
		return false
	for i in with.size():
		if with[i] != without[i] and (with[i] as DeliveryItem).ingredients.is_empty():
			return false
	return true


func _ids(orders: Array) -> Array:
	return orders.map(func(item: DeliveryItem) -> StringName: return item.id)


func _single(item: DeliveryItem) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = true
	return package


## A box of a fishbowl and a lamp, sealed.
func _tank_package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.open = true
	package.take_in(bowl)
	package.take_in(lamp)
	package.seal()
	return package


## A home facing +Z, Deliveries and an elf.
func _build_world() -> void:
	world = make_world()
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_yard = true
	home.yard_depth = 4.0
	world.add_child(home)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = add_scene(ELF_SCENE, Vector3(0, 0, 14), world) as Elf


## A new customer at the home who wants [param item], in place of the last.
func _new_customer(item: DeliveryItem) -> Character:
	if is_instance_valid(home.customer):
		home.customer.queue_free()
	for node in get_nodes_in_group(&"packages"):
		node.queue_free()
	await wait_frames(2)
	var customer := (load("res://entities/characters/character.tscn") as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	# As the spawner's: a throw drops at their feet.
	customer.catches_throws = false
	customer.wanted_item = item
	customer.transform = home.customer_spot()
	world.add_child(customer)
	home.customer = customer
	await wait_frames(2)
	return customer


## No results, money or popups, and [param package] in the elf's arms.
func _reset(package: Package) -> void:
	results.clear()
	deliveries.score = 0
	deliveries.last_popup_text = ""
	for child in deliveries.get_children():
		child.queue_free()
	if elf.is_carrying():
		elf._let_go().queue_free()
	elf._pick_up(package)


func _hold_beside(customer: Character, package: Package) -> void:
	_reset(package)
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await _hold(0.1)


## Holds Grab for [param seconds] and a little more.
func _hold(seconds: float) -> void:
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(seconds + 0.2)
	await _key(KEY_SPACE, false)
	await wait_frames(5)


func _throw_at(customer: Character, package: Package) -> void:
	await _throw_to(customer.global_position, package)


## Throws [param package] from out along +Z so it comes down at [param at].
func _throw_to(at: Vector3, package: Package) -> void:
	_reset(package)
	_place(at + Vector3(0, 0, elf.free_throw_distance), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
	await until(func() -> bool: return not results.is_empty(), 3.0)
	await wait_frames(2)


func _place(at: Vector3, facing: Vector3) -> void:
	at.y = 0.0
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = atan2(-facing.x, -facing.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
