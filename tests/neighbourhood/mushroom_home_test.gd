extends GameTest
## A MUSHROOM home plays exactly like a BLOCK one (collision, delivery zones,
## customer and window spots), has the same named parts, breaks and mends its
## windows, keeps its cap in the address colour and over the walls' corners, and
## rebuilds when an export changes. Builds its own scene: one of each with the
## Wild layout's sizes, the mushroom turned and moved.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PARTS := ["Walls", "Roof", "Door", "WindowLeft", "WindowRight", "Step"]

var block: Home
var mushroom: Home


func run() -> void:
	block = _make_home(Vector3.ZERO, 0.0)
	mushroom = _make_home(Vector3(12, 0, -4), 0.6, Home.Style.MUSHROOM)
	await wait_frames(3)

	check("a home with no style set is BLOCK", block.style == Home.Style.BLOCK and _part(block, "Walls").mesh is BoxMesh,
			"style %d, walls %s" % [block.style, _part(block, "Walls").mesh])
	check("the mushroom's walls aren't a box", not _part(mushroom, "Walls").mesh is BoxMesh)
	_check_same_gameplay()
	_check_parts()
	_check_windows()
	_check_cap_covers_corners()
	_check_stem_reaches_cap()
	_check_spots()
	_check_door_meets_step()
	await _check_rebuild()


## With Wild's exports. [param style] below 0 leaves it alone.
func _make_home(at: Vector3, turn: float, style := -1) -> Home:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.width = 1.6
	home.depth = 1.5
	home.wall_height = 1.2
	home.roof_height = 1.4
	home.has_mailbox = false
	home.has_yard = false
	home.yard_depth = 3.0
	home.customer_distance = 1.0
	home.roof_color = Color(0.82, 0.18, 0.18)
	if style >= 0:
		home.style = style as Home.Style
	home.position = at
	home.rotation.y = turn
	root.add_child(home)
	return home


func _check_same_gameplay() -> void:
	var expected := _shapes(block)
	var actual := _shapes(mushroom)
	# Walls, roof, porch and lawn.
	check("the block home has its four shapes", expected.size() == 4, "%s" % [expected.keys()])
	check("the same shapes and zones", actual.keys() == expected.keys(), "%s, block %s" % [actual.keys(), expected.keys()])
	for path: String in expected:
		if not actual.has(path):
			continue
		var same := _same_points(actual[path], expected[path])
		check("%s: same size and place" % path, same, "%s, block %s" % [actual[path], expected[path]])

	var spot := mushroom.global_transform.affine_inverse() * mushroom.customer_spot()
	var block_spot := block.global_transform.affine_inverse() * block.customer_spot()
	check("same customer spot", spot.is_equal_approx(block_spot), "%s, block %s" % [spot, block_spot])
	check("same doorstep marker", mushroom.get_doorstep().transform.is_equal_approx(block.get_doorstep().transform),
			"%s, block %s" % [mushroom.get_doorstep().transform, block.get_doorstep().transform])

	var points := mushroom.get_window_points()
	var block_points := block.get_window_points()
	check("two window points each", points.size() == 2 and block_points.size() == 2,
			"%d, block %d" % [points.size(), block_points.size()])
	for i in mini(points.size(), block_points.size()):
		var at := mushroom.to_local(points[i])
		var block_at := block.to_local(block_points[i])
		check("same window point %d" % i, _near(at, block_at), "%s, block %s" % [at, block_at])
		check("the block's window %d is at its point" % i, _near(block.get_windows()[i].position, block_at),
				"%s" % block.get_windows()[i].position)
		# So the check above can't pass just because the panes never moved.
		check("the mushroom's pane %d moved onto the stem" % i, mushroom.get_windows()[i].position.z < -0.05,
				"%s" % mushroom.get_windows()[i].position)


func _check_parts() -> void:
	for part: String in PARTS:
		check("the mushroom has a %s mesh" % part, _part(mushroom, part) != null)
	var material := _part(mushroom, "Roof").material_override as ShaderMaterial
	check("the cap is a toy material", material != null and material.shader == ToyMaterial.SHADER)
	if material == null:
		return
	var color: Color = material.get_shader_parameter(&"base_color")
	check("the cap is roof_color", color == mushroom.roof_color, "%s, roof_color %s" % [color, mushroom.roof_color])
	var variation: float = material.get_shader_parameter(&"variation")
	check("the cap's colour never varies", variation == 0.0, "%.3f" % variation)


func _check_windows() -> void:
	var windows := mushroom.get_windows()
	check("two front windows", windows.size() == 2, "%d" % windows.size())
	if windows.size() != 2:
		return
	var whole := _albedo(windows[0])
	mushroom.break_window(0)
	check("break_window(0) darkens window 0", _albedo(windows[0]).get_luminance() < whole.get_luminance() * 0.5,
			"%s -> %s" % [whole, _albedo(windows[0])])
	check("break_window(0) adds cracks", windows[0].get_node_or_null("Cracks") != null)
	check("window 1 stays whole", _albedo(windows[1]).is_equal_approx(whole), "%s" % _albedo(windows[1]))
	mushroom.repair_windows()
	check("repair_windows() restores window 0", _albedo(windows[0]).is_equal_approx(whole), "%s" % _albedo(windows[0]))
	check("repair_windows() removes the cracks", windows[0].get_node_or_null("Cracks") == null)


