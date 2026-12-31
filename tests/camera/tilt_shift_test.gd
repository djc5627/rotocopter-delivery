extends GameTest
## The board camera's tilt-shift and label: tilt_shift (key T) toggles a
## near and far depth-of-field blur on the camera's attributes, placed
## tilt_shift_band either side of the look-at point and following it as
## zoom to fit moves the camera; the label names the mode and tilt-shift
## state and hides with show_label = false. Builds its own scene with two
## stand-in Node3Ds in group "players".

const CAMERA_SCENE := "res://camera/camera_rig.tscn"
const SIZE_16_9 := Vector2i(1920, 1080)

var rig: CameraRig
var p1: Node3D
var p2: Node3D


func run() -> void:
	# Set after the first frame: a size set before it is overwritten.
	await wait_frames(1)
	root.size = SIZE_16_9
	_build_scene()
	await wait_frames(3)
	var attributes := rig.camera.attributes as CameraAttributesPractical
	check("camera has practical attributes", attributes != null, "%s" % rig.camera.attributes)
	if attributes == null:
		return

	# Off at the start.
	check("tilt-shift starts off", not rig.tilt_shift_on, "")
	check("blur off at the start", not attributes.dof_blur_far_enabled and not attributes.dof_blur_near_enabled,
			"far %s, near %s" % [attributes.dof_blur_far_enabled, attributes.dof_blur_near_enabled])
	var text_before := rig.label.text
	check("label names zoom to fit and tilt-shift off",
			text_before.contains("zoom to fit") and text_before.contains("Tilt-shift: off"), text_before)

	# T turns both blurs on, around the look-at point.
	await _press(KEY_T)
	check("tilt_shift turns blur on", attributes.dof_blur_far_enabled and attributes.dof_blur_near_enabled,
			"far %s, near %s" % [attributes.dof_blur_far_enabled, attributes.dof_blur_near_enabled])
	_check_distances("zoomed in")
	check("blur amount is tilt_shift_amount", is_equal_approx(attributes.dof_blur_amount, rig.tilt_shift_amount),
			"%.3f" % attributes.dof_blur_amount)
	var text_on := rig.label.text
	check("label changes to tilt-shift on", text_on != text_before and text_on.contains("Tilt-shift: on"), text_on)

	# T again turns them off.
	await _press(KEY_T)
	check("tilt_shift again turns blur off", not attributes.dof_blur_far_enabled and not attributes.dof_blur_near_enabled,
			"far %s, near %s" % [attributes.dof_blur_far_enabled, attributes.dof_blur_near_enabled])
	check("label changes back to tilt-shift off", rig.label.text.contains("Tilt-shift: off"), rig.label.text)

	# C names the whole board, and back.
	await _press(KEY_T)
	await _press(KEY_C)
	check("label changes to whole board", rig.label.text.contains("whole board")
			and rig.label.text.contains("Tilt-shift: on"), rig.label.text)
	await _press(KEY_C)

	# Zoom to fit: the blur follows the camera as it moves.
	p1.global_position = Vector3(-1, 0, 1)
	p2.global_position = Vector3(1, 0, 1)
	await wait_seconds(3.0)
	var near_distance := _camera_distance()
	_check_distances("zoomed back in")
	var half := rig.board_size * 0.5
	p1.global_position = Vector3(-half.x, 0, -half.y)
	p2.global_position = Vector3(half.x, 0, half.y)
	await wait_seconds(3.0)
	var far_distance := _camera_distance()
	check("zoom to fit moved the camera", absf(far_distance - near_distance) > 3.0,
			"%.2f m then %.2f m" % [near_distance, far_distance])
	_check_distances("zoomed out")

	# show_label = false hides the label. (copter_strip_test: it only shows while paused.)
	check("label visible by default", rig.label.visible, "")
	rig.show_label = false
	await wait_frames(1)
	check("show_label = false hides the label", not rig.label.visible, "")


func _camera_distance() -> float:
	return rig.camera.global_position.distance_to(rig.look_point())


## The far blur starts tilt_shift_band past the look-at point and the near
## blur tilt_shift_band before it (kept above zero).
func _check_distances(label: String) -> void:
	var attributes := rig.camera.attributes as CameraAttributesPractical
	var distance := _camera_distance()
	var want_far := distance + rig.tilt_shift_band
	var want_near := maxf(distance - rig.tilt_shift_band, 0.1)
	check(label + ": far blur at look-at distance + band", absf(attributes.dof_blur_far_distance - want_far) < 0.1,
			"%.2f m, want %.2f m" % [attributes.dof_blur_far_distance, want_far])
	check(label + ": near blur at look-at distance - band", absf(attributes.dof_blur_near_distance - want_near) < 0.1
			and attributes.dof_blur_near_distance > 0.0,
			"%.2f m, want %.2f m" % [attributes.dof_blur_near_distance, want_near])


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	rig = (load(CAMERA_SCENE) as PackedScene).instantiate()
	world.add_child(rig)
	p1 = Node3D.new()
	p1.position = Vector3(-1, 0, 0)
	p1.add_to_group("players")
	world.add_child(p1)
	p2 = Node3D.new()
	p2.position = Vector3(1, 0, 0)
	p2.add_to_group("players")
	world.add_child(p2)


## Presses and releases a key (a real key event, not an injected action).
func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames(2)
