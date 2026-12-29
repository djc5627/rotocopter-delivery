extends GameTest
## CustomerSpawner waves. With auto_start off nobody comes before start();
## start() puts out wave 1's full size. Wave 2 comes at its time, not before,
## even with homes free. With fewer free homes than a wave's size the rest are
## held over (held_over()) and come out as homes free, not at the next wave's
## time. Waves in households are in household_waves_test.gd. all_done fires once, after the
## last customer is served, never while one is held over or a wave is still
## to come. customers_left() counts down as customers are served. That nobody
## gives up is in waves_no_patience_test.gd (a long wait). Builds its own
## worlds: a floor and a row of Homes facing +Z with a spawner added after
## them.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SEED := 4321
const SPORE_JAR := "res://data/items/spore_jar.tres"
const LAMP := "res://data/items/lamp.tres"


func run() -> void:
	await _test_two_waves()
	await _test_held_over()
	await _test_held_over_last()
	await _test_next_wave_orders()


## Waves at [0, 5] s of [2, 3], with six homes: plenty free all along.
func _test_two_waves() -> void:
	var spawner := _build_world(Vector3.ZERO, 6, false, [0.0, 5.0], [2, 3])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_seconds(1.0)
	check("auto_start off: nobody before start()", spawner.spawned_count == 0,
			"%d spawned" % spawner.spawned_count)
	check("day_customers() sums the wave sizes", spawner.day_customers() == 5,
			"%d" % spawner.day_customers())

	spawner.start()
	await wait_frames(1)
	check("start(): wave 1 comes out in full", _wanting(spawner).size() == spawner.wave_sizes[0]
			and spawner.spawned_count == spawner.wave_sizes[0],
			"%d waiting, %d spawned" % [_wanting(spawner).size(), spawner.spawned_count])
	check("customers_left() is the whole day at the start", spawner.customers_left() == 5,
			"%d" % spawner.customers_left())

	# Serve wave 1 and send them in at once, so their homes are free too.
	await wait_seconds(1.0)
	var first := _wanting(spawner)
	_serve(first[0], true)
	check("customers_left() goes down by one for a serve", spawner.customers_left() == 4,
			"%d" % spawner.customers_left())
	_serve(first[1], true)
	await wait_frames(3)
	check("customers_left() goes down again", spawner.customers_left() == 3,
			"%d" % spawner.customers_left())
	var free_homes := spawner._free_homes().size()
	# Just before wave 2 is due.
	await wait_seconds(spawner.wave_times[1] - 1.0 - 0.2 - 3.0 / FPS)
	check("homes were free while waiting for wave 2", free_homes >= spawner.wave_sizes[1],
			"%d free" % free_homes)
	check("wave 2 doesn't come before its time", spawner.spawned_count == spawner.wave_sizes[0]
			and _wanting(spawner).is_empty(),
			"%d spawned, %d waiting" % [spawner.spawned_count, _wanting(spawner).size()])
	check("all_done not while a wave is still to come", done[0] == 0, "%d times" % done[0])
	await wait_seconds(0.3)
	check("wave 2 comes at its time", _wanting(spawner).size() == spawner.wave_sizes[1]
			and spawner.spawned_count == spawner.day_customers(),
			"%d waiting, %d spawned" % [_wanting(spawner).size(), spawner.spawned_count])

	var second := _wanting(spawner)
	for i in second.size() - 1:
		_serve(second[i], false)
	await wait_frames(3)
	check("all_done not while one is still waiting", done[0] == 0 and spawner.customers_left() == 1,
			"%d times, %d left" % [done[0], spawner.customers_left()])
	_serve(second[second.size() - 1], false)
	check("customers_left() is 0 once all are served", spawner.customers_left() == 0,
			"%d" % spawner.customers_left())
	await wait_frames(3)
	check("all_done fires after the last is served", done[0] == 1, "%d times" % done[0])
	await wait_seconds(1.0)
	check("all_done fires only once", done[0] == 1, "%d times" % done[0])
	check("nobody gave up", spawner.missed == 0, "%d missed" % spawner.missed)


