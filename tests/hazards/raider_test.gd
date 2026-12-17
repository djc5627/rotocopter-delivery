extends GameTest
## The raider: the board thief only raids the counter (plus shelves and parked
## carts), never a box lying loose, which it leaves to the pests. Both layouts
## send it in on the post office's side of the board, and its spawner always
## picks the way in whose gate is farthest from the elves.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const LAMP := "res://data/items/lamp.tres"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const LAYOUTS := ["res://levels/greybox_board/layouts/split.tscn",
		"res://levels/greybox_board/layouts/open.tscn"]
const COUNTER_AT := Vector3(0, 0, 15)
const EDGE := Vector3(9, 0, 18)
const GATE := Vector3(6, 0, 18)
const AREA := Rect2(-8, 12, 16, 12)

var world: Node3D


func run() -> void:
	await _ignores_loose()
	_gates_by_the_post_office()
	await _farthest_gate()


func _ignores_loose() -> void:
	await _build_world()
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	world.add_child(counter)
	await wait_frames(1)
	counter.add_package(_box())
	await wait_frames(2)
	var on_counter := counter.packages()[0]
	var thief: BoardThief = (load(THIEF_SCENE) as PackedScene).instantiate()
	world.add_child(thief)
	check("the raider doesn't take loose boxes by default", not thief.takes_loose)
	# A loose box right by where it comes in, long loose enough.
	var loose := _box()
	loose.lifetime = 0.0
	world.add_child(loose)
	loose.global_position = GATE + Vector3(-1, 0.3, 0)
	loose.release()
	await wait_seconds(thief.loose_delay + 0.2)
	var listed := BoardThief.stealable(self, AREA, -1.0)
	check("stealable() with no loose time lists the counter box, not the loose one",
			listed.has(on_counter) and not listed.has(loose), "%d listed" % listed.size())
	check("with a loose time it lists the loose one too (old layouts)",
			BoardThief.stealable(self, AREA, thief.loose_delay).has(loose))
	thief.start(EDGE, GATE, AREA)
	for i in 15 * FPS:
		if thief.carried_package() != null:
			break
		await wait_frames(1)
	check("it walks past the loose box and takes the counter's", thief.carried_package() == on_counter,
			"carrying %s" % thief.carried_package())
	check("the loose box is left lying", is_instance_valid(loose) and loose.loose_time() >= 0.0)


func _gates_by_the_post_office() -> void:
	for path: String in LAYOUTS:
		var layout := (load(path) as PackedScene).instantiate() as BoardLayout
		var office := layout.get_node("PostOffice") as Node3D
		var office_z := office.position.z
		var gates := layout.thief_gates
		var near := gates.size() >= 2
		for gate in gates:
			near = near and absf(gate.z - office_z) <= 6.0
		check("%s: 2+ ways in, every gate within 6 m (z) of the post office" % path.get_file(), near,
				"gates %s, post office z %.1f" % [gates, office_z])
		check("%s: as many edges as gates" % path.get_file(), layout.thief_edges.size() == gates.size())
		layout.free()


func _farthest_gate() -> void:
	await _build_world()
	var spawner := ThiefSpawner.new()
	spawner.spawn_seed = 99
	spawner.enabled = false
	spawner.edges = PackedVector3Array([Vector3(-12, 0, -7), Vector3(12, 0, -7)])
	spawner.gates = PackedVector3Array([Vector3(-6.5, 0, -7), Vector3(6.5, 0, -7)])
	world.add_child(spawner)
	var elf := Node3D.new()
	elf.add_to_group(&"players")
	world.add_child(elf)
	elf.global_position = Vector3(-6.5, 0, -7)
	await wait_frames(1)
	var picks := []
	for i in 5:
		picks.append(spawner.pick_way())
	check("an elf at the left gate: the right one, every time", picks.all(func(w: int) -> bool: return w == 1),
			"%s" % [picks])
	elf.global_position = Vector3(6.5, 0, -7)
	picks.clear()
	for i in 5:
		picks.append(spawner.pick_way())
	check("an elf at the right gate: the left one, every time", picks.all(func(w: int) -> bool: return w == 0),
			"%s" % [picks])
	elf.remove_from_group(&"players")
	picks.clear()
	for i in 20:
		picks.append(spawner.pick_way())
	check("with no elves, either way", picks.has(0) and picks.has(1), "%s" % [picks])


func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	await wait_frames(2)


## A packed lamp box with no address, not in the tree.
func _box() -> Package:
	var box: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	box.item = load(LAMP) as DeliveryItem
	box.packed = true
	return box
