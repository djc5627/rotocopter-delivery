extends GameTest
## The day's guard: PestSpawner.start_day() puts one on guard_route besides the
## day's beetles, with the drop_item and the guard_facing. It isn't counted in
## max_for_day() or replaced once beaten (a beaten beetle is), start_day() twice
## sends only one, clear() sends it off and the next start_day() brings a new
## one, the beetles come on the same routes with it as without, and none comes
## without a guard_route or from a first customer. Then where the route comes
## from: BoardLayout.guard_route() and guard_facing(), passed on by LayoutLoader.
##
## Each part has its own spawner in one bare world, away from the origin (routes
## are world space), with its timings shortened and read back in the checks.

const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const LAMP := "res://data/items/lamp.tres"
const LAYOUT_A := "res://tests/layouts/test_layout_a.tscn"
const SAVE_PATH := "user://guard_spawn_test_layout.cfg"
const SPAWNER_AT := Vector3(20, 0, 10)
const ROUTES := [
	[Vector3(-6, 0, -2), Vector3(-2, 0, -2)],
	[Vector3(6, 0, -2), Vector3(2, 0, -2)],
]
## Short, so the guard soon gets to the far end.
const GUARD_ROUTE := [Vector3(0, 0, 4), Vector3(0, 0, 4.6)]
## Square to its beat, so it only faces this way if it's told to.
const FACING := Vector3.RIGHT
const EDGES := [Vector3(-9, 0, -2), Vector3(9, 0, -2), Vector3(0, 0, 7)]

var world: Node3D
var lamp: DeliveryItem
var spawner: PestSpawner
## Guards and beetles that spawner has sent (pest_came).
var guards_came := 0
var beetles_came := 0


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	await wait_frames(1)
	world = make_world()
	await _day_starts()
	await _beaten()
	await _next_day()
	await _none()
	await _same_beetles()
	_reads_layout()
	_loader_passes_it_on()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## One guard on its beat besides the day's beetles; a second start_day() adds
## none; at the far end of its beat it turns to guard_facing.
func _day_starts() -> void:
	_add_spawner()
	spawner.start_day()
	var guard := spawner.guard()
	check("start_day() sends the day's beetles and one guard", beetles_came == spawner.max_for_day()
			and guards_came == 1 and spawner.pests().size() == spawner.max_for_day() + 1,
			"%d beetles (max %d), %d guards" % [beetles_came, spawner.max_for_day(), guards_came])
	check("guard() is that guard, and pests() has it last", guard != null
			and guard.scene_file_path == GUARD_SCENE and spawner.pests().back() == guard)
	if guard == null:
		return
	check("it's already on its beat, patrolling", guard.state() == Pest.State.PATROLLING and guard.visible
			and flat(guard.global_position - GUARD_ROUTE[0]).length() < 0.01,
			"state %d at %s" % [guard.state(), guard.global_position])
	check("it has the drop_item", guard.drop_item == lamp)
	check("it has none of the beetles' routes", spawner.route_of(guard) == -1, "%d" % spawner.route_of(guard))
	spawner.start_day()
	check("start_day() again sends no second guard", guards_came == 1 and spawner.guard() == guard,
			"%d came" % guards_came)
	var beat: float = GUARD_ROUTE[0].distance_to(GUARD_ROUTE[1])
	await until(func() -> bool: return flat(guard.global_position - GUARD_ROUTE[1]).length() < 0.01,
			beat / guard.patrol_speed + 0.5)
	# Time to turn, well inside its pause.
	await wait_seconds(0.5)
	var ahead := -guard.global_basis.z
	check("standing at the end of its beat, it faces guard_facing",
			flat(guard.global_position - GUARD_ROUTE[1]).length() < 0.01 and ahead.dot(FACING) > 0.98,
			"facing %s at %s" % [ahead, guard.global_position])