## Two homes, waves at [0, 4] s of [3, 1]: one of wave 1 is held over, and comes out as
## soon as a home frees, well before wave 2. Wave 2 then waits for a home in its turn.
func _test_held_over() -> void:
	var spawner := _build_world(Vector3(300, 0, 0), 2, true, [0.0, 4.0], [3, 1])
	await wait_frames(3)
	check("held over: two homes, two out", spawner.spawned_count == 2,
			"%d spawned" % spawner.spawned_count)
	await wait_seconds(1.0)
	check("held over: the third is held over", spawner.held_over() == 1 and spawner.spawned_count == 2,
			"%d held" % spawner.held_over())
	_serve(_wanting(spawner)[0], true)
	await wait_frames(5)
	check("held over: comes out as a home frees, before the next wave", spawner.spawned_count == 3
			and spawner.held_over() == 0 and spawner._elapsed < spawner.wave_times[1] - 1.0,
			"%d spawned, %d held at %.1f s" % [spawner.spawned_count, spawner.held_over(), spawner._elapsed])
	await wait_seconds(spawner.wave_times[1] - spawner._elapsed + 0.2)
	check("held over: the next wave is, with the homes taken again", spawner.spawned_count == 3
			and spawner.held_over() == 1, "%d spawned, %d held" % [spawner.spawned_count, spawner.held_over()])


## Two homes, one wave of 4: two held over from the last wave come out as
## homes free; all_done waits for them.
func _test_held_over_last() -> void:
	var spawner := _build_world(Vector3(600, 0, 0), 2, true, [0.0], [4])
	var done := [0]
	spawner.all_done.connect(func() -> void: done[0] += 1)
	await wait_frames(3)
	check("last wave: two out, two held over", spawner.spawned_count == 2
			and spawner.held_over() == 2,
			"%d spawned, %d held" % [spawner.spawned_count, spawner.held_over()])
	var first := _wanting(spawner)
	_serve(first[0], false)
	var came := await until(func() -> bool: return spawner.spawned_count == 3, 20.0)
	check("last wave: a held-over customer comes out once a home frees", came
			and spawner.held_over() == 1, "%d spawned, %d held" % [spawner.spawned_count,
			spawner.held_over()])
	check("last wave: one at a time", _wanting(spawner).size() == 2,
			"%d waiting" % _wanting(spawner).size())
	for customer in _wanting(spawner):
		_serve(customer, false)
	await wait_frames(3)
	check("all_done not while one is held over", done[0] == 0 and spawner.held_over() == 1,
			"%d times, %d held" % [done[0], spawner.held_over()])
	came = await until(func() -> bool: return spawner.spawned_count == 4, 20.0)
	check("last wave: the last held-over customer comes out", came and spawner.held_over() == 0,
			"%d spawned, %d held" % [spawner.spawned_count, spawner.held_over()])
	await wait_frames(3)
	check("all_done not before the last is served", done[0] == 0, "%d times" % done[0])
	for customer in _wanting(spawner):
		_serve(customer, false)
	await wait_frames(3)
	check("last wave: all_done once the last is served", done[0] == 1, "%d times" % done[0])


## Serves [param customer] by mailbox; with [param send_in] they're freed at
## once instead of floating off, so their home is free in a frame or two.
## With items, upcoming_orders() is the whole next wave: all 3 of wave 1
## before it's due, then wave 2's 2, then none. The customers take those
## orders in order.
func _test_next_wave_orders() -> void:
	var spawner := _build_world(Vector3(0, 0, 200), 6, false, [1.0, 5.0], [3, 2])
	spawner.items = [load(SPORE_JAR) as DeliveryItem, load(LAMP) as DeliveryItem]
	spawner.order_preview = 1
	spawner.start()
	await wait_frames(1)
	var first := spawner.upcoming_orders()
	check("before wave 1: all 3 of its orders are upcoming", first.size() == spawner.wave_sizes[0],
			"%d upcoming" % first.size())
	await wait_seconds(spawner.wave_times[0] + 0.2)
	var out := _wanting(spawner)
	var taken: Array = []
	for customer in out:
		taken.append(customer.wanted_item)
	check("wave 1's customers take those orders", out.size() == 3 and taken == Array(first),
			"%s vs %s" % [taken, first])
	check("after wave 1: wave 2's 2 orders are upcoming",
			spawner.upcoming_orders().size() == spawner.wave_sizes[1],
			"%d upcoming" % spawner.upcoming_orders().size())
	await wait_seconds(spawner.wave_times[1] - spawner.wave_times[0])
	check("after the last wave: none upcoming", spawner.upcoming_orders().is_empty(),
			"%d upcoming" % spawner.upcoming_orders().size())


func _serve(customer: Character, send_in: bool) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	if send_in:
		customer.queue_free()


## A world at [param offset]: a floor, [param homes] homes in a row and a
## spawner with the given waves.
func _build_world(offset: Vector3, homes: int, auto_start: bool, times: Array,
		sizes: Array) -> CustomerSpawner:
	var world := Node3D.new()
	world.position = offset
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in homes:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = auto_start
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
