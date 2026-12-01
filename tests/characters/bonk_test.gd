extends GameTest
## A real throw from the cart at a standing character: the marker turns
## green on them, the package bonks them, the tracker counts it and the
## package bounces back.

var frame := 0
var bonked_by: Package = null
var thrown_package: Package = null
var throw_frame := -1
var level: Node3D


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var cart: CartController = level.get_node("Cart")
	var thrower: Thrower = cart.get_node("Thrower")
	var marker: LandingMarker = cart.get_node("LandingMarker")
	var tracker: DeliveryTracker = level.get_node("DeliveryTracker")
	var folk: Character = level.get_node("TestChunk/Characters/Folk2")  # stands, left side, d 30
	if frame == 5:
		folk.bonked.connect(func(p: Package, _pt: Vector3, _v: Vector3) -> void: bonked_by = p)
		thrower.thrown.connect(func(p: Package) -> void: thrown_package = p)
	if throw_frame < 0:
		# Freeze the cart a little before the folk and search charge and aim for a hit.
		cart.speed = 0.0
		cart.progress = 27.0
		cart.lateral_offset = 0.0
		cart._place()
		thrower.charging_side = -1
		var found := false
		for a: int in range(0, 60, 5):
			for c: int in 21:
				thrower.aim_angle = float(a)
				thrower.charge = c / 20.0
				marker._process(1.0 / 60.0)
				if marker.on_character:
					found = true
					break
			if found:
				break
		check("marker finds the folk (aim %.0f, charge %.2f, ring %s)" % [thrower.aim_angle, thrower.charge, marker.landing_point], found)
		if not found:
			complete()
			return false
		check("marker turns the hit colour", marker._material.albedo_color == marker.perfect_color)
		thrower._throw()
		throw_frame = frame
		return false
	if frame - throw_frame < 120:
		return false
	check("package bonked the folk", bonked_by != null and bonked_by == thrown_package)
	check("tracker counted 1 bonk, graded nothing (bonks %d, tally %s)" % [tracker.bonks, tracker.tally], tracker.bonks == 1 and tracker.tally == [0, 0, 0, 0])
	if is_instance_valid(thrown_package):
		var side_of_folk := (thrown_package.global_position - folk.global_position).dot(cart.global_basis.x)
		check("package bounced back toward the road (%.2f m to the folk's right)" % side_of_folk, side_of_folk > 0.0)
	complete()
	return false


