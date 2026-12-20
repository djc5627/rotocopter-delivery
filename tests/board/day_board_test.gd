extends GameTest
## The day on the real greybox board: no customers during the countdown, the
## first after it; three lost customers end the day with "Three strikes!",
## then the results screen shows the same title. Points DayResults at a test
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
		# Wild plays split_week.tres for now, so the file isn't named after it.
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
	check("no customers during the countdown", spawner.waiting_customers().is_empty(),
			"%d waiting" % spawner.waiting_customers().size())
	check("no thieves during the countdown", not thieves.enabled)
	check("the banner counts down", banner.banner_text() == str(ceili(day.countdown_left())),
			"'%s' with %.2f s left" % [banner.banner_text(), day.countdown_left()])

	await wait_seconds(day.countdown_time + 0.2)
	check("the day runs after the countdown", day.state == Day.State.RUNNING, "state %d" % day.state)
	check("the first wave is out", spawner.waiting_customers().size() == spawner.wave_sizes[0],
			"%d waiting" % spawner.waiting_customers().size())
	check("thieves may come once the day runs", thieves.enabled)
	# No thief during the rest: only the lost customers below count.
	thieves.enabled = false
	# Until step 5 of the day-flow spec replaces strikes with the clock: bring
	# the later waves forward so there are three customers to lose.
	var soon := PackedFloat32Array()
	for i in spawner.wave_times.size():
		soon.append(i * 0.5)
	spawner.wave_times = soon

	for i in day.max_strikes:
		var waiting := spawner.waiting_customers()
		if waiting.is_empty():
			await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 2.0)
			waiting = spawner.waiting_customers()
		check("a customer waits to lose (%d)" % (i + 1), not waiting.is_empty())
		if waiting.is_empty():
			return
		spawner.lose_customer(Home.of_customer(waiting[0]))
		await wait_frames(2)
		check("strike %d counted" % (i + 1), day.strikes == i + 1, "%d strikes" % day.strikes)

	check("the third strike ends the day", day.state == Day.State.OVER and day.out_of_strikes,
			"state %d, out_of_strikes %s" % [day.state, day.out_of_strikes])
	check("the banner says three strikes", banner.banner_text() == "Three strikes!",
			"'%s'" % banner.banner_text())
	check("no results yet", not results.is_showing())
	await wait_seconds(day.results_delay + 0.2)
	check("the results show", results.is_showing())
	check("the results say three strikes", results.title_text() == "Three strikes!",
			"'%s'" % results.title_text())
	check("the run is over, so the button plays again", results.button_text() == "Play again",
			"'%s'" % results.button_text())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
	RunState.reset()
