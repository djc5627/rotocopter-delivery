extends GameTest
## When the two crates come, what they want and how one is won (PartCrates,
## CustomerSpawner.first_wave_over()). They come once the first wave is served or has given up,
## or the second is out, by itself or called: never before, with one of the first wave waiting
## or held over, or once the day is over. The gold customer doesn't hold them back. They stand
## beside the copter in the world's axes, and want two different open items, the same for the
## same seed. A full one wins its version at once, even with both filled on one frame, and
## part_won comes once, at the slam, whatever is freed or ends meanwhile. With nothing left to
## offer none come. Builds its own worlds: a floor, a row of Homes, a spawner and the copter.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const COPTER := "res://entities/copter/copter.tscn"
const PACKAGE := "res://entities/package/package.tscn"
const SEED := 4321
const COPTER_AT := Vector3(3, 0, 9)
## Longer than anything here takes to bring the crates.
const A_WHILE := 0.5

var world: Node3D
var spawner: CustomerSpawner
var copter: Copter
var part_crates: PartCrates
## Each part_won: [the part's id, the version's id, show_elapsed()].
var won: Array[Array] = []


func run() -> void:
	Package.seal_fragile = false
	await _all_served()
	await _all_gave_up()
	await _second_wave()
	await _held_over()
	await _one_wave()
	await _gold_waiting()
	await _day_over()
	await _orders()
	await _few_open()
	await _nothing_to_offer()
	await _filling()
	await _same_frame()
	await _day_ends_in_show()
	await _filled_too_late()
	await _freed_in_show()
	world.free()
	RunState.reset()


func _all_served() -> void:
	await _start([A_WHILE, 60.0], [2, 1])
	await wait_seconds(A_WHILE * 0.5)
	check("before the first wave: none", spawner.spawned_count == 0 and not spawner.first_wave_over() and _none())
	await until(func() -> bool: return spawner.spawned_count == 2, 2.0)
	await wait_seconds(A_WHILE)
	check("the first wave waiting: none", not spawner.first_wave_over() and _none())
	_serve(spawner.waiting_customers()[0])
	await wait_seconds(A_WHILE)
	check("one of it still waiting: none", _wanting() == 1 and not spawner.first_wave_over() and _none())
	_serve(_first_wanting())
	await wait_frames(4)
	var crates := part_crates.crates()
	check("all served: both come", crates.size() == 2 and get_nodes_in_group(PartCrate.GROUP).size() == 2)
	if crates.size() != 2:
		return
	var versions := part_crates.offer().versions
	check("they hold the part's versions, in order", part_crates.offer() == RunState.crate_offer()
			and crates[0].version == versions[0] and crates[1].version == versions[1])
	check("they want as many boxes as they're told", crates.all(func(crate: PartCrate) -> bool: return crate.count == part_crates.boxes))
	var beside := func(crate: PartCrate) -> bool:
		return crate.get_parent() == copter.get_parent() and crate.global_basis.is_equal_approx(Basis.IDENTITY)
	check("beside the copter, its parent's, however it's turned", absf(copter.global_rotation.y) > 0.5
			and crates[0].global_position.is_equal_approx(COPTER_AT + part_crates.first_offset)
			and crates[1].global_position.is_equal_approx(COPTER_AT + part_crates.second_offset)
			and crates.all(beside), "%s %s" % [crates[0].global_position, crates[1].global_position])
	# With them gone and the time still right, only having come today keeps more away.
	for crate in crates:
		crate.free()
	await wait_seconds(A_WHILE)
	check("only once a day", spawner.first_wave_over() and _none())


func _all_gave_up() -> void:
	await _start([0.0, 60.0], [2, 1], 4, 2.0)
	await until(func() -> bool: return spawner.missed > 0, 10.0)
	await until(func() -> bool: return spawner.missed == 2, 3.0)
	check("setup: they went home unserved, long before wave 2", spawner.missed == 2 and spawner.spawned_count == 2)
	await wait_frames(4)
	check("all gave up: they come", part_crates.crates().size() == 2)


