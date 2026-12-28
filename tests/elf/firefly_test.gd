extends GameTest
## Catching fireflies (Firefly, FireflyGlade, ElfReach.catch_target). An empty-handed press
## of Use catches one inside its catch_range and the elf's whack cone, not outside either,
## while carrying or knocked out, nor with a beetle in whack reach, which is whacked. It
## drops one lamp, and is back return_time later, away from the elf. One darts away from a
## standing elf, then rests, and minds no knocked-out one. It outruns an elf straight behind
## it, which can catch it as it rests. Chased, they never leave the glade or get stuck, and
## one elf alone catches them. None of it moves the global random numbers. Then the
## board with the glade as its place.
##
## A bare world, with the glade away from the origin and each part's elf beside or in it.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const LAMP := "res://data/items/lamp.tres"
## Where the glade is, and its area round that.
const GLADE_AT := Vector3(20, 0, -10)
const AREA := Rect2(-4, -2.85, 8, 5.7)
## Out of any firefly's sight.
const FAR := Vector3(-20, 0, 10)
## An elf alone has caught one after this long (s), wherever it starts from.
const CHASE_LIMIT := 10.0

var world: Node3D
var elf: Elf
var glade: FireflyGlade


func run() -> void:
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	await _glade(7)
	_out()
	await _in_reach()
	await _full_hands()
	await _knocked_out()
	await _beetle_first()
	await _darts_and_rests()
	await _outruns()
	await _one_lamp_and_back()
	await _chases()
	await _own_rolls()
	world.free()
	await _board()


## A new glade in place of the last, with the elf far off.
func _glade(from_seed: int) -> void:
	if is_instance_valid(glade):
		glade.free()
	_clear_lamps()
	_put_elf(FAR)
	glade = FireflyGlade.new()
	glade.area = AREA
	glade.glade_seed = from_seed
	glade.position = GLADE_AT
	world.add_child(glade)
	await wait_frames(2)


func _put_elf(at: Vector3) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	elf.touch_move = Vector2.ZERO


func _clear_lamps() -> void:
	for node in get_nodes_in_group(&"packages"):
		node.free()


func _lamps() -> int:
	return get_nodes_in_group(&"packages").filter(func(node: Node) -> bool:
			return (node as Package).item == load(LAMP)).size()


## Only the first firefly of the glade, held still at [param offset] from the elf, which is put
## in the middle of the glade facing -Z.
func _hold(offset: Vector3) -> Firefly:
	_put_elf(GLADE_AT)
	for each in glade.fireflies():
		each.set_physics_process(false)
		each.global_position = FAR + Vector3.BACK * 10.0
	var firefly := glade.fireflies()[0]
	firefly.global_position = GLADE_AT + offset
	return firefly


func _press() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


func _places() -> PackedVector3Array:
	var places := PackedVector3Array()
	for firefly in glade.fireflies():
		places.append(firefly.position)
	return places


func _out() -> void:
	check("the glade has its fireflies out", glade.fireflies().size() == glade.count and glade.count > 1
			and glade.fireflies().all(func(each: Firefly) -> bool: return each.is_catchable() and each.visible))
	var bodies := glade.find_children("*", "CollisionObject3D", true, false)
	check("they touch nothing", bodies.is_empty(), str(bodies))


func _in_reach() -> void:
	var first := _places()
	await _glade(7)
	check("the same seed puts them in the same places", _places() == first)
	await _glade(8)
	check("another seed doesn't", _places() != first)

	var firefly := glade.fireflies()[0]
	var reach := firefly.catch_range
	# Off to the side, half of whack_cone_degrees from ahead, and 10 more or less.
	var edge := deg_to_rad(elf.whack_cone_degrees * 0.5)
	var spots := {
		"just out of range": [Vector3.FORWARD * (reach + 0.1), false],
		"in range beside the cone": [Vector3.FORWARD.rotated(Vector3.UP, edge + 0.17) * reach * 0.8, false],
		"in range at the cone's edge": [Vector3.FORWARD.rotated(Vector3.UP, edge - 0.17) * reach * 0.8, true],
		"just in range": [Vector3.FORWARD * (reach - 0.1), true],
	}
	for spot: String in spots:
		_hold(spots[spot][0])
		var wanted: bool = spots[spot][1]
		await wait_frames(2)
		check("%s, Use is %s it" % [spot, "for" if wanted else "not for"],
				(elf.use_target() == firefly) == wanted, "for %s" % elf.use_target())
		check("%s, it's %s" % [spot, "outlined" if wanted else "not outlined"],
				elf.outline().targets().has(firefly) == wanted)
		await _press()
		check("%s, a press %s it" % [spot, "catches" if wanted else "doesn't catch"],
				firefly.is_catchable() != wanted and _lamps() == (1 if wanted else 0), "%d lamps" % _lamps())
		_clear_lamps()
		if wanted:
			firefly.come_back(Vector3.ZERO)
			# Past the cooldown and the lean.
			await wait_seconds(elf.whack_cooldown)

	var near := glade.fireflies()[1]
	_hold(Vector3.FORWARD * reach * 0.9)
	near.global_position = GLADE_AT + Vector3.FORWARD * reach * 0.6
	await _press()
	check("of two, a press catches the nearer one only", not near.is_catchable() and firefly.is_catchable()
			and _lamps() == 1, "%d lamps" % _lamps())


