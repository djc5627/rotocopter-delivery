extends GameTest
## A household's one timer (Household, CustomerSpawner): it starts when the last of them has
## landed, everyone has the same share of it, and a recipe makes it longer once, also after
## it's served. Serving one gives the others served_time_back, never past full, also on the
## very last frame. At zero everyone unserved goes in together, each counted, and the door
## slams once. A package on its way to one of them holds them all. One who's knocked down
## follows once up, whatever is on its way, or is served first. A day that ends on the first
## loss counts them all, but no other home's. Only the first still waiting nags. Builds its
## own scene: homes in a row and a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const TANK := "res://data/items/glowing_tank.tres"
const PATIENCE := 30.0
const RECIPE_PATIENCE := 8.0
## Slack on timings, in seconds.
const SLACK := 0.1

var world: Node3D
var spawner: CustomerSpawner
var home: Home
var household: Household
var people: Array[Character] = []
## Everyone customer_gave_up was emitted for, and missed at the first of them.
var lost: Array[Character] = []
var missed_at_first := 0
## For each of people, how often they nagged.
var nags: Array[int] = []


func run() -> void:
	await _test_one_share()
	await _test_time_back()
	await _test_recipe()
	await _test_zero()
	await _test_last_frame()
	await _test_held()
	await _test_knocked_down()
	await _test_knocked_down_then_served()
	await _test_ends_the_day()
	await _test_nags()
	await _test_nag_stagger()
	world.free()


func _test_one_share() -> void:
	await _start([LAMP, FISHBOWL, LAMP])
	people[2].come_out_time = 2.0
	await until(func() -> bool: return not people[0].is_coming_out(), 3.0)
	await wait_seconds(0.5)
	check("the first landing doesn't start it", people[2].is_coming_out() and household.waited == 0.0
			and people[0].patience_share == 1.0, "%.2f s" % household.waited)
	await until(household.is_landed, 3.0)
	await wait_seconds(1.0)
	check("the last one does", absf(household.waited - 1.0) < SLACK, "%.2f s" % household.waited)
	_leave_seconds(PATIENCE * 0.4)
	await wait_frames(2)
	check("they all have the same share left", people.all(func(c: Character) -> bool:
			return c.has_patience and absf(c.patience_share - 0.4) < 0.01 \
					and spawner.patience_share(c) == c.patience_share), "%.3f" % people[0].patience_share)


func _test_time_back() -> void:
	await _start([LAMP, LAMP, LAMP])
	await _land()
	_leave_seconds(5.0)
	_serve(people[1])
	await wait_frames(2)
	check("serving one gives time back", absf(_seconds_left() - 5.0 - spawner.served_time_back) < SLACK
			and spawner.served_time_back > 1.0, "%.2f s left" % _seconds_left())
	_leave_seconds(PATIENCE - 1.0)
	_serve(people[0])
	await wait_frames(2)
	check("never past full", _seconds_left() <= PATIENCE and _seconds_left() > PATIENCE - SLACK,
			"%.2f s left" % _seconds_left())
	_leave_seconds(5.0)
	_serve(people[2])
	await wait_frames(2)
	check("serving the last gives none", absf(_seconds_left() - 5.0) < SLACK, "%.2f s left" % _seconds_left())

	await _start([LAMP, LAMP])
	await _land()
	_leave_seconds(5.0)
	spawner.lose_customer(home)
	await wait_frames(2)
	check("nor does losing one", absf(_seconds_left() - 5.0) < SLACK, "%.2f s left" % _seconds_left())


func _test_recipe() -> void:
	await _start([TANK, LAMP, TANK])
	check("two recipes add their time once", household.patience == PATIENCE + RECIPE_PATIENCE,
			"%.1f s" % household.patience)
	await _land()
	_serve(people[0])
	_serve(people[2])
	await wait_frames(2)
	check("and it still counts once they're served", household.patience == PATIENCE + RECIPE_PATIENCE
			and household.waiting().size() == 1, "%.1f s" % household.patience)
	await _start([LAMP, LAMP])
	check("without one, it's the plain time", household.patience == PATIENCE, "%.1f s" % household.patience)


func _test_zero() -> void:
	await _start([LAMP, LAMP, LAMP])
	await _land()
	_serve(people[0])
	await wait_frames(2)
	_leave_seconds(0.5)
	await wait_seconds(0.5 - SLACK)
	check("before zero they wait", household.waiting().size() == 2 and spawner.missed == 0)
	await until(func() -> bool: return spawner.missed > 0, 1.0)
	check("at zero both go in, in the same frame", people[1].is_going_home() and people[2].is_going_home()
			and not people[0].is_going_home())
	check("only the two count", spawner.missed == 2 and lost == ([people[1], people[2]] as Array[Character]),
			"%d missed" % spawner.missed)
	check("the door slams once", await _count_slams(2.0) == 1)
	check("and they're in", not is_instance_valid(people[1]) and not is_instance_valid(people[2]))


