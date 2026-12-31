extends GameTest
## RunDebugSkip: F2 during a day records the day with its numbers so far, whoever is
## unserved, and brings its results screen, while running or counting down; on the last day
## that's "Week won!". On the results screen it presses the
## button, after a lost day too, and on the evening's cards it takes the one under the
## cursor, then goes on to the next day. A skipped day is a pass with the stars won so far and
## its part as scrap (but for the last day's), though
## every day here asks for more than was served. L3 held then R3 (joypad events, device 0) fires the skip and
## leaves tilt-shift as it was; R3 alone still toggles it, and L3 alone
## changes nothing. With enabled off nothing happens. The ?day=N parse is
## tested directly. Builds its own worlds like tests/run/board_run_test.gd
## with a three-day plan made in code, plus DayResults (reload off, a test
## best file), the board camera and the RunDebugSkip (reload off).

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CAMERA_SCENE := "res://camera/camera_rig.tscn"
const BEST_PATH := "user://run_debug_skip_test_best.cfg"
const HOME_COUNT := 4
const SEED := 8642

var world: Node3D
var board_run: Run
var day: Day
var spawner: CustomerSpawner
var deliveries: Deliveries
var results: DayResults
var side_jobs: SideJobs
var camera: CameraRig
var skip: RunDebugSkip
var evening: Evening
var plan: RunPlan
var skipped_count := 0
var play_again_count := 0
var takeoff_count := 0


func run() -> void:
	_delete_best()
	RunState.forced_jobs = [SideJob.RAIDER]
	plan = _make_plan()
	_test_parse()
	await _test_skip_running()
	await _test_skip_countdown()
	await _test_skip_stars()
	await _test_evening()
	await _test_last_day()
	await _test_after_loss()
	await _test_chord(JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK)
	await _test_chord(JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_LEFT_STICK)
	await _test_single_sticks()
	await _test_disabled()
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.forced_jobs = []
	RunState.reset()
	_delete_best()


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	for day_name in ["Firstday", "Secondday", "Thirdday"]:
		var today := DayPlan.new()
		today.day_name = day_name
		today.wave_times = PackedFloat32Array([0.0, 60.0])
		today.wave_sizes = PackedInt32Array([2, 2])
		today.min_served = 3
		today.thief_first_delay = 60.0
		today.thief_interval = 60.0
		result.days.append(today)
	return result


func _test_parse() -> void:
	var cases := {"?day=3": 2, "?day=99": 2, "?day=0": -1, "": -1, "?day=1": 0,
			"?x=1&day=2": 1, "?day=abc": -1, "?days=2": -1}
	for query: String in cases:
		var got := RunDebugSkip.day_from_query(query, plan.days.size())
		check("parse \"%s\"" % query, got == cases[query], "%d, wanted %d" % [got, cases[query]])


## F2 during the running day 1 of 3: the day is recorded with its numbers
## so far and its results show, still on day 1 with no card picked.
func _test_skip_running() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	day.start_now()
	await wait_frames(2)
	var customers := _wanting()
	check("running: customers came", not customers.is_empty())
	if customers.is_empty():
		return
	_serve(customers[0])
	var points := int(deliveries.points.get("mailbox", 0))
	await _press_key(KEY_F2)
	check("F2 while running: customers were left unserved", day.customers_left() > 0,
			"%d left" % day.customers_left())
	_check_passed("F2 while running")
	_check_scrap("F2 while running", 0)
	check("F2 while running: skipped fires once", skipped_count == 1, "%d" % skipped_count)
	check("F2 while running: still on day 1, with no card picked", RunState.day_index == 0
			and RunState.cards.is_empty(), "day %d, %s" % [RunState.day_index, RunState.cards])
	check("F2 while running: day 1 is recorded", RunState.records.size() == 1, str(RunState.records))
	if RunState.records.size() == 1:
		var record: Dictionary = RunState.records[0]
		check("the record has the numbers so far", record.get("name") == "Firstday"
				and record.get("served") == 1
				and record.get("score") == points, str(record))
	check("the run total has the day's score", RunState.run_total == points,
			"%d, wanted %d" % [RunState.run_total, points])
	check("F2 while running: the results show", results.is_showing() and results.title_text() == "Firstday done!"
			and results.button_text() == "Next", results.title_text())
	await _press_key(KEY_F2)
	check("F2 again at once does nothing", results.is_showing() and skipped_count == 1 and play_again_count == 0
			and RunState.records.size() == 1, "%d skips, %d" % [skipped_count, play_again_count])


## F2 during the countdown of day 2 of 3: recorded, and its results show.
func _test_skip_countdown() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	await _build_world()
	check("countdown: the day is counting down", day.state == Day.State.COUNTDOWN, "%d" % day.state)
	await _press_key(KEY_F2)
	check("F2 in the countdown: still on day 2", RunState.day_index == 1, "day %d" % RunState.day_index)
	check("F2 in the countdown: the day is recorded", RunState.records.size() == 1
			and RunState.records[0].get("name") == "Secondday", str(RunState.records))
	_check_passed("F2 in the countdown")
	_check_scrap("F2 in the countdown", 1)
	check("F2 in the countdown: the results show", results.is_showing() and results.title_text() == "Secondday done!",
			results.title_text())