func _full_hands() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.FORWARD * 0.8)
	var item := ItemBin.make_item(load(LAMP) as DeliveryItem,
			load("res://entities/package/package.tscn") as PackedScene, 0.0)
	world.add_child(item)
	elf._pick_up(item)
	await wait_frames(2)
	check("carrying, Use isn't for a firefly", elf.is_carrying() and elf.use_target() == null
			and elf.reach().catch_target() == null)
	await _press()
	check("and a press throws the load instead", not elf.is_carrying() and firefly.is_catchable())


func _knocked_out() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.FORWARD * 0.8)
	# Lying there for longer than the test looks.
	elf.hearts().hit(elf.hearts().count(), Vector3.BACK)
	check("setup: the elf is knocked out", elf.hearts().is_knocked_out())
	elf.global_position = GLADE_AT
	firefly.set_physics_process(true)
	await _press()
	check("a knocked-out elf catches nothing", firefly.is_catchable() and _lamps() == 0)
	check("and doesn't scare one beside it", firefly.flat_distance(elf) < firefly.shy_range
			and firefly.state() == Firefly.State.DRIFTING, "%.1f m off, state %d" % [
			firefly.flat_distance(elf), firefly.state()])
	elf.free()
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	await wait_frames(2)


func _beetle_first() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.FORWARD * 0.8)
	var pest := add_scene(PEST_SCENE, GLADE_AT + Vector3(0.5, 0, -1.5), world) as Pest
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	var health := pest.health()
	check("setup: the beetle is the farther one", elf.whack_target() == pest)
	await _press()
	check("with a beetle in reach a press whacks that", pest.health() < health and firefly.is_catchable()
			and _lamps() == 0, "%d of %d health" % [pest.health(), health])
	pest.free()
	await wait_frames(2)
	await _press()
	check("and with it gone it catches the firefly", not firefly.is_catchable())


func _darts_and_rests() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.FORWARD)
	firefly.global_position = GLADE_AT + Vector3(-2.5, 0, 0)
	_put_elf(FAR)
	firefly.set_physics_process(true)
	var before := firefly.position
	await wait_seconds(0.5)
	var drifted := firefly.position.distance_to(before) / 0.5
	check("with no elf near it drifts slowly", firefly.state() == Firefly.State.DRIFTING
			and drifted > 0.1 and drifted < firefly.drift_speed + 0.05, "%.2f m/s" % drifted)

	var at := firefly.global_position
	_put_elf(at + Vector3.LEFT * (firefly.shy_range - 0.1))
	await physics_frame
	await physics_frame
	before = firefly.position
	check("an elf in shy_range makes it dart", firefly.state() == Firefly.State.DARTING)
	await wait_seconds(0.5)
	var darted := (firefly.position - before) / 0.5
	check("away from the elf, at dart_speed", absf(darted.length() - firefly.dart_speed) < 0.1
			and darted.normalized().dot(Vector3.RIGHT) > 0.4, "%s m/s" % darted)
	# Beside it all the way, so it has every reason to go on.
	var darting := 0.5
	while firefly.state() == Firefly.State.DARTING and darting < 5.0:
		elf.global_position = firefly.global_position + Vector3.LEFT
		darting += 1.0 / FPS
		await physics_frame
	check("for dart_time", absf(darting - firefly.dart_time) < 0.1, "%.2f s" % darting)
	before = firefly.position
	var resting := 0.0
	while firefly.state() == Firefly.State.RESTING and resting < 5.0:
		resting += 1.0 / FPS
		await physics_frame
		if firefly.state() == Firefly.State.RESTING and firefly.position != before:
			check("a resting one stays put", false, str(firefly.position))
			break
	check("then it rests for rest_time, with the elf beside it", absf(resting - firefly.rest_time) < 0.1,
			"%.2f s" % resting)
	await wait_frames(2)
	check("and then it darts again", firefly.state() == Firefly.State.DARTING)


