extends GameTest
## Pausing. On the greybox board a PauseMenu is hidden and the game runs. The
## "pause" action pauses the whole tree and shows the menu, and the menu keeps
## processing while paused; pressing it again resumes and hides it. Freeing
## the menu while paused unpauses. The action has a keyboard key and a
## controller's Start button.


func run() -> void:
	check("pause has the Start button", _has_joy_button(&"pause", JOY_BUTTON_START))
	check("pause has the Escape key", _has_key(&"pause", KEY_ESCAPE))

	var level := load_level("res://levels/greybox_board/greybox_board.tscn")
	await wait_frames(3)
	var menu := level.get_node_or_null("PauseMenu") as PauseMenu
	check("the board has a PauseMenu", menu != null)
	if menu == null:
		return
	check("it starts hidden, running", not menu.is_paused() and not paused)
	check("it keeps processing while paused", menu.process_mode == Node.PROCESS_MODE_ALWAYS)

	await _press_pause()
	check("pause pauses the game and shows the menu", paused and menu.is_paused(),
			"tree paused %s, menu %s" % [paused, menu.is_paused()])
	await wait_frames(5)
	check("it stays paused", paused)

	await _press_pause()
	check("pause again resumes and hides it", not paused and not menu.is_paused(),
			"tree paused %s, menu %s" % [paused, menu.is_paused()])

	menu.set_paused(true)
	check("set_paused(true) pauses", paused)
	menu.get_parent().remove_child(menu)
	check("taking the menu away while paused unpauses", not paused)
	menu.queue_free()
	level.queue_free()


func _press_pause() -> void:
	var down := InputEventAction.new()
	down.action = &"pause"
	down.pressed = true
	Input.parse_input_event(down)
	await wait_frames(2)
	var up := InputEventAction.new()
	up.action = &"pause"
	up.pressed = false
	Input.parse_input_event(up)
	await wait_frames(2)


func _has_joy_button(action: StringName, button: JoyButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_key(action: StringName, key: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false
