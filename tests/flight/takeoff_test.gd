extends GameTest
## The takeoff of a won week, on the real board (Takeoff). Take off! starts it: the button is
## only there on a won Friday, and a lost one goes straight to a new run. The HUD, elves and
## their boxes, beetles, raider and board's copter are gone for all of it, also when the window
## changes. On the copter are the week's crew, in their seats before it leaves the ground, with
## the run's parts, and it's out of the picture by the end, under clouds. The run is kept for
## the flight. Grab and Use work once seated. Start goes to the map, without pausing the game,
## and so does the debug skip, which then gets through the map to a new run.

const BEST_PATH := "user://takeoff_test_best.cfg"
const FLIGHT := "res://levels/flight/flight.tscn"
const FINE: Dictionary[StringName, int] = {&"wheels": 2, &"engine": 1, &"propeller": 2, &"horn": 1}
## How much later than its length it may end (s).
const SLACK := 0.2

var board: Node
var takeoff: Takeoff
var results: DayResults
var lefts: Array[bool] = []
var honks: Array[int] = []


func run() -> void:
	_delete_best()
	await _check_through()
	await _check_alone()
	await _check_skip(KEY_ESCAPE)
	await _check_skip(KEY_F2)
	await _check_lost()
	board.free()
	await _check_flight_skips()
	RunState.reset()
	_delete_best()


## A whole one, with two aboard.
func _check_through() -> void:
	await _win_friday([1, 2])
	var elf := get_nodes_in_group(&"players")[0] as Elf
	var box := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	board.add_child(box)
	# Further off than whatever is hidden for standing by the copter.
	elf.global_position = Vector3(-8.0, 0.1, 3.0)
	elf._pick_up(box)
	await wait_frames(2)
	var pest := (board.find_child("PestSpawner", true, false) as Node3D)
	var raider := (board.find_child("ThiefSpawner", true, false) as Node3D)
	var hud := board.get_node("Hud") as CanvasLayer
	var menu := (load("res://ui/quality/quality_menu.tscn") as PackedScene).instantiate() as QualityMenu
	menu.show_everywhere = true
	menu.save_path = "user://takeoff_test_quality.cfg"
	root.add_child(menu)
	check("setup: they're there before it", elf.is_carrying() and box.is_visible_in_tree() and menu.visible and elf.is_visible_in_tree() and pest.is_visible_in_tree()
			and raider.is_visible_in_tree() and hud.visible and _shown_copters() == 1)
	check("it waits for the button", not takeoff.is_playing() and takeoff.copter() == null)
	check("a won Friday: Take off!", results.button_text() == "Take off!", results.button_text())
	# Still held as it starts.
	_key(KEY_SPACE, true)
	await wait_frames(4)
	check("the button starts it", takeoff.is_playing() and not results.is_showing())
	var copter := takeoff.copter()
	check("the run's parts are on it", copter.piece(&"wheels") != null and _fits(copter))
	check("the week's crew are aboard, and nobody else", copter.crew_figure(1) != null
			and copter.crew_figure(2) != null)

	await _until_time(0.1)
	_key(KEY_SPACE, false)
	await _press(KEY_SPACE)
	await _press(KEY_F)
	check("no hop or honk before they're seated", not copter.crew_figure(1).is_hopping() and honks.is_empty())
	await _until_time(0.3 * takeoff.takeoff_time)
	for i in 2:
		check("player %d is in their seat before it revs" % (i + 1),
				copter.crew_figure(i + 1).position.is_equal_approx(FlyingCopter.SEATS[i]),
				str(copter.crew_figure(i + 1).position))
	await _press(KEY_SPACE)
	check("Grab: that elf hops", copter.crew_figure(1).is_hopping() and not copter.crew_figure(2).is_hopping())
	var horn := copter.piece(&"horn")
	var hung := horn.transform
	await _press(KEY_SLASH)
	check("Use: the bell swings", not horn.transform.is_equal_approx(hung))
	check("Use: that elf waves and the cowbell sounds", honks == ([2] as Array[int])
			and copter.crew_figure(2).current_pose() == ElfFigure.Pose.WAVE and _words().word() == "CLONK",
			"%s, \"%s\"" % [honks, _words().word()])
	check("the web's Graphics button is put away", not menu.visible)
	check("on the ground until it's up to speed", copter.position.y < 0.1 and copter.spin > 0.0)
	root.content_scale_size = Vector2i(648, 648)
	await wait_frames(3)
	_check_cleared("after the window changed")
	root.content_scale_size = Vector2i(1152, 648)
	# Pressed as it lifts off: the word goes up with it.
	await _until_time(0.68 * takeoff.takeoff_time)
	await _press(KEY_SLASH)
	var word_from := _words().word_rect().position.y
	var copter_from := root.get_camera_3d().unproject_position(copter.position).y
	await _until_time(0.8 * takeoff.takeoff_time)
	var risen := copter_from - root.get_camera_3d().unproject_position(copter.position).y
	check("the word rises with the copter", _words().word() == "CLONK" and risen > 50.0
			and absf(word_from - _words().word_rect().position.y - risen) < 25.0,
			"%.0f px, the copter %.0f" % [word_from - _words().word_rect().position.y, risen])
	await until(func() -> bool: return not lefts.is_empty(), takeoff.takeoff_time + SLACK)
	_check_cleared("at the end")
	var at := root.get_camera_3d().unproject_position(copter.global_position)
	check("gone from the picture by the end, at full speed", at.y < 0.0
			and copter.spin == FlightMoments.SPIN_FINE, str(at))
	check("then on to the flight, once, under the clouds", lefts == ([false] as Array[bool])
			and (_words().find_child("Wipe", true, false) as CloudWipe).amount == 1.0, str(lefts))
	check("the run is kept for it", RunState.records.size() == 1 and RunState.parts == FINE
			and RunState.flight_miles == 70, "%d miles" % RunState.flight_miles)
	board.free()
	check("the Graphics button is back once it's over", menu.visible)
	menu.free()


