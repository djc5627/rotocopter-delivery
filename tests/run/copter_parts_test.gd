extends GameTest
## The copter's parts (data/copter/) and what RunState remembers of them: their
## order comes from the run's seed, Monday to Thursday offer each once, the last
## day offers the first one not won in its fine version, and the points add up.
## A new run and reset() forget it all.
##
## Played through a Run: a day passed without its part customer earns the part as scrap,
## which the results name and which helps from the next morning. One won from them stays
## fine, a lost day and Friday earn none, and a whole week always ends with four parts.
## ?day=N earns them too. The verdicts, and the best copter: by points, stars, then money.
## best_path is a test-only file, deleted at the start and end.

const WEEK := "res://data/run/greybox_week.tres"
const BEST_PATH := "user://copter_parts_test_best.cfg"
const IDS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]

var world: Node3D
var elf: Elf
var copter: Copter
var offers: PartOffers
var deliveries: Deliveries
var day: Day
var board_run: Run
var results: DayResults


func run() -> void:
	RunState.reset()
	_test_book()
	_test_order()
	_test_week()
	_test_last_day()
	_test_other_plans()
	_test_levels()
	_test_forgetting()
	_test_page_address()
	_test_verdicts()
	await _test_scrap_day()
	await _test_fine_day()
	await _test_lost_day()
	await _test_whole_week()
	await _test_friday_alone()
	await _test_best()
	world.free()
	RunState.reset()
	_delete_best()


func _test_book() -> void:
	var book := CopterBook.book()
	check("the book loads", book != null)
	var ids: Array[StringName] = []
	var boosts := {}
	for part in book.parts:
		ids.append(part.id)
		boosts[part.boost] = true
		check("%s is found by its id" % part.id, book.part(part.id) == part)
		check("%s has its texts" % part.id, part.display_name != "" and part.effect_text != "")
		check("%s: fine helps more than scrap" % part.id, part.fine_amount > part.scrap_amount,
				"%.2f / %.2f" % [part.fine_amount, part.scrap_amount])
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
	check("each part boosts something else", boosts.size() == IDS.size(), str(boosts.keys()))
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
		complete_orders = complete_orders and _has_all(RunState.part_order)
	check("other seeds give other orders", orders.size() > 1, "%d orders" % orders.size())
	check("every order has each part once", complete_orders)
	# Other random rolls in the level mustn't shift.
	seed(TEST_SEED)
	var roll := randi()
	seed(TEST_SEED)
	RunState.start_new_run(4242)
	check("the shuffle leaves the global generator alone", randi() == roll)


func _test_week() -> void:
	var week := load(WEEK) as RunPlan
	for winning: bool in [false, true]:
		RunState.start_new_run(77)
		var offered: Array[StringName] = []
		for i in week.days.size() - 1:
			RunState.day_index = i
			var part := RunState.todays_offer(week)
			offered.append(part.id if part else &"none")
			if winning and part:
				RunState.win_part(part.id)
		check("Monday to Thursday offer the order (%s)" % ("all won" if winning else "none won"),
				offered == RunState.part_order and _has_all(offered), str(offered))


func _test_last_day() -> void:
	var week := load(WEEK) as RunPlan
	RunState.start_new_run(77)
	var order := RunState.part_order
	RunState.day_index = week.days.size() - 1
	check("Friday with none won offers the first", _offer(week) == order[0], _offer(week))
	RunState.win_part(order[0])
	RunState.win_part(order[2])
	check("Friday offers the first one missed", _offer(week) == order[1], _offer(week))
	RunState.parts[order[1]] = RunState.PART_SCRAP
	check("Friday still offers a part you have as scrap", _offer(week) == order[1], _offer(week))
	RunState.win_part(order[1])
	check("Friday offers the last one missed", _offer(week) == order[3], _offer(week))
	RunState.win_part(order[3])
	check("Friday offers none with all four", RunState.todays_offer(week) == null)


func _test_other_plans() -> void:
	RunState.start_new_run(77)
	var order := RunState.part_order
	var one := _plan(1)
	check("a one-day plan offers the first part", _offer(one) == order[0], _offer(one))
	RunState.win_part(order[0])
	check("a one-day plan is a last day", _offer(one) == order[1], _offer(one))
	var two := _plan(2)
	check("a two-day plan opens with the first part, though it's won", _offer(two) == order[0], _offer(two))
	RunState.day_index = 1
	check("its second day offers the first missed", _offer(two) == order[1], _offer(two))
	RunState.day_index = 2
	check("a day past the plan offers none", RunState.todays_offer(two) == null)
	check("no plan offers none", RunState.todays_offer(null) == null)
	RunState.day_index = order.size()
	check("a long plan runs out of parts", RunState.todays_offer(_plan(order.size() + 3)) == null)


