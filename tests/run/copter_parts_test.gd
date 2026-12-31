extends GameTest
## The copter's parts (data/copter/) and what RunState remembers of them: a run starts with
## all four as scrap, the order they're offered in comes from its seed, and the points add up.
## A new run and reset() forget what was won. (part_versions_test has the versions and what
## each day offers.)
##
## Played through a Run: a day passed, a day lost and the page's ?day=N earn no part, and one
## won stays. The best copter: by points, stars, then money.
## best_path is a test-only file, deleted at the start and end.

const WEEK := "res://data/run/greybox_week.tres"
const BEST_PATH := "user://copter_parts_test_best.cfg"
const IDS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]

var world: Node3D
var copter: Copter
var deliveries: Deliveries
var day: Day
var board_run: Run
var results: DayResults


func run() -> void:
	RunState.reset()
	_test_book()
	_test_order()
	_test_levels()
	_test_forgetting()
	_test_page_address()
	await _test_days()
	await _test_lost_day()
	await _test_best()
	world.free()
	RunState.reset()
	_delete_best()


func _test_book() -> void:
	var book := CopterBook.book()
	check("the book loads", book != null)
	var ids: Array[StringName] = []
	for part in book.parts:
		ids.append(part.id)
		check("%s is found by its id" % part.id, book.part(part.id) == part)
		check("%s has its name" % part.id, part.display_name != "")
		var model := part.model.instantiate() if part.model else null
		check("%s has a toy model" % part.id, model is ToyModel)
		if model:
			model.free()
		var scrap := part.scrap_model.instantiate() if part.scrap_model else null
		check("%s has a scrap toy model of its own" % part.id, scrap is ToyModel and part.scrap_model != part.model)
		if scrap:
			scrap.free()
		check("%s: each level's model" % part.id, part.model_at(RunState.PART_SCRAP) == part.scrap_model
				and part.model_at(RunState.PART_FINE) == part.model and part.model_at(RunState.PART_NONE) == part.model)
	check("the parts are in the book's order", ids == IDS, str(ids))
	check("an unknown id finds nothing", book.part(&"teapot") == null)


func _test_order() -> void:
	RunState.start_new_run(4242)
	var first := RunState.part_order.duplicate()
	RunState.start_new_run(4242)
	check("the same seed gives the same order", RunState.part_order == first, str(first))
	var orders := {}
	var complete_orders := true
	for i in 20:
		RunState.start_new_run(100 + i)
		orders[str(RunState.part_order)] = true
		complete_orders = complete_orders and _has_all_offered(RunState.part_order)
	check("other seeds give other orders", orders.size() > 1, "%d orders" % orders.size())
	check("every order has each part with versions once", complete_orders)
	# Other random rolls in the level mustn't shift.
	seed(TEST_SEED)
	var roll := randi()
	seed(TEST_SEED)
	RunState.start_new_run(4242)
	check("the shuffle leaves the global generator alone", randi() == roll)


func _test_levels() -> void:
	RunState.start_new_run(77)
	check("a new run has four scrap parts, 4 points", RunState.copter_points() == 4 and IDS.all(
			func(id: StringName) -> bool: return RunState.part_level(id) == RunState.PART_SCRAP), str(RunState.parts))
	RunState.win_part(&"wheels")
	check("a fine part is 1 more", RunState.part_level(&"wheels") == RunState.PART_FINE
			and RunState.copter_points() == 5, "%d" % RunState.copter_points())
	RunState.win_part(&"wheels")
	check("winning it again changes nothing", RunState.copter_points() == 5, "%d" % RunState.copter_points())
	for id in IDS:
		RunState.win_part(id)
	check("all four fine are 8 points", RunState.copter_points() == 8, "%d" % RunState.copter_points())


func _test_forgetting() -> void:
	RunState.start_new_run(77)
	RunState.win_part(&"wheels")
	RunState.start_new_run(78)
	check("a new run has scrap wheels", RunState.part_level(&"wheels") == RunState.PART_SCRAP
			and RunState.copter_points() == 4)
	check("a new run has one order, not two", _has_all_offered(RunState.part_order), str(RunState.part_order))
	RunState.win_part(&"wheels")
	RunState.reset()
	check("reset: no parts", RunState.parts.is_empty() and RunState.part_level(&"wheels") == RunState.PART_NONE,
			str(RunState.parts))
	check("reset: no order", RunState.part_order.is_empty(), str(RunState.part_order))


