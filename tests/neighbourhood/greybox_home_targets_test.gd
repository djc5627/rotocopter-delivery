extends GameTest
## The greybox home's delivery targets and yard: mailbox, porch and lawn zones
## that Delivery.grade reads, front windows that break and mend, and the
## optional fenced front yard (fence on layer 8, gate in front of the door,
## mailbox on the fence line). Builds its own scene: two homes, one turned and
## moved so local and world space differ.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const FENCE_LAYER := 1 << 7

var home: GreyboxHome
var plain: GreyboxHome


func run() -> void:
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.position = Vector3(4, 0, -3)
	home.rotation.y = 0.6
	root.add_child(home)
	plain = (load(HOME_SCENE) as PackedScene).instantiate()
	plain.has_yard = false
	plain.position = Vector3(-30, 0, 0)
	root.add_child(plain)
	await wait_frames(3)
	await physics_frame
	await physics_frame

	check("yard is on by default", home.has_yard)
	_check_grades()
	_check_windows()
	_check_yard()
	_check_no_yard()
	await _check_rebuild()


func _check_grades() -> void:
	var space := home.get_world_3d().direct_space_state

	var porch := home.to_global(Vector3(0, 0, home.doorstep_depth * 0.5))
	var g := Delivery.grade(space, porch, null)
	check("doorstep grades GOOD", g.tier == Delivery.Tier.GOOD, Delivery.tier_name(g.tier))
	check("doorstep grades for this home", g.home == home, "home %s" % [g.home])

	var lawn := home.to_global(Vector3(home.width * 0.5 - 0.3, 0, home.yard_depth - 0.3))
	g = Delivery.grade(space, lawn, null)
	check("lawn grades SLOPPY", g.tier == Delivery.Tier.SLOPPY, Delivery.tier_name(g.tier))
	check("lawn grades for this home", g.home == home, "home %s" % [g.home])

	var street := home.to_global(Vector3(0, 0, home.yard_depth + 3.0))
	g = Delivery.grade(space, street, null)
	check("the street beyond the yard is a MISS", g.tier == Delivery.Tier.MISS, Delivery.tier_name(g.tier))

	# A ray from above, on the targets layer, finds the mailbox zone.
	var top := home.get_mailbox().global_position
	var query := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 10.0, top)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = DeliveryZone.TARGET_LAYER
	var hit := space.intersect_ray(query)
	var zone := hit.get("collider") as DeliveryZone
	check("a ray from above hits the mailbox zone on layer 4",
			zone != null and zone == home.get_mailbox_zone() and zone.collision_layer == DeliveryZone.TARGET_LAYER,
			"hit %s" % [hit.get("collider", "nothing")])
	if zone:
		g = Delivery.grade(space, hit.position, zone)
		check("mailbox zone grades PERFECT", g.tier == Delivery.Tier.PERFECT, Delivery.tier_name(g.tier))
		check("mailbox zone grades for this home", g.home == home, "home %s" % [g.home])


func _check_windows() -> void:
	var windows := home.get_windows()
	check("two front windows", windows.size() == 2, "%d" % windows.size())
	if windows.size() != 2:
		return
	var whole := _albedo(windows[0])
	home.break_window(0)
	check("break_window(0) darkens window 0", not _albedo(windows[0]).is_equal_approx(whole),
			"%s -> %s" % [whole, _albedo(windows[0])])
	check("break_window(0) adds cracks", windows[0].get_node_or_null("Cracks") != null)
	check("window 1 stays whole", _albedo(windows[1]).is_equal_approx(whole), "%s" % _albedo(windows[1]))
	check("window 0 reports broken", home.is_window_broken(0) and not home.is_window_broken(1))
	home.repair_windows()
	check("repair_windows() restores window 0", _albedo(windows[0]).is_equal_approx(whole),
			"%s" % _albedo(windows[0]))
	check("repair_windows() removes the cracks", windows[0].get_node_or_null("Cracks") == null)

	var points := home.get_window_points()
	check("two window points", points.size() == 2, "%d" % points.size())
	for i in points.size():
		var p := home.to_local(points[i])
		check("window point %d on the front wall" % i,
				absf(p.z) < 0.05 and absf(p.x) < home.width * 0.5 and p.y > 0.0 and p.y < home.wall_height,
				"local %s" % p)


