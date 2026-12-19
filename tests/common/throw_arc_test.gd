extends GameTest
## Checks ThrowArc against a flat floor and a raised block.

var frame := 0


func run() -> void:
	_add_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))  # floor, top at y 0
	_add_box(Vector3(-20, 1.0, 0), Vector3(4, 2, 4))      # block, top at y 2, centred x -20
	await completed


func _add_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	root.add_child(body)


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	var g := ThrowArc.default_gravity()
	var space := root.get_world_3d().direct_space_state
	print("gravity %.2f" % g)

	# 1. Analytic: from ground height, lands exactly at distance after T = 2 v sinθ / g.
	var v := ThrowArc.launch_velocity(Vector3.RIGHT, 6.0, 35.0, Vector3.ZERO, g)
	var flight := 2.0 * v.y / g
	var land := ThrowArc.position_at(Vector3.ZERO, v, flight, g)
	check("analytic landing x≈6, y≈0", absf(land.x - 6.0) < 0.001 and absf(land.y) < 0.001, "%s" % land)
	check("velocity_at returns to launch height speed", absf(ThrowArc.velocity_at(v, flight, g).y + v.y) < 0.001, "")

	# 2. Trace onto the floor from just above it.
	var o := Vector3(0, 0.01, 0)
	var hit := ThrowArc.trace(space, o, v, g)
	check("trace hits floor near x 6", not hit.is_empty() and absf(hit.position.x - 6.0) < 0.1 and absf(hit.position.y) < 0.01, "%s" % hit.get("position"))
	check("trace time ≈ flight time", not hit.is_empty() and absf(hit.time - flight) < 0.02, "%.3f vs %.3f" % [hit.get("time", -1.0), flight])

	# 3. Carried forward velocity shifts landing forward by speed × time, not sideways.
	var carry := Vector3(0, 0, -9)
	var vc := ThrowArc.launch_velocity(Vector3.RIGHT, 6.0, 35.0, carry, g)
	var hc := ThrowArc.trace(space, o, vc, g)
	check("carried throw lands 6 m out", absf(hc.position.x - 6.0) < 0.1, "%s" % hc.position)
	check("carried throw lands 9·T ahead", absf(hc.position.z - (-9.0 * flight)) < 0.15, "z %.2f expected %.2f" % [hc.position.z, -9.0 * flight])

	# 4. Side vector with a vertical part is flattened.
	var vt := ThrowArc.launch_velocity(Vector3(1, 0.5, 0), 6.0, 35.0, Vector3.ZERO, g)
	check("tilted side flattened", vt.is_equal_approx(v), "%s vs %s" % [vt, v])

	# 5. Raised launch (a carry height of 1.2) lands a little farther.
	var hr := ThrowArc.trace(space, Vector3(0, 1.2, 0), v, g)
	check("raised launch lands farther than 6", hr.position.x > 6.2 and hr.position.x < 8.0, "%s" % hr.position)

	# 6. The block in the way catches a left throw on its top or side.
	var vl := ThrowArc.launch_velocity(Vector3.LEFT, 20.0, 35.0, Vector3.ZERO, g)
	var hb := ThrowArc.trace(space, o, vl, g)
	check("block catches the throw before the floor", not hb.is_empty() and hb.position.x > -22.01 and hb.position.x < -17.99 and hb.position.y > 0.05, "%s" % hb.get("position"))

	# 7. Miss: no floor within max_time when thrown far away from everything upward.
	var hm := ThrowArc.trace(space, Vector3(0, 500, 0), Vector3.UP, g, 0xFFFFFFFF, [], 2.0)
	check("returns empty when nothing is hit", hm.is_empty(), "")

	complete()
	return false