func _check_alone() -> void:
	await _win_friday([2])
	await _press_button()
	check("player 2 alone: in front, and no one else", takeoff.copter().crew_figure(2) != null
			and takeoff.copter().crew_figure(1) == null)
	await _until_time(0.3 * takeoff.takeoff_time)
	check("player 2 alone: in the front seat",
			takeoff.copter().crew_figure(2).position.is_equal_approx(FlyingCopter.SEATS[0]))


## [param key] during it: straight to the map, with the game not paused.
func _check_skip(key: Key) -> void:
	var label := OS.get_keycode_string(key)
	await _win_friday([1])
	await _press_button()
	await _until_time(0.5)
	await _press(key)
	check("%s: the game isn't paused" % label, not paused)
	check("%s: goes to the map" % label, await until(func() -> bool: return not lefts.is_empty(),
			takeoff.skip_fade_time + SLACK) and lefts == ([true] as Array[bool]), str(lefts))
	check("%s: no debug mark on the run" % label, not RunState.debug_skipped)


func _check_lost() -> void:
	await _win_friday([1], false)
	check("a lost Friday: New run", results.button_text() == "New run", results.button_text())
	await _press_button()
	check("a lost Friday: no takeoff, and a new run", not takeoff.is_playing() and takeoff.copter() == null
			and RunState.day_index == 0 and RunState.records.is_empty())


## The flight's scene: started on the map, and its own debug skip.
func _check_flight_skips() -> void:
	for on_map: bool in [true, false]:
		_start_friday([1])
		RunState.finish_day(RunState.make_record("Friday", 0, 0, 0, 0))
		var flight := (load(FLIGHT) as PackedScene).instantiate() as Flight
		flight.changes_scene = false
		flight.starts_on_map = on_map
		var new_runs: Array[bool] = []
		flight.new_run.connect(func() -> void: new_runs.append(true))
		root.add_child(flight)
		if on_map:
			check("after a skipped takeoff it's on the map at once", flight.is_on_map())
		else:
			await wait_frames(Flight.WAIT_FRAMES + 2)
			check("else it's the flight", not flight.is_on_map())
			await _press(KEY_F2)
			check("F2 in the flight: the map", await until(flight.is_on_map, 1.0))
		await wait_seconds(0.5)
		await _press(KEY_F2)
		check("F2 while the map's copter moves does nothing", new_runs.is_empty())
		await wait_seconds(flight.map_time + 1.5)
		await _press(KEY_F2)
		check("F2 on the map: a new run", new_runs.size() == 1 and RunState.day_index == 0
				and RunState.records.is_empty(), "%d" % new_runs.size())
		flight.free()


## Nothing of the board's screens, elves, boxes, beetles, raider or copter shows.
func _check_cleared(when: String) -> void:
	var left: Array[String] = []
	for layer: CanvasLayer in board.find_children("*", "CanvasLayer", true, false):
		if layer.visible and not takeoff.is_ancestor_of(layer) and layer.name != "DayGrade":
			left.append(layer.name)
	for node in get_nodes_in_group(&"players") + get_nodes_in_group(&"pests") + get_nodes_in_group(&"thieves"):
		if (node as Node3D).is_visible_in_tree():
			left.append(node.name)
	var elf := get_nodes_in_group(&"players")[0] as Elf
	for box in elf.carried_packages():
		if box.is_visible_in_tree():
			left.append("a carried box")
	left.append_array(board.find_children("*", "TouchControls", true, false).map(func(node: Node) -> String: return node.name))
	check("%s: the board's screens, elves, beetles and raider are hidden" % when, left.is_empty()
			and _shown_copters() == 0, str(left))


func _shown_copters() -> int:
	return get_nodes_in_group(Copter.GROUP).filter(func(node: Node3D) -> bool: return node.is_visible_in_tree()).size()


func _fits(copter: FlyingCopter) -> bool:
	for id in FINE:
		var part := CopterBook.book().part(id)
		if copter.piece(id).scene_file_path != part.model_at(FINE[id]).resource_path:
			return false
	return true


func _words() -> FlightWords:
	return takeoff.get_node("Words") as FlightWords


func _start_friday(crew: Array[int]) -> void:
	RunState.reset()
	RunState.start_new_run(77)
	RunState.day_index = 4
	RunState.parts.assign(FINE)
	RunState.crew.assign(crew)


## The board at the end of Friday, its results up and ready to press.
func _win_friday(crew: Array[int], won := true) -> void:
	if is_instance_valid(board):
		board.free()
	lefts.clear()
	honks.clear()
	_start_friday(crew)
	board = load_level()
	takeoff = board.get_node("Takeoff") as Takeoff
	takeoff.change_scene = false
	takeoff.left.connect(func(to_map: bool) -> void: lefts.append(to_map))
	takeoff.honked.connect(func(player: int) -> void: honks.append(player))
	results = board.get_node("DayResults") as DayResults
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	var day := board.get_node("Day") as Day
	day.results_delay = 0.1
	await wait_frames(3)
	day.start_now()
	await wait_frames(3)
	day.end_day(won)
	await until(results.is_showing, 1.0)
	await wait_seconds(results.arm_delay + 0.05)


func _press_button() -> void:
	await _press(KEY_SPACE)
	await wait_frames(2)


func _until_time(t: float) -> void:
	await until(func() -> bool: return takeoff.time >= t, takeoff.takeoff_time + SLACK)


func _press(key: Key) -> void:
	_key(key, true)
	await wait_frames(2)
	_key(key, false)
	await wait_frames(1)


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
