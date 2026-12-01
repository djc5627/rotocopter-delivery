extends GameTest
## Charging a throw shifts the camera view toward that side, smoothly, and back.

var frame := 0
var level: Node3D
var cart: CartController
var rig: CameraRig
var last_pos := Vector3.ZERO
var max_step := 0.0
var samples := {}
var shift_190 := 1.0


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	cart = level.get_node("Cart")
	rig = level.get_node("CameraRig")
	await completed


## Camera's sideways position (relative to the cart's road frame) and how far
## right its view points (dot of view direction with road right).
func _measure() -> Vector2:
	var right := cart.global_basis.x
	var side_pos := (rig.global_position - cart.global_position).dot(right)
	var view := -rig.global_basis.z
	return Vector2(side_pos, view.dot(right))


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 60:
		Input.action_press("throw_right")
	if frame == 105:
		Input.action_release("throw_right")
	if frame == 200:
		Input.action_press("throw_left")
	if frame == 245:
		Input.action_release("throw_left")
	if frame > 3:
		max_step = maxf(max_step, rig.global_position.distance_to(last_pos))
	last_pos = rig.global_position
	if frame == 190:
		shift_190 = rig._throw_shift
	if frame in [59, 104, 190, 244, 330]:
		samples[frame] = _measure()
		print("f%d  camera side %+.2f m  view right %+.3f" % [frame, samples[frame].x, samples[frame].y])
	if frame >= 330:
		var idle: Vector2 = samples[59]
		var right: Vector2 = samples[104]
		var left: Vector2 = samples[244]
		check("charging right moves camera right ~0.4 m", right.x - idle.x > 0.3, "%.2f" % (right.x - idle.x))
		check("charging right turns view right", right.y > idle.y + 0.02, "")
		check("charging left moves camera left", left.x - idle.x < -0.3, "%.2f" % (left.x - idle.x))
		check("charging left turns view left", left.y < idle.y - 0.02, "")
		check("eases back after release (shift %.3f, %.3f)" % [shift_190, rig._throw_shift], absf(shift_190) < 0.02 and absf(rig._throw_shift) < 0.02, "")
		check("no jumps (max move per frame < 0.25 m)", max_step < 0.25, "%.3f" % max_step)
		complete()
		return false
	return false


