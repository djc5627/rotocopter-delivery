extends GameTest
## The drawn arrow is length_scale of the throw (at least min_length), points
## at the level-ground landing spot, and the ring stays on the real landing.

var frame := 0


func run() -> void:
	var level: Node3D = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var level := root.get_child(root.get_child_count() - 1)
	var cart: CartController = level.get_node("Cart")
	var thrower: Thrower = cart.get_node("Thrower")
	var marker: LandingMarker = cart.get_node("LandingMarker")
	var head := marker.get_node("Head") as Node3D
	var ring := marker.get_node("Ring") as Node3D
	cart.progress = 8.0
	cart._place()
	for c: float in [0.0, 0.5, 1.0]:
		thrower.charging_side = -1
		thrower.charge = c
		marker._ring_shown = false
		marker._process(1.0 / 60.0)
		var st := thrower.launch_state()
		var origin: Vector3 = st.origin
		# Arrow tip: apex of the head prism (+0.5 along its scaled Y).
		var tip: Vector3 = head.global_position + head.global_basis.y * (marker.head_length * 0.5)
		var start := origin
		var full := Vector2(marker.arrow_tip.x - start.x, marker.arrow_tip.z - start.z)
		var is_level: bool = absf(tip.y - origin.y) < 0.01
		var drawn := Vector2(tip.x - start.x, tip.z - start.z)
		var want := minf(full.length() - marker.start_gap, maxf(marker.min_length, (full.length() - marker.start_gap) * marker.length_scale)) + marker.start_gap
		var aligned := full.normalized().dot(drawn.normalized()) > 0.999
		var ring_gap := Vector2(ring.global_position.x - marker.landing_point.x, ring.global_position.z - marker.landing_point.z).length()
		check("charge %.1f: throw %.1f m, arrow %.1f m (want %.1f), points at landing %s, level %s, ring on landing (%.2f m)" % [
			c, full.length(), drawn.length(), want, aligned, is_level, ring_gap],
			absf(drawn.length() - want) < 0.05 and aligned and is_level and ring_gap < 0.05, "")
	thrower.charging_side = 0
	complete()
	return false