func _check_yard() -> void:
	var fence := home.get_fence()
	check("has a fence", fence != null)
	if fence == null:
		return
	check("fence is on layer 8 only", fence.collision_layer == FENCE_LAYER, "layer %d" % fence.collision_layer)
	check("fence has collision", _shape_count(fence) > 0, "%d shapes" % _shape_count(fence))

	# The path through the gate, from the street to the doorstep, is clear at
	# knee height; just beside the gate the fence is in the way.
	var through := _ray(home, Vector3(0, 0.2, home.yard_depth + 2.0), Vector3(0, 0.2, home.doorstep_depth))
	check("the path through the gate is clear", through.is_empty(), "hit %s" % [through.get("collider", "")])
	var x := home.gate_width * 0.5 + 0.2
	var beside := _ray(home, Vector3(x, 0.2, home.yard_depth + 2.0), Vector3(x, 0.2, home.doorstep_depth))
	check("beside the gate, the fence blocks", beside.get("collider") == fence,
			"hit %s" % [beside.get("collider", "nothing")])

	var m := home.get_mailbox().position
	check("mailbox on the fence line", absf(m.z - home.yard_depth) < 0.05, "z %.2f, yard_depth %.2f" % [m.z, home.yard_depth])
	check("mailbox beside the gate, not in it", absf(m.x) > home.gate_width * 0.5 and absf(m.x) < home.width * 0.5,
			"x %.2f" % m.x)


func _check_no_yard() -> void:
	check("no yard: no fence", plain.get_fence() == null and _fence_bodies(plain) == 0,
			"%d fence bodies" % _fence_bodies(plain))
	check("no yard: mailbox at mailbox_offset", plain.get_mailbox().position.is_equal_approx(plain.mailbox_offset),
			"at %s" % plain.get_mailbox().position)
	check("no yard: zones still built", _zones(plain).size() == 3, "%d" % _zones(plain).size())


func _check_rebuild() -> void:
	check("one set of zones", _zone_kinds(home) == [0, 1, 2], "%s" % [_zone_kinds(home)])
	home.width += 1.0
	home.yard_depth += 0.5
	await wait_frames(2)
	check("rebuilt: still one set of zones", _zone_kinds(home) == [0, 1, 2], "%s" % [_zone_kinds(home)])
	check("rebuilt: one fence", _fence_bodies(home) == 1, "%d" % _fence_bodies(home))

	home.has_yard = false
	await wait_frames(2)
	check("yard off: fence gone", _fence_bodies(home) == 0, "%d" % _fence_bodies(home))
	check("yard off: mailbox back at mailbox_offset", home.get_mailbox().position.is_equal_approx(home.mailbox_offset),
			"at %s" % home.get_mailbox().position)
	check("yard off: one set of zones", _zone_kinds(home) == [0, 1, 2], "%s" % [_zone_kinds(home)])


func _albedo(mesh: MeshInstance3D) -> Color:
	return (mesh.material_override as StandardMaterial3D).albedo_color


func _ray(h: GreyboxHome, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(h.to_global(from), h.to_global(to))
	return h.get_world_3d().direct_space_state.intersect_ray(query)


func _shape_count(body: Node) -> int:
	var n := 0
	for child: Node in body.get_children(true):
		if child is CollisionShape3D:
			n += 1
	return n


# Generated parts are internal children, which find_children skips.
func _all(node: Node, out: Array[Node]) -> Array[Node]:
	for child: Node in node.get_children(true):
		out.append(child)
		_all(child, out)
	return out


func _zones(h: GreyboxHome) -> Array[DeliveryZone]:
	var zones: Array[DeliveryZone] = []
	for node: Node in _all(h, []):
		if node is DeliveryZone and node.is_inside_tree():
			zones.append(node)
	return zones


func _zone_kinds(h: GreyboxHome) -> Array:
	var kinds := []
	for zone in _zones(h):
		kinds.append(int(zone.kind))
	kinds.sort()
	return kinds


func _fence_bodies(h: GreyboxHome) -> int:
	var n := 0
	for node: Node in _all(h, []):
		if node is CollisionObject3D and (node as CollisionObject3D).collision_layer & FENCE_LAYER:
			n += 1
	return n
