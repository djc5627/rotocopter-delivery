extends GameTest
## The day on the real greybox board: no customers during the countdown or
## just after it (the first wave comes wave_times[0] into the day), the day's
## beetles and a guard already out patrolling right after it, and the
## order board shows that wave's orders as NEXT tickets; then the first wave
## (pulled forward here rather than waited for) comes out; the clock (shortened here) runs out with the minimum served and customers still
## waiting and ends the day with "Day done!", then the results screen shows
## "Monday done!" and its button goes on to the evening's cards. Points DayResults at a test
## file so the real best score isn't touched, and doesn't reload on Play again.
## The board plays a run: a Run with the week plan starts it on Monday.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const BEST_PATH := "user://day_board_test_best.cfg"


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
	# A run left over from another test would start the board on a later day.
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(3)

	var day := level.find_children("*", "Day", true, false).front() as Day
	var spawner := level.find_children("*", "CustomerSpawner", true, false).front() as CustomerSpawner
	var thieves := level.find_children("*", "ThiefSpawner", true, false).front() as ThiefSpawner
	var banner := level.find_children("*", "DayBanner", true, false).front() as DayBanner
	var results := level.find_children("*", "DayResults", true, false).front() as DayResults
	check("the board has a day, spawner, thief spawner, banner and results",
			day != null and spawner != null and thieves != null and banner != null and results != null)
	if not (day and spawner and thieves and banner and results):
		return
	results.best_path = BEST_PATH
	results.reload_on_play_again = false

	var runs := level.find_children("*", "Run", true, false)
	check("the board has one Run", runs.size() == 1, "%d found" % runs.size())
	var board_run := runs.front() as Run if runs.size() > 0 else null
	if board_run:
		var loader := level.find_children("*", "LayoutLoader", true, false).front() as LayoutLoader
		var layout_plan: RunPlan = loader.current().plan if loader and loader.current() else null
		check("the Run plays the layout's week",
				layout_plan != null and board_run.plan == layout_plan
				and board_run.plan.resource_path.begins_with("res://data/run/layouts/")
				and board_run.plan.resource_path.ends_with("_week.tres")
				and board_run.day_count() == 5,
				"plan %s" % board_run.plan)
		check("the Run is wired to the day, spawners and deliveries",
				board_run.day == day and board_run.spawner == spawner
				and board_run.thief_spawner == thieves
				and board_run.deliveries == level.find_children("*", "Deliveries", true, false).front())
		var score := level.find_children("*", "Hud", true, false).front() as Hud
		check("the banner, HUD and results follow the run",
				banner.run == board_run and results.run == board_run and score != null and score.run == board_run)
		var skips := level.find_children("*", "RunDebugSkip", true, false)
		var skip := skips.front() as RunDebugSkip if skips.size() > 0 else null
		check("the board has a RunDebugSkip wired to the run and results",
				skip != null and skip.run == board_run and skip.results == results)
		if skip:
			skip.reload_on_skip = false
		check("a new run starts on Monday", RunState.running and board_run.day_name() == "Monday",
				"'%s', running %s" % [board_run.day_name(), RunState.running])
		var monday: DayPlan = board_run.plan.days[0]
		check("the spawner has Monday's waves",
				spawner.wave_times == monday.wave_times and spawner.wave_sizes == monday.wave_sizes
				and not monday.wave_times.is_empty(),
				"%s / %s" % [spawner.wave_times, spawner.wave_sizes])
		check("the day has Monday's length", day.day_length == monday.day_length,
				"%.1f, wanted %.1f" % [day.day_length, monday.day_length])
		check("the day has Monday's minimum", day.min_served == monday.min_served and day.minimum() == 5,
				"%d, wanted %d" % [day.min_served, monday.min_served])
		check("the thief spawner has Monday's delays",
				is_equal_approx(thieves.first_delay, monday.thief_first_delay)
				and is_equal_approx(thieves.interval, monday.thief_interval))
		check("the score starts at 0 on Monday", board_run.day_start_score() == 0)

	var touch := level.find_children("*", "TouchControls", true, false)
	check("the board has touch controls", touch.size() == 1, "%d found" % touch.size())

	var sky := level.find_children("*", "DaySky", true, false).front() as DaySky
	var sun := level.get_node_or_null("Sun") as DirectionalLight3D
	check("the board has a DaySky wired to its day and sun",
			sky != null and sun != null and sky.day == day and sky.sun == sun,
			"sky %s, sun %s" % [sky, sun])
	if sky and sun:
		check("the sun starts at sunrise",
				absf(rad_to_deg(-sun.rotation.x) - sky.sunrise_elevation) < 1.0,
				"elevation %.1f" % rad_to_deg(-sun.rotation.x))

	check("counting down at the start", day.state == Day.State.COUNTDOWN, "state %d" % day.state)
	# A short day, so the clock runs out with the first wave still waiting.
	day.day_length = 1.0
	check("no customers during the countdown", spawner.waiting_customers().is_empty(),
			"%d waiting" % spawner.waiting_customers().size())
	check("no thieves during the countdown", not thieves.enabled)
	# Monday opens with what the run is about.
	await until(func() -> bool: return day.countdown_left() < Day.COUNT_FROM - 0.1, day.countdown_time)
	check("the banner counts down", banner.banner_text() == str(ceili(day.countdown_left())),
			"'%s' with %.2f s left" % [banner.banner_text(), day.countdown_left()])

	await wait_seconds(day.countdown_left() + 0.2)
	check("the day runs after the countdown", day.state == Day.State.RUNNING, "state %d" % day.state)
	check("the first wave comes later in the day", spawner.wave_times[0] > 0.5, str(spawner.wave_times))
	check("no customer out right after the countdown", spawner.waiting_customers().is_empty(),
			"%d waiting" % spawner.waiting_customers().size())
	var pest_spawner := level.find_children("*", "PestSpawner", true, false).front() as PestSpawner
	var pests: Array[Pest] = []
	if pest_spawner:
		pests = pest_spawner.pests()
	check("the day's beetles and one guard are out right after the countdown, patrolling", pest_spawner != null
			and pests.size() == pest_spawner.max_for_day() + 1 and pest_spawner.guard() != null
			and pests.all(func(p: Pest) -> bool: return p.state() == Pest.State.PATROLLING),
			"%d pests, max %d" % [pests.size(), pest_spawner.max_for_day() if pest_spawner else -1])
	var boards := level.find_children("*", "OrderTickets", true, false)
	var board := boards.front() as OrderTickets if boards.size() > 0 else null
	var upcoming := spawner.upcoming_orders().size()
	check("the order tickets show the first wave as NEXT tickets", board != null and upcoming > 0
			and board.next_tickets().size() == upcoming and board.tickets().is_empty(),
			"%d next, %d upcoming, %d waiting tickets" % [board.next_tickets().size() if board else -1,
			upcoming, board.tickets().size() if board else -1])
	_pull_first_wave(spawner)
	await wait_frames(3)
	check("the first wave is out", spawner.waiting_customers().size() == spawner.wave_sizes[0],
			"%d waiting" % spawner.waiting_customers().size())
	check("thieves may come once the day runs", thieves.enabled)
	# No thief during the rest.
	thieves.enabled = false
	day.served = day.minimum()
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)
	check("the clock runs out with customers waiting",
			day.state == Day.State.OVER and day.time_left() == 0.0 and day.customers_left() > 0
			and not spawner.waiting_customers().is_empty(),
			"state %d, %d customers left" % [day.state, day.customers_left()])
	check("the banner says the day is done", banner.banner_text() == "Day done!",
			"'%s'" % banner.banner_text())
	check("no results yet", not results.is_showing())
	await wait_seconds(day.results_delay + 0.2)
	check("the results show", results.is_showing())
	check("the results say Monday is done", results.title_text() == "Monday done!",
			"'%s'" % results.title_text())
	check("the run goes on, so the button reads Next", results.button_text() == "Next",
			"'%s'" % results.button_text())
	await wait_seconds(results.arm_delay + 0.1)
	Input.action_press("ui_accept")
	await wait_frames(3)
	Input.action_release("ui_accept")
	var evening := level.get_node_or_null(^"Evening") as Evening
	check("the press goes on to the evening's cards", evening != null and evening.is_showing()
			and not results.is_showing() and RunState.running and RunState.records.size() == 1,
			"day index %d, %d records" % [RunState.day_index, RunState.records.size()])

	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
	RunState.reset()


## Moves [param spawner]'s waves earlier so the first is due now (the gaps
## between waves stay), instead of waiting out its delay. Returns how many
## seconds they moved.
func _pull_first_wave(spawner: CustomerSpawner) -> float:
	var times := spawner.wave_times.duplicate()
	if times.is_empty():
		return 0.0
	var shift := times[0]
	for i in times.size():
		times[i] -= shift
	spawner.wave_times = times
	return shift
