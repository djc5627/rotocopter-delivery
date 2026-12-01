extends GameTest
## Characters stand beside the road where the chunk put them, stay on the
## ground, and pacers walk their beat.

var frame := 0
var starts := {}
var max_moved := {}


func run() -> void:
	var level: Node3D = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	var level := root.get_child(root.get_child_count() - 1)
	var chunk: Chunk = level.get_node("TestChunk")
	var folks := chunk.get_node("Characters").get_children()
	if frame == 5:
		for c: Character in folks:
			starts[c.name] = c.global_position
	if frame > 5:
		for c: Character in folks:
			max_moved[c.name] = maxf(max_moved.get(c.name, 0.0), c.global_position.distance_to(starts[c.name]))
	if frame < 600:
		return false
	for c: Character in folks:
		var frame_t := chunk.global_transform * chunk.frame_at(c.road_distance)
		var lateral := (c.beat_start - frame_t.origin).dot(frame_t.basis.x) * c.side
		var want := chunk.half_width() + c.edge_offset
		var moved: float = max_moved[c.name]
		# Ground height under the character.
		var q := PhysicsRayQueryParameters3D.create(c.global_position + Vector3.UP * 3, c.global_position + Vector3.DOWN * 3, 1)
		var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
		var ground_y: float = hit.position.y if hit else -99.0
		var ground_gap := c.global_position.y - ground_y
		var walks := c.routine != Character.Routine.STAND
		var seg := c.beat_end - c.beat_start
		var t := clampf((c.global_position - c.beat_start).dot(seg) / maxf(seg.length_squared(), 0.0001), 0, 1)
		var on_beat := c.beat_start + seg * t
		var off_beat := Vector2(on_beat.x - c.global_position.x, on_beat.z - c.global_position.z).length() if walks else 0.0
		check("%s: placed %.2f m out (want %.2f), on ground (gap %.2f), moved %.2f m, off beat %.2f, layer %d" % [
				c.name, lateral, want, ground_gap, moved, Vector2(off_beat, 0).x, c.collision_layer],
				absf(lateral - want) < 0.05 and absf(ground_gap) < 0.1 and (moved > 0.3) == walks and off_beat < 0.3 and c.collision_layer == 16)
	complete()
	return false


