extends GameTest
## Pausing. On the greybox board a PauseMenu is hidden and the game runs. The
## "pause" action pauses the whole tree and shows the menu, and the menu keeps
## processing while paused; pressing it again resumes and hides it. Freeing
## the menu while paused unpauses. The action has a keyboard key and a
## controller's Start button.
##
## The menu's Start over row: one press only asks, two start a fresh Monday,
## unpaused. Going to another row, a click elsewhere or closing the menu cancels,
## and a held press is one press. The menu fits a phone held sideways.
##
## The debug money row, there only while the board's RunDebugSkip is on: each press gives the
## run DEBUG_MONEY, in the day and in the evening, no part of what the day made. The shop shows
## it at once, and the run saves no best.

const SOUND_SAVE := "user://pause_test_sound.cfg"
const MUSIC_SAVE := "user://pause_test_music.cfg"
const BEST_SAVE := "user://pause_test_best.cfg"
## Any controller works, so not the first one's.
const PAD := 3
const RUN_SEED := 77
## The smallest screen, a phone's and a square one.
const SHAPES := [Vector2i(1152, 648), Vector2i(1404, 648), Vector2i(648, 648)]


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
	await wait_frames(2)
	await _test_start_over()
	await _test_debug_money()


func _test_debug_money() -> void:
	_clean_up()
	RunState.reset()
	var off := (load("res://levels/greybox_board/greybox_board.tscn") as PackedScene).instantiate()
	(off.find_children("*", "RunDebugSkip", true, false).front() as RunDebugSkip).enabled = false
	root.add_child(off)
	await wait_frames(2)
	check("no debug money row with the debug skip off", off.find_child("DebugMoney", true, false) == null
			and off.find_child("StartOver", true, false) != null)
	off.free()

	RunState.reset()
	var level := _load_board()
	disable_pests()
	await wait_frames(3)
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	var run := level.get_node(^"Run") as Run
	var evening := level.get_node(^"Evening") as Evening
	evening.reload_on_next_day = false
	var row := menu.find_child("DebugMoney", true, false) as Button
	check("the board has a debug money row, above Start over", row != null and menu._rows[-2] == row)
	if row == null:
		return
	run.day.start_now()
	run.deliveries._add_points(12)
	await _open_debug(menu)
	check("it says what there is", row.text.contains("$12)"), row.text)
	await _key(KEY_D)
	check("a press gives the run money", RunState.run_total == PauseMenu.DEBUG_MONEY
			and run.deliveries.score == PauseMenu.DEBUG_MONEY + 12 and row.text.contains("$1012)"), row.text)
	check("which today didn't make", run.day_score() == 12, "$%d" % run.day_score())
	await _dpad(JOY_BUTTON_A)
	await _touch(row.get_global_rect().get_center())
	var wanted := PauseMenu.DEBUG_MONEY * 3 + 12
	check("so do A and a tap", run.deliveries.score == wanted and paused, "$%d" % run.deliveries.score)
	await _press_pause()

	run.day.end_day(true)
	check("the day is recorded with what it made", RunState.run_total == wanted
			and RunState.records[-1]["score"] == 12, "$%d, %s" % [RunState.run_total, RunState.records])
	RunState.run_total = 0
	evening._open_shop()
	var shop := evening.shop()
	await wait_seconds(shop.arm_delay + 0.1)
	check("setup: the shop is too dear", shop.is_showing() and not Shop.can_afford() and shop.title_text().ends_with("$0"),
			shop.title_text())
	await _open_debug(menu)
	await _key(KEY_ENTER)
	await _press_pause()
	check("over the shop it's shown at once", Shop.can_afford()
			and shop.title_text().ends_with("$%d" % PauseMenu.DEBUG_MONEY), shop.title_text())
	await _key(KEY_W)
	shop.press()
	check("and buys an upgrade at its price", RunState.upgrades.size() == 1
			and RunState.run_total == PauseMenu.DEBUG_MONEY - Shop.price(), "%s, $%d" % [RunState.upgrades, RunState.run_total])
	level.free()

	# Friday won, with some and without.
	for with_money: bool in [true, false]:
		RunState.start_new_run(RUN_SEED)
		RunState.day_index = 4
		RunState.win_part(RunState.part_order[0])
		level = _load_board()
		await wait_frames(3)
		run = level.get_node(^"Run") as Run
		if with_money:
			run.add_debug_money(PauseMenu.DEBUG_MONEY)
		run.day.end_day(true)
		var results := level.get_node(^"DayResults") as DayResults
		await until(results.is_showing, 5.0)
		check("a won week %s debug money %s" % ["with" if with_money else "without",
				"saves no best" if with_money else "saves its best"],
				results.is_showing() and results.is_new_best() != with_money
				and FileAccess.file_exists(BEST_SAVE) != with_money, results.stat_text("Best"))
		level.free()
	RunState.start_new_run(RUN_SEED)
	check("a new run starts clean", not RunState.debug_money)
	RunState.reset()
	_clean_up()


