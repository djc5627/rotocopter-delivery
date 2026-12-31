extends GameTest
## The race on the real board: no crates in the morning, and none while the first wave waits.
## Once it's served, two come down beside the copter, for two boxes each on Monday. Player 1
## hands in one by hand and throws the other, the part goes on in the version its crate held,
## and both elves can do what it does there and then. On Tuesday's board it's all still there,
## with the other part to win, and the evening after names no part but one won that day. The
## copter stands clear of every path, both bridges, the elves' starting places and the
## raider's ways in, and an elf can walk all round it.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SEED := 2024
## An elf's radius and some room, in m.
const ELF_ROOM := 0.4

var level: Node
var spawner: CustomerSpawner
var copter: Copter
var crates: PartCrates
var p1: Elf
var p2: Elf


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	# Hold to lob first, so what it does shows on the board.
	RunState.part_order.assign([&"propeller", &"engine"])
	await _load_board()
	await _test_win()
	_test_out_of_the_way()
	level.free()
	RunState.advance()
	await _load_board()
	await _test_tuesday()
	level.free()
	RunState.reset()


func _test_win() -> void:
	(level.find_children("*", "ThiefSpawner", true, false)[0] as ThiefSpawner).set_physics_process(false)
	check("the copter is all scrap", copter.has_part(&"propeller") and copter.shown_version(&"propeller") == &""
			and RunState.copter_points() == 4)
	var day := level.get_node(^"Day") as Day
	day.start_now()
	await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 10.0)
	await wait_seconds(1.0)
	check("the first wave waits: no crates", _crates_there() == 0 and not spawner.first_wave_over())
	for customer in spawner.waiting_customers():
		customer.serve_by_mailbox(_box(customer.wanted_item))
	await until(func() -> bool: return crates.crates().size() == 2 and crates.crates()[0].is_open(), 6.0)
	check("it's served: two crates for Monday's two boxes", crates.crates().size() == 2
			and crates.crates().all(func(crate: PartCrate) -> bool: return crate.is_open() and crate.count == 2),
			"%d" % _crates_there())
	if crates.crates().size() != 2:
		return
	check("beside the copter", crates.crates().all(func(crate: PartCrate) -> bool:
			return absf(crate.global_position.x - copter.global_position.x) < 3.0))
	var full := crates.crates()[0]
	check("setup: it holds Hold to lob", full.version.id == &"lob" and not p1.can_lob)

	p1.global_position = full.global_position + Vector3(0, 0.1, 1.3)
	p1.rotation.y = 0.0
	p1.velocity = Vector3.ZERO
	p1._pick_up(_box(full.item))
	await wait_frames(3)
	await _press(&"p1_grab")
	check("by hand: one is in", full.count_in() == 1 and not p1.is_carrying(), "%d in" % full.count_in())
	p1.global_position = full.global_position + Vector3(0, 0.1, p1.free_throw_distance)
	p1._pick_up(_box(full.item))
	await wait_frames(3)
	await _press(&"p1_use")
	check("thrown: it's full, and the part is won", await until(func() -> bool: return RunState.has_version(&"lob"), 3.0))
	check("but not on yet", not p1.can_lob and copter.shown_version(&"propeller") == &"")
	await until(func() -> bool: return copter.shown_version(&"propeller") == &"lob", 3.0)
	await wait_frames(1)
	check("the part is on, and both can lob", copter.shown_version(&"propeller") == &"lob" and p1.can_lob and p2.can_lob)
	await until(func() -> bool: return _crates_there() == 0, 6.0)
	check("both crates are gone, and no more come", _crates_there() == 0 and crates.won_part().id == &"propeller")
	# The first wave was served without the day counting it: only the crates' could have.
	check("the copter's boxes are no customers' and pay nothing", day.served == 0
			and day.deliveries.score == 0, "%d served, $%d" % [day.served, day.deliveries.score])

	# What it does, on the board: over the yellow cottage.
	var box := _box(load("res://data/items/fishbowl.tres") as DeliveryItem)
	p1.global_position = Vector3(-11.6, 0.1, -4.0)
	p1._pick_up(box)
	await wait_frames(3)
	Input.action_press(&"p1_use")
	await wait_seconds(p1.lob().aim_after + 0.1)
	check("holding Use aims", p1.lob().is_aiming())
	Input.action_release(&"p1_use")
	await wait_frames(3)
	check("letting go lobs it", not p1.is_carrying() and is_instance_valid(box) and box.is_flying() and box.lobbed)
	await _check_evening("Hold to lob! Throw a box anywhere.")


