extends GameTest
## The race on the real board: from the countdown the day has a part customer; player 1
## hands them their order, the part flies to the copter and fits itself, its name pops
## up once, and the elves have its boost. On Tuesday's board it's all still there. The
## copter stands clear of every path, both bridges, the elves' starting places and the
## raider's ways in, and an elf can walk all round it.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SEED := 2024
## An elf's radius and some room, in m.
const ELF_ROOM := 0.45

var level: Node
var spawner: CustomerSpawner
var copter: Copter
var p1: Elf
var p2: Elf


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	# The wheels first, so the boost shows in how fast they walk.
	RunState.part_order.assign([&"wheels", &"engine", &"propeller", &"horn"])
	await _load_board()
	await _test_win()
	_test_out_of_the_way()
	level.free()
	RunState.finish_day(RunState.make_record("Monday", 0, 0, 0, 0))
	RunState.advance()
	await _load_board()
	_test_tuesday()
	RunState.reset()


func _test_win() -> void:
	var own_speed := p1.walk_speed
	var part := CopterBook.book().part(&"wheels")
	check("in the countdown: the day has a part customer for the wheels",
			spawner.part_state() == CustomerSpawner.PartState.COMING and spawner.part_offer() == part
			and spawner.part_order() != null)
	check("the copter has no parts yet", not copter.has_part(&"wheels"))

	var said: Array[String] = []
	var listen := func(node: Node) -> void:
		if node is Label3D and copter.is_ancestor_of(node):
			said.append((node as Label3D).text)
	node_added.connect(listen)
	# Now, not a minute and a half in.
	spawner._part_time = 0.0
	(level.find_children("*", "Day", true, false)[0] as Day).start_now()
	(level.find_children("*", "ThiefSpawner", true, false)[0] as ThiefSpawner).enabled = false
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	var customer := spawner.part_customer()
	check("the part customer is out", customer != null)
	if customer == null:
		return
	await wait_seconds(customer.come_out_time)

	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = customer.wanted_item
	package.packed = true
	var out := flat(customer.global_position - Home.of_customer(customer).global_position).normalized()
	p1.global_position = customer.global_position + out * 0.9
	p1.look_at(Vector3(customer.global_position.x, 0, customer.global_position.z))
	p1._pick_up(package)
	await wait_frames(3)
	Input.action_press("p1_grab")
	await wait_frames(6)
	Input.action_release("p1_grab")
	check("they have their order", customer.has_package)
	check("the part is won", spawner.part_state() == CustomerSpawner.PartState.WON
			and RunState.part_level(&"wheels") == RunState.PART_FINE)
	check("every elf walks faster at once", is_equal_approx(p1.walk_speed, own_speed * part.fine_amount)
			and p2.walk_speed == p1.walk_speed, "%.2f, was %.2f" % [p1.walk_speed, own_speed])
	check("the part isn't on the copter until it gets there", not copter.has_part(&"wheels"))
	await wait_seconds(copter.fly_delay + copter.fly_time * 0.5)
	check("half way: still flying", not copter.has_part(&"wheels") and said.is_empty())
	await wait_seconds(copter.fly_time * 0.5 + 0.1)
	check("it lands in its place", copter.has_part(&"wheels") and not copter.has_part(&"engine"))
	await wait_seconds(copter.land_time + 0.1)
	check("and sits there at its own size", copter.part_model(&"wheels").scale.is_equal_approx(Vector3.ONE),
			str(copter.part_model(&"wheels").scale))
	check("its name and what it does pop up once",
			said == (["Wheels! You walk faster."] as Array[String]), str(said))
	node_added.disconnect(listen)


func _test_tuesday() -> void:
	var scene_elf := (load("res://entities/elf/elf.tscn") as PackedScene).instantiate() as Elf
	var boosted := scene_elf.walk_speed * CopterBook.book().part(&"wheels").fine_amount
	scene_elf.free()
	check("Tuesday: the wheels are on the copter", copter.has_part(&"wheels") and not copter.has_part(&"engine"))
	check("Tuesday: the elves still walk faster, no more than on Monday",
			is_equal_approx(p1.walk_speed, boosted), "%.2f, want %.2f" % [p1.walk_speed, boosted])
	check("Tuesday: the next part is offered", spawner.part_offer() == CopterBook.book().part(&"engine"))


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
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			p1 = node
		else:
			p2 = node