## With one of the first wave still waiting.
func _second_wave() -> void:
	await _start([0.0, 1.0], [1, 1])
	await wait_seconds(0.8)
	check("second wave to come: none", spawner.spawned_count == 1 and _none())
	await until(func() -> bool: return spawner.spawned_count == 2, 2.0)
	await wait_frames(4)
	check("second wave by itself: they come", _wanting() == 2 and part_crates.crates().size() == 2)
	await _start([0.0, 60.0], [1, 1])
	await wait_seconds(A_WHILE)
	check("second wave not called yet: none", _none())
	check("setup: it can be called", spawner.call_wave() == 1)
	await wait_frames(4)
	check("second wave called: they come", _wanting() == 2 and part_crates.crates().size() == 2)


func _held_over() -> void:
	await _start([0.0, 60.0], [2, 1], 1)
	var first := _first_wanting()
	_serve(first)
	await wait_seconds(A_WHILE)
	check("nobody waiting but one held over: none", _wanting() == 0 and spawner.held_over() == 1
			and not spawner.first_wave_over() and _none())
	first.queue_free()
	await until(func() -> bool: return _wanting() == 1, 2.0)
	_serve(_first_wanting())
	await wait_frames(4)
	check("once they're served too: they come", part_crates.crates().size() == 2)


func _one_wave() -> void:
	await _start([0.0], [1])
	await wait_seconds(A_WHILE)
	check("a day of one wave, waiting: none", not spawner.first_wave_over() and _none())
	_serve(_first_wanting())
	await wait_frames(4)
	check("a day of one wave, served: they come", part_crates.crates().size() == 2)


func _gold_waiting() -> void:
	await _start([0.0, 60.0], [1, 1], 4, 0.0, func() -> void: spawner.set_part(CopterBook.book().parts[0], null, 0.0))
	var gold := spawner.part_customer()
	check("gold and one of the first wave waiting: none", gold != null and _wanting() == 2 and _none())
	for customer in spawner.waiting_customers():
		if customer != gold:
			_serve(customer)
	await wait_frames(4)
	check("only gold waiting: they come", spawner.part_customer() == gold and _wanting() == 1
			and part_crates.crates().size() == 2)


func _day_over() -> void:
	await _start([0.0, 60.0], [1, 1])
	spawner.stop()
	_serve(_first_wanting())
	await wait_seconds(A_WHILE)
	check("the day is over: none, though the first wave is too", spawner.first_wave_over() and _none())


func _orders() -> void:
	var seen := {}
	for i in 12:
		var items := await _items_of(SEED + i)
		var open := DayDemand.open_items(RunState.day_index)
		check("seed %d: two different open items" % (SEED + i), items.size() == 2 and items[0] != items[1]
				and open.has(items[0]) and open.has(items[1]), _ids(items))
		if i < 3:
			check("seed %d: the same again" % (SEED + i), await _items_of(SEED + i) == items)
		seen[_ids(items)] = true
	check("other seeds, other orders", seen.size() > 2, str(seen.keys()))


func _items_of(run_seed: int) -> Array[DeliveryItem]:
	await _start([0.0, 60.0], [0, 1], 1, 0.0, Callable(), run_seed)
	var items: Array[DeliveryItem] = []
	for crate in part_crates.crates():
		items.append(crate.item)
	return items


## Without a place only two items are open: each crate has one of them.
func _few_open() -> void:
	RunState.forced_place = &""
	var items := await _items_of(SEED)
	var open := DayDemand.open_items(RunState.day_index)
	RunState.forced_place = &"beetle_rocks"
	check("two open: one each", open.size() == 2 and items.size() == 2 and items[0] != items[1], _ids(items))


func _nothing_to_offer() -> void:
	# Past the days that have a part of their own.
	var win_all := func(but: int) -> void:
		RunState.day_index = CopterBook.book().parts.size()
		var with_versions := CopterBook.book().parts.filter(func(part: CopterPart) -> bool: return not part.versions.is_empty())
		for part: CopterPart in with_versions.slice(but):
			RunState.win_part(part.id, part.versions[0].id)
	await _start([0.0, 60.0], [0, 1], 1, 0.0, win_all.bind(1))
	check("one part left: they come", part_crates.offer() != null and part_crates.crates().size() == 2)
	await _start([0.0, 60.0], [0, 1], 1, 0.0, win_all.bind(0))
	await wait_seconds(A_WHILE)
	check("nothing left to offer: none", spawner.first_wave_over() and part_crates.offer() == null and _none())