func _test_levels() -> void:
	RunState.start_new_run(77)
	check("a new run has no points", RunState.copter_points() == 0, "%d" % RunState.copter_points())
	check("a part not won is none", RunState.part_level(&"horn") == RunState.PART_NONE)
	RunState.parts[&"horn"] = RunState.PART_SCRAP
	check("a scrap part is 1 point", RunState.copter_points() == 1, "%d" % RunState.copter_points())
	RunState.win_part(&"wheels")
	check("a fine part is 2 more", RunState.copter_points() == 3, "%d" % RunState.copter_points())
	RunState.win_part(&"wheels")
	check("winning it again changes nothing", RunState.part_level(&"wheels") == RunState.PART_FINE
			and RunState.copter_points() == 3, "%d" % RunState.copter_points())
	RunState.win_part(&"horn")
	check("winning a scrap part makes it fine", RunState.part_level(&"horn") == RunState.PART_FINE)
	for id in IDS:
		RunState.win_part(id)
	check("all four fine are 8 points", RunState.copter_points() == 8, "%d" % RunState.copter_points())


func _test_forgetting() -> void:
	RunState.start_new_run(77)
	RunState.win_part(&"wheels")
	RunState.start_new_run(78)
	check("a new run has no parts", RunState.part_level(&"wheels") == RunState.PART_NONE
			and RunState.copter_points() == 0)
	check("a new run has one order, not two", RunState.part_order.size() == IDS.size(),
			str(RunState.part_order))
	RunState.win_part(&"wheels")
	RunState.reset()
	check("reset: no parts", RunState.parts.is_empty(), str(RunState.parts))
	check("reset: no order", RunState.part_order.is_empty(), str(RunState.part_order))
	check("with no run going, nothing is offered", RunState.todays_offer(load(WEEK) as RunPlan) == null
			and RunState.todays_offer(_plan(1)) == null)


## ?day=N: a run that passed the days before, each with its part as scrap.
func _test_page_address() -> void:
	var board := Run.new()
	board.plan = load(WEEK) as RunPlan
	board.new_run_seed = 77
	var skip := RunDebugSkip.new()
	skip.run = board
	for number: int in [1, 4, 5]:
		RunState.reset()
		skip.apply_day_query("?day=%d" % number)
		var wanted: Dictionary[StringName, int] = {}
		for id in RunState.part_order.slice(0, number - 1):
			wanted[id] = RunState.PART_SCRAP
		check("?day=%d: %d parts, as scrap" % [number, number - 1], RunState.day_index == number - 1
				and RunState.parts.size() == number - 1 and RunState.parts == wanted, str(RunState.parts))
	skip.free()
	board.free()


func _test_verdicts() -> void:
	for points: Array in [[8, "It flies like a dream!"], [7, "It flies. Mostly."], [6, "It flies. Mostly."],
			[5, "It hops."], [4, "It's a lovely bench."], [0, "It's a lovely bench."]]:
		check("%d points: %s" % points, CopterCard.verdict(points[0]) == points[1], CopterCard.verdict(points[0]))


## Monday passed without its part customer, then Tuesday morning, then the fine one.
func _test_scrap_day() -> void:
	var wheels := CopterBook.book().part(&"wheels")
	_start_week()
	await _build()
	var own := elf.walk_speed
	check("setup: Monday offers the wheels, and there are none yet", RunState.todays_offer(board_run.plan) == wheels
			and RunState.parts.is_empty() and board_run.scrap_earned() == null)
	day.end_day(true)
	check("passed without the customer: scrap", RunState.parts == ({&"wheels": RunState.PART_SCRAP}
			as Dictionary[StringName, int]) and board_run.scrap_earned() == wheels, str(RunState.parts))
	await wait_frames(5)
	check("it does nothing to the day that's over", elf.walk_speed == own and not copter.has_part(&"wheels"),
			"%.2f, was %.2f" % [elf.walk_speed, own])
	check("the results name it", results.copter_card().earned_text() == "Wheels! You walk faster."
			and results.copter_card().row_parts() == ([&"wheels"] as Array[StringName]),
			"\"%s\"" % results.copter_card().earned_text())
	var picture := results.copter_card().find_child("wheels", true, false) as TextureRect
	check("with its scrap picture", picture.texture == ItemPicture.sticker_for(wheels.scrap_model))
	var biggest := 0.0
	for i in ceili((results.copter_card().pop_delay + results.copter_card().pop_time + 0.1) * FPS):
		await wait_frames(1)
		biggest = maxf(biggest, picture.scale.x)
	check("which pops and settles", biggest > 1.2 and is_equal_approx(picture.scale.x, 1.0), "up to %.2f" % biggest)

	RunState.advance()
	await _build()
	check("the next morning it's on the copter", copter.shown_level(&"wheels") == RunState.PART_SCRAP)
	check("and helps as scrap", is_equal_approx(elf.walk_speed, own * wheels.scrap_amount),
			"%.2f, own %.2f" % [elf.walk_speed, own])
	RunState.win_part(&"wheels")
	offers.part_won.emit(wheels, Vector3.ZERO)
	check("a fine one helps in its place, not on top", is_equal_approx(elf.walk_speed, own * wheels.fine_amount),
			"%.2f, own %.2f" % [elf.walk_speed, own])