## With the guard still out, a beaten beetle is replaced. A beaten guard isn't,
## not even by another start_day() that day.
func _beaten() -> void:
	_add_spawner()
	spawner.start_day()
	var guard := spawner.guard()
	var beetle := spawner.pests()[0]
	check("setup: a beetle is beaten", beetle != guard and beetle.knock_down(Vector3.FORWARD))
	await until(func() -> bool: return beetles_came > spawner.max_for_day(), 3.0)
	check("a beaten beetle is replaced while the guard is out", beetles_came == spawner.max_for_day() + 1
			and guard != null and guard.is_active(), "%d came, max %d" % [beetles_came, spawner.max_for_day()])
	if guard == null:
		return
	check("setup: the guard is beaten", guard.knock_down(Vector3.FORWARD))
	check("guard() still has it while it's down", spawner.guard() == guard)
	var left := await until(func() -> bool: return guard.state() == Pest.State.LEAVING, 3.0)
	# From here a beetle would be due in one spawn_interval.
	await wait_seconds(2.0 * spawner.spawn_interval)
	check("a beaten guard isn't replaced within 2 spawn_intervals", left and guards_came == 1,
			"%d came" % guards_came)
	spawner.start_day()
	check("nor by start_day() again the same day", guards_came == 1, "%d came" % guards_came)
	await until(func() -> bool: return spawner.guard() == null, 3.0)
	check("guard() is null once it's gone", spawner.guard() == null)


## clear() sends the guard off, and it doesn't hold up the next day's.
func _next_day() -> void:
	_add_spawner()
	spawner.start_day()
	var old := spawner.guard()
	spawner.clear()
	check("clear() sends the guard off", old != null and old.state() == Pest.State.LEAVING)
	await wait_frames(2)
	check("setup: it's still leaving", is_instance_valid(old) and spawner.guard() == old)
	spawner.start_day()
	var fresh := spawner.guard()
	check("the next start_day() brings a new guard", guards_came == 2 and fresh != null and fresh != old
			and fresh.state() == Pest.State.PATROLLING, "%d came" % guards_came)


## No guard without a guard_route, nor from the day's first customer.
func _none() -> void:
	_add_spawner(false)
	spawner.start_day()
	check("with no guard_route, only the beetles come", guards_came == 0 and spawner.guard() == null
			and beetles_came == spawner.max_for_day(), "%d guards, %d beetles" % [guards_came, beetles_came])
	_add_spawner()
	var customers := CustomerSpawner.new()
	customers.auto_start = false
	world.add_child(customers)
	spawner.customer_spawner = customers
	customers.customer_spawned.emit(null, null)
	await until(func() -> bool: return beetles_came > 0, spawner.first_delay + 0.5)
	check("a first customer without start_day() brings a beetle but no guard", beetles_came > 0
			and guards_came == 0, "%d beetles, %d guards" % [beetles_came, guards_came])


## The same seed picks the same routes for the beetles, with a guard or without.
func _same_beetles() -> void:
	var picked: Array[PackedInt32Array] = []
	for with_guard: bool in [false, true]:
		_add_spawner(with_guard)
		spawner.max_by_day = PackedInt32Array([1])
		var routes := PackedInt32Array()
		for i in 10:
			spawner.start_day()
			for pest in spawner.pests():
				if pest.state() != Pest.State.LEAVING and pest != spawner.guard():
					routes.append(spawner.route_of(pest))
			spawner.clear()
		picked.append(routes)
		check("setup: %d guards over 10 days" % guards_came, guards_came == (10 if with_guard else 0))
	check("setup: both routes get picked", picked[0].has(0) and picked[0].has(1), str(picked[0]))
	check("the beetles' routes are the same with a guard", picked[0] == picked[1] and picked[0].size() == 10,
			"%s, %s" % [picked[0], picked[1]])
	await wait_frames(1)


