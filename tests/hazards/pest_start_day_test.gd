extends GameTest
## PestSpawner.start_day() puts the day's pests out at once: max_for_day() of
## them that same frame, with no customer heard, each already PATROLLING
## (not ENTERING), fully up and visible, standing on a point of its route
## (not at an edge), spread over the routes by the fewest rule, two on one
## beat at different points. A customer after it changes nothing. When one
## leave()s, a replacement comes spawn_interval later, ENTERING from the edge
## nearest its route's first point. clear() then start_day() fills up again.
## Builds its own small world: a floor, a bare CustomerSpawner and the spawner
## with two two-point routes and four edges, away from the origin (routes and
## edges are world space).

const SPAWNER_AT := Vector3(40, 0, 40)
const ROUTES := [
	[Vector3(-6, 0, -2), Vector3(-2, 0, -2)],
	[Vector3(6, 0, 2), Vector3(2, 0, 2)],
]
const EDGES := [Vector3(-12, 0, -2), Vector3(12, 0, -2), Vector3(-12, 0, 8), Vector3(12, 0, 8)]
## The day picked, and the test's own max_by_day, which needs 2 or more per route
## on that day.
const DAY := 4
const MAX_BY_DAY := [1, 1, 1, 1, 4]

var world: Node3D
var spawner: PestSpawner
var customers: CustomerSpawner


func run() -> void:
	await _build_world()
	var came: Array[Pest] = []
	spawner.pest_came.connect(func(p: Pest) -> void: came.append(p))
	var most := spawner.max_for_day()
	check("the day allows 2+ pests per route", most >= 2 * ROUTES.size(), "%d" % most)
	await wait_seconds(0.5)
	check("none before start_day()", spawner.pests().is_empty(), "%d pests" % spawner.pests().size())

	spawner.start_day()
	var pests := spawner.pests()
	check("start_day(): max_for_day() pests out that same frame", pests.size() == most
			and came.size() == most, "%d pests, %d came, max %d" % [pests.size(), came.size(), most])
	_check_on_route(pests, "that same frame")
	var per_route := [0, 0]
	var points := {}
	for pest in pests:
		var route := spawner.route_of(pest)
		if route >= 0:
			per_route[route] += 1
			var point := _point_index(route, pest.global_position)
			points["%d/%d" % [route, point]] = int(points.get("%d/%d" % [route, point], 0)) + 1
	check("spread over the routes (fewest first)", absi(per_route[0] - per_route[1]) <= 1, str(per_route))
	check("no two pests on the same point of a route", points.values().all(func(n: int) -> bool: return n == 1),
			str(points))

	await wait_frames(2)
	_check_on_route(spawner.pests(), "two frames on")
	# A customer after start_day() doesn't restart the countdown: if it did,
	# the replacement below would come first_delay (shorter than
	# spawn_interval here) after the leave, and fail its timing check.
	customers.customer_spawned.emit(null, null)
	check("first_delay is shorter than spawn_interval here", spawner.first_delay < spawner.spawn_interval,
			"%.1f / %.1f" % [spawner.first_delay, spawner.spawn_interval])

	# One leaves: a replacement comes spawn_interval later, from an edge.
	var leaver: Pest = pests[0]
	leaver.leave()
	await wait_seconds(spawner.spawn_interval - 0.1)
	check("no replacement before spawn_interval", came.size() == most, "%d came" % came.size())
	await wait_seconds(0.2)
	check("a replacement just after spawn_interval", came.size() == most + 1 and _active() == most,
			"%d came, %d active" % [came.size(), _active()])
	if came.size() > most:
		var fresh := came[most]
		var route := spawner.route_of(fresh)
		var edge := _nearest(PackedVector3Array(EDGES), ROUTES[maxi(route, 0)][0])
		var at := fresh.global_position
		check("it comes in from the edge nearest its route's first point (ENTERING)",
				route >= 0 and fresh.state() == Pest.State.ENTERING and Vector2(at.x - edge.x, at.z - edge.z).length() < 0.5,
				"route %d, state %d, at %s, edge %s" % [route, fresh.state(), at, edge])

	# clear(), then a new day fills up again.
	spawner.clear()
	await wait_frames(1)
	check("clear() sends them all off", _active() == 0, "%d active" % _active())
	spawner.start_day()
	check("the next start_day() fills up again, on the routes", _active() == most,
			"%d active" % _active())
	_check_on_route(_active_pests(), "after clear()")
	world.queue_free()


## Every pest in [param pests] PATROLLING, started, visible, fully up, on a
## point of its own route and not at an edge.
func _check_on_route(pests: Array[Pest], when: String) -> void:
	var bad := []
	for pest in pests:
		var route := spawner.route_of(pest)
		var at := pest.global_position
		var off := INF if route < 0 else _flat(at - ROUTES[route][_point_index(route, at)]).length()
		var edge := _flat(at - _nearest(PackedVector3Array(EDGES), at)).length()
		var visual := pest.get_node("Visual") as Node3D
		if pest.state() != Pest.State.PATROLLING or not pest.visible or off > 0.3 or edge < 2.0 \
				or visual.position.y < -0.05:
			bad.append("state %d, route %d, %.2f m off a point, %.1f m from an edge, sunk %.2f"
					% [pest.state(), route, off, edge, -visual.position.y])
	check("%s: each patrols from a point of its route, up and not at an edge" % when,
			not pests.is_empty() and bad.is_empty(), str(bad))


## The index of [param route]'s point nearest [param at] (flat).
func _point_index(route: int, at: Vector3) -> int:
	var best := 0
	for i in ROUTES[route].size():
		if _flat(at - ROUTES[route][i]).length() < _flat(at - ROUTES[route][best]).length():
			best = i
	return best


static func _nearest(points: PackedVector3Array, to: Vector3) -> Vector3:
	var best := points[0]
	for point in points:
		if _flat(point - to).length() < _flat(best - to).length():
			best = point
	return best


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The spawner's pests not leaving.
func _active_pests() -> Array[Pest]:
	var result: Array[Pest] = []
	for pest in spawner.pests():
		if pest.state() != Pest.State.LEAVING:
			result.append(pest)
	return result


func _active() -> int:
	return _active_pests().size()


func _build_world() -> void:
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
	spawner = PestSpawner.new()
	spawner.spawn_seed = 4321
	spawner.first_delay = 0.5
	spawner.spawn_interval = 1.0
	spawner.max_by_day = PackedInt32Array(MAX_BY_DAY)
	spawner.customer_spawner = customers
	spawner.position = SPAWNER_AT
	for route: Array in ROUTES:
		spawner.routes.append(PackedVector3Array(route))
	spawner.edges = PackedVector3Array(EDGES)
	world.add_child(spawner)
	spawner.set_day(DAY)
