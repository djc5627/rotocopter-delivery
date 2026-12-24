extends GameTest
## The copter's parts (data/copter/) and what RunState remembers of them: their
## order comes from the run's seed, Monday to Thursday offer each once, the last
## day offers the first one not won in its fine version, and the points add up.
## A new run and reset() forget it all.

const WEEK := "res://data/run/greybox_week.tres"
const IDS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]


func run() -> void:
	RunState.reset()
	_test_book()
	_test_order()
	_test_week()
	_test_last_day()
	_test_other_plans()
	_test_levels()
	_test_forgetting()
	RunState.reset()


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
