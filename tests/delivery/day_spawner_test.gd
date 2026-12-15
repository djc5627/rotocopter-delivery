extends GameTest
## CustomerSpawner day mode: with auto_start off no customer comes until
## start(), which puts out the first phase's waiting count. Each phase keeps at
## most its phase_waiting customers waiting, a new one coming respawn_delay
## after a slot frees, and extra ones a phase allows coming respawn_delay
## apart. Once the day's customers (served or given up) are all out and none
## waits, all_done fires once and no more come out. stop() drops pending
## customers, stops the waiting ones' patience and hides their rings, and
## all_done never fires after it. With no phases it still replaces a served
## customer, endlessly. Builds its own worlds: a floor and a row of
## GreyboxHomes facing +Z with a spawner added after them.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 2468
const RESPAWN := 1.0
const PATIENCE := 300.0


func run() -> void:
	await _test_day()
	await _test_stop()
	await _test_stop_at_total()
	await _test_endless()


## A day of [2, 3, 1] customers, [1, 2, 1] waiting at once.
func _test_day() -> void:
	var spawner := _build_world(Vector3.ZERO, false, [2, 3, 1], [1, 2, 1])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_seconds(2.0)
	check("auto_start off: no customer before start()", _wanting(spawner).is_empty()
			and spawner.spawned_count == 0, "%d waiting" % _wanting(spawner).size())
	check("day_customers() sums the phases", spawner.day_customers() == 6, "%d" % spawner.day_customers())

	spawner.start()
	await wait_frames(2)
	check("start() puts out the first phase's waiting count",
			_wanting(spawner).size() == spawner.phase_waiting[0],
			"%d waiting" % _wanting(spawner).size())
	await wait_seconds(spawner.respawn_delay * 2.0)
	check("phase 1 never has two waiting", _wanting(spawner).size() == 1
			and spawner.pending_count() == 0,
			"%d waiting, %d pending" % [_wanting(spawner).size(), spawner.pending_count()])

	# Serving phase 1's first customer brings the second after respawn_delay.
	_serve(_wanting(spawner)[0])
	var gap := await _wait_for(func() -> bool: return _wanting(spawner).size() >= 1, 10.0)
	check("the next customer comes respawn_delay after a serve",
			absf(gap - spawner.respawn_delay) < 0.1, "after %.2f s" % gap)
	check("one at a time while it comes", _wanting(spawner).size() == 1,
			"%d waiting" % _wanting(spawner).size())

	# That was phase 1's last; phase 2 allows two, the second respawn_delay later.
	gap = await _wait_for(func() -> bool: return _wanting(spawner).size() >= 2, 10.0)
	check("phase 2: a second customer waits at once", _wanting(spawner).size() == 2,
			"%d waiting" % _wanting(spawner).size())
	check("phase 2: the second comes respawn_delay after the first, not with it",
			absf(gap - spawner.respawn_delay) < 0.1, "after %.2f s" % gap)
	await wait_seconds(spawner.respawn_delay * 1.5)
	check("phase 2 never has three waiting", _wanting(spawner).size() == 2,
			"%d waiting" % _wanting(spawner).size())

	# One gives up (counts towards the total); serve everyone else.
	var lost := _wanting(spawner)[0]
	check("lose_customer makes one give up", spawner.lose_customer(_home_of(lost)))
	var frames := 0
	while spawner.spawned_count < spawner.day_customers() or not _wanting(spawner).is_empty():
		for customer in _wanting(spawner):
			_serve(customer)
		await wait_frames(1)
		frames += 1
		if frames > 60 * 60:
			break
	check("every customer of the day came out", spawner.spawned_count == spawner.day_customers(),
			"%d of %d" % [spawner.spawned_count, spawner.day_customers()])
	await wait_frames(2)
	check("all_done fires once the last is served", done[0] == 1, "%d times" % done[0])
	await wait_seconds(spawner.respawn_delay * 3.0)
	check("no more come out after the day's total", _wanting(spawner).is_empty()
			and spawner.spawned_count == spawner.day_customers() and spawner.pending_count() == 0,
			"%d waiting, %d spawned, %d pending" % [_wanting(spawner).size(),
			spawner.spawned_count, spawner.pending_count()])
	check("all_done fires only once", done[0] == 1, "%d times" % done[0])


