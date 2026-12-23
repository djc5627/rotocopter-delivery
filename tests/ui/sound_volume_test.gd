extends GameTest
## The pause menu's sound row: left and right (keys, any controller's d-pad or
## stick) step the volume and stop at the ends, only while paused, once per
## push. A tap or click steps once and never acts the elf or resumes. A change
## is heard while paused, sets the Master bus and is there for the next menu.

const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"
const SAVE := "user://sound_volume_test.cfg"
const MUSIC_SAVE := "user://sound_volume_test_music.cfg"
## Any controller works, so not the first one's.
const PAD := 3


func run() -> void:
	DirAccess.remove_absolute(SAVE)
	var menu := _add_menu()
	await wait_frames(2)
	_check_level(menu, &"high", "it starts at High")
	check("starting writes no file", not FileAccess.file_exists(SAVE))

	menu.set_paused(true)
	await wait_frames(2)
	var plays := Sfx.play_count(&"item_moved")
	await _key(KEY_D)
	_check_level(menu, &"high", "right at High stays")
	check("no change, no sound", not _preview_playing())
	await _key(KEY_A)
	_check_level(menu, &"medium", "left goes to Medium")
	check("the change is heard while paused", paused and _preview_playing())
	check("it isn't counted as a real one", Sfx.play_count(&"item_moved") == plays)
	await _key(KEY_LEFT)
	_check_level(menu, &"low", "the left arrow too")
	await _dpad(JOY_BUTTON_DPAD_LEFT)
	_check_level(menu, &"off", "the d-pad too")
	await _dpad(JOY_BUTTON_DPAD_LEFT)
	_check_level(menu, &"off", "left at Off stays")
	await _dpad(JOY_BUTTON_DPAD_RIGHT)
	_check_level(menu, &"low", "d-pad right turns it up")

	await _stick([0.6, 0.8, 1.0, 0.9, 0.45, 0.7])
	_check_level(menu, &"medium", "a held stick steps once")
	await _stick([0.0, 0.7])
	_check_level(menu, &"high", "a second push steps again")
	await _stick([-0.7])
	_check_level(menu, &"medium", "straight to the other side steps back")
	await _stick([0.0])

	menu.set_paused(false)
	await _key(KEY_A)
	await _dpad(JOY_BUTTON_DPAD_LEFT)
	await _stick([-1.0])
	_check_level(menu, &"medium", "left does nothing in play")
	menu.set_paused(true)
	await _stick([-0.9])
	_check_level(menu, &"medium", "a stick held since before the pause doesn't step")
	await _stick([0.0])
	menu.set_paused(false)
	await _key(KEY_D)
	await _dpad(JOY_BUTTON_DPAD_RIGHT)
	await _stick([1.0, 0.0])
	_check_level(menu, &"medium", "right does nothing in play")

	await _test_taps(menu)

	menu.step_sound(-1)
	var saved := menu.sound_level()
	menu.free()
	SoundVolume.apply(&"high")
	menu = _add_menu()
	_check_level(menu, saved, "a second menu starts at the saved level")
	check("which isn't the default", saved != SoundVolume.DEFAULT, saved)
	menu.free()

	SoundVolume.save_choice(SAVE, &"gone")
	menu = _add_menu()
	_check_level(menu, &"high", "an unknown saved level gives High")
	menu.free()
	SoundVolume.apply(&"low")
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("[sound\nlevel=")
	file.close()
	menu = _add_menu()
	_check_level(menu, &"high", "a broken file gives High")
	menu.free()
	DirAccess.remove_absolute(SAVE)


## With the touch controls on, where the mouse also acts as a finger.
func _test_taps(menu: PauseMenu) -> void:
	var touch := (load(CONTROLS_SCENE) as PackedScene).instantiate() as TouchControls
	touch.always_show = true
	root.add_child(touch)
	await wait_frames(2)
	var row := menu.find_child("Sound", true, false) as Button
	var at := row.get_global_rect().get_center() + Vector2.LEFT * 60.0
	await _touch(at, true)
	check("in play, a touch there steers", touch._move_finger != -1)
	await _touch(at, false)
	_check_level(menu, &"medium", "and changes nothing")

	menu.set_paused(true)
	await wait_frames(2)
	var screen := root.get_visible_rect()
	check("the row is on the screen", screen.encloses(row.get_global_rect()), str(row.get_global_rect()))
	for want: StringName in [&"high", &"off", &"low"]:
		await _touch(at, true)
		check("a tap on the row doesn't steer", touch._move_finger == -1)
		await _touch(at, false)
		_check_level(menu, want, "a tap goes on to %s" % want)
	for want: StringName in [&"medium", &"high"]:
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = root.get_final_transform() * at
			click.global_position = click.position
			click.pressed = down
			Input.parse_input_event(click)
			await wait_frames(2)
		_check_level(menu, want, "a click goes on to %s" % want)
	var arrow := Vector2(row.get_global_rect().position.x + menu.arrow_size.x, at.y)
	for want: StringName in [&"medium", &"low", &"off", &"off"]:
		await _touch(arrow, true)
		await _touch(arrow, false)
		_check_level(menu, want, "a tap on the left arrow goes down to %s" % want)
	menu.step_sound(3)
	check("still paused", paused and menu.is_paused())
	var beside := Vector2(row.get_global_rect().position.x - 60.0, at.y)
	await _touch(beside, true)
	check("a touch beside the row is the touch controls'", touch._move_finger != -1)
	await _touch(beside, false)
	_check_level(menu, &"high", "and changes nothing")
	menu.set_paused(false)
	touch.free()
	Input.emulate_touch_from_mouse = false


func _add_menu() -> PauseMenu:
	var menu := PauseMenu.new()
	menu.sound_path = SAVE
	menu.music_path = MUSIC_SAVE
	root.add_child(menu)
	return menu


## The menu's level, its text and the Master bus are all [param want].
func _check_level(menu: PauseMenu, want: StringName, label: String) -> void:
	var level: Dictionary = SoundVolume.LEVELS[want]
	var bus := AudioServer.get_bus_index(&"Master")
	var muted := AudioServer.is_bus_mute(bus)
	var share := 0.0 if muted else db_to_linear(AudioServer.get_bus_volume_db(bus))
	var text := (menu.find_child("Sound", true, false) as Button).text
	check(label, menu.sound_level() == want and is_equal_approx(share, level.share)
			and muted == (level.share == 0.0) and text == "Sound: " + level.name,
			"%s, bus at %.2f, muted %s, \"%s\"" % [menu.sound_level(), share, muted, text])


func _preview_playing() -> bool:
	var player := root.get_node_or_null(^"SfxPreview") as AudioStreamPlayer
	return player != null and player.playing


## Presses [param key], holds it long enough to repeat once, and lets go.
func _key(key: Key) -> void:
	for state: String in ["down", "echo", "up"]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = state != "up"
		event.echo = state == "echo"
		Input.parse_input_event(event)
		await wait_frames(1)


func _dpad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = PAD
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await wait_frames(1)


## Moves the stick sideways through [param values].
func _stick(values: Array[float]) -> void:
	for value in values:
		var event := InputEventJoypadMotion.new()
		event.device = PAD
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = value
		Input.parse_input_event(event)
		await wait_frames(1)


## A finger down or up, through Input so it also makes its mouse click.
func _touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	await wait_frames(2)
