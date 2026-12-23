extends GameTest
## A mushroom home's front door (Home.open_door): it swings out on its edge,
## showing a dark doorway, stays open door_hold_time and shuts where it was.
## Opening it again while it's open or shutting carries on from there. A block
## home's door does nothing. Builds its own scene: one of each, the mushroom
## turned 70 degrees.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
## The most the door may turn in one frame, over its usual speed.
const SLACK := 1.5

var home: Home
var door: MeshInstance3D
var shut: Transform3D


func run() -> void:
	home = _make_home(Vector3(3, 0, -2), Home.Style.MUSHROOM)
	var block := _make_home(Vector3(12, 0, 0), Home.Style.BLOCK)
	await wait_frames(3)
	door = _part(home, "Door")
	shut = door.transform
	_check_shut()
	await _check_opens_and_shuts()
	await _check_again_while_open()
	await _check_again_while_shutting()
	await _check_rebuild()
	await _check_block(block)


func _check_shut() -> void:
	check("shut to start with", home.door_open_amount() == 0.0 and not home.is_physics_processing())
	var foot := home.to_global(Vector3(0, 0, _box(door).end.z))
	check("door_position() is the foot of the door's front", home.door_position().distance_to(foot) < 0.02,
			"%s, door %s" % [home.door_position(), foot])
	var doorway := _box(_part(home, "Doorway"))
	var over := _box(door)
	check("the shut door covers the doorway", over.end.z > doorway.end.z + 0.005
			and over.position.x < doorway.position.x and over.end.x > doorway.end.x and over.end.y > doorway.end.y,
			"door %s, doorway %s" % [over, doorway])
	check("the doorway stands out of the frame", doorway.end.z > _box(_part(home, "DoorFrame")).end.z + 0.005,
			"%.3f, frame %.3f" % [doorway.end.z, _box(_part(home, "DoorFrame")).end.z])
	var color := (_part(home, "Doorway").material_override as ShaderMaterial).get_shader_parameter(&"base_color") as Color
	check("the doorway is dark, warm and not black", color.get_luminance() < home.door_color.get_luminance() * 0.6
			and color.r > color.b and color.r > 0.1, "%s" % color)


func _check_opens_and_shuts() -> void:
	var half := door.mesh.get_aabb().size.x * 0.5
	var hinge := shut * Vector3(-half, 0, 0)
	var edge := shut * Vector3(half, 0, 0)
	home.open_door()
	await wait_seconds(home.door_open_time * 0.5)
	check("halfway through it's partly open", home.door_open_amount() > 0.2 and home.door_open_amount() < 0.9,
			"%.2f" % home.door_open_amount())
	await wait_seconds(home.door_open_time * 0.5 + 0.05)
	var turned := rad_to_deg(door.basis.get_rotation_quaternion().angle_to(shut.basis.get_rotation_quaternion()))
	check("it opens to door_swing", absf(turned - home.door_swing) < 0.5, "%.1f degrees" % turned)
	check("outwards: its free edge is out in front", (door.transform * Vector3(half, 0, 0)).z > edge.z + half,
			"from %s to %s" % [edge, door.transform * Vector3(half, 0, 0)])
	check("its other edge stays put", (door.transform * Vector3(-half, 0, 0)).distance_to(hinge) < door.mesh.get_aabb().size.z,
			"from %s to %s" % [hinge, door.transform * Vector3(-half, 0, 0)])
	var doorway := _box(_part(home, "Doorway"))
	check("the open door clears most of the doorway", _box(door).end.x < doorway.position.x + doorway.size.x * 0.25,
			"door to x %.2f, doorway from %.2f" % [_box(door).end.x, doorway.position.x])
	await wait_seconds(home.door_hold_time - 0.15)
	check("it stays open for door_hold_time", home.door_open_amount() == 1.0, "%.2f" % home.door_open_amount())
	await wait_seconds(0.15 + home.door_shut_time + 0.1)
	check("then shuts exactly where it was", home.door_open_amount() == 0.0 and door.transform.is_equal_approx(shut),
			"%s, was %s" % [door.transform, shut])
	check("and rests", not home.is_physics_processing())


func _check_again_while_open() -> void:
	home.open_door()
	await wait_seconds(home.door_open_time + home.door_hold_time * 0.6)
	home.open_door()
	var least := 1.0
	for i in ceili(home.door_hold_time * 0.8 * FPS):
		await physics_frame
		least = minf(least, home.door_open_amount())
	check("opened again while open: it stays open for longer", least == 1.0, "down to %.2f" % least)
	await wait_seconds(home.door_hold_time * 0.2 + home.door_shut_time + 0.15)
	check("and still shuts", home.door_open_amount() == 0.0, "%.2f" % home.door_open_amount())


func _check_again_while_shutting() -> void:
	home.open_door()
	check("it starts to shut", await until(func() -> bool:
			return not home._door_opening and home.door_open_amount() < 0.7, 3.0))
	var before := home.door_open_amount()
	check("part shut", before > 0.2, "%.2f" % before)
	home.open_door()
	await physics_frame
	await physics_frame
	var step := home.door_open_amount() - before
	check("opened again while shutting: it opens from there", step > 0.0
			and step < 2.0 * SLACK / (home.door_open_time * FPS), "%.2f to %.2f" % [before, home.door_open_amount()])
	check("all the way", await until(func() -> bool: return home.door_open_amount() == 1.0, home.door_open_time + 0.05))
	check("then shuts", await until(func() -> bool: return home.door_open_amount() == 0.0,
			home.door_hold_time + home.door_shut_time + 0.15))


## Changing an export while the door is open makes a new door, which carries on.
func _check_rebuild() -> void:
	home.open_door()
	await wait_seconds(home.door_open_time + 0.05)
	home.wall_height += 0.2
	await wait_frames(3)
	door = _part(home, "Door")
	check("a rebuilt home's door is still open", home.door_open_amount() == 1.0
			and door.basis.get_rotation_quaternion().angle_to(Quaternion.IDENTITY) > 1.0)
	await wait_seconds(home.door_hold_time + home.door_shut_time + 0.1)
	check("and shuts", door.transform.basis.is_equal_approx(Basis.IDENTITY) and home.door_open_amount() == 0.0)


func _check_block(block: Home) -> void:
	var its_door := _part(block, "Door")
	var before := its_door.transform
	block.open_door()
	await wait_seconds(block.door_open_time + 0.1)
	check("a block home's door stays shut", its_door.transform == before and block.door_open_amount() == 0.0)
	check("a block home's door_position() is its front", block.door_position().is_equal_approx(block.global_position),
			"%s" % block.door_position())


func _make_home(at: Vector3, style: Home.Style) -> Home:
	var made := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	made.style = style
	made.width = 1.6
	made.depth = 1.5
	made.wall_height = 1.32
	made.roof_height = 1.4
	made.has_mailbox = false
	made.has_yard = false
	made.position = at
	made.rotation.y = deg_to_rad(70.0)
	root.add_child(made)
	return made


## Where [param part] is, in the home's space.
func _box(part: MeshInstance3D) -> AABB:
	return part.transform * part.mesh.get_aabb()


## Generated parts are internal children, which find_children skips.
func _part(of: Node, part: String) -> MeshInstance3D:
	for child: Node in of.get_children(true):
		if child is MeshInstance3D and child.name == part and not child.is_queued_for_deletion():
			return child
		var found := _part(child, part)
		if found:
			return found
	return null
