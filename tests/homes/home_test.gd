extends GameTest
## Checks home placement beside the road, tree clearing and lot collision/zones.

var frame := 0
var level: Node3D
var chunk: Chunk


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	chunk = level.get_node("TestChunk")
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var homes: Array[Node] = chunk.get_node("Homes").get_children()
	check("6 homes", homes.size() == 6, "%d" % homes.size())

	# Tree positions from the generated multimesh (world space).
	var trunks := chunk.find_child("Trunks", true, false) as MultiMeshInstance3D
	var tree_points: Array[Vector3] = []
	for i: int in trunks.multimesh.instance_count:
		tree_points.append(trunks.global_transform * trunks.multimesh.get_instance_transform(i).origin)
	print("trees: %d" % tree_points.size())

	var space := root.get_world_3d().direct_space_state
	for node: Node in homes:
		var home := node as Home
		var f := chunk.global_transform * chunk.frame_at(home.road_distance)
		var lateral := (home.global_position - f.origin).dot(f.basis.x)
		var expected := (chunk.half_width() + home.setback) * float(home.side)
		var faces_road := home.global_basis.z.dot(-f.basis.x * float(home.side)) > 0.99
		var trees_on_lot := tree_points.filter(func(p: Vector3) -> bool: return home.lot_contains(p, 0.5)).size()
		# Ray down onto the porch centre hits the porch top (y + 0.25).
		var porch := home.get_node("Porch") as Node3D
		var q := PhysicsRayQueryParameters3D.create(porch.global_position + Vector3.UP * 3, porch.global_position + Vector3.DOWN)
		var hit := space.intersect_ray(q)
		var porch_ok: bool = not hit.is_empty() and hit.collider == porch and absf(hit.position.y - (porch.global_position.y + 0.25)) < 0.01
		# Point inside the mailbox zone finds a MAILBOX DeliveryZone on layer 3.
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = home.get_node("MailboxZone").global_position
		pq.collide_with_areas = true
		pq.collide_with_bodies = false
		pq.collision_mask = DeliveryZone.TARGET_LAYER
		var kinds: Array = space.intersect_point(pq).map(func(r: Dictionary) -> int: return (r.collider as DeliveryZone).kind)
		var mailbox_ok := kinds.has(DeliveryZone.Kind.MAILBOX)
		var flag_ok := (home.get_node("Mailbox/Flag") as Node3D).visible == home.is_customer
		var ok := absf(lateral - expected) < 0.05 and faces_road and trees_on_lot == 0 and porch_ok and mailbox_ok and flag_ok
		check("%s at %.0f m %s: lateral %.2f (want %.2f), faces road %s, trees on lot %d, porch hit %s, mailbox zone %s, flag %s" % [
			home.name, home.road_distance, "R" if home.side > 0 else "L", lateral, expected, faces_road, trees_on_lot, porch_ok, mailbox_ok, flag_ok], ok, "")

	complete()
	return false