## Skipped with a side job won: it counts, and pays.
func _test_skip_stars() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	day.start_now()
	await wait_frames(2)
	check("setup: a side job is won", side_jobs.win(SideJob.RAIDER, Vector3.ZERO))
	await _press_key(KEY_F2)
	check("F2 with a side job won: its star and its bonus", RunState.stars == ([1] as Array[int])
			and RunState.run_total == board_run.star_bonus and RunState.run_total > 0
			and RunState.records[-1].get("stars") == 1, "%s, $%d" % [RunState.stars, RunState.run_total])


## The day was below the minimum, and still passed, with no star as no side job was won.
func _check_passed(label: String) -> void:
	check("%s: passed with no star, though too few were served" % label, day.served < day.minimum()
			and day.passed() and not board_run.is_lost() and RunState.running
			and RunState.stars == ([0] as Array[int]) and RunState.records[-1].get("star_bonus") == 0,
			"%d of %d served, stars %s" % [day.served, day.minimum(), RunState.stars])


## The run has the part of day [param index] as scrap, and no other.
func _check_scrap(label: String, index: int) -> void:
	check("%s: its part as scrap" % label, RunState.parts == ({RunState.part_order[index]: RunState.PART_SCRAP}
			as Dictionary[StringName, int]), str(RunState.parts))


## F2 on the results screen of a lost day starts a new run.
func _test_after_loss() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	await _build_world()
	day.start_now()
	await wait_frames(2)
	day.end_day()
	await wait_frames(2)
	check("lost: the results show it", board_run.is_lost() and results.button_text() == "New run",
			results.button_text())
	await wait_seconds(results.arm_delay + 0.1)
	await _press_key(KEY_F2)
	check("lost: F2 presses New run", play_again_count == 1 and RunState.running and RunState.day_index == 0
			and RunState.records.is_empty(), "%d presses, day %d" % [play_again_count, RunState.day_index])


## F2 all the way from a day to the next: the results, the cards (the second one, with the
## cursor on it) and the shop.
func _test_evening() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	day.start_now()
	await wait_frames(2)
	await _press_key(KEY_F2)
	await wait_seconds(results.arm_delay + 0.1)
	await _press_key(KEY_F2)
	var cards := evening.card_pick()
	check("F2 on the evening's results: the cards", cards.is_showing() and not results.is_showing()
			and skipped_count == 1, "%d skips" % skipped_count)
	await _press_key(KEY_F2)
	check("F2 too soon on the cards does nothing", RunState.cards.is_empty())
	await wait_seconds(cards.arm_delay + 0.1)
	await _press_key(KEY_D)
	await _press_key(KEY_F2)
	check("F2 on the cards takes the one the cursor is on", RunState.cards == ([CardDeck.offers(0)[1].id] as Array[StringName]),
			str(RunState.cards))
	var shop := evening.shop()
	await until(shop.is_showing, 3.0)
	await wait_seconds(shop.arm_delay + 0.1)
	await _press_key(KEY_F2)
	check("F2 in the shop starts the next day, once, and buys nothing", RunState.upgrades.is_empty() and RunState.day_index == 1 and RunState.cards.size() == 1,
			"day %d, %s" % [RunState.day_index, RunState.cards])


## F2 on the last day ends it with customers unserved ("Week won!"); F2 on the results
## screen presses its button, and the run stays for the flight (takeoff_test goes on).
func _test_last_day() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	RunState.advance()
	await _build_world()
	day.start_now()
	await wait_frames(2)
	await _press_key(KEY_F2)
	check("F2 on the last day: the day ends with customers unserved", day.state == Day.State.OVER
			and day.customers_left() > 0, "state %d, %d left" % [day.state, day.customers_left()])
	check("F2 on the last day: week done", board_run.is_week_done())
	_check_passed("F2 on the last day")
	check("F2 on the last day: no scrap part", RunState.parts.is_empty(), str(RunState.parts))
	check("F2 on the last day: RunState stays on the last day", RunState.day_index == 2,
			"day %d" % RunState.day_index)
	await wait_frames(2)
	check("F2 on the last day: \"Week won!\"", results.title_text() == "Week won!", results.title_text())
	await wait_seconds(results.arm_delay + 0.1)
	await _press_key(KEY_F2)
	check("F2 on the results screen: Take off!", takeoff_count == 1 and play_again_count == 0
			and not results.is_showing(), "%d takeoffs, %d again" % [takeoff_count, play_again_count])
	check("F2 on the results screen: the same run", RunState.running and RunState.day_index == 2
			and RunState.records.size() == 1, "day %d, %d records" % [RunState.day_index, RunState.records.size()])


