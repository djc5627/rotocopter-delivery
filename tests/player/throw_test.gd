extends GameTest
## Drives the real test_ride level: charge-and-release throws to both sides.
## Checks the package lands where ThrowArc.trace predicted at release.

var frame := 0
var level: Node3D
var cart: CartController
var thrower: Thrower
var overlay_label: Label

var predicted := {}
var landed_at := Vector3.INF
var landed_on: Object
var throws_seen := 0
var current_package: Package
var release_cart_pos := Vector3.ZERO
var release_cart_right := Vector3.ZERO
var charge_at_release := 0.0
var distance_at_release := 0.0
var max_charge_seen := 0.0

# Script: [start frame, end frame (release), action]
var plan := [
	[10, 40, "throw_right"],   # 0.5 s hold
	[200, 201, "throw_left"],  # tap
	[400, 500, "throw_right"], # held past full charge
]
var results: Array[Dictionary] = []


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	remove_thieves()
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	overlay_label = level.get_node("DebugOverlay/Label")
	thrower.thrown.connect(_on_thrown)
	await completed


func _on_thrown(p: Package) -> void:
	throws_seen += 1
	current_package = p
	landed_at = Vector3.INF
	release_cart_pos = cart.global_position
	release_cart_right = cart.global_basis.x
	p.landed.connect(func(pos: Vector3, col: Object) -> void:
		landed_at = pos
		landed_on = col)
	# Predict from the exact launch values, the same way the marker will.
	var space := root.get_world_3d().direct_space_state
	predicted = ThrowArc.trace(space, p._origin, p._velocity, ThrowArc.default_gravity(), p.landing_mask, [p.get_rid()])


func _process(_delta: float) -> bool:
	frame += 1
	for step: Array in plan:
		if frame == step[0]:
			Input.action_press(step[2])
		if frame == step[1]:
			charge_at_release = thrower.charge
			distance_at_release = thrower.current_distance()
			Input.action_release(step[2])
	if thrower.is_charging():
		max_charge_seen = maxf(max_charge_seen, thrower.charge)
	if frame == 30:
		print("overlay while charging: ", overlay_label.text.split("\n")[4])
		check("charging right at frame 30", thrower.is_charging() and thrower.charging_side == 1, "")
	# Record each landing once.
	if landed_at != Vector3.INF and results.size() < throws_seen:
		var side_dist := (landed_at - release_cart_pos).dot(release_cart_right)
		results.append({"err": landed_at.distance_to(predicted.get("position", Vector3.INF)),
			"side": side_dist, "charge": charge_at_release, "dist": distance_at_release,
			"collider": landed_on})
	if frame == 190:
		check("first package still exists 1 s after landing", is_instance_valid(current_package), "")
	if frame == 390:
		var packages := level.get_children().filter(func(n: Node) -> bool: return n is Package)
		print("packages in level at frame 390: %d" % packages.size())
	if frame >= 800:
		for i: int in results.size():
			var r := results[i]
			print("throw %d: charge %.2f target %.1f m | landed %.2f m to the side | error vs prediction %.3f m | on %s" % [
				i + 1, r.charge, r.dist, r.side, r.err, r.collider.name if r.collider else "?"])
		check("three throws, three landings", throws_seen == 3 and results.size() == 3, "%d/%d" % [throws_seen, results.size()])
		if results.size() == 3:
			check("all land within 5 cm of prediction", results.all(func(r: Dictionary) -> bool: return r.err < 0.05), "")
			check("right throws land right, left lands left", results[0].side > 0 and results[1].side < 0 and results[2].side > 0, "")
			check("tap is short (≈ min distance)", absf(results[1].dist - thrower.min_distance) < 0.5, "%.2f" % results[1].dist)
			check("long hold caps at full charge", is_equal_approx(results[2].charge, 1.0), "%.2f" % results[2].charge)
		var left := level.get_children().filter(func(n: Node) -> bool: return n is Package)
		check("packages removed after their lifetime", left.is_empty(), "%d left" % left.size())
		complete()
		return false
	return false