## An elf already walking comes straight up behind one with room for its whole dart, and
## goes on after it, with no press before it rests.
func _outruns() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.LEFT * 3.5)
	_put_elf(firefly.global_position + Vector3.LEFT * (firefly.shy_range + 1.0))
	elf.touch_move = Vector2.RIGHT
	await until(func() -> bool: return firefly.flat_distance(elf) <= firefly.shy_range, 2.0)
	var gap := firefly.flat_distance(elf)
	var speed := flat(elf.velocity).length()
	firefly.set_physics_process(true)
	await wait_frames(2)
	check("setup: it darts from an elf at full speed", firefly.state() == Firefly.State.DARTING
			and speed > elf.walk_speed * 0.95, "%.2f m/s, state %d" % [speed, firefly.state()])
	await until(func() -> bool: return firefly.state() != Firefly.State.DARTING, 5.0)
	var after := firefly.flat_distance(elf)
	check("it outruns an elf straight behind it", after > gap + 0.1, "%.2f m ahead, then %.2f m" % [gap, after])
	var rested := 0.0
	while firefly.state() == Firefly.State.RESTING:
		elf.touch_use = elf.use_target() == firefly and not elf.touch_use
		rested += 1.0 / FPS
		await physics_frame
	elf.touch_use = false
	elf.touch_move = Vector2.ZERO
	await wait_frames(2)
	check("and that elf catches it before its rest is over", not firefly.is_catchable() and _lamps() == 1,
			"%.2f s into it" % rested)


func _one_lamp_and_back() -> void:
	await _glade(7)
	var firefly := _hold(Vector3.FORWARD * 0.8)
	await _press()
	check("setup: it's caught", not firefly.is_catchable() and not firefly.visible)
	await wait_seconds(glade.return_time - 0.5)
	check("one firefly is one lamp, on the ground", _lamps() == 1, "%d lamps" % _lamps())
	check("it isn't back before return_time", not firefly.is_catchable())
	# It flies from now on, but only just.
	await wait_seconds(0.6)
	check("it's back after return_time", firefly.is_catchable() and firefly.visible)
	# Often enough that one would land by the elf if it could.
	glade.return_time = 0.1
	var nearest := INF
	var inside := true
	for i in 20:
		firefly.catch_by(elf)
		if not await until(firefly.is_catchable, 1.0):
			nearest = 0.0
			break
		nearest = minf(nearest, firefly.flat_distance(elf))
		inside = inside and AREA.has_point(Vector2(firefly.position.x, firefly.position.z))
	check("every time away from the elf, in the glade", nearest > firefly.shy_range * 1.5 and inside,
			"%.1f m off at the nearest" % nearest)


## One elf alone runs at the nearest firefly and presses once it's in reach.
func _chases() -> void:
	var slowest := 0.0
	var total := 0.0
	var left := ""
	var scared := false
	var runs := 0
	var area := AREA.grow(0.001)
	for from_seed in range(1, 9):
		await _glade(from_seed)
		_put_elf(GLADE_AT + Vector3(-4.8, 0, 1.2))
		for i in 3:
			var time := 0.0
			var lamps := _lamps()
			while _lamps() == lamps and time < CHASE_LIMIT:
				_steer()
				elf.touch_use = elf.use_target() is Firefly and not elf.touch_use
				await physics_frame
				time += 1.0 / FPS
				for firefly in glade.fireflies():
					scared = scared or firefly.state() == Firefly.State.DARTING
					if not area.has_point(Vector2(firefly.position.x, firefly.position.z)):
						left = str(firefly.position)
			elf.touch_use = false
			slowest = maxf(slowest, time)
			total += time
			runs += 1
	elf.touch_move = Vector2.ZERO
	check("one elf alone catches one by chasing it", slowest < CHASE_LIMIT,
			"%.1f s on average, %.1f s at most, in %d chases" % [total / runs, slowest, runs])
	await _glade(3)
	# Driven at with no catching, they end up against every edge.
	_put_elf(GLADE_AT)
	var at_edge := false
	for i in 20 * FPS:
		_steer()
		await physics_frame
		for firefly in glade.fireflies():
			var spot := Vector2(firefly.position.x, firefly.position.z)
			at_edge = at_edge or not AREA.grow(-0.01).has_point(spot)
			if not area.has_point(spot):
				left = str(firefly.position)
	elf.touch_move = Vector2.ZERO
	check("setup: they darted, and were driven to the edge", scared and at_edge)
	check("none ever left the glade", left == "", left)
	# Left alone, each ends its dart and its rest and drifts off again, edge or not.
	_put_elf(FAR)
	var tuned := glade.fireflies()[0]
	await wait_seconds(tuned.dart_time + tuned.rest_time + 0.1)
	var before := _places()
	await wait_seconds(0.5)
	var stuck := 0
	for i in before.size():
		var firefly := glade.fireflies()[i]
		if firefly.state() != Firefly.State.DRIFTING or firefly.position.distance_to(before[i]) < 0.05:
			stuck += 1
	check("and none got stuck", stuck == 0, "%d stuck" % stuck)


