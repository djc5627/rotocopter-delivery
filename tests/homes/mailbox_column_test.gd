extends GameTest

## Sweeps cart positions and charges at each customer mailbox. For every throw
## whose top-down path crosses the mailbox's footprint, checks whether the
## trace (as the package flies) is caught by the mailbox zone. Also reports how
## high the package was over the mailbox, and how many the old 0.9 m-tall zone
## (top at 1.7 m) would have caught.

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
	var space := root.get_world_3d().direct_space_state
	var g := ThrowArc.default_gravity()
	var crossing := 0
	var caught := 0
	var old_would_catch := 0
	var max_height := 0.0
	for h: Node in level.get_node("TestChunk/Homes").get_children():
		var home := h as Home
		var zone := home.get_node("MailboxZone") as Node3D
		var box := zone.global_position
		var base_y := home.global_position.y
		var k := 0
		while k <= 54:
			var p := home.road_distance - 25.0
			while p < home.road_distance + 3.0:
				cart.progress = p
				cart.lateral_offset = 0.0
				cart.speed = cart.cruise_speed
				cart._place()
				thrower.charging_side = int(home.side)
				thrower.charge = k / 54.0
				var st := thrower.launch_state()
				# Where does the flight pass the mailbox (top-down closest point)?
				var o: Vector3 = st.origin
				var v: Vector3 = st.velocity
				var flat_v := Vector2(v.x, v.z)
				var t := (Vector2(box.x - o.x, box.z - o.z)).dot(flat_v) / flat_v.length_squared()
				var at := ThrowArc.position_at(o, v, t, g)
				var local := zone.to_local(at)
				var ground := ThrowArc.trace(space, o, v, g, 1)
				# Crossing = passes over the footprint before reaching the ground.
				if t > 0.0 and absf(local.x) < 0.5 and absf(local.z) < 0.6 and not ground.is_empty() and ground.time > t:
					crossing += 1
					var height := at.y - base_y
					max_height = maxf(max_height, height)
					var hit := ThrowArc.trace(space, o, v, g, 1 | 8)
					if not hit.is_empty() and hit.collider is DeliveryZone:
						caught += 1
					if height <= 1.7:
						old_would_catch += 1
				p += 0.5
			k += 3
	thrower.charging_side = 0
	print("throws whose path crosses a mailbox: %d" % crossing)
	print("caught by the new 4 m column: %d (%.0f%%)" % [caught, 100.0 * caught / maxf(crossing, 1)])
	print("old 1.7 m-tall zone would have caught: %d (%.0f%%)" % [old_would_catch, 100.0 * old_would_catch / maxf(crossing, 1)])
	print("highest a crossing package was over a mailbox: %.2f m" % max_height)
	if caught != crossing:
		failures += 1
	complete()
	return false