## ?day=N: a run that passed the days before, with a copter still of scrap.
func _test_page_address() -> void:
	var board := Run.new()
	board.plan = load(WEEK) as RunPlan
	board.new_run_seed = 77
	var skip := RunDebugSkip.new()
	skip.run = board
	for number: int in [1, 4, 5]:
		RunState.reset()
		skip.apply_day_query("?day=%d" % number)
		check("?day=%d: four scrap parts" % number, RunState.day_index == number - 1
				and RunState.copter_points() == 4, str(RunState.parts))
	skip.free()
	board.free()


## The whole week passed, with one part won on Tuesday.
func _test_days() -> void:
	RunState.start_new_run(77)
	for i in 5:
		await _build()
		check("day %d: the copter has what the run has" % (i + 1), IDS.all(
				func(id: StringName) -> bool: return copter.shown_level(id) == RunState.part_level(id)))
		if i == 1:
			RunState.win_part(&"propeller", &"lob")
		day.end_day(true)
		await wait_frames(2)
		check("day %d passed: nothing earned but what was won" % (i + 1),
				RunState.copter_points() == (4 if i == 0 else 5) and results.is_showing(), str(RunState.parts))
		if i < 4:
			RunState.advance()
	check("the week is won", board_run.is_week_done())
	var card := results.copter_card()
	check("the big picture has each as good as it is", card.copter() != null and IDS.all(
			func(id: StringName) -> bool: return card.copter().shown_level(id) == RunState.part_level(id))
			and card.copter().shown_version(&"propeller") == &"lob")


func _test_lost_day() -> void:
	RunState.start_new_run(77)
	await _build()
	day.end_day()
	await wait_frames(2)
	check("a lost day gives none", board_run.is_lost() and RunState.copter_points() == 4, str(RunState.parts))


## A copter of 4 points with 3 stars and $400, against each best.
func _test_best() -> void:
	for case: Array in [
		["more points, fewer stars and less money", [3, 9, 900], true],
		["the same points, more stars, less money", [4, 2, 900], true],
		["the same points and stars, more money", [4, 3, 300], true],
		["the same in everything", [4, 3, 400], false],
		["the same points, fewer stars, more money", [4, 4, 300], false],
		["fewer points, more stars and money", [5, 0, 10], false],
	]:
		var label: String = case[0]
		var saved: Array = case[1]
		var beats: bool = case[2]
		RunState.start_new_run(77)
		RunState.day_index = 4
		RunState.stars.assign([1, 0, 2, 0])
		await _build()
		_save_best(saved)
		deliveries.score = 400
		day.end_day(true)
		await wait_frames(2)
		check("%s: %s" % [label, "a new best" if beats else "not"], results.is_showing()
				and results.is_new_best() == beats)
		check("%s: the best kept" % label, _saved_best() == ([4, 3, 400] if beats else saved), str(_saved_best()))


## A fresh world playing today: a floor, the copter, a spawner with no homes, the
## day, the Run and the results.
func _build() -> void:
	if is_instance_valid(world):
		world.free()
	_delete_best()
	world = make_world()
	copter = add_scene("res://entities/copter/copter.tscn", Vector3.ZERO, world) as Copter
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.results_delay = 0.0
	world.add_child(day)
	board_run = Run.new()
	board_run.plan = load(WEEK) as RunPlan
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	world.add_child(board_run)
	results = DayResults.new()
	results.day = day
	results.deliveries = deliveries
	results.run = board_run
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	world.add_child(results)
	await wait_frames(3)


## The best's points, stars and money in the test's file.
func _saved_best() -> Array:
	var config := ConfigFile.new()
	config.load(BEST_PATH)
	return ["best_copter", "best_copter_stars", "best_copter_money"].map(
			func(key: String) -> int: return config.get_value("board", key, -1))


func _save_best(values: Array) -> void:
	var config := ConfigFile.new()
	for i in 3:
		config.set_value("board", ["best_copter", "best_copter_stars", "best_copter_money"][i], values[i])
	config.save(BEST_PATH)


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


## Every part with versions, and no other, once each.
func _has_all_offered(ids: Array[StringName]) -> bool:
	var offered := CopterBook.book().parts.filter(func(part: CopterPart) -> bool: return not part.versions.is_empty())
	return ids.size() == offered.size() and offered.all(func(part: CopterPart) -> bool: return ids.has(part.id))
