extends GameTest
## The pest spawner waits for the day's first customer (its CustomerSpawner's
## customer_spawned): none come before it, the first comes first_delay after
## it, then one more every spawn_interval up to max_by_day for the day, never
## more. Each new pest takes the route with the fewest pests on it, and comes
## out at the edge nearest that route's first point (routes and edges are in
## world space, so the spawner sits away from the origin to show they aren't
## moved with it). clear() sends every pest off (LEAVING, then gone) and waits
## for a new first customer. Each part builds its own small world: a floor, a
## bare CustomerSpawner (no homes; its signal is emitted by hand) and the
## spawner with two square routes and four edges.

const SPAWNER_AT := Vector3(40, 0, 40)
const ROUTES := [
	[Vector3(-6, 0, -2), Vector3(-2, 0, -2), Vector3(-2, 0, 2), Vector3(-6, 0, 2)],
	[Vector3(6, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(6, 0, 2)],
]
const EDGES := [Vector3(-12, 0, -2), Vector3(12, 0, -2), Vector3(-12, 0, 8), Vector3(12, 0, 8)]

var world: Node3D
var spawner: PestSpawner
var customers: CustomerSpawner


func run() -> void:
	await _first()
	await _day_maximum()
	await _clear()


func _first() -> void:
	await _build_world()
	_add_spawner(0)
	# Room for a second one, soon.
	spawner.max_by_day = PackedInt32Array([2])
	spawner.spawn_interval = 1.0
	var came := []
	spawner.pest_came.connect(func(p: Pest) -> void: came.append([p, p.global_position]))
	await wait_seconds(spawner.first_delay + 2.0 * spawner.spawn_interval)
	check("none before a customer", _count() == 0, "%d pests" % _count())
	customers.customer_spawned.emit(null, null)
	await wait_seconds(spawner.first_delay - 0.1)
	check("none just before first_delay after the first customer", _count() == 0, "%d pests" % _count())
	await wait_seconds(0.2)
	check("one just after first_delay", _count() == 1 and came.size() == 1, "%d pests" % _count())
	if came.is_empty():
		return
	var pest: Pest = came[0][0]
	var at: Vector3 = came[0][1]
	check("a child of the spawner", pest.get_parent() == spawner)
	var route := spawner.route_of(pest)
	check("it has one of the routes", route >= 0 and route < ROUTES.size(), "route %d" % route)
	if route < 0:
		return
	var nearest := _nearest_edge(ROUTES[route][0])
	check("it comes out at the edge nearest its route's first point (world space)",
			Vector2(at.x - nearest.x, at.z - nearest.z).length() < 0.01, "at %s, wanted %s" % [at, nearest])
	# A second customer doesn't restart the countdown.
	customers.customer_spawned.emit(null, null)
	await wait_seconds(spawner.spawn_interval - 0.1)
	check("the next waits spawn_interval", _count() == 1, "%d pests" % _count())
	await wait_seconds(0.2)
	check("the second comes spawn_interval after the first", _count() == 2, "%d pests" % _count())


func _day_maximum() -> void:
	await _build_world()
	_add_spawner(4)
	spawner.first_delay = 0.5
	spawner.spawn_interval = 0.5
	var most_wanted := spawner.max_for_day()
	check("day index 4 allows max_by_day[4]", most_wanted == spawner.max_by_day[4] and most_wanted > 1,
			"%d" % most_wanted)
	customers.customer_spawned.emit(null, null)
	var most := 0
	for i in 60 * FPS:
		most = maxi(most, _count())
		await wait_frames(1)
	check("the count reaches the day's maximum and never goes past it over 60 s", most == most_wanted
			and _count() == most_wanted, "at most %d, now %d, max %d" % [most, _count(), most_wanted])
	var per_route := [0, 0]
	for pest in spawner.pests():
		per_route[spawner.route_of(pest)] += 1
	check("spread evenly over the routes (fewest first)", absi(per_route[0] - per_route[1]) <= 1,
			"%s" % [per_route])
	spawner.set_day(99)
	check("past the end, the last value applies",
			spawner.max_for_day() == spawner.max_by_day[spawner.max_by_day.size() - 1],
			"%d" % spawner.max_for_day())


func _clear() -> void:
	await _build_world()
	_add_spawner(2)
	spawner.first_delay = 0.5
	spawner.spawn_interval = 0.5
	customers.customer_spawned.emit(null, null)
	await wait_seconds(0.5 + 0.5 * spawner.max_for_day() + 0.5)
	var out := spawner.pests()
	check("pests are out before clear()", out.size() == spawner.max_for_day(), "%d" % out.size())
	spawner.clear()
	await wait_frames(1)
	check("clear(): every pest is LEAVING", out.all(func(p: Pest) -> bool:
			return is_instance_valid(p) and p.state() == Pest.State.LEAVING),
			"%s" % [out.map(func(p: Pest) -> String: return str(p.state()) if is_instance_valid(p) else "freed")])
	for i in 30 * FPS:
		if spawner.pests().is_empty():
			break
		await wait_frames(1)
	check("then they're all gone", spawner.pests().is_empty() and _count() == 0, "%d left" % _count())
	await wait_seconds(spawner.first_delay + 2.0 * spawner.spawn_interval)
	check("no new pests until the next first customer", _count() == 0, "%d pests" % _count())
	customers.customer_spawned.emit(null, null)
	await wait_seconds(spawner.first_delay + 0.1)
	check("the next day's first customer starts them again", _count() == 1, "%d pests" % _count())


## Clears the last world and builds a new one with a floor and a bare
## CustomerSpawner.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	spawner = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	customers = CustomerSpawner.new()
	customers.auto_start = false
	world.add_child(customers)
	await wait_frames(3)


func _add_spawner(day: int) -> void:
	spawner = PestSpawner.new()
	spawner.spawn_seed = 4321
	spawner.customer_spawner = customers
	spawner.position = SPAWNER_AT
	for route: Array in ROUTES:
		spawner.routes.append(PackedVector3Array(route))
	spawner.edges = PackedVector3Array(EDGES)
	world.add_child(spawner)
	spawner.set_day(day)


func _nearest_edge(point: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_distance := INF
	for edge: Vector3 in EDGES:
		var distance := edge.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = edge
	return best


## Pests out now (in group "pests", not being freed).
func _count() -> int:
	return get_nodes_in_group(&"pests").filter(
			func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