## Served after the spawner's last look before zero.
func _test_last_frame() -> void:
	await _start([LAMP, LAMP])
	await _land()
	household.waited = household.patience - 0.001
	_serve(people[0])
	await wait_seconds(1.0)
	check("served on the last frame: the other stays", spawner.missed == 0 and people[1].wants_package()
			and _seconds_left() > spawner.served_time_back - 1.0 - SLACK, "%.2f s left" % _seconds_left())


func _test_held() -> void:
	await _start([LAMP, FISHBOWL, LAMP])
	await _land()
	_leave_seconds(0.5)
	var package := _throw_up(FISHBOWL)
	await wait_seconds(0.5 + spawner.door_hold_max - SLACK)
	check("a package in the air for one holds them all", package.is_flying() and spawner.missed == 0
			and household.is_over() and household.waiting().size() == 3, "%d missed" % spawner.missed)
	_serve(people[1])
	await wait_frames(2)
	check("served then: the others get all their time back",
			absf(_seconds_left() - spawner.served_time_back) < SLACK, "%.2f s left" % _seconds_left())

	await _start([LAMP, FISHBOWL, LAMP])
	await _land()
	_leave_seconds(0.5)
	package = _throw_up(FISHBOWL)
	await wait_seconds(0.5 + spawner.door_hold_max + SLACK)
	check("but only for door_hold_max, counted from zero", package.is_flying() and spawner.missed == 3,
			"%d missed" % spawner.missed)


func _test_knocked_down() -> void:
	await _start([LAMP, FISHBOWL, LAMP])
	await _land()
	_knock_down(people[1], 3.0)
	# So a package could still hold them once they're up.
	spawner.door_hold_max = 60.0
	_leave_seconds(0.2)
	await wait_seconds(0.2 + SLACK)
	check("one down: the others go in", people[0].is_going_home() and people[2].is_going_home()
			and spawner.missed == 2 and people[1].wants_package())
	var package := _throw_up(FISHBOWL)
	check("setup: the door slams behind them", await _count_slams(2.0) == 1)
	check("setup: they're in, and the other still down", not is_instance_valid(people[0])
			and people[1].state == Character.State.DOWN)
	check("the home isn't free yet", not spawner._free_homes().has(home))
	var slams := [0]
	var went := await _until_slamming(func() -> bool: return spawner.missed == 3, 15.0, slams)
	check("they follow once up, whatever's on its way", went and package.is_flying()
			and people[1].is_going_home() and lost.size() == 3, "%d missed" % spawner.missed)
	await _until_slamming(func() -> bool: return not is_instance_valid(people[1]), 3.0, slams)
	await _until_slamming(func() -> bool: return false, 0.5, slams)
	check("through an open door that doesn't slam again", slams[0] == 0 and not is_instance_valid(people[1]))
	await wait_frames(3)
	check("then the home is free", spawner._free_homes().has(home))


func _test_knocked_down_then_served() -> void:
	await _start([LAMP, LAMP])
	await _land()
	_knock_down(people[1], 3.0)
	_leave_seconds(0.2)
	await wait_seconds(1.0)
	check("setup: one's gone in, one's down", spawner.missed == 1 and people[1].state == Character.State.DOWN)
	# As when it lands beside them.
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	world.add_child(package)
	package.global_position = people[1].global_position
	people[1].claim(package)
	await wait_seconds(5.0)
	check("served first: not missed", spawner.missed == 1 and lost.size() == 1, "%d missed" % spawner.missed)


## The first loss ends the day, with one of them down and another home's time up too.
func _test_ends_the_day() -> void:
	await _start([LAMP, LAMP, LAMP])
	spawner.customer_gave_up.connect(func(_c: Character, _h: Home) -> void: spawner.stop())
	var neighbours := spawner.put_out_household(spawner.get_homes()[1], [_item(LAMP), _item(LAMP)])
	await until(neighbours.is_landed, 3.0)
	_knock_down(people[2], 1.0)
	_leave_seconds(0.2)
	neighbours.waited = household.waited
	await wait_seconds(0.2 + SLACK)
	check("the first loss ends the day: both on their feet count", spawner.is_stopped() and spawner.missed == 2
			and lost.size() == 2, "%d missed" % spawner.missed)
	check("and did already when it ended", missed_at_first == 2, "%d" % missed_at_first)
	await until(func() -> bool: return spawner.missed == 3, 15.0)
	await wait_seconds(1.0)
	check("the one who was down follows and counts, and no neighbour does", spawner.missed == 3
			and lost.size() == 3 and neighbours.waiting().size() == 2, "%d missed" % spawner.missed)