## [param first] held, then [param second] pressed: the skip fires and
## tilt-shift ends as it was before the chord.
func _test_chord(first: JoyButton, second: JoyButton) -> void:
	var label := "L3 then R3" if first == JOY_BUTTON_LEFT_STICK else "R3 then L3"
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	var tilt_before := camera.tilt_shift_on
	await _joy(first, true)
	if first == JOY_BUTTON_RIGHT_STICK:
		check("%s: R3 first toggles tilt-shift" % label, camera.tilt_shift_on != tilt_before,
				"%s" % camera.tilt_shift_on)
	else:
		check("%s: L3 first changes nothing" % label, camera.tilt_shift_on == tilt_before,
				"%s" % camera.tilt_shift_on)
	await _joy(second, true)
	check("%s: the skip fires" % label, skipped_count == 1 and day.state == Day.State.OVER and results.is_showing(),
			"%d skips, state %d" % [skipped_count, day.state])
	check("%s: tilt-shift is as before" % label, camera.tilt_shift_on == tilt_before, "%s" % camera.tilt_shift_on)
	await _joy(second, false)
	await _joy(first, false)


## L3 alone changes nothing, R3 alone toggles tilt-shift; neither skips.
func _test_single_sticks() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	var tilt_before := camera.tilt_shift_on
	await _joy(JOY_BUTTON_LEFT_STICK, true)
	await _joy(JOY_BUTTON_LEFT_STICK, false)
	check("L3 alone leaves tilt-shift", camera.tilt_shift_on == tilt_before, "%s" % camera.tilt_shift_on)
	await _joy(JOY_BUTTON_RIGHT_STICK, true)
	await _joy(JOY_BUTTON_RIGHT_STICK, false)
	check("R3 alone toggles tilt-shift", camera.tilt_shift_on != tilt_before, "%s" % camera.tilt_shift_on)
	check("single sticks don't skip", skipped_count == 0 and RunState.day_index == 0,
			"%d skips, day %d" % [skipped_count, RunState.day_index])
	# Let go while the game is paused, L3 isn't held any more.
	await _joy(JOY_BUTTON_LEFT_STICK, true)
	paused = true
	await wait_frames(2)
	await _joy(JOY_BUTTON_LEFT_STICK, false)
	paused = false
	await wait_frames(2)
	await _joy(JOY_BUTTON_RIGHT_STICK, true)
	await _joy(JOY_BUTTON_RIGHT_STICK, false)
	check("nor with an L3 let go during a pause", skipped_count == 0 and RunState.day_index == 0,
			"%d skips, day %d" % [skipped_count, RunState.day_index])


## With enabled off, F2 and the chord do nothing (while running and on the
## results screen).
func _test_disabled() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _build_world()
	skip.enabled = false
	day.start_now()
	await wait_frames(2)
	await _press_key(KEY_F2)
	await _joy(JOY_BUTTON_LEFT_STICK, true)
	await _joy(JOY_BUTTON_RIGHT_STICK, true)
	await _joy(JOY_BUTTON_RIGHT_STICK, false)
	await _joy(JOY_BUTTON_LEFT_STICK, false)
	check("enabled off: no skip", skipped_count == 0 and RunState.day_index == 0
			and RunState.records.is_empty() and day.state == Day.State.RUNNING,
			"%d skips, day %d, %d records, state %d" % [skipped_count, RunState.day_index,
			RunState.records.size(), day.state])
	day.end_day()
	await wait_frames(2)
	check("enabled off: the results screen shows", results.is_showing())
	await wait_seconds(results.arm_delay + 0.1)
	await _press_key(KEY_F2)
	check("enabled off: F2 on the results screen does nothing", play_again_count == 0
			and RunState.day_index == 0, "%d, day %d" % [play_again_count, RunState.day_index])


## Presses and releases a key (a real key event).
func _press_key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames(2)


## Presses or releases a joypad button on device 0.
func _joy(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)


## Serves [param customer] by mailbox and scores it through Deliveries.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries._result("mailbox", home, customer.global_position)


func _home_of(customer: Character) -> Home:
	for node in world.get_children():
		var home := node as Home
		if home and home.customer == customer:
			return home
	return null


func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting


## Clears the last world and builds a new one: a floor, homes, a spawner,
## deliveries, the day, the Run, DayResults, the camera and the skip.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	skipped_count = 0
	play_again_count = 0
	takeoff_count = 0
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in HOME_COUNT:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.results_delay = 0.0
	world.add_child(day)
	side_jobs = SideJobs.new()
	side_jobs.day = day
	world.add_child(side_jobs)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	board_run.new_run_seed = SEED
	world.add_child(board_run)
	results = DayResults.new()
	results.day = day
	results.run = board_run
	results.deliveries = deliveries
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	results.play_again.connect(func() -> void: play_again_count += 1)
	results.takeoff_pressed.connect(func() -> void: takeoff_count += 1)
	world.add_child(results)
	camera = (load(CAMERA_SCENE) as PackedScene).instantiate()
	world.add_child(camera)
	skip = RunDebugSkip.new()
	skip.run = board_run
	skip.results = results
	evening = Evening.new()
	evening.run = board_run
	evening.results = results
	evening.reload_on_next_day = false
	world.add_child(evening)
	skip.evening = evening
	skip.skipped.connect(func() -> void: skipped_count += 1)
	world.add_child(skip)
	await wait_frames(3)


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
