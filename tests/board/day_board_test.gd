extends GameTest
## The day on the real greybox board: no customers during the countdown, the
## first after it; three lost customers end the day with "Three strikes!",
## then the results screen shows the same title. Points DayResults at a test
## file so the real best score isn't touched, and doesn't reload on Play again.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const BEST_PATH := "user://day_board_test_best.cfg"


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
	var level := load_level(LEVEL)
	await wait_frames(3)

	var day := level.find_children("*", "BoardDay", true, false).front() as BoardDay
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

	var touch := level.find_children("*", "BoardTouchControls", true, false)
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

	check("counting down at the start", day.state == BoardDay.State.COUNTDOWN, "state %d" % day.state)
	check("no customers during the countdown", spawner.waiting_customers().is_empty(),
			"%d waiting" % spawner.waiting_customers().size())
	check("no thieves during the countdown", not thieves.enabled)
	check("the banner counts down", banner.banner_text() == str(ceili(day.countdown_left())),
			"'%s' with %.2f s left" % [banner.banner_text(), day.countdown_left()])

	await wait_seconds(day.countdown_time + 0.2)
	check("the day runs after the countdown", day.state == BoardDay.State.RUNNING, "state %d" % day.state)
	check("the first customer is out", spawner.waiting_customers().size() == spawner.phase_waiting[0],
			"%d waiting" % spawner.waiting_customers().size())
	check("thieves may come once the day runs", thieves.enabled)
	# No thief during the rest: only the lost customers below count.
	thieves.enabled = false

	for i in day.max_strikes:
		var waiting := spawner.waiting_customers()
		if waiting.is_empty():
			await wait_seconds(spawner.respawn_delay + 0.5)
			waiting = spawner.waiting_customers()
		check("a customer waits to lose (%d)" % (i + 1), not waiting.is_empty())
		if waiting.is_empty():
			return
		spawner.lose_customer(SoftLock.home_of(waiting[0]))
		await wait_frames(2)
		check("strike %d counted" % (i + 1), day.strikes == i + 1, "%d strikes" % day.strikes)

	check("the third strike ends the day", day.state == BoardDay.State.OVER and day.out_of_strikes,
			"state %d, out_of_strikes %s" % [day.state, day.out_of_strikes])
	check("the banner says three strikes", banner.banner_text() == "Three strikes!",
			"'%s'" % banner.banner_text())
	check("no results yet", not results.is_showing())
	await wait_seconds(day.results_delay + 0.2)
	check("the results show", results.is_showing())
	check("the results say three strikes", results.title_text() == "Three strikes!",
			"'%s'" % results.title_text())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
