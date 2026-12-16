extends GameTest
## A greybox home at cottage size (1.6 m wide, 1.5 m deep, 1.2 m walls, a
## 1.4 m roof, a 3 m yard) still fits its door, two windows, doorstep,
## mailbox on the fence beside the gate, and its zones, with nothing
## overlapping. A default-size home beside it is unchanged.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const FENCE_LAYER := 1 << 7
const WORLD_LAYER := 1

var cottage: GreyboxHome
var standard: GreyboxHome


func run() -> void:
	cottage = (load(HOME_SCENE) as PackedScene).instantiate()
	# Set before add_child, so _ready builds it once at this size.
	cottage.width = 1.6
	cottage.depth = 1.5
	cottage.wall_height = 1.2
	cottage.roof_height = 1.4
	cottage.yard_depth = 3.0
	cottage.position = Vector3(4, 0, -3)
	cottage.rotation.y = 0.6
	root.add_child(cottage)
	standard = (load(HOME_SCENE) as PackedScene).instantiate()
	standard.position = Vector3(-30, 0, 0)
	root.add_child(standard)
	await wait_frames(3)
	await physics_frame
	await physics_frame

	_check_windows()
	_check_gate()
	_check_mailbox()
	_check_zones()
	await _check_customer()
	_check_default()


func _check_windows() -> void:
	var windows := cottage.get_windows()
	check("two windows", windows.size() == 2, "%d" % windows.size())
	var door := _part(cottage, "Door")
	check("has a door", door != null)
	if door == null:
		return
	var half_door := (door.mesh as BoxMesh).size.x * 0.5
	for window in windows:
		var x := window.position.x
		var half := (window.mesh as BoxMesh).size.x * 0.5
		var gap := absf(x) - half - half_door
		check("%s clear of the door" % window.name, gap > 0.0, "gap %.3f m" % gap)
		check("%s inside the front wall" % window.name, absf(x) + half < cottage.width * 0.5,
				"outer edge %.3f, half width %.3f" % [absf(x) + half, cottage.width * 0.5])
		check("%s below the eaves" % window.name,
				window.position.y + half < cottage.wall_height and window.position.y - half > 0.0,
				"y %.3f, size %.3f" % [window.position.y, half * 2.0])


func _check_gate() -> void:
	check("has a fence", cottage.get_fence() != null)
	var z_from := cottage.yard_depth + 2.0
	var z_to := cottage.doorstep_depth
	var through := _ray(cottage, Vector3(0, 0.2, z_from), Vector3(0, 0.2, z_to), FENCE_LAYER | WORLD_LAYER)
	check("the gate gap is clear", through.is_empty(), "hit %s" % [through.get("collider", "")])
	# Along the gate's edges too, just inside it.
	for sign_x: float in [-1.0, 1.0]:
		var x := sign_x * (cottage.gate_width * 0.5 - 0.1)
		var edge := _ray(cottage, Vector3(x, 0.2, z_from), Vector3(x, 0.2, z_to), FENCE_LAYER | WORLD_LAYER)
		check("the gate is clear at x %.2f" % x, edge.is_empty(), "hit %s" % [edge.get("collider", "")])
	var beside := cottage.gate_width * 0.5 + 0.1
	var blocked := _ray(cottage, Vector3(beside, 0.2, z_from), Vector3(beside, 0.2, z_to), FENCE_LAYER)
	check("beside the gate, the fence blocks", blocked.get("collider") == cottage.get_fence(),
			"hit %s" % [blocked.get("collider", "nothing")])


func _check_mailbox() -> void:
	var m := cottage.get_mailbox().position
	var half_post := GreyboxHome.POST_SIZE * 0.5
	check("mailbox on the fence line", absf(m.z - cottage.yard_depth) < 0.05,
			"z %.2f, yard_depth %.2f" % [m.z, cottage.yard_depth])
	check("mailbox clear of the gate gap", absf(m.x) - half_post > cottage.gate_width * 0.5,
			"post's inner edge %.3f, gate half %.3f" % [absf(m.x) - half_post, cottage.gate_width * 0.5])
	check("mailbox within the fence's front run", absf(m.x) + half_post <= cottage.width * 0.5,
			"post's outer edge %.3f, half width %.3f" % [absf(m.x) + half_post, cottage.width * 0.5])
	var wall := cottage.get_wall_shape()
	var wall_front := wall.position.z + (wall.shape as BoxShape3D).size.z * 0.5
	check("mailbox clear of the walls", m.z - half_post > wall_front, "post z %.2f, wall front %.2f" % [m.z, wall_front])