## Walks the elf at the nearest firefly (no camera: up is -Z).
func _steer() -> void:
	var nearest: Firefly = null
	for firefly in glade.fireflies():
		if firefly.is_catchable() and (nearest == null
				or firefly.flat_distance(elf) < nearest.flat_distance(elf)):
			nearest = firefly
	if nearest == null:
		elf.touch_move = Vector2.ZERO
		return
	var way := flat(nearest.global_position - elf.global_position).normalized()
	elf.touch_move = Vector2(way.x, way.z)


## A glade that drifts, darts, is caught from and gets one back leaves the global random
## numbers where they were.
func _own_rolls() -> void:
	seed(99)
	var next := randi()
	seed(99)
	await _glade(5)
	_put_elf(GLADE_AT)
	var darted := false
	for i in 2 * FPS:
		_steer()
		await physics_frame
		darted = darted or glade.fireflies().any(func(each: Firefly) -> bool:
				return each.state() == Firefly.State.DARTING)
	var firefly := _hold(Vector3.FORWARD * 0.8)
	await _press()
	var was_caught := not firefly.is_catchable()
	await wait_seconds(glade.return_time)
	check("setup: one darted, was caught and came back", darted and was_caught and firefly.is_catchable())
	check("no other roll moved", randi() == next)
	seed(TEST_SEED)


## The board with the glade as the week's place.
func _board() -> void:
	RunState.reset()
	RunState.forced_place = &"firefly_glade"
	var level := load_level()
	await wait_frames(3)
	(level.get_node(^"ThiefSpawner") as ThiefSpawner).set_physics_process(false)
	(level.get_node(^"Day") as Day).start_now()
	await wait_frames(2)
	var corner := (level.get_node(^"LayoutLoader") as LayoutLoader).current().corner()
	check("the board has the glade behind its creek", corner != null and corner.name == &"FireflyGlade",
			str(corner))
	var found := level.find_children("*", "FireflyGlade", true, false)
	check("with one FireflyGlade", found.size() == 1, "%d" % found.size())
	if found.size() != 1:
		return
	glade = found[0]
	check("and its fireflies out", glade.fireflies().size() == glade.count
			and glade.fireflies().all(func(each: Firefly) -> bool: return each.is_catchable()))
	var pests := level.find_children("*", "PestSpawner", true, false)[0] as PestSpawner
	check("a guard, and no small enemies", pests.guard() != null and pests.pests().size() == 1,
			"%d with the guard" % pests.pests().size())

	# The whole area is on the corner's ground and out of the water.
	var ground := corner.get_node(^"GladeGround") as Node3D
	var size: Vector2 = ground.get(&"size")
	var middle := Vector2(ground.global_position.x, ground.global_position.z)
	var origin := glade.global_position
	var area := Rect2(glade.area.position + Vector2(origin.x, origin.z), glade.area.size)
	check("they fly over the glade's ground only", Rect2(middle - size * 0.5, size).encloses(area), str(area))
	var wet := ""
	for i in 21:
		for j in 21:
			var spot := area.position + area.size * Vector2(i, j) / 20.0
			for creek in get_nodes_in_group(&"creeks"):
				if (creek as Creek).contains(Vector3(spot.x, 0, spot.y)):
					wet = str(spot)
	check("setup: the board has creeks", not get_nodes_in_group(&"creeks").is_empty())
	check("and never over the creek", wet == "", wet)
	var beat := pests.guard_route
	check("the guard's beat goes through the middle of it", beat.size() == 2
			and Geometry3D.get_closest_point_to_segment(Vector3(area.get_center().x, 0, area.get_center().y),
			beat[0], beat[1]).distance_to(Vector3(area.get_center().x, 0, area.get_center().y)) < 0.5, str(beat))

	var lamps := _lamps()
	elf = get_first_node_in_group(&"players") as Elf
	pests.guard().free()
	var firefly := glade.fireflies()[0]
	firefly.set_physics_process(false)
	elf.global_position = firefly.global_position + Vector3.BACK * 0.8
	elf.rotation.y = 0.0
	# The board's TouchControls set touch_use every frame.
	Input.action_press(&"p1_use")
	await wait_frames(2)
	Input.action_release(&"p1_use")
	await wait_frames(2)
	check("one caught there drops a lamp", _lamps() == lamps + 1
			and not firefly.is_catchable(), "%d lamps more" % (_lamps() - lamps))
	RunState.reset()
