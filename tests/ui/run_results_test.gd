extends GameTest
## The results screen with a Run (DayResults.run): the end of a day
## that isn't the last reads "<day> done!" with Money today and Run money rows,
## no Strikes, Days or Best row, saves no best, and its "Start <next day>"
## button advances RunState without starting a new run. The end of the
## last day reads "Week done!", and "Play again" starts a new run. A clock that
## runs out with customers unserved changes none of that. For now a run has no
## best: no Days or Best row, no "New best!", and the file isn't touched.
## Builds its own worlds like tests/ui/day_results_test.gd (a floor, an Elf,
## a CustomerSpawner never started, Deliveries, Day) plus a
## Run with a three-day plan made in code, added before the DayResults.
## best_path is a test-only file, deleted at the start and end.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BEST_PATH := "user://run_results_test_best.cfg"
## The run's seed, and the seed Run gives a run it starts.
const SEED := 1357
const NEW_RUN_SEED := 9753
## Seconds from the day's end to the results here (short, to keep it quick).
const RESULTS_DELAY := 0.2

var world: Node3D
var day: Day
var deliveries: Deliveries
var board_run: Run
var results: DayResults
var elf: Elf
var plan: RunPlan
var play_again_count := 0


func run() -> void:
	_delete_best()
	plan = _make_plan()
	await _test_between_days()
	await _test_week_done()
	await _test_unserved_between_days()
	await _test_unserved_last_day()
	Input.action_release("p1_grab")
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()
	_delete_best()


