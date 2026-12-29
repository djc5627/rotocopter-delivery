extends GameTest
## Calling a wave early (CustomerSpawner.can_call_wave, call_wave) and what it pays
## (Deliveries.pay_call). It can be called with people waiting if each of its households has a
## free home (the part customer's is taken), or with nobody waiting. It can't before the first
## wave, with anyone held over, after the last wave or once stopped. A called wave doesn't
## come again at its own time, and the next one keeps its own. Called customers without a
## free home come out as homes free. The new_customers sound is only for waves that come by
## themselves. Builds its own worlds: a floor and a row of Homes with a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := preload("res://entities/package/package.tscn")
const SEED := 4321
## Longer than the new_customers sound's gap.
const A_WHILE := 0.7

var world: Node3D


func run() -> void:
	await _test_room()
	await _test_times()
	await _test_stopped()
	await _test_part_customer_waiting()
	await _test_part_customer_to_come()
	await _test_no_free_home()
	await _test_held_over_from_before()
	await _test_still_held_at_the_next_wave()
	await _test_pay()


## Three homes and waves of 1, 2, 1 and 2, one to a home: a wave can be called as long as there's
## a free home for each of it, whoever is waiting.
func _test_room() -> void:
	var spawner := _build(3, [0.0, 60.0, 90.0, 120.0], [1, 2, 1, 2])
	spawner.start()
	await wait_frames(2)
	check("room: one waiting, two homes free, two to come: a call", _wanting(spawner) == 1 and spawner.can_call_wave())
	var size := spawner.call_wave()
	check("room: all of them are out at once", size == 2 and spawner.spawned_count == 3 and spawner.held_over() == 0
			and _wanting(spawner) == 3, "%d called, %d out" % [size, spawner.spawned_count])
	check("room: no call with every home taken", not spawner.can_call_wave() and spawner.call_wave() == 0)
	_serve(spawner.waiting_customers()[0], true)
	await wait_frames(5)
	check("room: a call again once one frees", spawner.call_wave() == 1 and spawner.spawned_count == 4)
	_serve(spawner.waiting_customers()[0], true)
	await wait_frames(5)
	check("room: one free home isn't enough for two", _wanting(spawner) == 2 and not spawner.can_call_wave()
			and spawner.call_wave() == 0 and spawner.spawned_count == 4, "%d waiting" % _wanting(spawner))


## Waves of 1, 2 and 3, with homes for all: wave 2 is called.
func _test_times() -> void:
	var spawner := _build(8, [1.0, 4.0, 6.0], [1, 2, 3])
	check("no call before start()", not spawner.can_call_wave() and spawner.call_wave() == 0)
	spawner.start()
	await wait_seconds(0.5)
	check("no call before the first wave", not spawner.can_call_wave() and spawner.call_wave() == 0
			and spawner.spawned_count == 0, "%d out" % spawner.spawned_count)
	await until(func() -> bool: return spawner.spawned_count == 1, 2.0)
	_serve_all(spawner)
	check("a call with nobody waiting", spawner.can_call_wave())

	# Past the first wave's sound's gap, so a sound now would count.
	await wait_seconds(A_WHILE)
	Sfx.reset()
	var size := spawner.call_wave()
	check("the call returns the wave's size", size == spawner.wave_sizes[1], "%d" % size)
	check("the whole wave is out at once", spawner.spawned_count == 3 and _wanting(spawner) == 2,
			"%d out, %d waiting" % [spawner.spawned_count, _wanting(spawner)])
	check("no counter bell for a called wave", Sfx.play_count(&"new_customers") == 0,
			"%d plays" % Sfx.play_count(&"new_customers"))
	_serve_all(spawner)

	await _until_time(spawner, spawner.wave_times[1] + 0.3)
	check("the called wave doesn't come again at its own time", spawner.spawned_count == 3,
			"%d out" % spawner.spawned_count)
	await _until_time(spawner, spawner.wave_times[2] - 0.2)
	check("the next wave isn't early", spawner.spawned_count == 3, "%d out" % spawner.spawned_count)
	await _until_time(spawner, spawner.wave_times[2] + 0.1)
	check("the next wave comes at its own time", spawner.spawned_count == 6,
			"%d out" % spawner.spawned_count)
	check("the counter bell plays for a wave that comes by itself",
			Sfx.play_count(&"new_customers") == 1, "%d plays" % Sfx.play_count(&"new_customers"))
	_serve_all(spawner)
	check("no call after the last wave", not spawner.can_call_wave() and spawner.call_wave() == 0
			and spawner.spawned_count == 6, "%d out" % spawner.spawned_count)


