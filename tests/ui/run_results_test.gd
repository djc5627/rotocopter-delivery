extends GameTest
## The results screen with a BoardRun (DayResults.run): the bell on a day
## that isn't the last reads "<day> done!" with Day score and Run total rows,
## no Days or Best row, saves no best, and its "Start <next day>" button
## advances RunState without starting a new run. The bell on the last day
## reads "Week done!" with Days "2 / 2", Best and "New best!", saves the run
## total as best_run, and "Play again" starts a new run. Three strikes read
## "Three strikes!" with Days "0 / 2"; the run total is saved as best only
## when it beats the old one.
## Builds its own worlds like tests/ui/day_results_test.gd (a floor, an Elf,
## a CustomerSpawner never started, BoardDeliveries, BoardDay) plus a
## BoardRun with a two-day plan made in code, added before the DayResults.
## The best is kept in a test-only file, deleted at the start and end.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BEST_PATH := "user://run_results_test_best.cfg"
## The run's seed, and the seed BoardRun gives a run it starts.
const SEED := 1357
const NEW_RUN_SEED := 9753

var world: Node3D
var day: BoardDay
var deliveries: BoardDeliveries
var board_run: BoardRun
var results: DayResults
var elf: Elf
var plan: RunPlan
var play_again_count := 0


func run() -> void:
	_delete_best()
	plan = _make_plan()
	await _test_bell_between_days()
	await _test_week_done()
	await _test_strikes()
	Input.action_release("p1_act")
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()
	_delete_best()


## The bell on day 1 of 2, with 200 from earlier in the run (as if a skipped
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
	check("the bell on day 1 of 2: Firstday done!", results.title_text() == "Firstday done!",
			"\"%s\"" % results.title_text())
	check("Day score row is today's points", results.stat_text("Day score") == "70",
			"\"%s\"" % results.stat_text("Day score"))
	check("Run total row", results.stat_text("Run total") == "270", "\"%s\"" % results.stat_text("Run total"))
	check("no Score row with a run", results.stat_text("Score") == "", "\"%s\"" % results.stat_text("Score"))
	check("Served row", results.stat_text("Served") == "0 / %d" % day.day_customers(),
			"\"%s\"" % results.stat_text("Served"))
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
	await _build_world()
	await wait_frames(3)
	deliveries.score = 350
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("the bell on the last day: Week done!", results.title_text() == "Week done!",
			"\"%s\"" % results.title_text())
	check("week done: Day score row", results.stat_text("Day score") == "50",
			"\"%s\"" % results.stat_text("Day score"))
	check("week done: Run total row", results.stat_text("Run total") == "350",
			"\"%s\"" % results.stat_text("Run total"))
	check("week done: Days 2 / 2", results.stat_text("Days") == "2 / 2", "\"%s\"" % results.stat_text("Days"))
	check("week done: Best shows the run total", results.stat_text("Best") == "350",
			"\"%s\"" % results.stat_text("Best"))
	check("week done: New best!", results.is_new_best())
	check("week done: best_run saved", _file_best() == 350, "%d" % _file_best())
	check("week done: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("Play again starts a new run", RunState.running and RunState.day_index == 0
			and RunState.run_total == 0 and RunState.records.is_empty()
			and RunState.run_seed == board_run.new_run_seed,
			"day %d, total %d, %d records, seed %d" % [RunState.day_index, RunState.run_total,
			RunState.records.size(), RunState.run_seed])


## Three strikes on day 1 of 2: under the saved best (350) nothing is saved;
## above it the run total is the new best.
func _test_strikes() -> void:
	for total: int in [120, 400]:
		RunState.reset()
		RunState.start_new_run(SEED)
		await _build_world()
		await wait_frames(3)
		var old_best := _file_best()
		deliveries.score = total
		day.strikes = day.max_strikes
		day.end_day(true)
		await wait_seconds(day.results_delay + 0.1)
		var label := "three strikes with %d (best %d)" % [total, old_best]
		check("%s: Three strikes!" % label, results.title_text() == "Three strikes!",
				"\"%s\"" % results.title_text())
		check("%s: Days 0 / 2" % label, results.stat_text("Days") == "0 / 2", "\"%s\"" % results.stat_text("Days"))
		check("%s: Run total row" % label, results.stat_text("Run total") == str(total),
				"\"%s\"" % results.stat_text("Run total"))
		var beats := total > old_best
		check("%s: new best only if it beats the old" % label, results.is_new_best() == beats,
				"new best %s" % results.is_new_best())
		check("%s: saved best" % label, _file_best() == maxi(total, old_best),
				"%d, wanted %d" % [_file_best(), maxi(total, old_best)])
		check("%s: Best row" % label, results.stat_text("Best") == str(maxi(total, old_best)),
				"\"%s\"" % results.stat_text("Best"))
		check("%s: the button reads Play again" % label, results.button_text() == "Play again",
				"\"%s\"" % results.button_text())


## Waits out arm_delay, then presses the elf's action once.
func _press_after_arm() -> void:
	await wait_seconds(results.arm_delay + 0.1)
	Input.action_press("p1_act")
	await wait_frames(3)
	Input.action_release("p1_act")
	await wait_frames(2)


func _on_play_again() -> void:
	play_again_count += 1


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	for day_name: String in ["Firstday", "Secondday"]:
		var day_plan := DayPlan.new()
		day_plan.day_name = day_name
		day_plan.phase_customers = PackedInt32Array([3, 8, 3])
		day_plan.phase_waiting = PackedInt32Array([1, 3, 2])
		result.days.append(day_plan)
	return result


## Clears the last world and builds a new one: a floor, an elf, a spawner
## (no homes, never started), deliveries, the day, the BoardRun and the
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
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	board_run = BoardRun.new()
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


## The best run total in the test's file (-1 with no file).
func _file_best() -> int:
	var config := ConfigFile.new()
	if config.load(BEST_PATH) != OK:
		return -1
	return int(config.get_value("board", "best_run", -1))


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
