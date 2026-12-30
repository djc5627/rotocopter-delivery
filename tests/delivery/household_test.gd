extends GameTest
## A household (Household, CustomerSpawner.put_out_household): three people come out of one
## home, stand Home.customer_spacing apart in the order of their orders, all facing out, and
## the others keep their places when one goes. The home is free only once the last of them is
## gone, whoever goes first. Home.customer is the first still waiting, and Home.of_customer()
## finds the home of each, wherever they are. Each one served or lost counts once, also two in
## the same frame. A wave still puts out one person for each home. Builds its own scene: two
## homes, turned, and a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEMS: Array[String] = ["res://data/items/fishbowl.tres", "res://data/items/lamp.tres"]
const TURN := 35.0

var world: Node3D
var spawner: CustomerSpawner
var home: Home
var household: Household
## Those who came out, in order.
var people: Array[Character] = []
## Everyone customer_spawned, customer_served and customer_gave_up were emitted for.
var spawned: Array[Character] = []
var served: Array[Character] = []
var lost: Array[Character] = []


func run() -> void:
	await _test_places()
	await _test_first_waiting()
	await _test_home_free()
	await _test_counts()
	await _test_waves()
	world.free()


func _test_places() -> void:
	await _start()
	check("three come out, each with their own order", people.size() == 3
			and people[0].wanted_item == _item(0) and people[1].wanted_item == _item(1)
			and people[2].wanted_item == _item(0))
	check("each is said to have come out, and counts", spawned == people and spawner.spawned_count == 3
			and spawner.waiting_customers() == people and spawner.customers_left() == 3)
	check("they share one household", people.all(func(c: Character) -> bool: return c.household == household)
			and household.home == home and household.waiting() == people)
	check("they look different", people[0].look != people[1].look and people[1].look != people[2].look)
	await until(household.is_landed, 3.0)
	await wait_seconds(0.5)
	var across := home.global_basis.x.normalized()
	var out := home.global_basis.z.normalized()
	var middle := home.customer_spot().origin
	for i in people.size():
		var away := flat(people[i].global_position - middle)
		check("person %d stands in their place" % i,
				absf(away.dot(across) - (i - 1) * home.customer_spacing) < 0.05 and absf(away.dot(out)) < 0.05,
				"%.2f across, %.2f out" % [away.dot(across), away.dot(out)])
		check("person %d faces out" % i, (-people[i].global_basis.z).dot(out) > 0.99)
	check("setup: they're apart", home.customer_spacing > 0.5, "%.2f" % home.customer_spacing)
	check("two stand either side of the spot", _across(home.customer_spot(0, 2)) < 0.0
			and is_equal_approx(_across(home.customer_spot(0, 2)), -_across(home.customer_spot(1, 2)))
			and is_equal_approx(_across(home.customer_spot(1, 2)), home.customer_spacing * 0.5))

	var first := people[0].global_position
	var last := people[2].global_position
	_serve(people[1])
	await wait_seconds(1.0)
	check("the others keep their places when one goes", people[0].global_position.distance_to(first) < 0.02
			and people[2].global_position.distance_to(last) < 0.02)
	check("and still wait", household.waiting() == ([people[0], people[2]] as Array[Character]))


func _test_first_waiting() -> void:
	await _start()
	check("the first is the home's customer", home.customer == people[0] and home.customers == people)
	# Out of reach of the customer spot, which would find the home for them too.
	for i in people.size():
		people[i].global_position += home.global_basis.z * (6.0 + 3.0 * i)
	check("the home of each is found", people.all(func(c: Character) -> bool: return Home.of_customer(c) == home))
	_serve(people[0])
	check("the next is, as soon as they're served", home.customer == people[1])
	await wait_frames(2)
	check("and after", home.customer == people[1] and not home.customers.has(people[0]))
	people[1].queue_free()
	await wait_frames(2)
	check("then the last, when one is freed", home.customer == people[2] and home.customers.size() == 1)
	_serve(people[2])
	await wait_frames(2)
	check("then nobody", home.customer == null and home.customers.is_empty())

	home.customers = [people[2]]
	check("with none waiting, it's the first there", home.customer == people[2])
	home.customer = null
	check("setting it replaces them all", home.customers.is_empty())