func _filling() -> void:
	await _start_landed()
	var crates := part_crates.crates()
	var part := part_crates.offer()
	check("nothing won yet", RunState.part_level(part.id) != RunState.PART_FINE and not part_crates.is_showing()
			and part_crates.won_part() == null)
	crates[0].take(_box(crates[0].item))
	for i in part_crates.boxes - 1:
		crates[1].take(_box(crates[1].item))
	await wait_seconds(A_WHILE)
	check("both part filled: nothing won", RunState.versions.is_empty() and part_crates.crates().size() == 2
			and crates[0].is_open() and crates[1].is_open())
	crates[1].take(_box(crates[1].item))
	check("full: won at once, in its version", RunState.part_level(part.id) == RunState.PART_FINE
			and RunState.versions.get(part.id) == part.versions[1].id, str(RunState.versions))
	check("full: the other gives its box back and is shut", crates[0].count_in() == 0 and not crates[0].is_open()
			and _lying(crates[0].item) == 1)
	check("full: the show is on, the part not on yet", part_crates.is_showing() and won.is_empty()
			and part_crates.full_crate() == crates[1] and part_crates.won_part() == part
			and part_crates.won_version() == part.versions[1])
	await _until_show(crates[1].box_hop_time * 0.5)
	check("the box hops in first", not world.has_node("CrateBits"))
	await _until_show(crates[1].box_hop_time)
	check("then it bursts", world.has_node("CrateBits"))
	await _until_show(part_crates.slam_time - 0.1)
	check("not on just before the slam", won.is_empty())
	await _until_show(part_crates.slam_time)
	check("part_won at the slam", won.size() == 1 and won[0][0] == part.id and won[0][1] == part.versions[1].id
			and absf(won[0][2] - part_crates.slam_time) < 0.03, str(won))
	await _until_show(part_crates.float_time - 0.1)
	check("the other still stands", is_instance_valid(crates[0]) and crates[0].covers(crates[0].global_position))
	await _until_show(part_crates.float_time)
	check("then it floats off", is_instance_valid(crates[0]) and not crates[0].covers(crates[0].global_position))
	var leaving := crates[0].swell_time + crates[0].rise_time
	await _until_show(part_crates.show_time)
	check("the show ends", not part_crates.is_showing() and part_crates.show_elapsed() > 0.0)
	await wait_seconds(leaving + A_WHILE)
	check("both gone, and part_won came once", _none() and won.size() == 1, str(won))


## The last box of each lands on one frame.
func _same_frame() -> void:
	await _start_landed()
	var crates := part_crates.crates()
	var last: Array[Package] = []
	for crate in crates:
		for i in part_crates.boxes - 1:
			crate.take(_box(crate.item))
		var box := _box(crate.item, crate.global_position + Vector3(0, 0, 1.1))
		box.in_arms = true
		last.append(box)
	await wait_seconds(A_WHILE)
	check("setup: each is one short, that box beside it", crates.all(func(crate: PartCrate) -> bool:
			return crate.is_open() and crate.count_in() == part_crates.boxes - 1))
	for box in last:
		box.in_arms = false
	await wait_frames(3)
	check("both at once: one is full, the other shut", crates[0].count_in() + crates[1].count_in() == part_crates.boxes
			and not crates[0].is_open() and not crates[1].is_open(), "%d and %d" % [crates[0].count_in(), crates[1].count_in()])
	var full := part_crates.full_crate()
	var other := crates[1] if full == crates[0] else crates[0]
	check("both at once: all the other's boxes are out", _lying(other.item) == part_crates.boxes, "%d" % _lying(other.item))
	var version := part_crates.won_version()
	await wait_seconds(part_crates.show_time + A_WHILE)
	check("both at once: one version won, and once", RunState.versions.size() == 1 and won.size() == 1
			and won[0][1] == version.id and RunState.has_version(version.id), "%s, %s" % [RunState.versions, won])