## guard_route() and guard_facing() in board space, from a GuardRoute that's
## moved and turned, whose first marker is turned and tipped too.
func _reads_layout() -> void:
	var layout := _layout()
	var route := layout.guard_route()
	# A quarter turn left takes +X to -Z, and +Z to +X.
	check("guard_route() has the markers in board space, in order", route.size() == 2
			and route[0].is_equal_approx(Vector3(10, 0, -5)) and route[1].is_equal_approx(Vector3(12, 0, -8)),
			str(route))
	# The marker's quarter turn and GuardRoute's make a half turn: -Z to +Z.
	check("guard_facing() is the first marker's forward, flat", layout.guard_facing().is_equal_approx(Vector3.BACK),
			str(layout.guard_facing()))
	check("GuardRoute isn't one of the pest_routes()", layout.pest_routes().is_empty())
	layout.free()
	var bare := BoardLayout.new()
	check("with no GuardRoute, no route and no facing", bare.guard_route().is_empty()
			and bare.guard_facing() == Vector3.ZERO)
	bare.free()


## LayoutLoader puts both on the spawner, and a layout without them clears them.
func _loader_passes_it_on() -> void:
	LayoutLoader.start_id = ""
	var layout := _layout()
	var scene := PackedScene.new()
	scene.pack(layout)
	layout.free()
	var board := Node3D.new()
	var holder := Node3D.new()
	world.add_child(holder)
	var loader := LayoutLoader.new()
	loader.layout_parent = holder
	loader.layouts = [scene, load(LAYOUT_A) as PackedScene]
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH
	var target := PestSpawner.new()
	target.enabled = false
	loader.pest_spawner = target
	board.add_child(loader)
	board.add_child(target)
	world.add_child(board)
	check("the layout's guard route and facing reach the spawner", target.guard_route.size() == 2
			and target.guard_route == loader.current().guard_route()
			and target.guard_facing.is_equal_approx(Vector3.BACK),
			"%s, %s" % [target.guard_route, target.guard_facing])
	loader.next_layout()
	check("a layout without a GuardRoute clears them", loader.current_index() == 1
			and target.guard_route.is_empty() and target.guard_facing == Vector3.ZERO,
			"%s, %s" % [target.guard_route, target.guard_facing])


## A layout with only a GuardRoute, a quarter turn left at (10, 0, -4), its first
## marker a quarter turn left and tipped down.
func _layout() -> BoardLayout:
	var layout := BoardLayout.new()
	layout.id = "guard_spawn_test"
	var route := Node3D.new()
	route.name = "GuardRoute"
	route.position = Vector3(10, 0, -4)
	route.rotation_degrees.y = 90.0
	layout.add_child(route)
	route.owner = layout
	for at: Vector3 in [Vector3(1, 0, 0), Vector3(4, 0, 2)]:
		var marker := Marker3D.new()
		marker.position = at
		route.add_child(marker)
		marker.owner = layout
	(route.get_child(0) as Marker3D).rotation_degrees = Vector3(-30, 90, 0)
	return layout


## Frees the last spawner with its pests, and adds a new one on Wednesday.
func _add_spawner(with_guard := true) -> void:
	if is_instance_valid(spawner):
		spawner.free()
	guards_came = 0
	beetles_came = 0
	spawner = PestSpawner.new()
	spawner.spawn_seed = 4321
	spawner.first_delay = 0.2
	spawner.spawn_interval = 0.5
	spawner.drop_item = lamp
	spawner.position = SPAWNER_AT
	for route: Array in ROUTES:
		spawner.routes.append(PackedVector3Array(route))
	spawner.edges = PackedVector3Array(EDGES)
	if with_guard:
		spawner.guard_route = PackedVector3Array(GUARD_ROUTE)
		spawner.guard_facing = FACING
	spawner.pest_came.connect(_on_pest_came)
	world.add_child(spawner)
	spawner.set_day(2)


func _on_pest_came(pest: Pest) -> void:
	if pest.scene_file_path == GUARD_SCENE:
		guards_came += 1
	else:
		beetles_came += 1
