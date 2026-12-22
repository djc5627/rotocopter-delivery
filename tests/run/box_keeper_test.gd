extends GameTest
## BoxKeeper: every elf has an empty box to start the day with. The first day has
## one each by the front of the post office, on clear ground an elf can walk to,
## apart from the counter, each other and the elves. Open boxes stay overnight
## where they were left (one in an elf's arms at its feet), but empty; packages,
## on the ground, in arms or on the counter, and loose items are gone. Then only
## the boxes that are missing are added, clear of those that stayed, and a new run
## starts afresh.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SEED := 4711
## In the woods, clear of the trees.
const WOODS := Vector3(-7.0, 0.0, -6.0)
const TURN := 0.6
const ELF_AT := Vector3(2.0, 0.0, 3.0)
## The board's ground (x by z), for the walk grid.
const BOUNDS := Rect2(-12, -9, 24, 15.2)
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences

var level: Node


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _load_board()
	await _first_day()
	await _one_left_in_the_woods()
	await _in_the_arms()
	await _five()
	await _spot_taken()
	await _new_run()
	await _cleared()
	RunState.reset()


func _first_day() -> void:
	var boxes := _boxes()
	var elves := get_nodes_in_group(&"players")
	check("the first day has a box for every elf", RunState.boxes.is_empty() and elves.size() == 2
			and boxes.size() == elves.size(), "%d boxes, %d elves" % [boxes.size(), elves.size()])
	check("open, empty, and there to stay", boxes.all(func(box: Package) -> bool:
			return box.is_open_box() and box.count == 0 and box.lifetime == 0.0 and box.loose_time() >= 0.0))
	await physics_frame
	var counter := get_first_node_in_group(&"package_counters") as PackageCounter
	var space := (level as Node3D).get_world_3d().direct_space_state
	var elf := elves[0] as Elf
	var radius := ((elf.get_node(^"Shape") as CollisionShape3D).shape as CapsuleShape3D).radius
	for box in boxes:
		var at := box.global_position
		check("a box at %s stands on the ground" % at, absf(at.y - box.box_size().y * 0.5) < 0.05)
		# In the clear with room for an elf, so out of the counter too.
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = SphereShape3D.new()
		(room.shape as SphereShape3D).radius = radius
		room.transform = Transform3D(Basis.IDENTITY, flat(at) + Vector3.UP * 0.5)
		room.collision_mask = BLOCKING_MASK
		check("in the open", space.intersect_shape(room, 1).is_empty())
		check("not in the creek", get_nodes_in_group(&"creeks").all(func(creek: Node) -> bool:
				return not (creek as Creek).contains(at)))
		check("at the front of the post office", at.z > counter.global_position.z - 0.5
				and flat(at - counter.global_position).length() < 4.0)
		var walk := WalkDistances.measure(space, elf.global_position, PackedVector3Array([flat(at)]), BOUNDS, radius)
		check("an elf can walk to it", walk[0] >= 0.0, "%.2f m" % walk[0])
		for other: Node3D in elves + (boxes as Array):
			if other != box:
				check("clear of %s" % other.name, flat(other.global_position - at).length() >= _keeper().starting_clearance,
						"%.2f m" % flat(other.global_position - at).length())
		for i in counter.slot_count:
			check("it isn't nearer slot %d's front than what's on it" % i,
					flat(counter.slot_position(i) + Vector3.BACK * 0.75 - at).length() > 0.75)


## A filled box left in the woods is there the next day, empty, and one more by
## the post office. Packages and loose items are gone.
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

	# The results screen's button, as the next day starts.
	var results := level.get_node("DayResults") as DayResults
	results.reload_on_play_again = false
	results.visible = true
	results._shown_for = results.arm_delay + 1.0
	results._play_again_now()
	check("it's the next day", RunState.day_index == 1, "%d" % RunState.day_index)
	check("only the box is saved", RunState.boxes.size() == 1, str(RunState.boxes))
	await _load_board()

	var boxes := _boxes()
	check("the next day: that box, and one more", boxes.size() == 2, "%d" % boxes.size())
	check("both open and empty", boxes.all(func(box: Package) -> bool: return box.is_open_box() and box.count == 0))
	check("packages and loose items are gone", level.find_children("*", "Package", true, false).size() == boxes.size())
	var near := _nearest(boxes, was_at)
	check("it's within 0.1 m of where it was", near and near.global_position.distance_to(was_at) < 0.1,
			"%s, was %s" % [near.global_position if near else null, was_at])
	check("turned the same way", near and absf(angle_difference(near.global_rotation.y, TURN)) < 0.05)
	var fresh := _thing(true)
	check("with a fresh package's collisions", near and near.collision_layer == fresh.collision_layer
			and near.collision_mask == fresh.collision_mask)
	fresh.free()
	check("the other is by the post office", boxes.any(func(box: Package) -> bool: return _at_spot(box, 0)))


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
	check("and one more", _boxes().size() == 2, "%d" % _boxes().size())


## Five boxes stay five.
func _five() -> void:
	_free_boxes()
	for i in 5:
		make_open_box(null, 0, ELF_AT + Vector3(-i, 0, 0), level)
	await _next_day()
	check("five boxes stay five", _boxes().size() == 5, "%d" % _boxes().size())


## A box left right by the first starting spot: the new one goes to the next.
func _spot_taken() -> void:
	_free_boxes()
	var near_first := _spot(0) + Vector3(0.3, 0, 0)
	make_open_box(null, 0, near_first, level)
	await _next_day()
	var boxes := _boxes()
	check("a taken spot is passed over for the next", boxes.size() == 2
			and flat(boxes[0].global_position - near_first).length() < 0.1 and _at_spot(boxes[1], 1),
			str(boxes.map(func(box: Package) -> Vector3: return box.global_position)))


func _new_run() -> void:
	_free_boxes()
	make_open_box(null, 0, WOODS, level)
	_keeper().save_boxes()
	check("setup: there's a box to forget", RunState.boxes.size() == 1)
	RunState.start_new_run(SEED)
	await _load_board()
	check("a new run starts with its own two", _boxes().size() == 2 and _at_spot(_boxes()[0], 0)
			and _at_spot(_boxes()[1], 1), "%d" % _boxes().size())


## clear_boxes() leaves a board with none, called before they're put out or after.
func _cleared() -> void:
	clear_boxes()
	check("clear_boxes() takes them away", _boxes().is_empty())
	level.free()
	level = load_level()
	clear_boxes()
	await wait_frames(5)
	check("also straight after loading", _boxes().is_empty(), "%d" % _boxes().size())


func _next_day() -> void:
	_keeper().save_boxes()
	RunState.advance()
	await _load_board()


## A fresh board in place of the last one, as the reload between days does.
func _load_board() -> void:
	if is_instance_valid(level):
		level.free()
	level = load_level()
	disable_pests()
	await wait_frames(20)


func _keeper() -> BoxKeeper:
	return level.get_node("BoxKeeper") as BoxKeeper


## Starting spot [param i], in the world.
func _spot(i: int) -> Vector3:
	return (get_first_node_in_group(&"post_office") as Node3D).to_global(_keeper().starting_spots[i])


func _at_spot(box: Package, i: int) -> bool:
	return flat(box.global_position - _spot(i)).length() < 0.05


## A lamp, not in the tree: a package, or loose.
func _thing(packed: bool) -> Package:
	var package := ItemBin.make_item(load(LAMP), load(PACKAGE_SCENE), 0.0)
	package.packed = packed
	return package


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