func _day_ends_in_show() -> void:
	await _start_landed()
	var other := part_crates.crates()[1]
	_fill(part_crates.crates()[0])
	await _until_show(part_crates.slam_time * 0.5)
	spawner.stop()
	check("setup: the day ends before the slam", won.is_empty())
	await wait_seconds(part_crates.show_time + A_WHILE)
	check("the day ends in the show: it goes on", won.size() == 1 and RunState.versions.size() == 1
			and not is_instance_valid(other), str(won))


func _filled_too_late() -> void:
	await _start_landed()
	spawner.stop()
	_fill(part_crates.crates()[0])
	await wait_seconds(part_crates.slam_time + A_WHILE)
	check("filled once the day is over: nothing won", won.is_empty() and RunState.versions.is_empty()
			and not part_crates.is_showing(), str(won))


func _freed_in_show() -> void:
	for gone: String in ["full", "other", "copter", "other, before"]:
		await _start_landed()
		var crates := part_crates.crates()
		if gone == "other, before":
			crates[1].free()
		_fill(crates[0])
		await wait_frames(3)
		match gone:
			"full":
				crates[0].free()
			"other":
				crates[1].free()
			"copter":
				copter.free()
		await wait_seconds(part_crates.show_time + A_WHILE)
		check("freed (%s): part_won still comes, once" % gone, won.size() == 1 and RunState.versions.size() == 1, str(won))


## A fresh world and run, a few frames after its day has started: [param homes] homes and these
## waves, one customer to a home, who wait [param patience] seconds (0: forever).
## [param before] is called just before the day starts.
func _start(times: Array, sizes: Array, homes := 4, patience := 0.0, before := Callable(), run_seed := SEED) -> void:
	if is_instance_valid(world):
		world.free()
	won.clear()
	RunState.start_new_run(run_seed)
	world = make_world()
	for i in homes:
		add_scene(HOME_SCENE, Vector3(i * 10.0 - 15.0, 0, -8), world)
	copter = (load(COPTER) as PackedScene).instantiate() as Copter
	copter.position = COPTER_AT
	copter.rotation.y = 1.0
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	spawner.patience = patience
	part_crates = PartCrates.new()
	part_crates.part_won.connect(func(part: CopterPart, version: PartVersion) -> void:
		won.append([part.id, version.id, part_crates.show_elapsed()]))
	# Before the others, which it has to find by itself.
	world.add_child(part_crates)
	world.add_child(spawner)
	world.add_child(copter)
	if before.is_valid():
		before.call()
	spawner.start()
	await wait_frames(4)


## A fresh world in which both crates have just landed.
func _start_landed() -> void:
	await _start([0.0, 60.0], [0, 1], 1)
	for crate in part_crates.crates():
		crate.drop_time = 0.1
	await until(func() -> bool:
		return part_crates.crates().size() == 2 and part_crates.crates().all(func(crate: PartCrate) -> bool: return crate.is_open()), 3.0)


func _fill(crate: PartCrate) -> void:
	while crate.is_open():
		crate.take(_box(crate.item))


## A sealed box lying at [param at] that never ages: far from the crates unless told.
func _box(item: DeliveryItem, at := Vector3(-20, 0, 15)) -> Package:
	var box := (load(PACKAGE) as PackedScene).instantiate() as Package
	box.lifetime = 0.0
	box.item = item
	box.packed = true
	box.position = at + Vector3.UP * (box.body_size().y * 0.5 + 0.02)
	world.add_child(box)
	box.release()
	return box


func _until_show(time: float) -> void:
	await until(func() -> bool: return part_crates.show_elapsed() >= time, 10.0)
	await wait_frames(1)


## How many boxes of [param item] there are.
func _lying(item: DeliveryItem) -> int:
	return get_nodes_in_group(&"packages").filter(func(node: Node) -> bool: return (node as Package).item == item).size()


func _none() -> bool:
	return part_crates.crates().is_empty() and get_nodes_in_group(PartCrate.GROUP).is_empty()


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE) as PackedScene).instantiate() as Package)


func _wanting() -> int:
	return spawner.waiting_customers().filter(func(customer: Character) -> bool: return customer.wants_package()).size()


func _first_wanting() -> Character:
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			return customer
	return null


func _ids(items: Array[DeliveryItem]) -> String:
	return "+".join(items.map(func(item: DeliveryItem) -> String: return String(item.id)))
