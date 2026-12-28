extends GameTest
## BoxKeeper: the first day has no boxes. Open boxes stay overnight
## where they were left (one in an elf's arms at its feet), but empty; packages,
## on the ground, in arms or on the counter, and loose items are gone. A box on a
## slot of the shelf or the table comes back on that slot, or on the ground in
## front of it if it can't. The packing table's own new box costs nothing more when one was
## kept on it. A new run starts with none.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SEED := 4711
## In the woods, clear of the trees.
const WOODS := Vector3(-7.0, 0.0, -6.0)
const TURN := 0.6
const ELF_AT := Vector3(2.0, 0.0, 3.0)

var level: Node


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _load_board()
	await _first_day()
	await _one_left_in_the_woods()
	await _in_the_arms()
	await _five()
	await _on_slots()
	await _kept_on_the_table()
	await _slot_gone_or_taken()
	await _new_run()
	RunState.reset()


func _first_day() -> void:
	check("the first day has no boxes", RunState.boxes.is_empty() and _boxes().is_empty(), "%d boxes" % _boxes().size())
	var wood := (get_first_node_in_group(&"post_office") as Node3D).get_node(^"WoodBin") as ItemBin
	check("but wood to make one for each elf", wood.stock() >= get_nodes_in_group(&"players").size(), "%d wood" % wood.stock())


## A filled box left in the woods is there the next day, empty, and no other.
## Packages and loose items are gone.
func _one_left_in_the_woods() -> void:
	_free_boxes()
	var left := make_open_box(load(LAMP), 2, WOODS, level)
	left.rotation.y = TURN
	var counter := get_first_node_in_group(&"package_counters") as PackageCounter
	check("setup: a package on slot 1", counter.add_package_at(_thing(true), 1))
	for packed: bool in [true, false]:
		var thing := _thing(packed)
		level.add_child(thing)
		thing.global_position = ELF_AT + Vector3(1.0 if packed else -1.0, 0.3, 1.0)
		thing.release()
	var table := get_first_node_in_group(&"packing_tables") as PackingTable
	check("setup: a lamp on the table", table.place(_thing(false)))
	(get_first_node_in_group(&"players") as Elf)._pick_up(_thing(true))
	await wait_frames(20)
	var was_at := left.global_position

	# As the evening's last screen starts the next day.
	var evening := level.get_node("Evening") as Evening
	evening.reload_on_next_day = false
	evening._start_next_day()
	check("it's the next day", RunState.day_index == 1, "%d" % RunState.day_index)
	check("only the box is saved", RunState.boxes.size() == 1, str(RunState.boxes))
	await _load_board()

	var boxes := _boxes()
	check("the next day: that box, and no more", boxes.size() == 1, "%d" % boxes.size())
	check("open and empty", boxes.all(func(box: Package) -> bool: return box.is_open_box() and box.count == 0))
	check("packages and loose items are gone", level.find_children("*", "Package", true, false).size() == boxes.size())
	var near := _nearest(boxes, was_at)
	check("it's within 0.1 m of where it was", near and near.global_position.distance_to(was_at) < 0.1,
			"%s, was %s" % [near.global_position if near else null, was_at])
	check("turned the same way", near and absf(angle_difference(near.global_rotation.y, TURN)) < 0.05)
	var fresh := _thing(true)
	check("with a fresh package's collisions", near and near.collision_layer == fresh.collision_layer
			and near.collision_mask == fresh.collision_mask)
	fresh.free()


## A box in an elf's arms is set down where the elf stood.
func _in_the_arms() -> void:
	_free_boxes()
	var elf := get_first_node_in_group(&"players") as Elf
	elf.global_position = ELF_AT
	elf._pick_up(make_open_box(load(LAMP), 3, WOODS, level))
	await wait_frames(20)
	var elf_at := elf.global_position
	await _next_day()
	check("one box saved out of the arms", RunState.boxes.size() == 1, str(RunState.boxes))
	var dropped := _nearest(_boxes(), elf_at)
	check("it's where the elf stood, empty", dropped and flat(dropped.global_position - elf_at).length() < 0.1
			and dropped.count == 0 and dropped.global_position.y < 0.4,
			"%s, stood %s" % [dropped.global_position if dropped else null, elf_at])
	check("and no more", _boxes().size() == 1, "%d" % _boxes().size())


## Five boxes stay five.
func _five() -> void:
	_free_boxes()
	for i in 5:
		make_open_box(null, 0, ELF_AT + Vector3(-i, 0, 0), level)
	await _next_day()
	check("five boxes stay five", _boxes().size() == 5, "%d" % _boxes().size())