func _test_stopped() -> void:
	var spawner := _build(4, [0.0, 60.0], [1, 2])
	spawner.start()
	await wait_frames(2)
	_serve_all(spawner)
	var before := spawner.can_call_wave()
	spawner.stop()
	check("no call once stopped", before and not spawner.can_call_wave() and spawner.call_wave() == 0
			and spawner.spawned_count == 1, "%s before, %d out" % [before, spawner.spawned_count])


## Only the part customer is waiting, and their home is needed.
func _test_part_customer_waiting() -> void:
	var spawner := _build(2, [0.0, 60.0], [1, 2])
	spawner.set_part(CopterBook.book().parts[0], null, 0.0)
	spawner.start()
	await wait_frames(2)
	var gold := spawner.part_customer()
	for customer in spawner.waiting_customers():
		if customer != gold:
			_serve(customer)
	check("no call with only the part customer waiting", gold != null and _wanting(spawner) == 1
			and not spawner.can_call_wave() and spawner.call_wave() == 0 and spawner.spawned_count == 1,
			"%d waiting, %d out" % [_wanting(spawner), spawner.spawned_count])
	_serve(gold)
	check("a call once they're served", spawner.can_call_wave())


## The part customer hasn't come out yet: they keep their own time.
func _test_part_customer_to_come() -> void:
	var spawner := _build(4, [0.0, 60.0], [1, 2])
	spawner.set_part(CopterBook.book().parts[0], null, 1.0)
	spawner.start()
	await wait_frames(2)
	_serve_all(spawner)
	var size := spawner.call_wave()
	await wait_frames(3)
	check("a call with the part customer still to come", size == 2 and spawner.spawned_count == 2 + 1,
			"%d called, %d out" % [size, spawner.spawned_count])
	check("a call doesn't bring them", spawner.part_state() == CustomerSpawner.PartState.COMING)
	await _until_time(spawner, 1.1)
	check("they come at their own time", spawner.part_customer() != null)


## Two homes, one still busy: the second of the called wave comes out when it frees.
func _test_no_free_home() -> void:
	var spawner := _build(2, [0.0, 60.0, 90.0], [2, 2, 1])
	spawner.start()
	await wait_frames(2)
	var first := spawner.waiting_customers()
	_serve(first[0], true)
	# Still floating off, so their home is busy.
	_serve(first[1])
	await wait_seconds(A_WHILE)
	Sfx.reset()
	var size := spawner.call_wave()
	check("busy home: the call is still for the whole wave", size == 2, "%d" % size)
	await wait_frames(5)
	check("busy home: only one is out", spawner.spawned_count == 3 and spawner.held_over() == 1,
			"%d out, %d held" % [spawner.spawned_count, spawner.held_over()])
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			_serve(customer)
	check("busy home: no second call while one is still to come out", _wanting(spawner) == 0
			and not spawner.can_call_wave() and spawner.call_wave() == 0)
	first[1].queue_free()
	await wait_frames(5)
	check("busy home: the other comes out as it frees", spawner.spawned_count == 4
			and spawner.held_over() == 0,
			"%d out, %d held" % [spawner.spawned_count, spawner.held_over()])
	check("busy home: no counter bell for them either", Sfx.play_count(&"new_customers") == 0,
			"%d plays" % Sfx.play_count(&"new_customers"))


## Two homes, a first wave of 3: with the third held over there's no call, even with nobody
## waiting, until they've been out and served too.
func _test_held_over_from_before() -> void:
	var spawner := _build(2, [0.0, 60.0, 90.0], [3, 1, 1])
	spawner.start()
	await wait_frames(2)
	var first := spawner.waiting_customers()
	_serve_all(spawner)
	await wait_frames(5)
	check("held over: no call, though nobody is waiting", _wanting(spawner) == 0 and spawner.held_over() == 1
			and not spawner.can_call_wave() and spawner.call_wave() == 0 and spawner.spawned_count == 2,
			"%d out, %d held" % [spawner.spawned_count, spawner.held_over()])
	first[0].queue_free()
	await wait_frames(5)
	check("held over: out as a home frees", spawner.spawned_count == 3 and spawner.held_over() == 0,
			"%d out, %d held" % [spawner.spawned_count, spawner.held_over()])
	_serve_all(spawner, true)
	await wait_frames(5)
	var size := spawner.call_wave()
	check("held over: then the next wave can be called", size == 1 and spawner.spawned_count == 4,
			"%d called, %d out" % [size, spawner.spawned_count])