## The first to go is the last to be gone.
func _test_home_free() -> void:
	await _start()
	check("setup: the other home is free", _free() and not spawner._free_homes().has(home))
	_serve(people[0])
	await wait_frames(2)
	check("one served: taken", not spawner._free_homes().has(home))
	people[1].queue_free()
	people[2].queue_free()
	await wait_frames(3)
	check("nobody waits, but one still floats off: taken", is_instance_valid(people[0])
			and spawner.waiting_customers().is_empty() and not spawner._free_homes().has(home))
	people[0].queue_free()
	await wait_frames(3)
	check("the last is gone: free", spawner._free_homes().has(home))

	# Two floating off, and one of them gone first.
	await _start()
	for person in people:
		_serve(person)
	await wait_frames(2)
	people[2].queue_free()
	await wait_frames(3)
	check("all served, one gone: taken", not spawner._free_homes().has(home))
	people[0].queue_free()
	people[1].queue_free()
	await wait_frames(3)
	check("all gone: free", spawner._free_homes().has(home))


func _test_counts() -> void:
	await _start()
	_serve(people[0])
	_serve(people[1])
	await wait_frames(5)
	check("two served in one frame count once each", served == ([people[0], people[1]] as Array[Character]),
			"%d" % served.size())
	check("one is left", spawner.customers_left() == 1 and spawner.missed == 0)
	_serve(people[2])
	await wait_frames(5)
	check("the third counts once", served == people and spawner.customers_left() == 0, "%d" % served.size())

	await _start()
	check("losing one at the home", spawner.lose_customer(home))
	await wait_frames(5)
	check("loses the first, once, and only them", lost == ([people[0]] as Array[Character]) and spawner.missed == 1
			and home.customer == people[1] and spawner.waiting_customers().size() == 2)


func _test_waves() -> void:
	await _start([2])
	check("a wave of two takes two homes", spawner.spawned_count == 2 and spawner._free_homes().is_empty()
			and spawner.get_homes().all(func(h: Home) -> bool: return h.customers.size() == 1))
	check("each alone in their household", spawner.waiting_customers().all(func(c: Character) -> bool:
			return c.household.customers == ([c] as Array[Character])))


## A fresh world with three people just come out of its first home, or with [param wave],
## a wave instead.
func _start(wave: Array[int] = []) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	people.clear()
	spawned.clear()
	served.clear()
	lost.clear()
	for i in 2:
		var made := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		made.has_mailbox = false
		made.has_yard = false
		# Clear of the house, which would push them off their places.
		made.customer_distance = 1.0
		made.position = Vector3(i * 20.0, 0, 0)
		made.rotation.y = deg_to_rad(TURN)
		world.add_child(made)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.waiting_count = 0
	spawner.items = [_item(0), _item(1)]
	if not wave.is_empty():
		spawner.wave_times = PackedFloat32Array([0.0])
		spawner.wave_sizes = PackedInt32Array(wave)
	world.add_child(spawner)
	spawner.customer_spawned.connect(func(c: Character, _h: Home) -> void: spawned.append(c))
	spawner.customer_served.connect(func(c: Character, _h: Home) -> void: served.append(c))
	spawner.customer_gave_up.connect(func(c: Character, _h: Home) -> void: lost.append(c))
	await wait_frames(3)
	spawner.start()
	if not wave.is_empty():
		return
	home = spawner.get_homes()[0]
	household = spawner.put_out_household(home, [_item(0), _item(1), _item(0)])
	people = household.customers.duplicate()
	await wait_frames(2)


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)


func _item(i: int) -> DeliveryItem:
	return load(ITEMS[i]) as DeliveryItem


func _free() -> bool:
	return spawner._free_homes().size() == 1


## How far along the home's front [param spot] is from its middle.
func _across(spot: Transform3D) -> float:
	return (home.global_transform.affine_inverse() * spot.origin).x
