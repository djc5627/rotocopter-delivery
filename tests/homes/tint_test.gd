extends GameTest
## The arrow turns green only on the mailbox of a home that wants a package.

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
	var homes := level.get_node("TestChunk/Homes")
	var mat := (marker.get_node("Shaft") as MeshInstance3D).mesh.get("material") as StandardMaterial3D
	# Find a charge and position that lands in each home's mailbox, then render the marker.
	for name: String in ["Home1", "Home3"]:  # customer, non-customer
		var home: Home = homes.get_node(name)
		var found := false
		var p := home.road_distance - 20.0
		while p < home.road_distance and not found:
			for k: int in range(0, 55):
				cart.progress = p
				cart.lateral_offset = 0.0
				cart._place()
				thrower.charging_side = int(home.side)
				thrower.charge = k / 54.0
				marker._process(1.0 / 60.0)
				if marker.visible and marker.landing_point.distance_to(home.get_node("MailboxZone").global_position) < 3.0 and marker.on_wanted_mailbox == home.wants_package() and (home.wants_package() or _on_zone(marker, home)):
					found = true
					break
			p += 0.25
		var green := mat.albedo_color.is_equal_approx(marker.perfect_color)
		check("%s (%s): arrow %s" % [name, "customer" if home.wants_package() else "not a customer", "green" if green else "yellow"], found and green == home.wants_package(), "")
	# Off any mailbox: yellow.
	cart.progress = 5.0
	cart._place()
	thrower.charging_side = -1
	thrower.charge = 0.0
	marker._process(1.0 / 60.0)
	check("open ground: arrow yellow", mat.albedo_color.is_equal_approx(marker.aim_color) and not marker.on_wanted_mailbox, "")
	thrower.charging_side = 0
	complete()
	return false


## For a non-customer, check the trace really ended on its mailbox zone.
func _on_zone(marker: LandingMarker, home: Home) -> bool:
	var zone := home.get_node("MailboxZone") as Node3D
	var local := zone.to_local(marker.landing_point)
	return absf(local.x) <= 0.51 and absf(local.z) <= 0.61