## stop() with one customer waiting and another pending (phase 2).
func _test_stop() -> void:
	var spawner := _build_world(Vector3(300, 0, 0), true, [1, 3], [1, 2])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("auto_start on: the first customer comes out on its own",
			_wanting(spawner).size() == 1, "%d waiting" % _wanting(spawner).size())
	_serve(_wanting(spawner)[0])
	await _wait_for(func() -> bool: return _wanting(spawner).size() >= 1, 10.0)
	await wait_frames(2)
	check("a second customer is pending before stop()", spawner.pending_count() == 1,
			"%d pending" % spawner.pending_count())
	var customer := _wanting(spawner)[0]
	var ring := spawner.patience_ring(customer)
	check("the ring shows before stop()", ring != null and ring.visible)
	spawner.stop()
	var left := spawner.patience_left(customer)
	await wait_seconds(spawner.respawn_delay + 0.5)
	check("stop(): no customer comes out after respawn_delay", _wanting(spawner).size() == 1
			and spawner.spawned_count == 2 and spawner.pending_count() == 0,
			"%d waiting, %d spawned" % [_wanting(spawner).size(), spawner.spawned_count])
	check("stop(): the waiting customer stays", is_instance_valid(customer) and customer.wants_package())
	check("stop(): their patience doesn't go down", absf(spawner.patience_left(customer) - left) < 0.001,
			"%.2f vs %.2f" % [spawner.patience_left(customer), left])
	check("stop(): their ring is hidden", ring != null and is_instance_valid(ring) and not ring.visible)
	check("stop(): lose_customer does nothing", not spawner.lose_customer(_home_of(customer))
			and customer.wants_package())
	check("stop(): all_done hasn't fired", done[0] == 0, "%d times" % done[0])


## stop() once the whole day is out: serving the rest doesn't fire all_done.
func _test_stop_at_total() -> void:
	var spawner := _build_world(Vector3(600, 0, 0), true, [2], [2])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("start() puts out a phase's whole waiting count at once",
			_wanting(spawner).size() == 2, "%d waiting" % _wanting(spawner).size())
	spawner.stop()
	for customer in _wanting(spawner):
		_serve(customer)
	await wait_seconds(spawner.respawn_delay + 0.5)
	check("they can still be served after stop()", _wanting(spawner).is_empty(),
			"%d waiting" % _wanting(spawner).size())
	check("all_done never fires after stop()", done[0] == 0, "%d times" % done[0])


## No phases: endless, a served customer is replaced, all_done never fires.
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


## Waits until [param condition] holds (at most [param max_seconds]); returns
## the seconds waited.
func _wait_for(condition: Callable, max_seconds: float) -> float:
	var frames := 0
	while not condition.call() and frames < max_seconds * FPS:
		await wait_frames(1)
		frames += 1
	return float(frames) / FPS


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())


func _home_of(customer: Character) -> GreyboxHome:
	for node in customer.get_parent().get_children():
		var home := node as GreyboxHome
		if home and home.customer == customer:
			return home
	return null


## A world at [param offset]: a floor, HOME_COUNT homes in a row and a spawner
## with the given phases.
func _build_world(offset: Vector3, auto_start: bool, customers: Array, waiting: Array) -> CustomerSpawner:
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
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = auto_start
	spawner.respawn_delay = RESPAWN
	spawner.patience_time = PATIENCE
	spawner.phase_customers = PackedInt32Array(customers)
	spawner.phase_waiting = PackedInt32Array(waiting)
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
