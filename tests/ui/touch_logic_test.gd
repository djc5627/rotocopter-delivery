extends GameTest
## BoardTouchControls: stick drift doesn't count as a controller, a controller
## hides the touch controls, a touch brings them back, and portrait shows the
## rotate prompt and pauses the game until it's turned back.

const CONTROLS_SCENE := "res://ui/touch_controls/board_touch_controls.tscn"


func run() -> void:
	var touch := (load(CONTROLS_SCENE) as PackedScene).instantiate() as BoardTouchControls
	touch.always_show = true
	root.add_child(touch)
	await wait_frames(3)
	var overlay := touch.get_node("Overlay") as Control
	var prompt := touch.get_node("RotatePrompt") as Control
	print("screen ", root.get_visible_rect().size)
	check("on in landscape: controls shown",
			touch.visible and touch.are_controls_shown() and overlay.visible and not prompt.visible)
	check("not paused", not paused)

	var drift := InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.2
	Input.parse_input_event(drift)
	await wait_frames(2)
	check("stick drift ignored", touch.are_controls_shown() and not touch.is_using_gamepad(),
			"threshold %.2f" % touch.gamepad_stick_threshold)

	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	Input.parse_input_event(button)
	await wait_frames(2)
	check("controller button hides controls",
			not touch.are_controls_shown() and not overlay.visible and touch.is_using_gamepad())
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)

	var tap := InputEventScreenTouch.new()
	tap.position = Vector2(600, 300)
	tap.pressed = true
	Input.parse_input_event(tap)
	tap = tap.duplicate()
	tap.pressed = false
	Input.parse_input_event(tap)
	await wait_frames(2)
	check("touch brings controls back",
			touch.are_controls_shown() and overlay.visible and not touch.is_using_gamepad())

	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = -0.9
	Input.parse_input_event(push)
	await wait_frames(2)
	check("pushing the stick hides controls", not touch.are_controls_shown() and not overlay.visible)
	push = push.duplicate()
	push.axis_value = 0.0
	Input.parse_input_event(push)

	root.size = Vector2i(390, 844)
	await wait_frames(3)
	print("screen ", root.get_visible_rect().size)
	check("portrait: prompt shown",
			prompt.visible and touch.is_showing_rotate_prompt() and not touch.are_controls_shown())
	check("portrait: game paused", paused)

	root.size = Vector2i(844, 390)
	await wait_frames(3)
	check("landscape again: prompt gone", not prompt.visible)
	check("landscape again: unpaused", not paused)
