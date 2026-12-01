extends GameTest
## Loads test_ride and checks that throws land on the road, the hill and the ground.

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
	var g := ThrowArc.default_gravity()
	var space := root.get_world_3d().direct_space_state

	var body := chunk.find_child("GroundCollision", true, false) as StaticBody3D
	check("chunk built GroundCollision on layer 1", body != null and body.collision_layer == 1 and body.get_child_count() == 2, "")

	# Straight down at several road distances: hit height should match frame_at.
	for d: float in [5.0, 40.0, 80.0, 100.0]:
		var f := chunk.global_transform * chunk.frame_at(d)
		var q := PhysicsRayQueryParameters3D.create(f.origin + Vector3.UP * 10.0, f.origin + Vector3.DOWN * 10.0)
		var hit := space.intersect_ray(q)
		check("down-ray on road at %.0f m hits road height %.2f" % [d, f.origin.y], not hit.is_empty() and absf(hit.position.y - f.origin.y) < 0.01, "%s" % hit.get("position"))

	# Throws from cart height, to both sides, onto the verge (6 m out) at flat and hill sections.
	for d: float in [10.0, 80.0]:
		var f := chunk.global_transform * chunk.frame_at(d)
		var origin := f.origin + Vector3.UP * 1.2
		for side: float in [-1.0, 1.0]:
			var v := ThrowArc.launch_velocity(f.basis.x * side, 6.0, 35.0, -f.basis.z * 9.0, g)
			var hit := ThrowArc.trace(space, origin, v, g, 1)
			var ok: bool = not hit.is_empty() and hit.collider == body
			var rise: float = 0.0 if hit.is_empty() else hit.position.y - f.origin.y
			check("throw %s at %.0f m lands on chunk ground (Δy %.2f)" % ["right" if side > 0 else "left", d, rise], ok, "%s" % hit.get("position"))

	# A long throw past the verge (half width 4.5 + verge 14 = 18.5 m) lands on Ground.
	var f0 := chunk.global_transform * chunk.frame_at(20.0)
	var vlong := ThrowArc.launch_velocity(f0.basis.x, 25.0, 35.0, Vector3.ZERO, g)
	var hlong := ThrowArc.trace(space, f0.origin + Vector3.UP * 1.2, vlong, g, 1)
	var ground_body := level.get_node("Ground/Body")
	check("long throw lands on Ground plane at y≈-0.05", not hlong.is_empty() and hlong.collider == ground_body and absf(hlong.position.y + 0.05) < 0.01, "%s" % hlong.get("position"))

	complete()
	return false


