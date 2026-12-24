extends GameTest
## The greybox week (data/run/greybox_week.tres) has five days, Monday to
## Friday, with the spec's numbers for Monday and Friday. RunState: a new run
## is on day 0 with a total of 0 and a non-zero seed; finish_day adds the
## record and its score; advance moves to the next day; is_last_day is true
## only on the plan's last day; day_seed differs between days, repeats for
## the same run seed and day, and never is 0; reset forgets it all.

const WEEK := "res://data/run/greybox_week.tres"
const NAMES := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]


func run() -> void:
	RunState.reset()
	_test_week()
	_test_run()
	_test_seeds()
	_test_reset()
	RunState.reset()


func _test_week() -> void:
	var week := load(WEEK) as RunPlan
	check("week loads as a RunPlan", week != null)
	if week == null:
		return
	check("week has 5 days", week.days.size() == 5, "%d" % week.days.size())
	var names: Array[String] = []
	for day in week.days:
		names.append(day.day_name if day != null else "<null>")
	check("days are Monday to Friday", names == NAMES, str(names))
	if week.days.size() < 5:
		return
	var monday: DayPlan = week.days[0]
	_check_day(monday, "Monday", [2, 2, 2, 2], 25.0, 25.0, 8)
	var friday: DayPlan = week.days[4]
	_check_day(friday, "Friday", [3, 4, 3, 3], 15.0, 14.0, 13)


func _check_day(day: DayPlan, label: String, sizes: Array,
		first_delay: float, interval: float, total: int) -> void:
	check("%s wave_times" % label, Array(day.wave_times) == [5.0, 90.0, 150.0, 210.0],
			str(day.wave_times))
	check("%s wave_sizes" % label, Array(day.wave_sizes) == sizes, str(day.wave_sizes))
	check("%s day_length" % label, is_equal_approx(day.day_length, 300.0), "%.1f" % day.day_length)
	check("%s thief first_delay / interval" % label,
			is_equal_approx(day.thief_first_delay, first_delay)
					and is_equal_approx(day.thief_interval, interval),
			"%.1f / %.1f" % [day.thief_first_delay, day.thief_interval])
	check("%s customer count" % label, day.customer_count() == total,
			"%d" % day.customer_count())


func _test_run() -> void:
	var week := load(WEEK) as RunPlan
	# Dirty the state first so start_new_run has something to clear.
	RunState.day_index = 3
	RunState.run_total = 999
	RunState.stars.append(2)
	RunState.finish_day(RunState.make_record("Old", 5, 1, 1, 0))
	RunState.start_new_run()
	check("new run is going", RunState.running)
	check("new run starts on day 0", RunState.day_index == 0, "%d" % RunState.day_index)
	check("new run total is 0", RunState.run_total == 0, "%d" % RunState.run_total)
	check("new run has no records", RunState.records.is_empty(), "%d" % RunState.records.size())
	check("new run has no stars", RunState.stars.is_empty(), str(RunState.stars))
	check("new run seed is not 0", RunState.run_seed != 0, "%d" % RunState.run_seed)
	check("day 0 is Monday", RunState.day_name(week) == "Monday", RunState.day_name(week))
	check("day 0 is not the last day", not RunState.is_last_day(week))

	var monday := RunState.make_record("Monday", 120, 9, 11, 2)
	RunState.finish_day(monday)
	check("finish_day adds the score", RunState.run_total == 120, "%d" % RunState.run_total)
	check("finish_day keeps the record", RunState.records.size() == 1
			and RunState.records[0] == monday, str(RunState.records))
	RunState.finish_day(RunState.make_record("Tuesday", 80, 7, 14, 0))
	check("totals add up over days", RunState.run_total == 200, "%d" % RunState.run_total)
	RunState.finish_day(RunState.make_record("Wednesday", 50, 11, 12, 0, 3, 40))
	check("a day's star bonus is money too", RunState.run_total == 290, "%d" % RunState.run_total)

	RunState.advance()
	check("advance moves to day 1", RunState.day_index == 1, "%d" % RunState.day_index)
	check("day 1 is Tuesday", RunState.day_name(week) == "Tuesday", RunState.day_name(week))
	RunState.day_index = 3
	check("day 3 is not the last day", not RunState.is_last_day(week))
	RunState.advance()
	check("day 4 is the last day", RunState.is_last_day(week), "%d" % RunState.day_index)
	check("day 4 is Friday", RunState.day_name(week) == "Friday", RunState.day_name(week))


func _test_seeds() -> void:
	RunState.start_new_run(4242)
	check("a fixed seed is kept", RunState.run_seed == 4242, "%d" % RunState.run_seed)
	var first := _day_seeds(5)
	RunState.start_new_run(4242)
	var second := _day_seeds(5)
	check("same run seed gives the same day seeds", first == second,
			"%s vs %s" % [first, second])
	var distinct := {}
	for value in first:
		distinct[value] = true
	check("day seeds differ between days", distinct.size() == first.size(), str(first))
	check("day seeds are never 0", not first.has(0), str(first))
	RunState.start_new_run(4243)
	var other := _day_seeds(5)
	check("another run seed gives other day seeds", other != first, str(other))
	# The same run seed and day, read twice, gives the same seed.
	RunState.day_index = 2
	check("day_seed repeats for the same day", RunState.day_seed() == RunState.day_seed())


## Today's seed for each of the first [param count] days of the current run.
func _day_seeds(count: int) -> Array[int]:
	var seeds: Array[int] = []
	for i in count:
		RunState.day_index = i
		seeds.append(RunState.day_seed())
	RunState.day_index = 0
	return seeds


func _test_reset() -> void:
	RunState.start_new_run(77)
	RunState.finish_day(RunState.make_record("Monday", 50, 3, 11, 0))
	RunState.stars.append(1)
	RunState.advance()
	RunState.reset()
	check("reset: no stars", RunState.stars.is_empty(), str(RunState.stars))
	check("reset: no run going", not RunState.running)
	check("reset: day 0", RunState.day_index == 0, "%d" % RunState.day_index)
	check("reset: total 0", RunState.run_total == 0, "%d" % RunState.run_total)
	check("reset: seed 0", RunState.run_seed == 0, "%d" % RunState.run_seed)
	check("reset: no records", RunState.records.is_empty(), "%d" % RunState.records.size())