## The end of day 1 of 3, with 200 from earlier in the run (as if a skipped
## day had scored it): the day's own score and the run total differ.
func _test_between_days() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 200
	await _build_world()
	await wait_frames(3)
	check("the score starts at the run total", deliveries.score == 200, "%d" % deliveries.score)
	deliveries.score = 270
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("shown after the day's end", results.is_showing())
	check("day 1 of 3: Firstday done!", results.title_text() == "Firstday done!",
			"\"%s\"" % results.title_text())
	check("Money today row is today's money", results.stat_text("Money today") == "$70",
			"\"%s\"" % results.stat_text("Money today"))
	check("Run money row", results.stat_text("Run money") == "$270", "\"%s\"" % results.stat_text("Run money"))
	check("no Score row with a run", results.stat_text("Score") == "", "\"%s\"" % results.stat_text("Score"))
	check("Served row", results.stat_text("Served") == "0 / %d" % day.day_customers(),
			"\"%s\"" % results.stat_text("Served"))
	check("no Strikes row", results.stat_text("Strikes") == "", "\"%s\"" % results.stat_text("Strikes"))
	check("no Days row mid-run", results.stat_text("Days") == "", "\"%s\"" % results.stat_text("Days"))
	check("no Best row mid-run", results.stat_text("Best") == "", "\"%s\"" % results.stat_text("Best"))
	check("mid-run 270 isn't a new best", not results.is_new_best())
	check("mid-run no best is saved", not FileAccess.file_exists(BEST_PATH))
	check("the button reads Start Secondday", results.button_text() == "Start Secondday",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("the press plays on once", play_again_count == 1, "%d" % play_again_count)
	check("the press advances to day 2", RunState.day_index == 1, "day index %d" % RunState.day_index)
	check("the press doesn't start a new run", RunState.running and RunState.run_seed == SEED
			and RunState.run_total == 270 and RunState.records.size() == 1,
			"seed %d, total %d, %d records" % [RunState.run_seed, RunState.run_total, RunState.records.size()])


## The end of the last day: the week is done, with no best shown or saved.
func _test_week_done() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 300
	RunState.advance()
	RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 350
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("the last day: Week done!", results.title_text() == "Week done!",
			"\"%s\"" % results.title_text())
	check("week done: Money today row", results.stat_text("Money today") == "$50",
			"\"%s\"" % results.stat_text("Money today"))
	check("week done: Run money row", results.stat_text("Run money") == "$350",
			"\"%s\"" % results.stat_text("Run money"))
	_check_no_best("week done")
	check("week done: no best is saved", not FileAccess.file_exists(BEST_PATH))
	check("week done: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("Play again starts a new run", RunState.running and RunState.day_index == 0
			and RunState.run_total == 0 and RunState.records.is_empty()
			and RunState.run_seed == board_run.new_run_seed,
			"day %d, total %d, %d records, seed %d" % [RunState.day_index, RunState.run_total,
			RunState.records.size(), RunState.run_seed])


## The clock runs out on day 2 of 3 with customers unserved: day 3 follows.
func _test_unserved_between_days() -> void:
	await _run_clock_out(1, 120)
	check("day 2 unserved: Secondday done!", results.title_text() == "Secondday done!",
			"\"%s\"" % results.title_text())
	check("day 2 unserved: Run money row", results.stat_text("Run money") == "$120",
			"\"%s\"" % results.stat_text("Run money"))
	_check_no_best("day 2 unserved")
	check("day 2 unserved: the button reads Start Thirdday", results.button_text() == "Start Thirdday",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("day 2 unserved: the press goes on to day 3 of the same run", RunState.day_index == 2
			and RunState.run_seed == SEED and RunState.run_total == 120,
			"day index %d, seed %d, total %d" % [RunState.day_index, RunState.run_seed, RunState.run_total])


## The clock runs out on the last day with customers unserved: the week is
## still done. An old best this run would have beaten stays as it was.
func _test_unserved_last_day() -> void:
	_save_file_best(1, 5)
	await _run_clock_out(2, 400)
	check("last day unserved: Week done!", results.title_text() == "Week done!",
			"\"%s\"" % results.title_text())
	check("last day unserved: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())
	_check_no_best("last day unserved")
	check("last day unserved: the old best is untouched", _file_best("best_days") == 1
			and _file_best("best_money") == 5,
			"%d days, $%d" % [_file_best("best_days"), _file_best("best_money")])


func _check_no_best(label: String) -> void:
	check("%s: no Days or Best row, no new best" % label, results.is_showing()
			and results.stat_text("Days") == "" and results.stat_text("Best") == ""
			and not results.is_new_best(),
			"\"%s\" / \"%s\", new best %s" % [results.stat_text("Days"), results.stat_text("Best"),
			results.is_new_best()])


## Plays day [param index] (0-based) of a run with a short clock until it runs
## out with nobody served and [param money] made, and waits for the results.
func _run_clock_out(index: int, money: int) -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	for i in index:
		RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = money
	day.day_length = 1.0
	day.start_now()
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)
	check("day %d: the clock ran out with customers unserved" % (index + 1),
			day.state == Day.State.OVER and day.time_left() == 0.0 and day.customers_left() > 0,
			"state %d, %d left" % [day.state, day.customers_left()])
	await wait_seconds(day.results_delay + 0.1)


## Waits out arm_delay, then presses Use once (day_results_test does it with Grab).
func _press_after_arm() -> void:
	await wait_seconds(results.arm_delay + 0.1)
	Input.action_press("p1_use")
	await wait_frames(3)
	Input.action_release("p1_use")
	await wait_frames(2)


func _on_play_again() -> void:
	play_again_count += 1


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	for day_name: String in ["Firstday", "Secondday", "Thirdday"]:
		var day_plan := DayPlan.new()
		day_plan.day_name = day_name
		day_plan.wave_times = PackedFloat32Array([0.0, 75.0, 150.0])
		day_plan.wave_sizes = PackedInt32Array([3, 8, 3])
		result.days.append(day_plan)
	return result


## Clears the last world and builds a new one: a floor, an elf, a spawner
## (no homes, never started), deliveries, the day, the Run and the
## results screen.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	play_again_count = 0
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	world.add_child(elf)
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.results_delay = RESULTS_DELAY
	world.add_child(day)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	board_run.new_run_seed = NEW_RUN_SEED
	world.add_child(board_run)
	results = DayResults.new()
	results.day = day
	results.deliveries = deliveries
	results.run = board_run
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	results.play_again.connect(_on_play_again)
	world.add_child(results)


## The best's [param key] in the test's file (-1 with no file or key).
func _file_best(key: String) -> int:
	var config := ConfigFile.new()
	if config.load(BEST_PATH) != OK:
		return -1
	return int(config.get_value("board", key, -1))


func _save_file_best(days: int, money: int) -> void:
	var config := ConfigFile.new()
	config.set_value("board", "best_days", days)
	config.set_value("board", "best_money", money)
	config.save(BEST_PATH)


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
