extends GameTest
## MilesFlown and Run saving to it. The total is read back from its file, whose other
## sections stay; with no path it's only kept in memory. A won week saves its miles once,
## before run_ended, however often the day's end is reported; a lost day, and a won one that
## isn't the last, save none. Two weeks of 40 are exactly the marsh. Debug money, a day the
## debug skip ended (the last or an earlier one) and ?day=5 save none, though RunState has
## what the flight would be; ?day=1 and a skip that only presses through the results save as
## usual. A new run forgets all of it. Builds its own worlds: a Day, a Run on a
## five-day plan, a DayResults and the RunDebugSkip.

const PATH := "user://miles_flown_test_progress.cfg"
const BEST_PATH := "user://miles_flown_test_best.cfg"
const SEED := 97531
const DAYS := 5

var world: Node
var board_run: Run
var day: Day
var results: DayResults
var skip: RunDebugSkip
var plan := RunPlan.new()
## The saved total each time run_ended came.
var ended: Array[int] = []


func run() -> void:
	check("tests never use the player's file", MilesFlown.path == "", MilesFlown.path)
	_delete_files()
	for i in DAYS:
		var today := DayPlan.new()
		today.day_name = "Day%d" % (i + 1)
		plan.days.append(today)
	_test_memory()
	MilesFlown.path = PATH
	_test_file()
	await _test_won()
	await _test_not_won()
	await _test_debug()
	await _test_not_debug()
	world.free()
	MilesFlown.path = ""
	RunState.reset()
	_delete_files()


func _test_memory() -> void:
	MilesFlown.reset_memory()
	MilesFlown.add(40)
	MilesFlown.add(15)
	check("no path: kept in memory", MilesFlown.total() == 55, "%d" % MilesFlown.total())
	MilesFlown.reset_memory()
	check("no path: forgotten", MilesFlown.total() == 0, "%d" % MilesFlown.total())
	MilesFlown.add(7)


func _test_file() -> void:
	check("no file yet: no miles, and none from memory", MilesFlown.total() == 0, "%d" % MilesFlown.total())
	var other := ConfigFile.new()
	other.set_value("other", "kept", 3)
	other.save(PATH)
	MilesFlown.add(40)
	MilesFlown.add(25)
	MilesFlown.reset_memory()
	var saved := ConfigFile.new()
	var err := saved.load(PATH)
	check("the total is in the file", err == OK and saved.get_value("flight", "miles", 0) == 65,
			"%s" % saved.get_value("flight", "miles", 0))
	check("and is read again from it", MilesFlown.total() == 65, "%d" % MilesFlown.total())
	check("the rest of the file is kept", saved.get_value("other", "kept", 0) == 3)


## Two weeks of four scrap parts.
func _test_won() -> void:
	_set_saved(0)
	for week: int in [1, 2]:
		RunState.start_new_run(SEED)
		await _build_world(DAYS - 1)
		for part in CopterBook.book().parts:
			RunState.earn_scrap(part)
		day.end_day(true)
		var label := "won week %d" % week
		check("%s: 40 miles, saved before run_ended" % label, ended == ([40 * week] as Array[int]), str(ended))
		check("%s: from where to how far" % label, RunState.flight_from == 40 * (week - 1)
				and RunState.flight_miles == 40, "%d + %d" % [RunState.flight_from, RunState.flight_miles])
		day.day_ended.emit(true)
		day.day_ended.emit(true)
		check("%s: saved once, however often the day ends" % label, MilesFlown.total() == 40 * week
				and RunState.flight_from == 40 * (week - 1), "%d" % MilesFlown.total())
	check("40 and 40 are the marsh", MilesFlown.total() == MilesFlown.MARSH, "%d" % MilesFlown.total())

	RunState.start_new_run(SEED)
	check("a new run forgets the flight", RunState.flight_from == 0 and RunState.flight_miles == 0)
	await _build_world(DAYS - 1)
	RunState.win_part(&"wheels")
	RunState.win_part(&"horn")
	day.end_day(true)
	check("two fine parts, past the marsh: every mile", MilesFlown.total() == 80 + 70, "%d" % MilesFlown.total())