## A box on the shelf's last slot, one on the table and one on the ground each come
## back empty where they were. An item and a package on the shelf don't.
func _on_slots() -> void:
	_free_boxes()
	var last := _shelf().slot_count - 1
	check("setup: things on the shelf and the table", _shelf().place(_thing(false), 0)
			and _shelf().place(_thing(true), 1) and _shelf().place(_filled_box(), last)
			and _table().place(_filled_box(), 0))
	make_open_box(load(LAMP), 2, WOODS, level)
	await wait_frames(20)
	await _next_day()
	check("slots: three boxes are saved", RunState.boxes.size() == 3, str(RunState.boxes))
	check("slots: three boxes, all empty, and nothing else", _boxes().size() == 3
			and _boxes().all(func(box: Package) -> bool: return box.count == 0)
			and level.find_children("*", "Package", true, false).size() == 3, "%d boxes" % _boxes().size())
	for i in last:
		check("slots: slot %d of the shelf is free" % i, _shelf().thing_at(i) == null)
	for slots: ItemSlots in [_shelf(), _table()]:
		var i := last if slots == _shelf() else 0
		var box := slots.thing_at(i)
		check("slots: the box is back on the %s" % slots.name, box != null and box.is_open_box()
				and flat(box.global_position - slots.slot_position(i)).length() < 0.05
				and box.global_position.y > slots.slot_position(i).y, str(slots.things()))
		check("slots: it can be taken off the %s" % slots.name, box != null and slots.take(box) == box
				and box.is_in_group(&"packages") and box.collision_layer != 0)
	var on_ground := _nearest(_boxes(), WOODS)
	check("slots: the one on the ground is where it was", on_ground
			and flat(on_ground.global_position - WOODS).length() < 0.1)


## The table keeps its box overnight, and no wood is taken for a new one. With none kept
## there, one is.
func _kept_on_the_table() -> void:
	RunState.start_new_run(SEED)
	for kept: bool in [true, false]:
		_free_boxes()
		check("setup: a box on the table", _table().place(_filled_box(), 0) if kept else _table().is_empty())
		_keeper().save_boxes()
		RunState.advance()
		await _load_board(true)
		await wait_seconds(_table().refill_time + 0.2)
		var wood := (get_first_node_in_group(&"post_office") as Node3D).get_node(^"WoodBin") as ItemBin
		check("a box kept on the table: %s: one there, for %d wood" % [kept, int(not kept)], _boxes().size() == 1
				and _table().current() != null and wood.stock() == wood.start_stock - int(not kept),
				"%d boxes, %d wood" % [_boxes().size(), wood.stock()])
	RunState.start_new_run(SEED)
	await _load_board()


## Saved from a slot that's taken, or isn't there, the next day: on the ground in
## front of where it was.
func _slot_gone_or_taken() -> void:
	_free_boxes()
	check("setup: a box on the shelf and one on the table", _shelf().place(_filled_box(), 0)
			and _table().place(_filled_box(), 0))
	_keeper().save_boxes()
	var shelf_path := level.get_path_to(_shelf())
	for entry in RunState.boxes.duplicate():
		if entry["slots"] == shelf_path:
			# The same slot twice: the second one finds it taken.
			RunState.boxes.append(entry.duplicate())
		else:
			entry["slots"] = NodePath("Gone/PackingTable")
	# Not advance(): past Friday a new run starts, with no boxes.
	RunState.day_index = 1
	await _load_board()
	check("no slot: all three are there", _boxes().size() == 3, "%d" % _boxes().size())
	check("no slot: the first has the shelf's slot", _shelf().thing_at(0) != null)
	check("no slot: the table is empty", _table().is_empty())
	for slots: ItemSlots in [_shelf(), _table()]:
		var front := slots.slot_position(0) + slots.global_basis.z * _keeper().slot_front
		var loose := _boxes().filter(func(box: Package) -> bool: return box.is_in_group(&"packages"))
		var box := _nearest(loose, front)
		check("no slot: one lies on the ground in front of the %s" % slots.name, box
				and flat(box.global_position - front).length() < 0.15 and box.global_position.y < 0.4
				and box.loose_time() >= 0.0, "%s, wanted %s" % [box.global_position if box else null, front])


func _new_run() -> void:
	_free_boxes()
	make_open_box(null, 0, WOODS, level)
	_keeper().save_boxes()
	check("setup: there's a box to forget", RunState.boxes.size() == 1)
	RunState.start_new_run(SEED)
	await _load_board()
	check("a new run starts with none", _boxes().is_empty(), "%d" % _boxes().size())


func _next_day() -> void:
	_keeper().save_boxes()
	RunState.advance()
	await _load_board()


## A fresh board in place of the last one, as the reload between days does. The table makes
## no boxes there unless [param refilling].
func _load_board(refilling := false) -> void:
	if is_instance_valid(level):
		level.free()
	level = load_level()
	disable_pests()
	await process_frame
	_table().set_physics_process(refilling)
	await wait_frames(20)


func _keeper() -> BoxKeeper:
	return level.get_node("BoxKeeper") as BoxKeeper


## A lamp, not in the tree: a package, or loose.
func _thing(packed: bool) -> Package:
	var package := ItemBin.make_item(load(LAMP), load(PACKAGE_SCENE), 0.0)
	package.packed = packed
	return package


## An open box of two lamps, not in the tree.
func _filled_box() -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.open = true
	box.item = load(LAMP)
	box.count = 2
	return box


func _shelf() -> PackageCounter:
	return get_first_node_in_group(&"package_counters") as PackageCounter


func _table() -> PackingTable:
	return get_first_node_in_group(&"packing_tables") as PackingTable


func _free_boxes() -> void:
	for box in _boxes():
		box.free()


func _boxes() -> Array[Package]:
	var found: Array[Package] = []
	for node in level.find_children("*", "Package", true, false):
		if (node as Package).is_open_box():
			found.append(node)
	return found


func _nearest(boxes: Array[Package], to: Vector3) -> Package:
	var best: Package = null
	for box in boxes:
		if best == null or box.global_position.distance_to(to) < best.global_position.distance_to(to):
			best = box
	return best
