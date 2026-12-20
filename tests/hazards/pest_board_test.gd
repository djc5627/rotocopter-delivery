extends GameTest
## Pests on the real greybox board. Each layout has 2 or more pest routes, each a
## two-point beat 4 to 7 m long, every
## point on the board and every stretch of every loop (and the walk in from
## each edge to each route's first point) clear of the safe zones. Once the
## day starts and its first customer is out, a pest comes first_delay later
## and patrols; the bell sends every pest off, and switching layouts clears
## them too.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
## How far from a safe zone route points must stay (m).
const POINT_MARGIN := 0.5
## How long a beat (a two-point route) may be (m).
const BEAT_MIN := 4.0
const BEAT_MAX := 7.0

var level: Node
var loader: LayoutLoader
var spawner: PestSpawner
var day: Day


func run() -> void:
	await _load_board()
	check("the board has a PestSpawner wired to the loader, day and run", spawner != null
			and loader.pest_spawner == spawner and day.pest_spawner == spawner
			and (level.get_node("Run") as Run).pest_spawner == spawner
			and spawner.customer_spawner == level.get_node("Characters/CustomerSpawner"))
	if spawner == null:
		return
	check("no pests before the day starts", not spawner.enabled and spawner.pests().is_empty())
	# The day first, on the board as loaded. Then a fresh board for the
	# switches: switching in place (no reload) once customers are out leaves
	# the customer spawner with the old layout's homes.
	await _comes_and_goes()
	await _load_board()
	loader.reload_on_switch = false
	for i in loader.layouts.size():
		loader.switch_to(i)
		await wait_frames(3)
		_check_routes(loader.current())
	await _switch_clears()


func _load_board() -> void:
	if is_instance_valid(level):
		level.queue_free()
		await wait_frames(2)
	level = load_level(LEVEL)
	await wait_frames(3)
	loader = level.get_node("LayoutLoader") as LayoutLoader
	spawner = level.get_node("Characters/PestSpawner") as PestSpawner
	day = level.get_node("Day") as Day


func _check_routes(layout: BoardLayout) -> void:
	var name := layout.name
	var routes := spawner.routes
	check("%s: 2+ routes reach the spawner" % name, routes.size() >= 2 and routes == layout.pest_routes(),
			"%d routes" % routes.size())
	check("%s: 2+ pest edges" % name, spawner.edges.size() >= 2, "%d edges" % spawner.edges.size())
	# Each route is a beat: two points, 4 to 7 m apart, walked back and forth.
	var bad_beats := []
	for r in routes.size():
		var beat := routes[r]
		var length := Vector2(beat[1].x - beat[0].x, beat[1].z - beat[0].z).length() if beat.size() == 2 else -1.0
		if length < BEAT_MIN or length > BEAT_MAX:
			bad_beats.append("route %d: %d points, %.1f m" % [r + 1, beat.size(), length])
	check("%s: every route is a two-point beat %.0f to %.0f m long" % [name, BEAT_MIN, BEAT_MAX],
			bad_beats.is_empty(), "%s" % [bad_beats])
	var margin := (load("res://entities/hazards/pest/pest.tscn") as PackedScene)
	var probe := margin.instantiate() as Pest
	var step_margin := probe.safe_margin
	probe.free()
	var bad_points := []
	var bad_legs := []
	for r in routes.size():
		var route := routes[r]
		for k in route.size():
			var point := route[k]
			if SafeZones.contains(self, point, POINT_MARGIN) or absf(point.x) >= 11.5 or point.z <= -8.5 or point.z >= 5.7:
				bad_points.append("route %d point %d %s" % [r + 1, k + 1, point])
			var next := route[(k + 1) % route.size()]
			if _leg_crosses(point, next, step_margin):
				bad_legs.append("route %d leg %d" % [r + 1, k + 1])
		# A new pest comes out at the edge nearest the route's first point and
		# walks to the route's point nearest that edge.
		var edge := _nearest(spawner.edges, route[0])
		if _leg_crosses(edge, _nearest(route, edge), step_margin):
			bad_legs.append("its edge to route %d" % [r + 1])
	check("%s: every route point is on the board and clear of safe zones" % name, bad_points.is_empty(),
			"%s" % [bad_points])
	check("%s: no route leg crosses a safe zone" % name, bad_legs.is_empty(), "%s" % [bad_legs])


static func _nearest(points: PackedVector3Array, to: Vector3) -> Vector3:
	var best := points[0]
	for point in points:
		if point.distance_to(to) < best.distance_to(to):
			best = point
	return best


## True if the straight line [param from] to [param to] passes within
## [param margin] of a safe zone anywhere (sampled every 0.1 m).
func _leg_crosses(from: Vector3, to: Vector3, margin: float) -> bool:
	var steps := maxi(ceili(from.distance_to(to) / 0.1), 1)
	for i in steps + 1:
		if SafeZones.contains(self, from.lerp(to, float(i) / steps), margin):
			return true
	return false


func _comes_and_goes() -> void:
	day.start_now()
	check("the day's start switches the spawner on", spawner.enabled)
	# The first wave comes some way into the day: bring it out now.
	_pull_first_wave(level.get_node("Characters/CustomerSpawner") as CustomerSpawner)
	for i in 15 * FPS:
		if spawner.heard_customer():
			break
		await wait_frames(1)
	check("a customer comes out", spawner.heard_customer())
	check("no pest yet, just after the first customer", spawner.pests().is_empty(),
			"%d pests" % spawner.pests().size())
	await wait_seconds(spawner.first_delay + 1.0)
	var pests := spawner.pests()
	check("a pest within first_delay + 1 s of the first customer", pests.size() >= 1, "%d pests" % pests.size())
	if pests.is_empty():
		return
	await wait_seconds(4.0)
	var pest: Pest = pests[0]
	check("it's out and active (patrolling, chasing or the like)", is_instance_valid(pest) and pest.is_active(),
			"state %s" % (pest.state() if is_instance_valid(pest) else -1))
	day.end_day(false)
	check("the bell switches the spawner off", not spawner.enabled)
	var leaving := spawner.pests().all(func(p: Pest) -> bool: return p.state() == Pest.State.LEAVING)
	check("and sends every pest off", leaving, "%d pests" % spawner.pests().size())
	for i in 10 * FPS:
		if spawner.pests().is_empty():
			break
		await wait_frames(1)
	check("they're all gone within 10 s", spawner.pests().is_empty(), "%d left" % spawner.pests().size())


func _switch_clears() -> void:
	# A fresh day on the same board: put a pest out by hand, then switch.
	spawner.enabled = true
	spawner.set_physics_process(true)
	var pest := spawner.pest_scene.instantiate() as Pest
	spawner.add_child(pest)
	pest.start(spawner.routes[0], spawner.edges)
	await wait_frames(5)
	check("a pest is out before the switch", spawner.pests().size() == 1)
	loader.switch_to(0)  # Wild again: the board has one layout
	await wait_frames(2)
	check("switching layouts sends it off", not is_instance_valid(pest) or pest.state() == Pest.State.LEAVING,
			"state %s" % (pest.state() if is_instance_valid(pest) else -1))
	check("and the new layout's routes are in place", spawner.routes == loader.current().pest_routes())


## Moves [param spawner]'s waves earlier so the first is due now (the gaps
## between waves stay), instead of waiting out its delay. Returns how many
## seconds they moved.
func _pull_first_wave(spawner: CustomerSpawner) -> float:
	var times := spawner.wave_times.duplicate()
	if times.is_empty():
		return 0.0
	var shift := times[0]
	for i in times.size():
		times[i] -= shift
	spawner.wave_times = times
	return shift