func _check_zones() -> void:
	var mailbox_zone := cottage.get_mailbox_zone()
	var porch := cottage.get_porch_zone()
	var lawn := cottage.get_lawn_zone()
	check("mailbox zone exists", mailbox_zone != null and mailbox_zone.kind == DeliveryZone.Kind.MAILBOX)
	check("porch zone exists", porch != null and porch.kind == DeliveryZone.Kind.PORCH)
	check("lawn zone exists", lawn != null and lawn.kind == DeliveryZone.Kind.LAWN)
	if mailbox_zone == null:
		return
	var size := _zone_size(mailbox_zone)
	var inner := absf(mailbox_zone.position.x) - size.x * 0.5
	check("mailbox zone kept off the gate path", inner >= cottage.gate_width * 0.5 - 0.001,
			"inner edge %.3f, gate half %.3f" % [inner, cottage.gate_width * 0.5])
	var post_x := absf(cottage.get_mailbox().position.x)
	check("mailbox zone covers the box", absf(post_x - absf(mailbox_zone.position.x)) + GreyboxHome.MAILBOX_SIZE.x * 0.5 <= size.x * 0.5 + 0.001,
			"post x %.3f, zone x %.3f, zone width %.3f" % [post_x, mailbox_zone.position.x, size.x])
	if lawn:
		var lawn_size := _zone_size(lawn)
		check("lawn zone reaches the mailbox",
				absf(cottage.get_mailbox().position.x) < lawn_size.x * 0.5 and cottage.get_mailbox().position.z < lawn_size.z,
				"lawn %s, mailbox %s" % [lawn_size, cottage.get_mailbox().position])


func _check_customer() -> void:
	# Ground to stand on (layer 1, like the board's), its top at y 0.
	var ground := StaticBody3D.new()
	ground.collision_layer = WORLD_LAYER
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	root.add_child(ground)
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	root.add_child(customer)
	var doorstep := cottage.get_doorstep()
	customer.set_beat(doorstep.global_transform, Vector3.ZERO)
	await wait_seconds(0.5)
	# The body as seen: the widest Build's capsule, standing (feet just off
	# the ground) where the customer settled.
	var widest := 0.0
	var tallest := 0.0
	for size: Array in Character.BUILD_SIZES.values():
		widest = maxf(widest, size[0])
		tallest = maxf(tallest, size[1])
	var body_shape := CapsuleShape3D.new()
	body_shape.radius = widest
	body_shape.height = maxf(tallest, widest * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body_shape
	query.transform = Transform3D(customer.global_basis,
			customer.global_position + Vector3.UP * (body_shape.height * 0.5 + 0.05))
	query.collision_mask = WORLD_LAYER
	query.exclude = [customer.get_rid()]
	var hits := cottage.get_world_3d().direct_space_state.intersect_shape(query)
	var names: Array[String] = []
	for hit in hits:
		var body := hit.collider as CollisionObject3D
		names.append("%s/%s" % [body.name, body.shape_owner_get_owner(body.shape_find_owner(hit.shape)).name])
	check("a customer on the doorstep is clear of the walls", hits.is_empty(), "hits %s" % [names])
	var local := cottage.to_local(customer.global_position)
	check("the customer stays on the doorstep",
			local.z > 0.0 and local.z < cottage.doorstep_depth and absf(local.x) < cottage.door_width
			and absf(local.y) < 0.1,
			"local %s" % local)
	customer.queue_free()
	ground.queue_free()


func _check_default() -> void:
	# The defaults, read from a fresh script instance so tuning them is fine.
	var fresh := GreyboxHome.new()
	check("default home keeps its size",
			is_equal_approx(standard.width, fresh.width) and is_equal_approx(standard.depth, fresh.depth)
			and is_equal_approx(standard.wall_height, fresh.wall_height),
			"%.2f x %.2f x %.2f" % [standard.width, standard.depth, standard.wall_height])
	var expected := Vector3(-(standard.gate_width * 0.5 + GreyboxHome.MAILBOX_GATE_GAP), 0, standard.yard_depth)
	check("default home's mailbox is where it was", standard.get_mailbox().position.is_equal_approx(expected),
			"at %s, expected %s" % [standard.get_mailbox().position, expected])
	var zone := standard.get_mailbox_zone()
	var zone_expected := expected + Vector3(0, GreyboxHome.POST_HEIGHT + GreyboxHome.MAILBOX_SIZE.y * 0.5, 0)
	check("default home's mailbox zone is where it was", zone.position.is_equal_approx(zone_expected),
			"at %s, expected %s" % [zone.position, zone_expected])
	check("default home's mailbox zone size unchanged", _zone_size(zone).is_equal_approx(GreyboxHome.MAILBOX_ZONE_SIZE),
			"%s" % _zone_size(zone))
	check("default home has two windows", standard.get_windows().size() == 2, "%d" % standard.get_windows().size())
	fresh.free()


func _part(home: GreyboxHome, part_name: String) -> MeshInstance3D:
	for child in home.get_children(true):
		if child.name == "Generated":
			return child.get_node_or_null(part_name) as MeshInstance3D
	return null


func _zone_size(zone: DeliveryZone) -> Vector3:
	return ((zone.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size


func _ray(h: GreyboxHome, from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(h.to_global(from), h.to_global(to), mask)
	return h.get_world_3d().direct_space_state.intersect_ray(query)
