extends GameTest
## TouchControls: controller hides the touch controls, a touch brings them
## back, portrait shows the rotate prompt and pauses the game.





func _frames(n: int) -> void:
	for i in n:
		await process_frame


func run() -> void:
	var level: Node = (load("res://levels/test_ride.tscn") as PackedScene).instantiate()
	var touch := level.get_node("TouchControls") as TouchControls
	touch.always_show = true
	root.add_child(level)
	await _frames(3)
	var joystick := touch.get_node("Joystick") as Control
	var prompt := touch.get_node("RotatePrompt") as Control
	print("screen ", root.get_visible_rect().size)
	check("on in landscape: controls shown", touch.visible and joystick.visible and not prompt.visible)
	check("not paused", not paused)

	var drift := InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.2
	Input.parse_input_event(drift)
	await _frames(2)
	check("stick drift ignored", joystick.visible and not touch.is_using_gamepad())

	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	Input.parse_input_event(button)
	await _frames(2)
	check("controller button hides controls", not joystick.visible and touch.is_using_gamepad())

	var tap := InputEventScreenTouch.new()
	tap.position = Vector2(600, 300)
	tap.pressed = true
	Input.parse_input_event(tap)
	tap = tap.duplicate()
	tap.pressed = false
	Input.parse_input_event(tap)
	await _frames(2)
	check("touch brings controls back", joystick.visible and not touch.is_using_gamepad())

	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = -0.9
	Input.parse_input_event(push)
	await _frames(2)
	check("pushing the stick hides controls", not joystick.visible)

	root.size = Vector2i(390, 844)
	await _frames(3)
	print("screen ", root.get_visible_rect().size)
	check("portrait: prompt shown", prompt.visible and not joystick.visible)
	check("portrait: game paused", paused)

	root.size = Vector2i(844, 390)
	await _frames(3)
	check("landscape again: prompt gone", not prompt.visible)
	check("landscape again: unpaused", not paused)

