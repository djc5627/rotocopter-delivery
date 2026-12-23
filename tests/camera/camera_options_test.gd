extends GameTest
## CameraRig's playtest options: V, D-pad up and the phone's camera button each
## step to the next angle and lens and wrap round, the choice outlives the rig,
## and the fog, shadows and near plane move with the camera.

const CAMERA_SCENE := "res://camera/camera_rig.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"

var world: Node3D
var rig: CameraRig


func run() -> void:
	await wait_frames(1)
	root.size = Vector2i(1920, 1080)
	CameraRig.option = 0
	world = Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.add_to_group(&"suns")
	world.add_child(sun)
	await _add_rig()
	var own := [rig.pitch, rig.fov, rig.focus, rig.zoom]
	var own_distance := rig.view_distance()
	var own_fog := environment.environment.fog_depth_begin
	var own_shadow := sun.directional_shadow_max_distance
	var name_label := rig.get_node("Overlay/OptionName") as Label
	check("no option name at the start", not name_label.visible)

	await _press_key()
	var first: Dictionary = CameraRig.OPTIONS[0]
	check("V steps to the first option", rig.pitch == first["pitch"] and rig.fov == first["fov"]
			and rig.focus == own[2] + first["shift"], "%s° fov %s" % [rig.pitch, rig.fov])
	check("with its own zoom", first["zoom"] != own[3] and rig.zoom == first["zoom"], "zoom %.2f" % rig.zoom)
	check("its name shows", name_label.visible and name_label.text.contains(first["name"]), name_label.text)
	await wait_seconds(CameraRig.OPTION_NAME_TIME + 0.2)
	check("the name goes again", not name_label.visible)

	# The last option is the old short lens: much nearer, and what's measured
	# from the camera comes with it.
	while CameraRig.option != CameraRig.OPTIONS.size():
		rig.next_option()
	await wait_frames(2)
	check("an option without a zoom uses the scene's", rig.zoom == own[3], "zoom %.2f" % rig.zoom)
	var further := rig.view_distance() - own_distance
	check("a shorter lens sits much nearer", further < -20.0, "%.1f m" % further)
	check("the fog moves with it", is_equal_approx(environment.environment.fog_depth_begin - own_fog, further),
			"%.1f m" % (environment.environment.fog_depth_begin - own_fog))
	check("and the shadows", is_equal_approx(sun.directional_shadow_max_distance - own_shadow, further),
			"%.1f m" % (sun.directional_shadow_max_distance - own_shadow))
	rig.next_option()
	rig.next_option()
	await wait_frames(2)

	# The near plane cuts off nothing on the board, in any option.
	for i in CameraRig.OPTIONS.size() + 1:
		var nearest := INF
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				# As high as a balloon goes while it's on the screen.
				var top := Vector3(rig.board_size.x * 0.5 * x, 8.0, rig.board_size.y * 0.5 * z)
				nearest = minf(nearest, -(rig.camera.global_transform.affine_inverse() * top).z)
		check("%s: the near plane is in front of the board" % rig.option_name(), rig.camera.near < nearest,
				"near %.1f, nearest %.1f" % [rig.camera.near, nearest])
		rig.next_option()
		await wait_frames(2)

	# The choice outlives the board's reload between days.
	rig.queue_free()
	await wait_frames(2)
	await _add_rig()
	check("a new rig keeps the option", CameraRig.option == 1 and rig.fov == first["fov"], "option %d" % CameraRig.option)

	# D-pad up steps on; wrapping round gets the scene's own back.
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	pad.pressed = true
	Input.parse_input_event(pad)
	await wait_frames(2)
	check("D-pad up steps on", CameraRig.option == 2, "option %d" % CameraRig.option)
	while CameraRig.option != 0:
		rig.next_option()
	check("wrapping round brings back the scene's own", [rig.pitch, rig.fov, rig.focus, rig.zoom] == own)

	# The phone's button: a tap, once.
	var touch := (load(CONTROLS_SCENE) as PackedScene).instantiate() as TouchControls
	touch.always_show = true
	world.add_child(touch)
	await wait_frames(2)
	check("a phone shows the camera button", touch.is_button_shown(TouchControls.CAMERA), str(touch.debug_buttons()))
	var at := touch.button_center(TouchControls.CAMERA)
	await _touch(at, true)
	await wait_seconds(0.5)
	await _touch(at, false)
	check("a tap on it steps once", CameraRig.option == 1, "option %d" % CameraRig.option)
	rig.queue_free()
	await wait_frames(2)
	check("no camera, no button", not touch.is_button_shown(TouchControls.CAMERA))
	CameraRig.option = 0


func _add_rig() -> void:
	rig = (load(CAMERA_SCENE) as PackedScene).instantiate()
	world.add_child(rig)
	await wait_frames(2)


func _press_key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_V
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames(2)


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
