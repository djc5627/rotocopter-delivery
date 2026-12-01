extends GameTest
## Arrow shadow on a slope: on the steepest uphill stretch, with a throw
## charged forward, every shadow vertex sits just above the ground below it
## (not buried under it), and the old flat strip would have been buried.





func _ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 40.0, 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else -INF


func run() -> void:
	var level: Node3D = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	var cart: CartController = level.get_node("Cart")
	var chunk: Chunk = cart.chunk
	# Let the chunk build its road first.
	await wait_frames(2)
	# Find the steepest climb over the next 8 m.
	var best := 0.0
	var best_rise := -INF
	var length := chunk.get_length()
	var d := 0.0
	while d < length - 10.0:
		var rise := chunk.frame_at(d + 8.0).origin.y - chunk.frame_at(d).origin.y
		if rise > best_rise:
			best_rise = rise
			best = d
		d += 1.0
	print("steepest climb: %.2f m over 8 m at %.0f m" % [best_rise, best])
	cart.progress = best
	cart.speed = cart.min_speed
	for i in 5:
		await process_frame
	Input.action_press("throw_right")
	Input.action_press("steer_left")
	for _i in ceili(1.6 * FPS):
		cart.progress = best
		await process_frame
	await physics_frame
	var marker: LandingMarker = cart.get_node("LandingMarker")
	var shadow := marker.get_node("Shadow") as MeshInstance3D
	var mesh := shadow.mesh
	check("shadow drawn", shadow.visible and mesh.get_surface_count() == 1)
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var space := root.get_world_3d().direct_space_state
	var worst_buried := INF
	var worst_float := -INF
	var old_buried := INF
	for v in verts:
		var g := _ground(space, v)
		worst_buried = minf(worst_buried, v.y - g)
		worst_float = maxf(worst_float, v.y - g)
		old_buried = minf(old_buried, cart.global_position.y + marker.lift - g)
	print("shadow vs ground: lowest %+.3f m, highest %+.3f m; old flat strip lowest %+.3f m" % [worst_buried, worst_float, old_buried])
	check("never under the ground", worst_buried > -0.01)
	check("hugs the ground", worst_float < marker.lift + 0.1)
	check("old flat strip would have been buried here", old_buried < -0.1)
	Input.action_release("steer_left")
	Input.action_release("throw_right")
