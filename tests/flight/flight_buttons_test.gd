extends GameTest
## On board the flight (levels/flight/flight.tscn, FlightButtons) and from it to the map.
## Each player's Grab and Use move only their own elf, by key or by the controller the board
## remembered, and only a new press counts; nobody else's do anything, nor anyone's behind the
## clouds, in the landing or on the map. The horn's word stays clear of the miles, and gives
## way to the flight's own. Mashing changes neither the miles nor the length. Skipping goes to
## the map with all the miles from anywhere; left alone the flight gets there after exactly
## its length. Drawing the map ahead leaves no trace. On the map nothing else is drawn, and
## New run starts on Monday with only the miles kept. Taps work on a touch device alone.

const FLIGHT := "res://levels/flight/flight.tscn"
const SCREENS: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1512, 648)]
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]
## Each player's Grab and Use keys.
const GRAB_KEYS: Dictionary[int, Key] = {1: KEY_SPACE, 2: KEY_ENTER}
const USE_KEYS: Dictionary[int, Key] = {1: KEY_F, 2: KEY_SLASH}
## The controllers the board remembers for them, and one it doesn't.
const PADS: Dictionary[int, int] = {1: 3, 2: 0}
const STRANGE_PAD := 5
## A moment with no big word of its own (s).
const QUIET := 2.0
const FRAME := 1.0 / FPS
const EVERYONE: Array[int] = [1, 2]


## A button on the screen that keeps the touches on it, as the web's Graphics button.
class Blocker:
	extends Node
	var place := Rect2()


	func blocks_touch(at: Vector2) -> bool:
		return place.has_point(at)


var flight: Flight
var copter: FlyingCopter
var words: FlightWords
var map: WorldMap
var ending: FlightEnding
var buttons: FlightButtons
var fade: ColorRect
var honks: Array[int] = []
var landings := 0
var maps := 0
var new_runs := 0


func run() -> void:
	PlayerJoin.forget_all()
	PlayerJoin._remembered.assign(PADS)
	await _check_held()
	await wait_frames(2)
	# Not before: the first frame puts the window back.
	root.size = SCREENS[0]
	await wait_frames(2)
	await _check_players()
	await _check_strangers()
	await _check_when()
	for size in SCREENS:
		root.size = size
		await wait_frames(2)
		# A fine engine climbs the highest, with either horn.
		for set_of: int in [7, 15]:
			_check_horn_word(set_of, "at %dx%d" % [size.x, size.y])
	root.size = SCREENS[0]
	await wait_frames(2)
	_check_mashing()
	await _check_skips()
	await _check_ahead()
	await _check_map()
	await _check_new_run()
	await _check_no_touch()
	flight.free()
	await _check_touch()
	PlayerJoin.forget_all()


func _add_flight(touch := false) -> void:
	flight = (load(FLIGHT) as PackedScene).instantiate() as Flight
	flight.changes_scene = false
	(flight.get_node("Buttons") as FlightButtons).always_touch = touch
	root.add_child(flight)
	flight.set_process(false)
	copter = flight.get_node("Copter") as FlyingCopter
	words = flight.get_node("Words") as FlightWords
	ending = flight.get_node("Ending") as FlightEnding
	map = ending.get_node("Map") as WorldMap
	fade = ending.get_node("Fade") as ColorRect
	buttons = flight.get_node("Buttons") as FlightButtons
	flight.honked.connect(func(player: int) -> void: honks.append(player))
	flight.landed.connect(func() -> void: landings += 1)
	flight.map_shown.connect(func() -> void: maps += 1)
	flight.new_run.connect(func() -> void: new_runs += 1)


## Starts over with the parts of [param set_of] (a bit for each fine one), and waits
## [param waits] of the frames behind the clouds.
func _start(set_of := 0, crew := EVERYONE, from := 0, waits := Flight.WAIT_FRAMES) -> void:
	var parts: Dictionary[StringName, int] = {}
	for i in PARTS.size():
		parts[PARTS[i]] = RunState.PART_FINE if set_of & (1 << i) else RunState.PART_SCRAP
	flight.start(parts, crew, from)
	for i in waits:
		flight._process(FRAME)
	honks.clear()
	landings = 0
	maps = 0
	new_runs = 0


