extends GameTest
## The greybox home (GreyboxHome) builds walls, roof, door, windows, doorstep
## and mailbox from its exports, rebuilds when one changes, keeps a Doorstep
## marker in front of the door, and its walls collide while the doorstep is
## walkable. Builds its own scene: one home without a yard at the origin,
## ground at y = 0.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PARTS := ["Walls", "Roof", "Door", "WindowLeft", "WindowRight", "Step"]

var home: GreyboxHome


func run() -> void:
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	# The plain home: the yard (fence, mailbox on the fence line) is covered
	# by greybox_home_targets_test.
	home.has_yard = false
	root.add_child(home)
	await wait_frames(3)

	# Every part is there as a mesh.
	var meshes := _mesh_names()
	for part: String in PARTS:
		check("has a %s mesh" % part, part in meshes, "meshes %s" % [meshes])
	check("has a mailbox", home.get_mailbox() != null)

	# The wall collision matches width and wall_height.
	_check_walls("walls")

	# Changing wall_height rebuilds them.
	var new_height := home.wall_height + 0.8
	home.wall_height = new_height
	await wait_frames(1)
	check("rebuilt to the new wall_height", is_equal_approx(_wall_box().size.y, new_height),
			"box height %.2f, wall_height %.2f" % [_wall_box().size.y, new_height])
	_check_walls("rebuilt walls")

	# The Doorstep marker: in front of the front wall within doorstep_depth,
	# at x = 0, facing out (its forward, -Z, points along +Z).
	var marker := home.get_node_or_null("Doorstep") as Marker3D
	check("has a Doorstep marker", marker != null)
	if marker:
		var p := marker.position
		check("doorstep marker in front of the front wall", p.z > 0.0 and p.z <= home.doorstep_depth,
				"z %.2f, doorstep_depth %.2f" % [p.z, home.doorstep_depth])
		check("doorstep marker at x = 0", absf(p.x) < 0.001, "x %.3f" % p.x)
		var forward := -marker.basis.z
		check("doorstep marker faces +Z", forward.dot(Vector3.BACK) > 0.99, "forward %s" % forward)

	# The mailbox post is at mailbox_offset.
	var mailbox := home.get_mailbox()
	check("mailbox at mailbox_offset", mailbox.position.is_equal_approx(home.mailbox_offset),
			"at %s, offset %s" % [mailbox.position, home.mailbox_offset])

	# Rays need the rebuilt bodies in the physics space.
	await physics_frame
	await physics_frame

	# Straight down onto the doorstep: nothing above ground + 0.2 m.
	for x: float in [-0.3, 0.0, 0.3]:
		for z: float in [0.05, home.doorstep_depth * 0.5, home.doorstep_depth - 0.05]:
			var hit := _ray(Vector3(x, 10, z), Vector3(x, 0.2, z))
			check("doorstep walkable at (%.2f, %.2f)" % [x, z], hit.is_empty(),
					"hit at %s" % [hit.get("position", "")])

	# At 1 m height, rays at the front, back and sides hit the walls.
	var half_w := home.width * 0.5
	var mid_z := -home.depth * 0.5
	var probes := {
		"front": [Vector3(0.9, 1, 5), Vector3(0.9, 1, mid_z), 0.0],
		"back": [Vector3(0, 1, -home.depth - 5), Vector3(0, 1, mid_z), -home.depth],
		"left": [Vector3(-half_w - 5, 1, mid_z), Vector3(0, 1, mid_z), -half_w],
		"right": [Vector3(half_w + 5, 1, mid_z), Vector3(0, 1, mid_z), half_w],
	}
	for side: String in probes:
		var probe: Array = probes[side]
		var hit := _ray(probe[0], probe[1])
		var ok := not hit.is_empty()
		var at := 0.0
		if ok:
			var pos: Vector3 = hit.position
			at = pos.z if side in ["front", "back"] else pos.x
			ok = absf(at - float(probe[2])) < 0.05
		check("a ray at 1 m hits the %s wall" % side, ok, "hit %s" % [hit.get("position", "nothing")])

	# The mailbox post collides.
	var post := home.mailbox_offset
	var hit := _ray(Vector3(post.x - 3, 0.5, post.z), Vector3(post.x + 3, 0.5, post.z))
	check("the mailbox post collides", not hit.is_empty() and absf((hit.position as Vector3).x - post.x) < 0.2,
			"hit %s" % [hit.get("position", "nothing")])


func _check_walls(label: String) -> void:
	var box := _wall_box()
	check("%s height matches wall_height" % label, is_equal_approx(box.size.y, home.wall_height),
			"box %.2f, wall_height %.2f" % [box.size.y, home.wall_height])
	check("%s width matches width" % label, is_equal_approx(box.size.x, home.width),
			"box %.2f, width %.2f" % [box.size.x, home.width])
	var centre_y := home.get_wall_shape().global_position.y
	check("%s stand on the ground" % label, is_equal_approx(centre_y, home.wall_height * 0.5),
			"centre y %.2f" % centre_y)


func _wall_box() -> BoxShape3D:
	return home.get_wall_shape().shape as BoxShape3D


func _mesh_names() -> Array[String]:
	var names: Array[String] = []
	# Generated parts are internal children, which find_children skips.
	for child: Node in home.get_children(true):
		for node: Node in child.get_children(true):
			if node is MeshInstance3D:
				names.append(String(node.name))
	return names


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	return home.get_world_3d().direct_space_state.intersect_ray(query)