func _test_tuesday() -> void:
	check("Tuesday: none in the morning", _crates_there() == 0)
	check("Tuesday: the part is on the copter", copter.shown_version(&"propeller") == &"lob"
			and copter.shown_level(&"engine") == RunState.PART_SCRAP)
	check("Tuesday: both can still lob", p1.can_lob and p2.can_lob)
	check("Tuesday: the engine is offered, for three boxes each", crates.offer() == CopterBook.book().part(&"engine")
			and crates.boxes == 3, "%d boxes" % crates.boxes)
	(level.get_node(^"Day") as Day).start_now()
	await wait_frames(2)
	await _check_evening("")


## Ends the day: the results name the part won today, and only that ([param words]).
func _check_evening(words: String) -> void:
	var results := level.get_node(^"DayResults") as DayResults
	(level.get_node(^"Day") as Day).end_day(true)
	check("the results come", await until(results.is_showing, 6.0))
	var card := results.copter_card()
	check("the results say \"%s\", under the copter with the propeller won" % words, card.won_text() == words
			and card.copter() != null and card.copter().shown_version(&"propeller") == &"lob", "\"%s\"" % card.won_text())


func _crates_there() -> int:
	return get_nodes_in_group(PartCrate.GROUP).size()


func _box(item: DeliveryItem) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = true
	return package


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_frames(4)
	Input.action_release(action)
	await wait_frames(2)


func _test_out_of_the_way() -> void:
	# With an elf's room to spare, on every line that has to stay open.
	var layout := (level.find_children("*", "LayoutLoader", true, false)[0] as LayoutLoader).current()
	var lines := {}
	for strip in layout.get_node("Paths").get_children():
		var node := strip as Node3D
		var half: float = node.get("length") * 0.5
		lines["path " + node.name] = [node.global_position - node.global_basis.z * half,
				node.global_position + node.global_basis.z * half]
	for bridge: String in ["SideBridge", "FrontBridge"]:
		var node := layout.get_node("Obstacles/" + bridge) as Node3D
		lines[bridge] = [node.global_position - node.global_basis.x * 2.5,
				node.global_position + node.global_basis.x * 2.5]
	var shelf := (get_first_node_in_group(&"package_counters") as Node3D).global_position
	for i in layout.thief_edges.size():
		lines["raider's way in %d" % i] = [layout.thief_edges[i], layout.thief_gates[i]]
		lines["raider to the shelf %d" % i] = [layout.thief_gates[i], shelf]
	for spot in layout.elf_spawns():
		lines["start " + spot.name] = [spot.global_position, spot.global_position + Vector3.BACK * 0.1]
	for bin in get_nodes_in_group(&"item_bins"):
		var at := (bin as Node3D).global_position
		lines["bin " + bin.name] = [at, at + Vector3.BACK]
	for name: String in lines:
		var line: Array = lines[name]
		check("the copter is clear of: %s" % name, not _hits_copter(line[0], line[1]))
	check("setup: a line through the copter does hit it",
			_hits_copter(copter.global_position + Vector3.RIGHT * 4.0, copter.global_position + Vector3.LEFT * 4.0))
	# Round it, a little further out than its body.
	var corners: Array[Vector3] = []
	var shape := (copter.get_node("Body/Shape") as CollisionShape3D).shape as BoxShape3D
	var reach := shape.size * 0.5 + Vector3.ONE * (ELF_ROOM + 0.05)
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
		corners.append(copter.to_global(corner * Vector3(reach.x, 0, reach.z)))
	var open := true
	for i in 4:
		open = open and _first_hit(corners[i], corners[(i + 1) % 4]) == null
	check("an elf can walk all round it", open)


func _hits_copter(from: Vector3, to: Vector3) -> bool:
	var body := copter.get_node("Body")
	var query := _sweep(from, to)
	for hit in copter.get_world_3d().direct_space_state.intersect_shape(query, 64):
		if hit.collider == body:
			return true
	return false


## The first wall an elf-sized box along the line touches, or null.
func _first_hit(from: Vector3, to: Vector3) -> Node:
	var hits := copter.get_world_3d().direct_space_state.intersect_shape(_sweep(from, to), 64)
	return hits[0].collider as Node if not hits.is_empty() else null


## A box as wide as an elf lying along the line, off the ground.
func _sweep(from: Vector3, to: Vector3) -> PhysicsShapeQueryParameters3D:
	var along := flat(to - from)
	var box := BoxShape3D.new()
	box.size = Vector3(ELF_ROOM * 2.0, 0.4, along.length() + ELF_ROOM * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = Transform3D(Basis.looking_at(along.normalized()), (flat(from) + flat(to)) * 0.5 + Vector3.UP * 0.5)
	return query


func _load_board() -> void:
	level = load_level()
	await wait_frames(4)
	disable_pests()
	spawner = level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	copter = get_first_node_in_group(Copter.GROUP) as Copter
	crates = level.get_node(^"PartCrates") as PartCrates
	check("no crates on the first frames", _crates_there() == 0)
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			p1 = node
		else:
			p2 = node
