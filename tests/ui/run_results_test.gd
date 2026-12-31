extends GameTest
## The results screen with a Run (DayResults.run): the end of a day
## that isn't the last reads "<day> done!" with a star for each of the day's side jobs, Served,
## Money today, Star bonus (if one was won) and Run money rows,
## no Strikes, Days or Best row, saves no best, and its "Next"
## button only hides it and says so (next_pressed), for the Evening to go on. The end of the
## last day reads "Week won!", and "Take off!" hides it and says so (takeoff_pressed), with the
## run kept for the flight. A clock that
## runs out with customers unserved changes none of that when the day has no minimum.
##
## A lost day reads "So close!" (one short) or "Day lost", Served is against the minimum
## and the only row, with no stars,
## and "New run" starts a fresh first day, keeping nothing. On the last
## day too: a copter that would be the best isn't saved. With the stars' bonus, Run money
## and the best's money have it and Money today doesn't.
##
## The copter stands there every evening, lost ones too, with the part won today named under
## it, if there was one, and nothing else: how it flies is the flight's to tell. The Copter
## row and Best count its good parts. Best is the best copter, here against one saved before
## its stars were: by points, then money (copter_parts_test has the stars). An
## old best_days in the file isn't mixed up with it. The panel fits a phone held
## sideways.
## Builds its own worlds like tests/ui/day_results_test.gd (a floor, an Elf,
## a CustomerSpawner never started, Deliveries, Day) plus a
## Run with a three-day plan made in code, and PartCrates that only say what was won
## (won_today), added before the DayResults.
## best_path is a test-only file, deleted at the start and end.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BEST_PATH := "user://run_results_test_best.cfg"
## The run's seed, and the seed Run gives a run it starts.
const SEED := 1357
const NEW_RUN_SEED := 9753
## Seconds from the day's end to the results here (short, to keep it quick).
const RESULTS_DELAY := 0.2


## Crates that never come, and say [member today] was won from them.
class WonCrates extends PartCrates:
	var today: PartVersion

	func _physics_process(_delta: float) -> void:
		pass

	func won_version() -> PartVersion:
		return today


var items: Array[DeliveryItem] = [load("res://data/items/lamp.tres"), load("res://data/items/spore_jar.tres"),
		load("res://data/items/fishbowl.tres")]
var world: Node3D
var day: Day
var deliveries: Deliveries
var board_run: Run
var side_jobs: SideJobs
var results: DayResults
var elf: Elf
var plan: RunPlan
## The version of the propeller the next world's crates gave, or null for none.
var won_today: PartVersion
var play_again_count := 0
var next_count := 0
var takeoff_count := 0