## The cap's narrowest reach, all the way round, is past the walls' corners.
func _check_cap_covers_corners() -> void:
	var cap := _part(mushroom, "Roof")
	var rim := PackedVector2Array()
	for vertex: Vector3 in cap.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := cap.transform * vertex
		rim.append(Vector2(at.x, at.z))
	var hull := Geometry2D.convex_hull(rim)
	var wall := mushroom.get_wall_shape()
	var half := (wall.shape as BoxShape3D).size * 0.5
	for x: float in [-half.x, half.x]:
		for z: float in [-half.z, half.z]:
			var corner := Vector2(wall.position.x + x, wall.position.z + z)
			check("the cap covers the walls' corner %s" % corner, Geometry2D.is_point_in_polygon(corner, hull),
					"cap %s" % [cap.transform * cap.mesh.get_aabb()])


## No gap to see through: the stem's top is above the highest point of the cap's
## hollow underside, which is the first point of its outline.
func _check_stem_reaches_cap() -> void:
	var stem := _part(mushroom, "Walls")
	var cap := _part(mushroom, "Roof")
	var stem_top := (stem.transform * stem.mesh.get_aabb()).end.y
	var hollow := cap.position.y + MushroomHouse.CAP_PROFILE[0].y * cap.mesh.get_aabb().size.y
	check("the stem reaches into the cap", stem_top > hollow, "stem to %.3f, cap's hollow to %.3f" % [stem_top, hollow])


## From above, the spots leave the cap's colour bold.
func _check_spots() -> void:
	var spots := _area_from_above(_part(mushroom, "Spots").mesh)
	var cap := _area_from_above(_part(mushroom, "Roof").mesh)
	var share := spots / cap
	check("spots cover some of the cap, but under a fifth", share > 0.03 and share < 0.2, "%.3f" % share)


func _check_door_meets_step() -> void:
	var door := _part(mushroom, "Door")
	var step := _part(mushroom, "Step")
	var door_box := door.transform * door.mesh.get_aabb()
	var step_box := step.transform * step.mesh.get_aabb()
	check("the doorstep starts under the door's front", step_box.position.z < door_box.end.z and step_box.end.z > door_box.end.z,
			"step %.2f to %.2f, door front %.2f" % [step_box.position.z, step_box.end.z, door_box.end.z])
	check("the door reaches down to the doorstep", door_box.position.y < step_box.end.y,
			"door from %.2f, step top %.2f" % [door_box.position.y, step_box.end.y])
	var stem := _part(mushroom, "Walls")
	var stem_front := (stem.transform * stem.mesh.get_aabb()).end.z
	check("the door stands out of the stem", door_box.end.z > stem_front, "door %.3f, stem %.3f" % [door_box.end.z, stem_front])


func _check_rebuild() -> void:
	var before := _part(mushroom, "Roof").mesh.get_aabb().size.x
	mushroom.width += 1.0
	mushroom.roof_color = Color(0.2, 0.4, 0.9)
	await wait_frames(2)
	var roof := _part(mushroom, "Roof")
	check("a wider home gets a wider cap", roof.mesh.get_aabb().size.x > before + 0.3,
			"%.2f -> %.2f" % [before, roof.mesh.get_aabb().size.x])
	var color: Color = (roof.material_override as ShaderMaterial).get_shader_parameter(&"base_color")
	check("a new roof_color recolours the cap", color == mushroom.roof_color, "%s" % color)
	_check_cap_covers_corners()

	mushroom.style = Home.Style.BLOCK
	await wait_frames(2)
	check("back to BLOCK: box walls, no spots", _part(mushroom, "Walls").mesh is BoxMesh and _part(mushroom, "Spots") == null)
	mushroom.style = Home.Style.MUSHROOM
	await wait_frames(2)
	check("and MUSHROOM again: spots", _part(mushroom, "Spots") != null)


## Every collision shape under [param home], by its path from the generated
## root: its points in the home's space (a box's two far corners and its
## middle, a convex shape's points).
func _shapes(home: Home) -> Dictionary[String, PackedVector3Array]:
	var found: Dictionary[String, PackedVector3Array] = {}
	for node in _all(home, []):
		var shape := node as CollisionShape3D
		if shape == null:
			continue
		var place := home.global_transform.affine_inverse() * shape.global_transform
		var points := PackedVector3Array()
		if shape.shape is BoxShape3D:
			var half := (shape.shape as BoxShape3D).size * 0.5
			points = PackedVector3Array([-half, half, Vector3.ZERO])
		elif shape.shape is ConvexPolygonShape3D:
			points = (shape.shape as ConvexPolygonShape3D).points
		var body := shape.get_parent() as CollisionObject3D
		var kind := int((body as DeliveryZone).kind) if body is DeliveryZone else -1
		found["%s/%s (layer %d, mask %d, kind %d)" % [body.name, shape.name, body.collision_layer, body.collision_mask, kind]] = place * points
	return found


func _same_points(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size() or a.is_empty():
		return false
	for i in a.size():
		if not _near(a[i], b[i]):
			return false
	return true


func _near(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < 0.001


## The area of [param mesh]'s upward faces, seen from straight above.
func _area_from_above(mesh: Mesh) -> float:
	var area := 0.0
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		# Front faces wind clockwise.
		area += maxf((faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).y * 0.5, 0.0)
	return area


func _part(home: Home, part: String) -> MeshInstance3D:
	for node in _all(home, []):
		if node is MeshInstance3D and node.name == part:
			return node
	return null


func _albedo(mesh: MeshInstance3D) -> Color:
	return (mesh.material_override as StandardMaterial3D).albedo_color


# Generated parts are internal children, which find_children skips.
func _all(node: Node, out: Array[Node]) -> Array[Node]:
	for child: Node in node.get_children(true):
		out.append(child)
		_all(child, out)
	return out
