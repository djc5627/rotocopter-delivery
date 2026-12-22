extends GameTest
## The results screen with a Run (DayResults.run): the bell on a day
## that isn't the last reads "<day> done!" with Money today and Run money rows,
## no Strikes, Days or Best row, saves no best, and its "Start <next day>"
## button advances RunState without starting a new run. The bell on the last
## day reads "Week done!" with Days "3 / 3", Best "3 / 3 days" and "New best!",
## saves the days and money, and "Play again" starts a new run. Out of time
## on the second day reads "Out of time!" with Days "1 / 3".
## The best is the furthest day, with money as the tiebreak: 3 days beats a
## saved 2 with more money; the same days with more money beats it, with less
## doesn't; fewer days never does, whatever the money.
## Builds its own worlds like tests/ui/day_results_test.gd (a floor, an Elf,
## a CustomerSpawner never started, Deliveries, Day) plus a
## Run with a three-day plan made in code, added before the DayResults.
## The best is kept in a test-only file, deleted at the start and end. With
## no LayoutLoader the keys are plain "best_days" and "best_money".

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
	await _test_bell_between_days()
	await _test_week_done()
	await _test_out_of_time()
	await _test_best_order()
	Input.action_release("p1_grab")
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()
	_delete_best()


## The bell on day 1 of 3, with 200 from earlier in the run (as if a skipped
## day had scored it): the day's own score and the run total differ.
func _test_bell_between_days() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 200
	await _build_world()
	await wait_frames(3)
	check("the score starts at the run total", deliveries.score == 200, "%d" % deliveries.score)
	deliveries.score = 270
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("shown after the bell", results.is_showing())
	check("the bell on day 1 of 3: Firstday done!", results.title_text() == "Firstday done!",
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


## The bell on the last day: the run is won.
func _test_week_done() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 300
	RunState.advance()
	RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 350
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("the bell on the last day: Week done!", results.title_text() == "Week done!",
			"\"%s\"" % results.title_text())
	check("week done: Money today row", results.stat_text("Money today") == "$50",
			"\"%s\"" % results.stat_text("Money today"))
	check("week done: Run money row", results.stat_text("Run money") == "$350",
			"\"%s\"" % results.stat_text("Run money"))
	check("week done: Days 3 / 3", results.stat_text("Days") == "3 / 3", "\"%s\"" % results.stat_text("Days"))
	check("week done: Best shows the days", results.stat_text("Best") == "3 / 3 days",
			"\"%s\"" % results.stat_text("Best"))
	check("week done: New best!", results.is_new_best())
	check("week done: best days and money saved", _file_best("best_days") == 3
			and _file_best("best_money") == 350,
			"%d days, $%d" % [_file_best("best_days"), _file_best("best_money")])
	check("week done: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("Play again starts a new run", RunState.running and RunState.day_index == 0
			and RunState.run_total == 0 and RunState.records.is_empty()
			and RunState.run_seed == board_run.new_run_seed,
			"day %d, total %d, %d records, seed %d" % [RunState.day_index, RunState.run_total,
			RunState.records.size(), RunState.run_seed])


## Out of time on day 2 of 3: the run is lost with 1 day done.
func _test_out_of_time() -> void:
	_delete_best()
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 120
	day.end_day(true)
	await wait_seconds(day.results_delay + 0.1)
	check("out of time: Out of time!", results.title_text() == "Out of time!", "\"%s\"" % results.title_text())
	check("out of time: Days 1 / 3", results.stat_text("Days") == "1 / 3", "\"%s\"" % results.stat_text("Days"))
	check("out of time: Run money row", results.stat_text("Run money") == "$120",
			"\"%s\"" % results.stat_text("Run money"))
	check("out of time: Best shows the days", results.stat_text("Best") == "1 / 3 days",
			"\"%s\"" % results.stat_text("Best"))
	check("out of time with no best: New best!", results.is_new_best())
	check("out of time: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())


## The best is the most days, with money as the tiebreak.
func _test_best_order() -> void:
	_delete_best()
	_save_file_best(2, 500)
	await _end_run(3, 100)
	check("3 days beats a saved 2 with more money", results.is_new_best()
			and _file_best("best_days") == 3 and _file_best("best_money") == 100,
			"new best %s, file %d days $%d" % [results.is_new_best(), _file_best("best_days"),
			_file_best("best_money")])
	await _end_run(3, 150)
	check("the same days with more money beats it", results.is_new_best()
			and _file_best("best_days") == 3 and _file_best("best_money") == 150,
			"new best %s, file %d days $%d" % [results.is_new_best(), _file_best("best_days"),
			_file_best("best_money")])
	await _end_run(3, 120)
	check("the same days with less money doesn't", not results.is_new_best()
			and _file_best("best_money") == 150,
			"new best %s, file $%d" % [results.is_new_best(), _file_best("best_money")])
	await _end_run(1, 9999)
	check("fewer days never does, whatever the money", not results.is_new_best()
			and _file_best("best_days") == 3 and _file_best("best_money") == 150,
			"new best %s, file %d days $%d" % [results.is_new_best(), _file_best("best_days"),
			_file_best("best_money")])
	check("Best shows the saved days", results.stat_text("Best") == "3 / 3 days",
			"\"%s\"" % results.stat_text("Best"))


## Ends a run with [param days] days done and [param money]: the week done
## (all 3 days), or out of time on day days + 1.
func _end_run(days: int, money: int) -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	var last_day := mini(days, plan.days.size() - 1)
	for i in last_day:
		RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = money
	day.end_day(days < plan.days.size())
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