## Opens [param menu] afresh and goes down to its debug money row.
func _open_debug(menu: PauseMenu) -> void:
	menu.set_paused(false)
	menu.set_paused(true)
	for i in menu._rows.size() - 2:
		await _key(KEY_S)


func _test_start_over() -> void:
	_clean_up()
	var alone := PauseMenu.new()
	alone.sound_path = SOUND_SAVE
	alone.music_path = MUSIC_SAVE
	root.add_child(alone)
	check("no Run, no Start over row", alone.find_child("StartOver", true, false) == null)
	alone.free()

	var level := _load_board()
	disable_pests()
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	var run := level.get_node(^"Run") as Run
	var row := menu.find_child("StartOver", true, false) as Button
	check("the board has a Start over row", row != null)
	if row == null:
		return
	run.reload_on_start_over = false
	run.new_run_seed = RUN_SEED
	var starts := [0]
	run.started_over.connect(func() -> void: starts[0] += 1)
	make_pile([load("res://data/items/lamp.tres") as DeliveryItem], Vector3(1, 0, 1), level)
	await wait_frames(3)

	await _test_fit(level, menu, row)

	# One press, by each kind of input, and each way to cancel it.
	_dirty_run()
	var before := _run_text()
	await _open(menu)
	await _key(KEY_D)
	check("one press asks", row.text == PauseMenu.SURE, row.text)
	check("and does nothing to the run", starts[0] == 0 and _run_text() == before and paused and menu.is_paused(),
			"%d starts, %s" % [starts[0], _run_text()])
	await _key(KEY_W)
	check("going up cancels", row.text == PauseMenu.START_OVER, row.text)
	await _key(KEY_S)
	await _key(KEY_D)
	check("then one press only asks again", starts[0] == 0 and row.text == PauseMenu.SURE,
			"%d starts, %s" % [starts[0], row.text])

	# Read before going down to the row, which would cancel by itself.
	await _press_pause()
	await _press_pause()
	check("closing and opening again cancels", menu.is_paused() and row.text == PauseMenu.START_OVER, row.text)
	await _open(menu)
	await _key(KEY_LEFT)
	check("and one press only asks again", starts[0] == 0 and row.text == PauseMenu.SURE,
			"%d starts, %s" % [starts[0], row.text])

	menu.set_paused(true)
	await _key(KEY_ENTER)
	check("Enter on another row does nothing", starts[0] == 0 and row.text == PauseMenu.START_OVER and paused, row.text)

	var at := row.get_global_rect().get_center()
	await _click(at + Vector2.LEFT * (row.size.x * 0.5 + 40.0))
	check("a click beside the row cancels", row.text == PauseMenu.START_OVER and paused, row.text)
	await _click(at)
	check("a click asks", starts[0] == 0 and row.text == PauseMenu.SURE, "%d starts, %s" % [starts[0], row.text])
	await _click((menu.find_child("Sound", true, false) as Button).get_global_rect().get_center())
	check("a click on another row cancels", row.text == PauseMenu.START_OVER, row.text)
	await _touch(at)
	check("a tap asks once", starts[0] == 0 and row.text == PauseMenu.SURE, "%d starts, %s" % [starts[0], row.text])
	await _touch(at + Vector2.LEFT * (row.size.x * 0.5 + 40.0))
	check("a tap beside the row cancels", row.text == PauseMenu.START_OVER, row.text)

	# Held presses.
	await _open(menu)
	await _key(KEY_D, 5)
	check("a held key is one press", starts[0] == 0 and row.text == PauseMenu.SURE,
			"%d starts, %s" % [starts[0], row.text])
	await _open(menu)
	for x: float in [0.6, 1.0, 0.8, 0.45, 0.9]:
		await _stick(Vector2(x, 0.0))
	check("a held stick is one press", starts[0] == 0 and row.text == PauseMenu.SURE,
			"%d starts, %s" % [starts[0], row.text])
	await _stick(Vector2(0.4, 0.9))
	await _stick(Vector2(0.9, 0.4))
	check("nor is rolling it down and back a second", starts[0] == 0, "%d starts" % starts[0])
	await _stick(Vector2.ZERO)

	# Two presses, each kind of input.
	var ways := {
		"key": _key.bind(KEY_D),
		"Enter": _key.bind(KEY_ENTER, 3),
		"d-pad": _dpad.bind(JOY_BUTTON_DPAD_RIGHT),
		"A": _dpad.bind(JOY_BUTTON_A),
		"stick": func() -> void:
			await _stick(Vector2.RIGHT)
			await _stick(Vector2.ZERO),
		"click": _click.bind(at),
		"tap": _touch.bind(at),
	}
	for way: String in ways:
		_dirty_run()
		starts[0] = 0
		await _open(menu)
		await (ways[way] as Callable).call()
		check("%s: the first asks" % way, starts[0] == 0 and row.text == PauseMenu.SURE,
				"%d starts, %s" % [starts[0], row.text])
		await (ways[way] as Callable).call()
		check("%s: two start a fresh Monday" % way, starts[0] == 1 and _is_fresh(),
				"%d starts, %s" % [starts[0], _run_text()])
		check("%s: and unpause" % way, not paused and not menu.is_paused())

	run._on_day_ended(true)
	check("the dropped day can't be recorded in the new run", _is_fresh(), _run_text())

	# Between the day's end and the results: nothing of the old day is kept.
	var day := run.day
	run._recorded = false
	_dirty_run()
	RunState.day_index = run.day_count() - 1
	day.end_day(true)
	check("the day was recorded", RunState.records.size() == 2, "%d records" % RunState.records.size())
	await _open(menu)
	await _key(KEY_D)
	await _key(KEY_D)
	check("after the day's end, a fresh Monday", _is_fresh(), _run_text())
	check("no best was saved", not FileAccess.file_exists(BEST_SAVE))
	level.free()

	# For real, mid-countdown: the board is reloaded.
	level = _load_board()
	current_scene = level
	await wait_frames(3)
	menu = level.get_node(^"PauseMenu") as PauseMenu
	run = level.get_node(^"Run") as Run
	run.new_run_seed = RUN_SEED
	_dirty_run()
	check("it's still the countdown", run.day.state == Day.State.COUNTDOWN)
	var old := level.get_instance_id()
	await _open(menu)
	await _key(KEY_D)
	await _key(KEY_D)
	await wait_frames(5)
	var board := current_scene
	check("the board is a new one", board != null and board.get_instance_id() != old and not is_instance_id_valid(old))
	if board:
		check("on Monday, running", _is_fresh() and not paused
				and not (board.get_node(^"PauseMenu") as PauseMenu).is_paused(), _run_text())
		board.free()
	RunState.reset()
	_clean_up()