## Two homes, both busy from when wave 2 (of 1) is called until after wave 3 (of 2) has
## come by itself. The called one comes out first, quietly, and then wave 3's, with the bell.
func _test_still_held_at_the_next_wave() -> void:
	var spawner := _build(2, [0.0, 1.4, 1.5, 60.0], [2, 1, 2, 1])
	spawner.start()
	await wait_frames(2)
	var first := spawner.waiting_customers()
	_serve_all(spawner)
	await wait_seconds(A_WHILE)
	Sfx.reset()
	spawner.call_wave()
	await _until_time(spawner, spawner.wave_times[2] + 0.1)
	check("next wave: everyone is held", spawner.spawned_count == 2 and spawner.held_over() == 3,
			"%d out, %d held" % [spawner.spawned_count, spawner.held_over()])
	first[0].queue_free()
	await wait_frames(5)
	check("next wave: the called one comes out first, quietly", spawner.spawned_count == 3
			and spawner.held_over() == 2 and Sfx.play_count(&"new_customers") == 0,
			"%d out, %d held, %d plays" % [spawner.spawned_count, spawner.held_over(),
			Sfx.play_count(&"new_customers")])
	first[1].queue_free()
	await wait_frames(5)
	check("next wave: then one of its own, with the bell", spawner.spawned_count == 4
			and spawner.held_over() == 1 and Sfx.play_count(&"new_customers") == 1,
			"%d out, %d held, %d plays" % [spawner.spawned_count, spawner.held_over(),
			Sfx.play_count(&"new_customers")])


func _test_pay() -> void:
	_build(0, [], [])
	var deliveries := Deliveries.new()
	world.add_child(deliveries)
	var results: Array[String] = []
	deliveries.delivered.connect(func(result: String, _home: Home, _at: Vector3) -> void:
		results.append(result))
	await wait_frames(2)
	Sfx.reset()
	var at := Vector3(3, 0, 2)
	deliveries.pay_call(2, at)
	var bonus := deliveries.call_bonus
	check("a call pays the bonus for each customer", bonus > 0 and deliveries.score == 2 * bonus,
			"$%d" % deliveries.score)
	var popup := deliveries.get_node_or_null(^"Popup") as Label3D
	check("it pops up in gold over the spot", popup != null and popup.text == "+$%d" % (2 * bonus)
			and popup.modulate == deliveries.points_gain_color
			and flat(popup.global_position).is_equal_approx(at),
			"%s at %s" % [popup.text, popup.global_position] if popup else "none")
	check("it isn't a delivery", results.is_empty(), str(results))
	check("it makes no delivery sound", Sfx.play_count(&"delivery_paid") == 0
			and Sfx.play_count(&"day_won") == 0)
	deliveries.closed = true
	deliveries.last_popup_text = ""
	deliveries.pay_call(1, at)
	check("nothing once closed", deliveries.score == 2 * bonus and deliveries.last_popup_text.is_empty(),
			"$%d, \"%s\"" % [deliveries.score, deliveries.last_popup_text])


## A fresh world with [param homes] homes in a row and a spawner with the given waves,
## which start() starts.
func _build(homes: int, times: Array, sizes: Array) -> CustomerSpawner:
	if world:
		world.free()
	world = make_world(Vector3(120, 1, 60))
	for i in homes:
		add_scene(HOME_SCENE, Vector3(i * 10.0 - 35.0, 0, 0), world)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	world.add_child(spawner)
	return spawner


## Waits until [param time] seconds after the spawner's start().
func _until_time(spawner: CustomerSpawner, time: float) -> void:
	await until(func() -> bool: return spawner._elapsed >= time, 30.0)


## Serves [param customer]; with [param send_in] they're freed at once instead of floating
## off, so their home is free in a frame or two.
func _serve(customer: Character, send_in := false) -> void:
	customer.serve_by_mailbox(PACKAGE_SCENE.instantiate())
	if send_in:
		customer.queue_free()


func _serve_all(spawner: CustomerSpawner, send_in := false) -> void:
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			_serve(customer, send_in)


## How many are waiting for a package.
func _wanting(spawner: CustomerSpawner) -> int:
	return spawner.waiting_customers().filter(func(customer: Character) -> bool:
		return customer.wants_package()).size()