func run() -> void:
	_delete_best()
	plan = _make_plan()
	await _test_between_days()
	await _test_week_done()
	await _test_unserved_between_days()
	await _test_unserved_last_day()
	await _test_best_copter()
	await _test_bonus()
	await _test_evening(0)
	await _test_evening(1)
	await _test_lost(1, 2, "So close!")
	await _test_lost(1, 1, "Day lost")
	await _test_lost(2, 2, "So close!")
	await _test_lost(1, 1, "Day lost", true)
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
	RunState.win_part(&"engine", &"six")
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
	check("no side job won: its star is hollow, with no Star bonus row", results.stars_shown() == 0
			and results.stars_in_all() == 1 and results.stat_text("Star bonus") == "", "%d stars" % results.stars_shown())
	check("no Thieves stopped row with a run", results.stat_text("Thieves stopped") == "")
	check("no Strikes row", results.stat_text("Strikes") == "", "\"%s\"" % results.stat_text("Strikes"))
	check("no Days row mid-run", results.stat_text("Days") == "", "\"%s\"" % results.stat_text("Days"))
	check("no Best row mid-run", results.stat_text("Best") == "", "\"%s\"" % results.stat_text("Best"))
	check("mid-run 270 isn't a new best", not results.is_new_best())
	check("mid-run no best is saved", not FileAccess.file_exists(BEST_PATH))
	_check_copter("mid-run, the engine won before today", "")
	check("mid-run: the engine in its version", results.copter_card().copter().shown_version(&"engine") == &"six"
			and results.copter_card().copter().shown_level(&"horn") == RunState.PART_SCRAP)
	check("mid-run: no Copter row", results.stat_text("Copter") == "")
	check("the button reads Next", results.button_text() == "Next",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("the press says so once, and hides it", next_count == 1 and play_again_count == 0
			and not results.is_showing(), "%d next, %d again" % [next_count, play_again_count])
	check("the day is the Evening's to move on", RunState.day_index == 0, "day index %d" % RunState.day_index)
	check("the press doesn't start a new run", RunState.running and RunState.run_seed == SEED
			and RunState.run_total == 270 and RunState.records.size() == 1,
			"seed %d, total %d, %d records" % [RunState.run_seed, RunState.run_total, RunState.records.size()])


## The end of the last day: the week is done, and the copter is shown.
func _test_week_done() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 300
	RunState.win_part(&"wheels")
	RunState.win_part(&"horn")
	RunState.advance()
	RunState.advance()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 350
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("the last day: Week won!", results.title_text() == "Week won!",
			"\"%s\"" % results.title_text())
	check("week done: Money today row", results.stat_text("Money today") == "$50",
			"\"%s\"" % results.stat_text("Money today"))
	check("week done: Run money row", results.stat_text("Run money") == "$350",
			"\"%s\"" % results.stat_text("Run money"))
	var card := results.copter_card()
	check("week done: the copter has the parts won", card.is_visible_in_tree() and card.copter() != null
			and card.copter().shown_level(&"wheels") == RunState.PART_FINE and card.copter().shown_level(&"horn") == RunState.PART_FINE
			and card.copter().shown_level(&"engine") == RunState.PART_SCRAP and card.copter().shown_level(&"propeller") == RunState.PART_SCRAP)
	_check_copter("week done, none won today", "")
	check("week done: the picture's copter isn't taken for the board's",
			get_nodes_in_group(Copter.GROUP).is_empty())
	check("week done: Copter row", results.stat_text("Copter") == "2 / 4",
			"\"%s\"" % results.stat_text("Copter"))
	check("week done: the first best is saved", results.is_new_best()
			and _file_best("best_copter") == 6 and _file_best("best_copter_money") == 350,
			"%d points, $%d" % [_file_best("best_copter"), _file_best("best_copter_money")])
	_check_phone_fit()
	check("week done: the button reads Take off!", results.button_text() == "Take off!",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("Take off! says so once, and hides it", takeoff_count == 1 and next_count == 0
			and play_again_count == 0 and not results.is_showing(),
			"%d takeoffs, %d next, %d again" % [takeoff_count, next_count, play_again_count])
	check("the run is still there for the flight", RunState.running and RunState.day_index == 2
			and RunState.run_total == 350 and RunState.copter_points() == 6 and RunState.run_seed == SEED,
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
	check("day 2 unserved: the button reads Next", results.button_text() == "Next",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("day 2 unserved: the press goes on with the same run", next_count == 1 and RunState.day_index == 1
			and RunState.run_seed == SEED and RunState.run_total == 120,
			"day index %d, seed %d, total %d" % [RunState.day_index, RunState.run_seed, RunState.run_total])


## The clock runs out on the last day with customers unserved: the week is
## still done. An old best from before the copter is ignored, and stays as it was.
func _test_unserved_last_day() -> void:
	_delete_best()
	_save_file_best({"best_days": 5, "best_money": 9999})
	await _run_clock_out(2, 400)
	check("last day unserved: Week won!", results.title_text() == "Week won!",
			"\"%s\"" % results.title_text())
	check("last day unserved: the button reads Take off!", results.button_text() == "Take off!",
			"\"%s\"" % results.button_text())
	check("last day unserved: all scrap, $400 is the first best", results.is_new_best()
			and results.stat_text("Best") == "0 / 4" and _file_best("best_copter_money") == 400,
			"\"%s\", $%d" % [results.stat_text("Best"), _file_best("best_copter_money")])
	check("last day unserved: the old best is untouched", _file_best("best_days") == 5
			and _file_best("best_money") == 9999,
			"%d days, $%d" % [_file_best("best_days"), _file_best("best_money")])


## The best copter wins on points, then on money, against a best with no stars saved.
func _test_best_copter() -> void:
	var ids: Array[StringName] = [&"wheels", &"horn"]
	for case: Array in [
		["more points, less money", 4, 900, 400, true],
		["the same points, more money", 6, 300, 400, true],
		["the same points and money", 6, 400, 400, false],
		["the same points, less money", 6, 500, 400, false],
		["fewer points, more money", 8, 10, 400, false],
	]:
		_delete_best()
		_save_file_best({"best_copter": case[1], "best_copter_money": case[2]})
		RunState.reset()
		RunState.start_new_run(SEED)
		for id in ids:
			RunState.win_part(id)
		RunState.advance()
		RunState.advance()
		await _build_world()
		await wait_frames(3)
		deliveries.score = case[3]
		day.end_day()
		await until(results.is_showing, 1.0)
		var beaten: bool = case[4]
		check("%s: %s" % [case[0], "a new best" if beaten else "no new best"], results.is_showing()
				and results.is_new_best() == beaten)
		check("%s: the best kept" % case[0], _file_best("best_copter") == (6 if beaten else case[1])
				and _file_best("best_copter_money") == (case[3] if beaten else case[2]),
				"%d points, $%d" % [_file_best("best_copter"), _file_best("best_copter_money")])
		check("%s: the Best row" % case[0], results.stat_text("Best") == "%d / 4" % (maxi(case[1], 6) - 4),
				"\"%s\"" % results.stat_text("Best"))


## A last day with both side jobs won.
func _test_bonus() -> void:
	_delete_best()
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 100
	RunState.stars.assign([0, 2])
	_win_propeller()
	RunState.forced_jobs = [SideJob.GUARD, SideJob.RAIDER]
	RunState.advance()
	RunState.advance()
	await _build_world()
	board_run.spawner.items = items
	await wait_frames(3)
	_win(2)
	deliveries.score = 150
	day.end_day()
	await until(results.is_showing, 1.0)
	var wanted := 150 + 2 * board_run.star_bonus
	check("two stars: Money today is the deliveries'", results.stat_text("Money today") == "$50",
			results.stat_text("Money today"))
	check("two stars: Run money has the bonus", board_run.star_bonus > 0
			and results.stat_text("Run money") == "$%d" % wanted, results.stat_text("Run money"))
	check("two stars: the stars, and a row for their bonus", results.stars_shown() == 2 and results.stars_in_all() == 2
			and results.stat_text("Star bonus") == "$%d" % (2 * board_run.star_bonus),
			"%d, %s" % [results.stars_shown(), results.stat_text("Star bonus")])
	check("the week's stars, today's with them", results.stat_text("Stars") == "4 / 5", results.stat_text("Stars"))
	# No verdict and no miles: only the part.
	_check_copter("week won with a part won today", "Hold to lob! Throw a box anywhere.")
	check("setup: that's the tallest it gets", results.is_new_best())
	_check_phone_fit()
	check("two stars: so has the best's money", _file_best("best_copter_money") == wanted,
			"$%d" % _file_best("best_copter_money"))
	RunState.forced_jobs = []


## The first evening of 3 with [param stars] of two side jobs won, and with one the
## propeller too.
func _test_evening(stars: int) -> void:
	var label := "evening, %d won" % stars
	RunState.forced_jobs = [SideJob.GUARD, SideJob.RAIDER]
	_delete_best()
	RunState.reset()
	RunState.start_new_run(SEED)
	if stars > 0:
		_win_propeller()
	await _build_world()
	board_run.spawner.items = items
	await wait_frames(3)
	_win(stars)
	deliveries.score = 50
	day.end_day()
	await until(results.is_showing, 1.0)
	check("%s: that many of two stars, and their bonus, if any" % label, results.stars_shown() == stars
			and results.stars_in_all() == 2
			and results.stat_text("Star bonus") == ("$%d" % (stars * board_run.star_bonus) if stars > 0 else "")
			and results.stat_text("Run money") == "$%d" % (50 + stars * board_run.star_bonus),
			"%d, %s, %s" % [results.stars_shown(), results.stat_text("Star bonus"), results.stat_text("Run money")])
	for i in 2:
		var id: StringName = [SideJob.GUARD, SideJob.RAIDER][i]
		var cell := results.find_child("Job_%s" % id, true, false)
		check("%s: %s is %s" % [label, id, "in colour" if i < stars else "a dark shape"], cell != null
				and ((cell.get_node(^"Picture") as TextureRect).material == null) == (i < stars)
				and (cell.get_node(^"Star") as StarRow).won() == (1 if i < stars else 0))
	_check_copter(label, "Hold to lob! Throw a box anywhere." if stars > 0 else "")
	check("%s: the propeller as good as it is" % label, results.copter_card().copter().shown_version(&"propeller")
			== (&"lob" if stars > 0 else &""))
	check("%s: no Stars row for the week yet" % label, results.stat_text("Stars") == "")
	_check_phone_fit()
	RunState.forced_jobs = []


## Starts the day and wins the first [param count] of its side jobs.
func _win(count: int) -> void:
	day.start_now()
	for id: StringName in side_jobs.jobs().slice(0, count):
		side_jobs.win(id, Vector3.ZERO)
	check("setup: %d won" % count, side_jobs.won().size() == count)


## Day [param index] (from 0) of 3 lost with [param served] of 3, by a run with a copter
## better than the best, and with [param has_won] the propeller won that day.
func _test_lost(index: int, served: int, title: String, has_won := false) -> void:
	var label := "day %d lost with %d%s" % [index + 1, served, " and a part won" if has_won else ""]
	_delete_best()
	_save_file_best({"best_copter": 1, "best_copter_money": 10})
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.run_total = 200
	RunState.stars.assign([2])
	RunState.win_part(&"wheels")
	if has_won:
		_win_propeller()
	RunState.day_index = index
	RunState.forced_jobs = [SideJob.RAIDER]
	await _build_world()
	RunState.forced_jobs = []
	board_run.spawner.items = items
	_win(1)
	day.min_served = 3
	day.served = served
	deliveries.score = 270
	day.end_day()
	await until(results.is_showing, 1.0)
	check("%s: %s" % [label, title], results.title_text() == title, "\"%s\"" % results.title_text())
	check("%s: Served is against the minimum" % label, results.stat_text("Served") == "%d / 3" % served,
			"\"%s\"" % results.stat_text("Served"))
	check("%s: no money, stars or tomorrow" % label, results.stat_text("Money today") == ""
			and results.stat_text("Run money") == "" and results.stat_text("Star bonus") == ""
			and results.stars_shown() == -1,
			"%s, %d" % [results.stat_text("Run money"), results.stars_shown()])
	_check_copter(label, "Hold to lob! Throw a box anywhere." if has_won else "")
	check("%s: the parts it had" % label, results.copter_card().copter().shown_level(&"wheels") == RunState.PART_FINE)
	_check_phone_fit()
	_check_no_best(label)
	check("%s: the best is untouched" % label, _file_best("best_copter") == 1
			and _file_best("best_copter_money") == 10,
			"%d points, $%d" % [_file_best("best_copter"), _file_best("best_copter_money")])
	check("%s: the button reads New run" % label, results.button_text() == "New run",
			"\"%s\"" % results.button_text())
	await _press_after_arm()
	check("%s: the press starts a fresh first day" % label, play_again_count == 1 and RunState.running
			and RunState.day_index == 0 and RunState.run_seed == NEW_RUN_SEED and RunState.run_total == 0
			and RunState.records.is_empty() and RunState.stars.is_empty() and RunState.copter_points() == 4,
			"%d presses, day index %d, seed %d, $%d, %s, %s" % [play_again_count, RunState.day_index,
			RunState.run_seed, RunState.run_total, RunState.stars, RunState.parts])


## The run has the propeller, from the next world's crates.
func _win_propeller() -> void:
	won_today = CopterBook.book().part(&"propeller").version(&"lob")
	RunState.win_part(&"propeller", &"lob")


## The big copter is there, beside the rows, and says [param words] and nothing else.
func _check_copter(label: String, words: String) -> void:
	var card := results.copter_card()
	check("%s: the big copter" % label, card.is_visible_in_tree() and card.copter() != null
			and card.size.y >= card.picture_size.y)
	check("%s: it says \"%s\"" % [label, words], card.won_text() == words, "\"%s\"" % card.won_text())


## The panel is scaled to fit whatever the screen; on a phone held sideways (the game's
## height of 648 at 20:9) its text must still be big enough to read.
func _check_phone_fit() -> void:
	var phone := Vector2(648.0 * 20.0 / 9.0, 648.0) * results.fit_margin
	var size := results.panel().size
	var scale := minf(1.0, minf(phone.x / size.x, phone.y / size.y))
	check("the panel fits a phone at a readable size", scale * results.stat_font_size >= 26.0,
			"%.0f x %.0f, rows %.0f px" % [size.x, size.y, scale * results.stat_font_size])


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
	next_count = 0
	takeoff_count = 0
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
	side_jobs = SideJobs.new()
	side_jobs.day = day
	world.add_child(side_jobs)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	board_run.new_run_seed = NEW_RUN_SEED
	world.add_child(board_run)
	var crates := WonCrates.new()
	crates.today = won_today
	won_today = null
	world.add_child(crates)
	results = DayResults.new()
	results.day = day
	results.deliveries = deliveries
	results.run = board_run
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	results.play_again.connect(_on_play_again)
	results.next_pressed.connect(func() -> void: next_count += 1)
	results.takeoff_pressed.connect(func() -> void: takeoff_count += 1)
	world.add_child(results)


## The best's [param key] in the test's file (-1 with no file or key).
func _file_best(key: String) -> int:
	var config := ConfigFile.new()
	if config.load(BEST_PATH) != OK:
		return -1
	return int(config.get_value("board", key, -1))


func _save_file_best(values: Dictionary) -> void:
	var config := ConfigFile.new()
	for key: String in values:
		config.set_value("board", key, values[key])
	config.save(BEST_PATH)


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