## The whole menu is on the screen, and off the phone's buttons, on every shape.
func _test_fit(level: Node, menu: PauseMenu, row: Button) -> void:
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	touch._phone = true
	touch.set_process_input(true)
	touch._refresh()
	menu.set_paused(true)
	menu._set_sure(true)
	var old_size := root.size
	var old_base := root.content_scale_size
	var title := menu.find_child("Title", true, false) as Control
	for shape: Vector2i in SHAPES:
		root.size = shape
		root.content_scale_size = Vector2i(mini(shape.x, 1152), 648)
		await wait_frames(3)
		var screen := root.get_visible_rect()
		check("%s: the menu fits" % shape, screen.size == Vector2(shape)
				and screen.encloses(title.get_global_rect()) and screen.encloses(row.get_global_rect()),
				"%.0f to %.0f of %s" % [title.get_global_rect().position.y, row.get_global_rect().end.y, screen.size])
		if shape.x > shape.y:
			var at := touch.button_center(TouchControls.PAUSE)
			check("%s: the rows leave the pause button free" % shape, touch.is_button_shown(TouchControls.PAUSE)
					and not menu.blocks_touch(at) and not menu.blocks_touch(at + Vector2.LEFT * touch.skip_radius), str(at))
	root.content_scale_size = old_base
	root.size = SHAPES[0]
	menu.set_paused(false)
	touch._phone = false
	touch.set_process_input(false)
	touch._refresh()
	await wait_frames(3)


## The board, saving only to this test's own files.
func _load_board() -> Node:
	var level := load_level()
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	menu.sound_path = SOUND_SAVE
	menu.music_path = MUSIC_SAVE
	(level.get_node(^"DayResults") as DayResults).best_path = BEST_SAVE
	return level


## A run on Wednesday with something of everything.
func _dirty_run() -> void:
	RunState.start_new_run(5)
	RunState.day_index = 2
	RunState.finish_day(RunState.make_record("Tuesday", 90, 6, 8, 1, 2, 20))
	RunState.stars.append(2)
	RunState.win_part(RunState.part_order[0])


func _is_fresh() -> bool:
	return RunState.running and RunState.day_index == 0 and RunState.run_total == 0 and RunState.run_seed == RUN_SEED \
			and RunState.records.is_empty() and RunState.stars.is_empty() \
			and RunState.copter_points() == 4


func _run_text() -> String:
	return "day %d, $%d, seed %d, %d records, stars %s, parts %s" % [RunState.day_index, RunState.run_total,
			RunState.run_seed, RunState.records.size(), RunState.stars, RunState.parts]


## Opens [param menu] afresh and goes down to its last row, Start over.
func _open(menu: PauseMenu) -> void:
	menu.set_paused(false)
	menu.set_paused(true)
	for i in menu._rows.size() - 1:
		await _key(KEY_S)


func _clean_up() -> void:
	for path: String in [SOUND_SAVE, MUSIC_SAVE, BEST_SAVE]:
		DirAccess.remove_absolute(path)


## Presses [param key], repeats it [param echoes] times and lets go.
func _key(key: Key, echoes := 0) -> void:
	for i in echoes + 2:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = i < echoes + 1
		event.echo = i > 0 and event.pressed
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


func _stick(to: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.device = PAD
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


## A finger down and up, through Input so it also makes its mouse click.
func _touch(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = down
		Input.parse_input_event(event)
		await wait_frames(2)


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