func _test_not_won() -> void:
	_set_saved(10)
	RunState.start_new_run(SEED)
	await _build_world(DAYS - 1)
	day.day_ended.emit(false)
	check("lost: nothing saved", board_run.is_lost() and MilesFlown.total() == 10 and RunState.flight_miles == 0,
			"%d" % MilesFlown.total())
	RunState.start_new_run(SEED)
	await _build_world(DAYS - 2)
	day.end_day(true)
	check("not the last day: nothing saved", not board_run.is_week_done() and MilesFlown.total() == 10
			and RunState.flight_miles == 0, "%d" % MilesFlown.total())


func _test_debug() -> void:
	RunState.start_new_run(SEED)
	await _build_world(DAYS - 1)
	board_run.add_debug_money(50)
	day.end_day(true)
	_check_unsaved("debug money")

	RunState.start_new_run(SEED)
	await _build_world(DAYS - 1)
	skip.skip()
	_check_unsaved("the last day skipped")

	RunState.start_new_run(SEED)
	await _build_world(DAYS - 2)
	skip.skip()
	RunState.advance()
	await _build_world(DAYS - 1)
	day.end_day(true)
	_check_unsaved("the day before skipped")

	RunState.reset()
	await _build_world(0)
	check("?day=5 starts on the last day", skip.apply_day_query("?day=5") and RunState.day_index == DAYS - 1)
	await _build_world(DAYS - 1)
	day.end_day(true)
	_check_unsaved("?day=5")


func _test_not_debug() -> void:
	RunState.reset()
	await _build_world(0)
	check("setup: ?day=1", skip.apply_day_query("?day=1") and RunState.day_index == 0)
	await _build_world(DAYS - 1)
	day.end_day(true)
	_check_saved("?day=1")

	RunState.start_new_run(SEED)
	await _build_world(DAYS - 2)
	day.end_day(true)
	skip.skip()
	await until(results.is_showing, day.results_delay + 1.0)
	await wait_seconds(results.arm_delay + 0.1)
	var pressed := [0]
	results.next_pressed.connect(func() -> void: pressed[0] += 1)
	skip.skip()
	check("setup: the skip pressed the results' button", pressed[0] == 1, "%d" % pressed[0])
	RunState.advance()
	await _build_world(DAYS - 1)
	day.end_day(true)
	_check_saved("skipping only the screens")


## The week was won, with a flight of 40 miles from 10, and the total is still 10.
func _check_unsaved(label: String) -> void:
	check("%s: the week is won, but no miles saved" % label, board_run.is_week_done() and RunState.is_debug_run()
			and MilesFlown.total() == 10, "%d" % MilesFlown.total())
	check("%s: the flight still knows its miles" % label, RunState.flight_from == 10
			and RunState.flight_miles == 40, "%d + %d" % [RunState.flight_from, RunState.flight_miles])


func _check_saved(label: String) -> void:
	check("%s: saves its miles" % label, board_run.is_week_done() and not RunState.is_debug_run()
			and MilesFlown.total() == 50, "%d" % MilesFlown.total())
	_set_saved(10)


func _set_saved(miles: int) -> void:
	MilesFlown.add(miles - MilesFlown.total())


## Clears the last world and builds a new one on day [param index] of the plan.
func _build_world(index: int) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	ended.clear()
	if RunState.running:
		RunState.day_index = index
	world = Node.new()
	root.add_child(world)
	day = Day.new()
	world.add_child(day)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.new_run_seed = SEED
	board_run.run_ended.connect(func() -> void: ended.append(MilesFlown.total()))
	world.add_child(board_run)
	results = DayResults.new()
	results.day = day
	results.run = board_run
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	world.add_child(results)
	skip = RunDebugSkip.new()
	skip.run = board_run
	skip.results = results
	world.add_child(skip)
	await wait_frames(2)


func _delete_files() -> void:
	for path: String in [PATH, BEST_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
