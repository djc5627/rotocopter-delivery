extends GameTest
## CustomerSpawner stop() and endless mode (the waves themselves are in
## waves_test.gd). stop() keeps later waves from coming out and leaves the
## waiting customers waiting (lose_customer() no longer works on them), and
## all_done never fires after it, even once everyone is served. With no waves
## it replaces a served customer respawn_delay later, endlessly, and all_done
## never fires. Builds its own worlds: a floor and a row of Homes facing +Z
## with a spawner added after them.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 2468
const RESPAWN := 1.0


func run() -> void:
	await _test_stop()
	await _test_stop_at_total()
	await _test_endless()


## stop() with one customer waiting and a second wave of three still to come.
func _test_stop() -> void:
	var spawner := _build_world(Vector3(300, 0, 0), true, [0.0, 2.0], [1, 3])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("auto_start on: the first wave comes out on its own",
			_wanting(spawner).size() == 1, "%d waiting" % _wanting(spawner).size())
	var customer := _wanting(spawner)[0]
	spawner.stop()
	await wait_seconds(spawner.wave_times[1] + 0.5)
	check("stop(): the next wave doesn't come out", _wanting(spawner).size() == 1
			and spawner.spawned_count == 1,
			"%d waiting, %d spawned" % [_wanting(spawner).size(), spawner.spawned_count])
	check("stop(): the waiting customer stays", is_instance_valid(customer) and customer.wants_package())
	check("stop(): lose_customer does nothing", not spawner.lose_customer(_home_of(customer))
			and customer.wants_package())
	check("stop(): all_done hasn't fired", done[0] == 0, "%d times" % done[0])


## stop() once the whole day is out: serving the rest doesn't fire all_done.
func _test_stop_at_total() -> void:
	var spawner := _build_world(Vector3(600, 0, 0), true, [0.0], [2])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("start() puts out a wave's whole size at once",
			_wanting(spawner).size() == 2, "%d waiting" % _wanting(spawner).size())
	spawner.stop()
	for customer in _wanting(spawner):
		_serve(customer)
	await wait_seconds(spawner.respawn_delay + 0.5)
	check("they can still be served after stop()", _wanting(spawner).is_empty(),
			"%d waiting" % _wanting(spawner).size())
	check("all_done never fires after stop()", done[0] == 0, "%d times" % done[0])


## No waves: endless, a served customer is replaced, all_done never fires.
func _test_endless() -> void:
	var spawner := _build_world(Vector3(900, 0, 0), true, [], [])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("endless: waiting_count wait", _wanting(spawner).size() == spawner.waiting_count,
			"%d of %d" % [_wanting(spawner).size(), spawner.waiting_count])
	check("endless: day_customers() is 0", spawner.day_customers() == 0)
	_serve(_wanting(spawner)[0])
	await wait_seconds(spawner.respawn_delay + 0.25)
	check("endless: a served customer is replaced", _wanting(spawner).size() == spawner.waiting_count
			and spawner.spawned_count == spawner.waiting_count + 1,
			"%d waiting, %d spawned" % [_wanting(spawner).size(), spawner.spawned_count])
	check("endless: all_done never fires", done[0] == 0, "%d times" % done[0])


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())


func _home_of(customer: Character) -> Home:
	for node in customer.get_parent().get_children():
		var home := node as Home
		if home and home.customer == customer:
			return home
	return null


## A world at [param offset]: a floor, HOME_COUNT homes in a row and a spawner
## with the given waves.
func _build_world(offset: Vector3, auto_start: bool, times: Array, sizes: Array) -> CustomerSpawner:
	var world := Node3D.new()
	world.position = offset
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	for i in HOME_COUNT:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = auto_start
	spawner.respawn_delay = RESPAWN
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	world.add_child(spawner)
	return spawner


## The spawner's waiting customers still wanting a package (a served one stays
## in its list until the next physics frame).
func _wanting(spawner: CustomerSpawner) -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
