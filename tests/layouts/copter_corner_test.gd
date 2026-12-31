extends GameTest
## The copter's corner of the Wild board: an elf at either crate's spot, in front of it or
## between it and the copter doesn't make the camera zoom out, and with both crates down it
## can still walk to all the ground there. A takeoff clears the way for its low camera: no home
## and no crate stands between it and the copter, and the copter eases from the board's size to
## the flight's as the camera comes down.

const CRATE := "res://entities/copter/part_crate.tscn"
const RADIUS := 0.32  # the elf's capsule (elf.tscn)
## Step of the grid the walk is measured on (m), and how far round the copter it's looked at.
const STEP := 0.1
const CORNER := Rect2(-15, -9.9, 8, 5)

var level: Node
var copter: Copter
var spots: Array[Vector3] = []


func run() -> void:
	RunState.reset()
	LayoutLoader.start_id = "wild"
	# Set after the first frame: a size set before it is overwritten.
	await wait_frames(1)
	root.size = Vector2i(1920, 1080)
	level = load_level()
	await wait_frames(3)
	disable_pests()
	copter = get_first_node_in_group(Copter.GROUP) as Copter
	var crates := PartCrates.new()
	for offset: Vector3 in [crates.first_offset, crates.second_offset]:
		spots.append(copter.global_position + offset)
	crates.free()
	check("setup: a spot to each side of the copter", spots.size() == 2 and spots[0].x < copter.global_position.x
			and spots[1].x > copter.global_position.x)
	await _check_camera()
	await _check_walk()
	await _check_takeoff()
	level.free()
	RunState.reset()


func _check_camera() -> void:
	var rig := level.get_node("CameraRig") as CameraRig
	rig.set_physics_process(false)
	for node in get_nodes_in_group(&"players"):
		(node as Node3D).set_physics_process(false)
	var elf := get_nodes_in_group(&"players")[0] as Elf
	for spot in spots:
		for way: Vector3 in [Vector3.ZERO, Vector3.BACK * 1.2, Vector3(signf(copter.global_position.x - spot.x), 0, 0.6)]:
			elf.global_position = spot + way
			await wait_frames(5)
			check("an elf at %s doesn't zoom the camera out" % (spot + way), not rig.is_zoomed_out())
	elf.global_position = Vector3(-18, 0, 6)
	await wait_frames(5)
	check("setup: one far outside does", rig.is_zoomed_out())
	elf.global_position = Vector3(-2, 0, 0)


func _check_walk() -> void:
	for spot in spots:
		var crate := (load(CRATE) as PackedScene).instantiate() as PartCrate
		crate.setup(CopterBook.book().part(&"engine").versions[0], load("res://data/items/fishbowl.tres"), 3)
		crate.position = spot
		level.add_child(crate)
	await until(func() -> bool: return get_nodes_in_group(PartCrate.GROUP).all(
			func(crate: PartCrate) -> bool: return crate.has_landed()), 5.0)
	await wait_frames(3)
	var body := CapsuleShape3D.new()
	body.radius = RADIUS
	body.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = Elf.WORLD_LAYER
	var space := copter.get_world_3d().direct_space_state
	var free: Dictionary[Vector2i, bool] = {}
	for x in range(ceili(CORNER.position.x / STEP), floori(CORNER.end.x / STEP)):
		for z in range(ceili(CORNER.position.y / STEP), floori(CORNER.end.y / STEP)):
			query.transform.origin = Vector3(x * STEP, 0.75, z * STEP)
			if space.intersect_shape(query, 1).is_empty():
				free[Vector2i(x, z)] = true
	var start := Vector2i(roundi(copter.global_position.x / STEP), floori(CORNER.end.y / STEP) - 1)
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if free.has(at + step) and not seen.has(at + step):
				seen[at + step] = true
				open.append(at + step)
	var lost := free.keys().filter(func(at: Vector2i) -> bool: return not seen.has(at))
	check("setup: there's ground behind the copter", free.keys().any(
			func(at: Vector2i) -> bool: return at.y * STEP < copter.global_position.z - 1.0))
	check("with both crates down an elf can walk to all of it", lost.is_empty(), "not to %s" % [lost.slice(0, 5)])


func _check_takeoff() -> void:
	var takeoff := level.get_node("Takeoff") as Takeoff
	takeoff.change_scene = false
	var size := copter.size
	var ground := copter.global_position
	takeoff.play()
	takeoff.set_process(false)
	takeoff.show_at(0.0)
	check("it starts as big as the board's", is_equal_approx(takeoff.copter().scale.x, size) and size > 1.0,
			"%.2f of %.2f" % [takeoff.copter().scale.x, size])
	takeoff.show_at(Takeoff.CAMERA_DOWN * takeoff.takeoff_time)
	check("and is the flight's size with the camera down", is_equal_approx(takeoff.copter().scale.x, 1.0))
	var eye := root.get_camera_3d().global_position
	var things: Array[Node] = level.find_children("*", "Home", true, false)
	things.append_array(get_nodes_in_group(PartCrate.GROUP))
	things.append(level.find_child("PostOffice", true, false))
	var between: Array[String] = []
	for thing in things:
		for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			if not mesh.is_visible_in_tree():
				continue
			var into := mesh.global_transform.affine_inverse()
			# The camera itself mustn't be inside one, and the crew stand to both sides.
			for x: float in [-3.0, 0.0, 3.0]:
				var to := ground + Vector3(x, 1.0, 0.0)
				if mesh.get_aabb().intersects_segment(into * eye, into * to):
					between.append(str(thing.name))
	check("setup: the camera is right by a home", things.any(func(thing: Node) -> bool:
			return thing is Home and flat((thing as Home).global_position - eye).length() < 2.0))
	check("nothing stands between it and the copter", between.is_empty(), str(between))