func _test_nags() -> void:
	await _start([LAMP, LAMP, LAMP], 0.0)
	await _land()
	var first := people[0].nag
	await wait_seconds(first.first_wait + first.stagger * 3.0 + 0.5)
	check("only the first nags", nags == ([1, 0, 0] as Array[int]), str(nags))
	first._left = 0.0
	await wait_frames(3)
	_serve(people[0])
	await wait_seconds(1.0)
	check("the next doesn't at once", nags == ([2, 0, 0] as Array[int]), str(nags))
	await wait_seconds(first.first_wait + SLACK)
	check("but then takes over", nags == ([2, 1, 0] as Array[int]), str(nags))

	await _start([LAMP, LAMP], 1000.0)
	await _land()
	# Until they have straightened up: they don't nag before.
	await wait_seconds(0.5)
	household.waited = household.patience * 0.8
	# Would be due at once by the usual spreading out: a whole number of cross intervals.
	people[1].nag._left = people[1].nag.interval_cross * 3.0
	spawner.served_time_back = 0.0
	await wait_frames(3)
	_serve(people[0])
	var before := nags[1]
	await wait_seconds(people[1].nag.interval_cross - SLACK)
	check("cross: not at once either", before == 0 and nags[1] == 0, str(nags))
	await wait_seconds(SLACK * 2.0)
	check("cross: but an interval later", nags[1] == 1, str(nags))


func _test_nag_stagger() -> void:
	await _start([LAMP, LAMP, LAMP], 0.0)
	var other := spawner.put_out_household(spawner.get_homes()[1], [_item(LAMP), _item(LAMP)])
	var nag := other.customers[0].nag
	check("the next home's nags start one stagger later, not three",
			absf(nag.time_left() - nag.first_wait - nag.stagger) < 0.01
			and people[0].nag.time_left() <= nag.first_wait, "%.2f s" % nag.time_left())
	check("the same for everyone at a home", other.customers[1].nag.time_left() == nag.time_left()
			and people[2].nag.time_left() == people[0].nag.time_left())
	await _land()
	await until(other.is_landed, 3.0)
	spawner.frantic = true
	var naggers: Array[CustomerNag] = [people[0].nag, nag]
	check("frantic: everyone is, and the two who nag are apart", people[2].nag.frantic and nag.frantic
			and absf(naggers[0].time_left() - naggers[1].time_left()) > nag.stagger - SLACK,
			"%.2f and %.2f s" % [naggers[0].time_left(), naggers[1].time_left()])


## A fresh world with two homes, and a household that wants [param orders] just out of the
## first.
func _start(orders: Array[String], patience := PATIENCE) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	lost.clear()
	missed_at_first = 0
	for i in 2:
		var made := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		made.style = Home.Style.MUSHROOM
		made.has_mailbox = false
		made.has_yard = false
		# Clear of the house, which would push them off their places.
		made.customer_distance = 1.0
		made.position = Vector3(i * 20.0, 0, 0)
		world.add_child(made)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.waiting_count = 0
	spawner.patience = patience
	spawner.recipe_patience = RECIPE_PATIENCE
	spawner.items = [_item(LAMP), _item(FISHBOWL)]
	world.add_child(spawner)
	spawner.customer_gave_up.connect(func(c: Character, _h: Home) -> void:
		if lost.is_empty():
			missed_at_first = spawner.missed
		lost.append(c))
	await wait_frames(3)
	spawner.start()
	home = spawner.get_homes()[0]
	var wanted: Array[DeliveryItem] = []
	for path in orders:
		wanted.append(_item(path))
	household = spawner.put_out_household(home, wanted)
	people = household.customers.duplicate()
	nags.clear()
	for i in people.size():
		nags.append(0)
		people[i].nag.nagged.connect(func() -> void: nags[i] += 1)


func _land() -> void:
	await until(household.is_landed, 3.0)


func _seconds_left() -> float:
	return household.patience - household.waited


func _leave_seconds(seconds: float) -> void:
	household.waited = household.patience - seconds


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)


## Knocks [param customer] down for [param seconds].
func _knock_down(customer: Character, seconds: float) -> void:
	customer.min_down_time = seconds
	customer.max_down_time = seconds
	customer.bonk(null, customer.global_position + Vector3.UP, Vector3(0, 0, 4))


## How often the door slams in the next [param seconds].
func _count_slams(seconds: float) -> int:
	var slams := [0]
	await _until_slamming(func() -> bool: return false, seconds, slams)
	return slams[0]


## until(), adding each time the home's door slams meanwhile to [param slams][0].
func _until_slamming(condition: Callable, timeout: float, slams: Array) -> bool:
	var squashed := home.squash_amount() < 1.0
	for i in ceili(timeout * FPS):
		if condition.call():
			return true
		await physics_frame
		var now := home.squash_amount() < 1.0
		if now and not squashed:
			slams[0] += 1
		squashed = now
	return condition.call()


func _item(path: String) -> DeliveryItem:
	return load(path) as DeliveryItem


## Throws the item at [param path], sealed, straight up far away: in the air until long
## after the test is done with it.
func _throw_up(path: String) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.max_flight_time = 60.0
	package.item = _item(path)
	package.packed = true
	world.add_child(package)
	package.launch(Vector3(30, 1, 10), Vector3.UP * 200.0)
	return package