func _test_fine_day() -> void:
	_start_week()
	await _build()
	RunState.win_part(&"wheels")
	day.end_day(true)
	await wait_frames(2)
	check("passed with the customer served: it stays fine", RunState.parts == ({&"wheels": RunState.PART_FINE}
			as Dictionary[StringName, int]) and board_run.scrap_earned() == null, str(RunState.parts))
	check("and the results name no scrap", results.is_showing() and results.copter_card().earned_text() == "",
			results.copter_card().earned_text())


func _test_lost_day() -> void:
	_start_week()
	await _build()
	day.end_day()
	await wait_frames(2)
	check("a lost day gives none", board_run.is_lost() and RunState.parts.is_empty()
			and board_run.scrap_earned() == null and results.copter_card().earned_text() == "", str(RunState.parts))


## Every day passed, only Tuesday's and Friday's part customers served.
func _test_whole_week() -> void:
	_start_week()
	for i in 4:
		await _build()
		if i == 1:
			RunState.win_part(RunState.part_order[1])
		day.end_day(true)
		check("day %d: %d parts" % [i + 1, i + 1], RunState.parts.size() == i + 1, str(RunState.parts))
		RunState.advance()
	await _build()
	var first := RunState.part_order[0]
	var offered := RunState.todays_offer(board_run.plan)
	check("Friday offers the first scrap one", board_run.is_last_day() and offered.id == first
			and RunState.part_level(first) == RunState.PART_SCRAP, str(offered.id))
	check("three scrap and one fine: 5 points", RunState.copter_points() == 5, "%d" % RunState.copter_points())
	RunState.win_part(offered.id)
	day.end_day(true)
	check("winning it makes it fine", RunState.part_level(first) == RunState.PART_FINE)
	check("a won week has all four, and Friday added none", board_run.is_week_done() and RunState.parts.size() == 4
			and RunState.copter_points() == 6 and board_run.scrap_earned() == null, str(RunState.parts))
	await wait_frames(2)
	var card := results.copter_card()
	check("the big picture has each as good as it is", card.copter() != null and IDS.all(
			func(id: StringName) -> bool: return card.copter().shown_level(id) == RunState.part_level(id)))


## Friday with a part still missing, as no week has it: it isn't given as scrap.
func _test_friday_alone() -> void:
	_start_week()
	RunState.day_index = 4
	await _build()
	check("setup: Friday has a part to give", RunState.todays_offer(board_run.plan) != null)
	day.end_day(true)
	check("Friday gives no scrap", board_run.is_week_done() and RunState.parts.is_empty(), str(RunState.parts))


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
		_start_week()
		for id in IDS:
			RunState.parts[id] = RunState.PART_SCRAP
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


## A run on Monday, whose part is the wheels.
func _start_week() -> void:
	RunState.start_new_run(77)
	RunState.part_order.assign(IDS)


## A fresh world playing today: a floor, an elf, the copter, a spawner with no homes, the
## day, the Run, its boosts and the results.
func _build() -> void:
	if is_instance_valid(world):
		world.free()
	_delete_best()
	world = make_world()
	elf = add_scene("res://entities/elf/elf.tscn", Vector3(5, 0, 5), world) as Elf
	copter = add_scene("res://entities/copter/copter.tscn", Vector3.ZERO, world) as Copter
	offers = PartOffers.new()
	world.add_child(offers)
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
	world.add_child(RunBoosts.new())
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


## The id of today's offer in [param plan], or "none".
func _offer(plan: RunPlan) -> StringName:
	var part := RunState.todays_offer(plan)
	return part.id if part else &"none"


func _has_all(ids: Array[StringName]) -> bool:
	return ids.size() == IDS.size() and IDS.all(func(id: StringName) -> bool: return ids.has(id))


func _plan(days: int) -> RunPlan:
	var plan := RunPlan.new()
	for i in days:
		plan.days.append(DayPlan.new())
	return plan
