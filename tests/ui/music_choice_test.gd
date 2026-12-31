extends GameTest
## The pause menu's Music row: there only with tracks, reached with down, going
## round Off and every track, heard while paused, looping, and remembered. The
## sounds folder stands in for the tracks.

const SAVE := "user://music_choice_test.cfg"
const SOUND_SAVE := "user://music_choice_test_sound.cfg"


func run() -> void:
	await wait_frames(1)
	_clean_up()
	var real_folder := Music.folder
	var known := Music.choices()
	for file in Music._files(Music.interlude_folder) + Music._files(Music.map_folder):
		known.append(StringName(file.get_basename()))
	var unknown := Music.TRACKS.keys().filter(func(id: StringName) -> bool: return not known.has(id))
	check("every track in TRACKS has a file", unknown.is_empty(), str(unknown))
	for id in Music.choices().slice(1):
		check("%s has a credit" % id, Music.credit(id) != "")
		Music.play(id)
		await wait_frames(1)
		var track := (root.get_node(^"MusicPlayer") as AudioStreamPlayer).stream
		check("%s plays and loops" % id, Music.current() == id and track.get(&"loop") == true)
	var credited := _add_menu()
	Music.play(Music.OFF)
	credited.step_music(1)
	var shown := (credited.find_child("Credit", true, false) as Label).text
	check("the menu shows the track's credit", shown == Music.credit(Music.current()) and shown != "", shown)
	credited.step_music(-1)
	check("and none for Off", (credited.find_child("Credit", true, false) as Label).text == "")
	var flight := credited.find_child("FlightCredit", true, false) as Label
	check("the flight's tune is credited even then", flight != null and flight.text.contains("tcarisland")
			and flight.text.contains("CC BY"))
	check("but isn't a choice", not Music.choices().has(&"jumping_jamboree"))
	credited.free()
	_clean_up()
	Music.folder = "res://common/audio/music_choice_test_none/"
	var menu := _add_menu()
	check("no tracks, no Music row", menu.find_child("Music", true, false) == null)
	menu.set_paused(true)
	check("nor a Music volume one", menu.find_child("MusicVolume", true, false) == null)
	await _key(KEY_S)
	await _key(KEY_A)
	check("down then stays on Sound", menu.sound_level() == &"medium", menu.sound_level())
	menu.free()

	Music.folder = Sfx.FOLDER
	var ids := Music.choices()
	var sounds := {}
	for id: StringName in Sfx.SOUNDS:
		for file: StringName in Sfx.files_of(id):
			sounds[file] = true
	check("Off comes first, then the tracks by name", ids[0] == Music.OFF and ids.size() == sounds.size() + 1
			and ids[1] == &"beetle_alert", str(ids.slice(0, 3)))
	menu = _add_menu()
	await wait_frames(2)
	_check_track(menu, ids[1], "the first track plays to begin with")
	check("starting writes no file", not FileAccess.file_exists(SAVE))
	var player := root.get_node(^"MusicPlayer") as AudioStreamPlayer
	await wait_seconds(0.5)
	check("a track loops", (player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
			and (player.stream as AudioStreamWAV).loop_end > 1000)
	check("the file's own sound doesn't", (load(Sfx.FOLDER + ids[1] + ".wav") as AudioStreamWAV).loop_mode
			== AudioStreamWAV.LOOP_DISABLED)

	await _key(KEY_S)
	await _key(KEY_D)
	_check_track(menu, ids[1], "nothing changes in play")
	menu.set_paused(true)
	var level := menu.sound_level()
	await _key(KEY_S)
	await _key(KEY_D)
	_check_track(menu, ids[2], "down, then right, is the next track")
	check("heard while paused", paused and player.playing and player.can_process())
	check("the volume stays", menu.sound_level() == level)
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_check_track(menu, Music.OFF, "left twice is Off")
	await _key(KEY_LEFT)
	_check_track(menu, ids[-1], "left again goes round to the last")
	await _key(KEY_D)
	_check_track(menu, Music.OFF, "right goes round to Off")
	await _stick(Vector2(0.3, -0.9))
	await _stick(Vector2.ZERO)
	await _stick(Vector2(-0.9, 0.6))
	await _stick(Vector2.ZERO)
	check("stick up, then left with a drift down, turns the sound down", menu.sound_level() != level
			and Music.current() == Music.OFF, "%s, %s" % [menu.sound_level(), Music.current()])

	var row := menu.find_child("Music", true, false) as Button
	await _click(row.get_global_rect().get_center())
	_check_track(menu, ids[1], "a click on the row is the next one")
	await _click(row.get_global_rect().position + Vector2(menu.arrow_size.x, row.size.y * 0.5))
	_check_track(menu, Music.OFF, "a click on its left arrow is the one before")
	await _click(row.get_global_rect().get_center())
	await _click(row.get_global_rect().get_center())
	_check_track(menu, ids[2], "two more clicks")
	check("the row blocks touches", menu.blocks_touch(row.get_global_rect().get_center()))

	await _volume(menu, player)
	_check_track(menu, ids[2], "the volume leaves the track")

	var stream := player.stream
	menu.free()
	menu = _add_menu()
	await wait_frames(2)
	_check_track(menu, ids[2], "the next menu has the same track")
	check("which carries on, not starts again", player.stream == stream and player.playing)
	_check_volume(menu, player, &"low", "and the same volume")
	menu.step_music(1)
	_check_volume(menu, player, &"low", "the next track is as quiet")
	check("saving a track keeps the volume", Music.load_level(SAVE) == &"low", Music.load_level(SAVE))
	menu.free()
	Music.play(Music.OFF)
	check("Off is saved as a choice", _saved_after_off() == Music.OFF)
	Music.save_choice(SAVE, &"gone")
	check("a track that's gone gives the first", Music.load_choice(SAVE) == ids[1])
	Music.save_level(SAVE, &"gone")
	check("an unknown volume gives High", Music.load_level(SAVE) == &"high")
	_clean_up()
	Music.save_choice(SAVE, ids[2])
	check("so does a file with only a track", Music.load_level(SAVE) == &"high" and Music.load_choice(SAVE) == ids[2])
	Music.set_level(Music.DEFAULT_LEVEL)
	Music.folder = real_folder
	_clean_up()


## The Music volume row, under Music: it stops at its ends by key, goes round by
## click, and changes the music playing. Leaves it at Low.
func _volume(menu: PauseMenu, player: AudioStreamPlayer) -> void:
	_check_volume(menu, player, &"high", "the music starts at High")
	menu.set_paused(false)
	menu.set_paused(true)
	await _key(KEY_S)
	await _key(KEY_S)
	await _key(KEY_D)
	_check_volume(menu, player, &"high", "right at High stays")
	await _key(KEY_A)
	_check_volume(menu, player, &"medium", "left is Medium")
	await _key(KEY_A)
	await _key(KEY_A)
	_check_volume(menu, player, &"low", "and stops at Low")
	var row := menu.find_child("MusicVolume", true, false) as Button
	await _click(row.get_global_rect().get_center())
	_check_volume(menu, player, &"medium", "a click goes up")
	await _click(row.get_global_rect().get_center())
	await _click(row.get_global_rect().get_center())
	_check_volume(menu, player, &"low", "and round")
	var bottom := (menu.find_child("FlightCredit", true, false) as Control).get_global_rect().end.y
	check("the menu fits the screen", bottom <= root.get_visible_rect().end.y, "%.0f" % bottom)


## The level, the row's text and the player all agree on [param want]. High is
## 80% of the track's own volume.
func _check_volume(menu: PauseMenu, player: AudioStreamPlayer, want: StringName, label: String) -> void:
	var text := (menu.find_child("MusicVolume", true, false) as Button).text
	var share := db_to_linear(player.volume_db - Music.DEFAULT_DB)
	check(label, Music.level() == want and is_equal_approx(share, 0.8 * Music.LEVELS[want].share)
			and text == "Music volume: " + Music.LEVELS[want].name, "%s, share %.2f, \"%s\"" % [Music.level(), share, text])


func _saved_after_off() -> StringName:
	Music.save_choice(SAVE, Music.OFF)
	return Music.load_choice(SAVE)


func _clean_up() -> void:
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SOUND_SAVE)


func _add_menu() -> PauseMenu:
	var menu := PauseMenu.new()
	menu.sound_path = SOUND_SAVE
	menu.music_path = SAVE
	root.add_child(menu)
	return menu


## The track, the row's text and the player all agree on [param want].
func _check_track(menu: PauseMenu, want: StringName, label: String) -> void:
	var player := root.get_node_or_null(^"MusicPlayer") as AudioStreamPlayer
	var text := (menu.find_child("Music", true, false) as Button).text
	check(label, Music.current() == want and text == "Music: " + Music.title(want)
			and player.playing == (want != Music.OFF), "%s, \"%s\", playing %s" % [Music.current(), text, player.playing])


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await wait_frames(1)


func _stick(to: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.device = 3
		event.axis = axis
		event.axis_value = to.x if axis == JOY_AXIS_LEFT_X else to.y
		Input.parse_input_event(event)
		await wait_frames(1)


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = root.get_final_transform() * at
		click.global_position = click.position
		click.pressed = down
		Input.parse_input_event(click)
		await wait_frames(2)