func _key(key: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)


func _pad(device: int, button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		Input.parse_input_event(event)
	await wait_frames(2)
	flight.show_at(flight.time)


func _press_key(key: Key) -> void:
	_key(key, true)
	_key(key, false)
	await wait_frames(2)
	if not flight.is_on_map():
		flight.show_at(flight.time)


func _press_pad(device: int, button: JoyButton) -> void:
	_pad(device, button, true)
	_pad(device, button, false)
	await wait_frames(2)
	if not flight.is_on_map():
		flight.show_at(flight.time)


## What the crew are doing: "1 hops", "2 waves", and the horn's word.
func _doing() -> Array[String]:
	var doing: Array[String] = []
	for player in EVERYONE:
		var figure := copter.crew_figure(player)
		if figure and figure.is_hopping():
			doing.append("%d hops" % player)
		if figure and figure.current_pose() == ElfFigure.Pose.WAVE:
			doing.append("%d waves" % player)
	if words.word():
		doing.append(words.word())
	return doing


## Held since before the scene, by key and controller: nothing till let go and pressed again.
func _check_held() -> void:
	for down: Key in [KEY_SPACE, KEY_F, KEY_ESCAPE]:
		_key(down, true)
	_pad(PADS[2], JOY_BUTTON_A, true)
	_pad(PADS[2], JOY_BUTTON_X, true)
	await wait_frames(2)
	_add_flight()
	check("with no run it starts by itself", flight.plan != null and copter.crew_figure(1) != null)
	_start()
	flight.show_at(QUIET)
	for i in 5:
		for down: Key in [KEY_SPACE, KEY_F, KEY_ESCAPE]:
			_key(down, true, true)
		await wait_frames(1)
	flight.show_at(QUIET)
	check("held since before, nothing happens", _doing().is_empty() and honks.is_empty()
			and not ending.is_leaving(), str(_doing()))
	for down: Key in [KEY_SPACE, KEY_F, KEY_ESCAPE]:
		_key(down, false)
	_pad(PADS[2], JOY_BUTTON_A, false)
	_pad(PADS[2], JOY_BUTTON_X, false)
	await wait_frames(2)
	flight.show_at(QUIET)
	check("nor as it's let go", _doing().is_empty() and not ending.is_leaving(), str(_doing()))
	await _press_key(KEY_SPACE)
	check("pressed again it counts", _doing() == (["1 hops"] as Array[String]), str(_doing()))


func _check_players() -> void:
	for player in EVERYONE:
		for with: String in ["key", "controller"]:
			for grab: bool in [true, false]:
				_start()
				flight.show_at(QUIET)
				if with == "key":
					await _press_key(GRAB_KEYS[player] if grab else USE_KEYS[player])
				else:
					await _press_pad(PADS[player], JOY_BUTTON_A if grab else JOY_BUTTON_X)
				var meant: Array[String] = []
				meant.assign(["%d hops" % player] if grab else ["%d waves" % player, "CLONK"])
				check("player %d's %s: %s moves only them" % [player, with, "Grab" if grab else "Use"],
						_doing() == meant and honks == ([] if grab else [player]), "%s, honks %s" % [_doing(), honks])
	_start(15)
	flight.show_at(QUIET)
	var hung := copter.piece(&"horn").transform
	await wait_frames(3)
	check("the horn is still until it's sounded", copter.piece(&"horn").transform == hung)
	await _press_key(USE_KEYS[1])
	check("then it swings", not copter.piece(&"horn").transform.is_equal_approx(hung))
	_start(15)
	flight.show_at(flight.plan.start_of(FlightPlan.Phase.HORN) + flight.moment_time * 0.4)
	await wait_frames(3)
	hung = copter.piece(&"horn").transform
	flight.show_at(flight.plan.start_of(FlightPlan.Phase.HORN) + flight.moment_time * 0.5)
	await wait_frames(3)
	check("in its own moment too, with its word", words.word() == "HONK!"
			and not copter.piece(&"horn").transform.is_equal_approx(hung))
	_start(15)
	flight.show_at(QUIET)
	await _press_key(USE_KEYS[1])
	await _press_key(USE_KEYS[2])
	check("both at once, with a fine horn", _doing() == (["1 waves", "2 waves", "HONK!"] as Array[String])
			and honks == EVERYONE, str(_doing()))
	flight.show_at(QUIET + flight.wave_time + 0.01)
	check("the wave ends first", _doing() == (["HONK!"] as Array[String]), str(_doing()))
	flight.show_at(QUIET + flight.honk_time + 0.01)
	check("then the word", _doing().is_empty(), str(_doing()))
	# The crew have both hands up in the loop.
	flight.show_at(flight.plan.start_of(FlightPlan.Phase.PROPELLER) + flight.moment_time * 0.5)
	await _press_key(USE_KEYS[1])
	check("a wave shows in the loop too", copter.crew_figure(1).current_pose() == ElfFigure.Pose.WAVE
			and copter.crew_figure(2).current_pose() == ElfFigure.Pose.UP)


func _check_strangers() -> void:
	for alone: int in EVERYONE:
		var other := 3 - alone
		_start(0, [alone])
		flight.show_at(QUIET)
		await _press_key(GRAB_KEYS[other])
		await _press_key(USE_KEYS[other])
		await _press_pad(PADS[other], JOY_BUTTON_A)
		await _press_pad(PADS[other], JOY_BUTTON_X)
		check("player %d isn't aboard: nothing" % other, _doing().is_empty() and honks.is_empty(), str(_doing()))
		await _press_pad(STRANGE_PAD, JOY_BUTTON_A)
		await _press_pad(STRANGE_PAD, JOY_BUTTON_X)
		check("a strange controller: nothing", _doing().is_empty() and honks.is_empty(), str(_doing()))
		await _press_key(USE_KEYS[alone])
		check("player %d alone: works" % alone, honks == [alone], str(honks))
	check("nobody has the controller of a player who has none", PlayerJoin.joypad_of(7) == -1)


## Nothing behind the clouds or in the landing.
func _check_when() -> void:
	_start(0, EVERYONE, 0, 1)
	await _press_key(GRAB_KEYS[1])
	await _press_key(USE_KEYS[1])
	check("nothing behind the clouds", honks.is_empty() and not copter.crew_figure(1).is_hopping(), str(honks))
	_start()
	var down := flight.plan.start_of(FlightPlan.Phase.LANDING)
	flight.show_at(down - 0.1)
	await _press_key(USE_KEYS[1])
	check("just before the landing it works", honks == [1] and "1 waves" in _doing(), str(_doing()))
	flight.show_at(down + 0.05)
	check("the landing ends it", _doing() == (["AAAAAA!"] as Array[String])
			or _doing().is_empty(), str(_doing()))
	honks.clear()
	for t: float in [0.1, flight.landing_time * 0.6, flight.landing_time - 0.5]:
		flight.show_at(down + t)
		var before := _doing()
		await _press_key(GRAB_KEYS[1])
		await _press_key(USE_KEYS[1])
		check("nothing %.1f s into the landing" % t, honks.is_empty() and _doing() == before, str(_doing()))


## Sounding the horn all the way: its word is always on the screen and off the miles, and the
## flight's own words are the same as ever.
func _check_horn_word(set_of: int, shape: String) -> void:
	var length := flight.plan.start_of(FlightPlan.Phase.LANDING)
	var own: Array[String] = []
	_start(set_of)
	for i in floori(length * 10.0):
		flight.show_at(i * 0.1)
		own.append(words.word())
	_start(set_of)
	var crowded := []
	var wrong := []
	var horn := "HONK!" if set_of & 8 else "CLONK"
	for i in floori(length * 10.0):
		flight.show_at(i * 0.1)
		buttons.used.emit(1)
		flight.show_at(i * 0.1)
		if words.word() != (own[i] if own[i] else horn):
			wrong.append([flight.time, words.word()])
		var place := words.word_rect()
		if not root.get_visible_rect().encloses(place) or place.intersects(words.miles_rect()):
			crowded.append([flight.time, place])
	check("set %d %s: the horn's word whenever there's no other" % [set_of, shape], wrong.is_empty(), str(wrong.slice(0, 3)))
	check("set %d %s: on the screen and off the miles" % [set_of, shape], crowded.is_empty(), str(crowded.slice(0, 3)))


## Plays the flight from the clouds to the map; mashing, every button of both players goes
## down every other frame. Gives the frames it took and the miles on each.
func _play_through(set_of: int, mash: bool) -> Array:
	_start(set_of)
	var frames := 0
	var miles := []
	while maps == 0 and frames < 60 * FPS:
		if mash and frames % 2:
			for player in EVERYONE:
				for keys: Dictionary[int, Key] in [GRAB_KEYS, USE_KEYS]:
					var event := InputEventKey.new()
					event.physical_keycode = keys[player]
					event.keycode = keys[player]
					event.pressed = true
					buttons._input(event)
		flight._process(FRAME)
		frames += 1
		miles.append(words.miles_text())
	return [frames, miles, flight.plan.miles, landings]


func _check_mashing() -> void:
	for set_of: int in [0, 15]:
		var calm := _play_through(set_of, false)
		var length := flight.plan.start_of(FlightPlan.Phase.MAP)
		check("set %d: left alone it gets to the map after its length" % set_of,
				absi(int(calm[0]) - roundi(length * FPS)) <= 1 and landings == 1 and maps == 1,
				"%d frames of %.0f" % [calm[0], length * FPS])
		check("set %d: with its miles" % set_of, _flown() == "+%d" % flight.plan.miles, _flown())
		var mashed := _play_through(set_of, true)
		check("set %d: mashing sounds the horn" % set_of, honks.size() > 100, "%d" % honks.size())
		check("set %d: and changes neither miles nor length" % set_of, calm == mashed and _flown() == "+%d" % calm[2],
				"%d and %d frames" % [calm[0], mashed[0]])


func _flown() -> String:
	return (map.get_node("Flown") as CutOutWord).text()


## Skips now, with Start or Escape, and says what's wrong with where it ends up, if anything.
func _skip_now(from: int) -> Array:
	var at := flight.time
	if from % 2:
		await _press_pad(STRANGE_PAD, JOY_BUTTON_START)
	else:
		await _press_key(KEY_ESCAPE)
	var frames := 0
	while maps == 0 and frames < FPS:
		flight._process(FRAME)
		frames += 1
	if maps != 1 or landings != 0 or not map.visible or map.layer != 2 or _flown() != "+%d" % flight.plan.miles \
			or absf(frames * FRAME - ending.skip_fade_time) > FRAME * 1.5:
		return [at, "maps %d" % maps, "landings %d" % landings, map.visible, map.layer, _flown(), "%d frames" % frames]
	return []


func _check_skips() -> void:
	var wrong := []
	for waited in Flight.WAIT_FRAMES:
		_start(15, EVERYONE, 0, waited)
		wrong.append(await _skip_now(waited))
	wrong = wrong.filter(func(each: Array) -> bool: return not each.is_empty())
	check("a skip from any frame behind the clouds", wrong.is_empty(), str(wrong))
	wrong.clear()
	var ends := flight.plan.start_of(FlightPlan.Phase.MAP)
	var times: Array[float] = [0.0, 0.3, ends - 0.2, ends - FRAME * 0.5]
	for phase: FlightPlan.Phase in [FlightPlan.Phase.WHEELS, FlightPlan.Phase.ENGINE, FlightPlan.Phase.PROPELLER,
			FlightPlan.Phase.HORN, FlightPlan.Phase.LANDING]:
		times.append(flight.plan.start_of(phase) + 2.0)
	for set_of: int in [0, 15]:
		for i in times.size():
			_start(set_of)
			flight.show_at(times[i])
			wrong.append(await _skip_now(i))
	wrong = wrong.filter(func(each: Array) -> bool: return not each.is_empty())
	check("a skip from every phase", wrong.is_empty(), str(wrong))
	_start()
	flight.show_at(QUIET)
	await _skip_now(0)
	for i in FPS:
		flight._process(FRAME)
	map.show_at(map.map_time + map.arm_delay + 0.5)
	await _press_pad(STRANGE_PAD, JOY_BUTTON_START)
	await _press_key(KEY_ESCAPE)
	check("on the map it does nothing", maps == 1 and new_runs == 0 and map.visible and not fade.visible)
	_start()
	check("started again, the flight is back", flight.is_visible_in_tree() and words.visible and not map.visible
			and (flight.get_node("Camera") as Camera3D).current and not flight.is_on_map())


## The map is drawn behind the clouds, with everything, and can't be pressed; then it's as if
## it never was.
func _check_ahead() -> void:
	_start(15, EVERYONE, 0, 0)
	var button := map.get_node("NewRun") as Button
	var start_seen := false
	var end_seen := false
	var bad := []
	var wipe := words.get_node("Wipe") as CloudWipe
	for i in Flight.WAIT_FRAMES:
		flight._process(FRAME)
		if not map.visible:
			continue
		if map.layer >= words.layer or wipe.amount < 1.0 or map.is_armed() or fade.visible:
			bad.append([i, map.layer, wipe.amount, map.is_armed()])
		start_seen = start_seen or map.time == 0.0
		if map.has_stopped() and button.visible and (map.get_node("Verdict") as Control).visible \
				and (map.get_node("Later") as Control).visible:
			end_seen = true
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = button.get_global_rect().get_center()
			click.global_position = click.position
			for down: bool in [true, false]:
				click.pressed = down
				root.push_input(click)
			map.press_new_run()
			await _press_key(KEY_ENTER)
			await _press_pad(PADS[1], JOY_BUTTON_A)
	check("the map is drawn ahead, start and end", start_seen and end_seen)
	check("under the clouds, and not to be pressed", bad.is_empty() and new_runs == 0 and maps == 0
			and landings == 0, "%s, %d new runs" % [bad, new_runs])
	check("and leaves no trace", not map.visible and map.layer == 2 and map.time == 0.0 and not map.is_processing()
			and flight.time == 0.0 and not flight.is_on_map() and flight.visible and not fade.visible
			and not copter.is_loose(FlyingCopter.FRAME))
	flight.show_at(1.0)
	flight.skip()
	for i in FPS:
		flight._process(FRAME)
	map.show_at(map.map_time + map.arm_delay)
	check("then New run can still be pressed", map.is_armed())


func _check_map() -> void:
	_start(3, EVERYONE, 20)
	flight.map_time = 2.5
	_start(3, EVERYONE, 20)
	var ends := flight.plan.start_of(FlightPlan.Phase.MAP)
	flight.show_at(ends - ending.fade_out_time * 1.01)
	var clear := not fade.visible
	flight.show_at(ends - ending.fade_out_time * 0.5)
	check("the landing fades out at its end", clear and fade.visible and absf(fade.modulate.a - 0.5) < 0.01,
			"%.2f" % fade.modulate.a)
	flight.show_at(ends - 0.001)
	flight.set_process(true)
	await wait_frames(2)
	check("the map comes up under the fade", flight.is_on_map() and map.visible and fade.modulate.a > 0.9
			and fade.color == MapBackdrop.SKY, "%.2f" % fade.modulate.a)
	var shown := flight.find_children("*", "VisualInstance3D", true, false).filter(func(node: Node) -> bool:
			return (node as Node3D).is_visible_in_tree() and node.get_viewport() == root)
	check("nothing of the flight is drawn any more", shown.is_empty() and not words.visible
			and root.get_camera_3d() == null, str(shown.slice(0, 3)))
	check("the map has the flight's numbers", _flown() == "+%d" % flight.plan.miles and map.miles_at(0.0) == 20.0
			and map.map_time == flight.map_time, "%s from %.0f" % [_flown(), map.miles_at(0.0)])
	var moved_under := false
	while fade.visible:
		moved_under = moved_under or map.miles_at(map.time) > 20.0
		await wait_frames(1)
	check("the copter waits for the fade", not moved_under and map.miles_at(map.time) == 20.0, "at %.2f s" % map.time)
	await wait_seconds(0.5)
	check("then the map runs", map.miles_at(map.time) > 20.0, "at %.2f s" % map.time)
	check("it says so once", maps == 1 and landings == 1, "%d, %d" % [maps, landings])
	flight.set_process(false)
	flight.map_time = 3.0


## Straight to the map of a flight with [param crew], ready to be pressed.
func _to_armed_map(crew: Array[int]) -> void:
	_start(0, crew)
	flight.skip()
	while not flight.is_on_map():
		flight._process(FRAME)
	for i in 20:
		flight._process(FRAME)
	map.set_process(false)
	map.show_at(map.map_time + map.arm_delay - 0.05)


func _check_new_run() -> void:
	check("the board is the game's main scene", Flight.BOARD == ProjectSettings.get_setting("application/run/main_scene"))
	_to_armed_map([1])
	honks.clear()
	await _press_pad(PADS[2], JOY_BUTTON_X)
	check("nothing before New run can be pressed", new_runs == 0 and honks.is_empty(), "%d" % new_runs)
	map.show_at(map.map_time + map.arm_delay)
	await _press_pad(STRANGE_PAD, JOY_BUTTON_X)
	check("a strange controller's X doesn't press it", new_runs == 0, "%d" % new_runs)

	# A won week, with a bit of everything.
	RunState.start_new_run(77)
	RunState.day_index = 4
	RunState.finish_day(RunState.make_record("Friday", 90, 9, 10, 1))
	RunState.stars.append(2)
	RunState.win_part(&"horn")
	RunState.cards.append(&"fragile")
	RunState.upgrades.append(&"boots")
	RunState.debug_money = true
	RunState.debug_skipped = true
	RunState.note_played(2)
	RunState.flight_from = 40
	RunState.flight_miles = 55
	MilesFlown.reset_memory()
	MilesFlown.add(95)
	await _press_pad(PADS[2], JOY_BUTTON_X)
	await _press_pad(PADS[2], JOY_BUTTON_A)
	await _press_key(USE_KEYS[1])
	check("anyone's Use presses it, aboard or not, once", new_runs == 1, "%d" % new_runs)
	check("a new run, on Monday", RunState.running and RunState.day_index == 0 and RunState.run_seed != 77)
	check("nothing is kept", RunState.records.is_empty() and RunState.run_total == 0 and RunState.stars.is_empty()
			and RunState.copter_points() == 4 and RunState.cards.is_empty() and RunState.upgrades.is_empty()
			and RunState.crew.is_empty() and not RunState.is_debug_run() and RunState.flight_from == 0
			and RunState.flight_miles == 0)
	check("but the miles", MilesFlown.total() == 95, "%d" % MilesFlown.total())
	check("and who has which controller", PlayerJoin.joypad_of(1) == PADS[1] and PlayerJoin.joypad_of(2) == PADS[2])
	MilesFlown.reset_memory()
	for press: String in ["player 1's Grab key", "player 2's Use key", "player 1's controller"]:
		_to_armed_map([1])
		map.show_at(map.map_time + map.arm_delay)
		match press:
			"player 1's Grab key":
				await _press_key(GRAB_KEYS[1])
			"player 2's Use key":
				await _press_key(USE_KEYS[2])
			_:
				await _press_pad(PADS[1], JOY_BUTTON_X)
		check("%s presses it" % press, new_runs == 1, "%d" % new_runs)


## Touches somewhere that isn't a touch device.
func _check_no_touch() -> void:
	_start()
	flight.show_at(QUIET)
	var screen := root.get_visible_rect().size
	await _tap(screen * Vector2(0.75, 0.5))
	await _tap(screen * Vector2(0.25, 0.5))
	await _tap(buttons.skip_center())
	check("off a touch device taps do nothing", _doing().is_empty() and honks.is_empty()
			and not ending.is_leaving() and not _skip_mark().is_visible_in_tree(), str(_doing()))


func _skip_mark() -> Control:
	return buttons.get_node("SkipLayer/Skip") as Control


func _check_touch() -> void:
	_add_flight(true)
	await wait_frames(2)
	var screen := root.get_visible_rect().size
	for crew: Array[int] in [[1, 2] as Array[int], [2] as Array[int]]:
		_start(0, crew)
		flight.show_at(QUIET)
		await _tap(screen * Vector2(0.55, 0.5))
		var who := crew[0]
		check("%s: a tap on the right is Grab" % [crew], _doing() == (["%d hops" % who] as Array[String]), str(_doing()))
		_start(0, crew)
		flight.show_at(QUIET)
		await _tap(screen * Vector2(0.45, 0.5))
		check("%s: and on the left Use" % [crew], _doing() == (["%d waves" % who, "CLONK"] as Array[String]), str(_doing()))
	var blocker := Blocker.new()
	blocker.place = Rect2(0.0, 0.0, 120.0, 60.0)
	blocker.add_to_group(&"touch_blockers")
	root.add_child(blocker)
	_start()
	flight.show_at(QUIET)
	await _tap(Vector2(60.0, 30.0))
	var kept := _doing().is_empty()
	await _tap(Vector2(60.0, 90.0))
	check("a tap on another button is left to it", kept and honks == [1], str(honks))
	blocker.free()
	for size in SCREENS:
		root.size = size
		await wait_frames(2)
		screen = root.get_visible_rect().size
		buttons.insets = Vector3(60.0, 44.0, 21.0)
		var place := Rect2(buttons.skip_center(), Vector2.ZERO).grow(buttons.skip_radius)
		check("at %dx%d: the >> is on the screen, inside the notch and off the miles" % [size.x, size.y],
				_skip_mark().is_visible_in_tree() and _skip_mark().position == buttons.skip_center()
				and Rect2(60.0, 0.0, screen.x - 104.0, screen.y).encloses(place)
				and not place.intersects(words.miles_rect()), str(place))
	_start(0, EVERYONE, 0, 3)
	check("it's there behind the clouds too", _skip_mark().is_visible_in_tree())
	_start()
	flight.show_at(QUIET)
	var grabs := [0]
	buttons.grabbed.connect(func(_player: int) -> void: grabs[0] += 1)
	await _tap(buttons.skip_center())
	check("a tap on it skips, and isn't a Grab", ending.is_leaving() and grabs[0] == 0
			and not _skip_mark().is_visible_in_tree())
	while not flight.is_on_map():
		flight._process(FRAME)
	map.set_process(false)
	map.show_at(map.map_time + map.arm_delay + 0.5)
	await _tap_map(screen * Vector2(0.75, 0.4))
	await _tap_map(screen * Vector2(0.25, 0.4))
	await _tap_map(buttons.skip_center())
	check("on the map a tap elsewhere does nothing", new_runs == 0 and maps == 1 and honks.is_empty()
			and not _skip_mark().is_visible_in_tree(), "%d" % new_runs)
	await _tap_map((map.get_node("NewRun") as Button).get_global_rect().get_center())
	check("a tap on New run presses it", new_runs == 1, "%d" % new_runs)


func _tap_map(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = down
		Input.parse_input_event(event)
		await wait_frames(2)
