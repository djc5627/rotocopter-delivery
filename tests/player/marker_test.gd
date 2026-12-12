extends GameTest
## Checks the landing marker: hidden when idle, shown while charging, and its
## last position before release matches where the package actually lands.

var frame := 0
var level: Node3D
var cart: CartController
var thrower: Thrower
var marker: LandingMarker

var marker_last := Vector3.INF
var marker_was_visible := false
var landed_at := Vector3.INF
var errors: Array[float] = []
var labels: Array[String] = []
var marker_hidden_while_idle := true

# [press frame, release frame, throw action, steer action or ""]
var plan := [
	[20, 60, "throw_right", ""],
	[200, 230, "throw_left", "steer_right"],   # steering while charging
	[400, 460, "throw_right", "accelerate"],   # speed changing while charging
]
var hill_throw_done := false


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	remove_thieves()
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	marker = cart.get_node("LandingMarker")
	thrower.thrown.connect(func(p: Package) -> void:
		p.landed.connect(func(pos: Vector3, _c: Object) -> void: landed_at = pos))
	await completed


func _process(_delta: float) -> bool:
	frame += 1
	for step: Array in plan:
		if frame == step[0]:
			Input.action_press(step[2])
			if step[3] != "":
				Input.action_press(step[3])
		if frame == step[1]:
			Input.action_release(step[2])
		if frame == step[1] + 10 and step[3] != "":
			Input.action_release(step[3])
			labels.append("%s%s" % [step[2], " + " + step[3] if step[3] != "" else ""])
	# Hill throw: start charging when the cart reaches ~70 m.
	if not hill_throw_done and frame > 600 and cart.progress > 68.0 and cart.progress < 70.0 and not thrower.is_charging():
		Input.action_press("throw_left")
	if not hill_throw_done and thrower.is_charging() and thrower.charge > 0.6 and cart.progress > 68.0:
		Input.action_release("throw_left")
		hill_throw_done = true
		labels.append("throw_left on the hill (progress %.0f)" % cart.progress)

	# Marker state after this frame's processing is read on the next frame, so
	# remember the last position seen while it was visible.
	if marker.visible:
		marker_last = marker.landing_point
		marker_was_visible = true
	elif not thrower.is_charging() and frame > 5 and frame < 20:
		marker_hidden_while_idle = marker_hidden_while_idle and not marker.visible

	if landed_at != Vector3.INF:
		errors.append(landed_at.distance_to(marker_last))
		landed_at = Vector3.INF

	if frame >= 1400:
		check("marker hidden before any charge", marker_hidden_while_idle, "")
		check("marker appeared while charging", marker_was_visible, "")
		check("marker hidden after the last throw", not marker.visible, "")
		for i: int in errors.size():
			print("  %s: marker vs landing %.3f m" % [labels[i] if i < labels.size() else "?", errors[i]])
		check("4 throws landed", errors.size() == 4, "%d" % errors.size())
		check("every landing within 0.35 m of the marker", errors.all(func(e: float) -> bool: return e < 0.35), "")
		complete()
		return false
	return false


