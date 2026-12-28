extends GameTest
## The day's sounds (Sfx): a tick for each number the countdown shows, the first
## one too, then "go" once. A passed day ends with day_won, once, and never
## day_lost: one ended by hand, and one whose clock runs out with a customer
## still to come. A lost one is the other way round. A Day alone, with a CustomerSpawner
## only for the ones whose clock runs out.

var day: Day


func run() -> void:
	await wait_frames(2)
	await _countdown()
	await _ends_by_hand()
	await _ends_unserved(0)
	await _ends_unserved(1)


func _countdown() -> void:
	_new_day()
	var numbers := ceili(day.countdown_time)
	for i in numbers:
		var number := numbers - i
		await until(func() -> bool: return day.countdown_left() < number - 0.5, 2.0)
		check("half way through \"%d\": %d ticked, no go yet" % [number, i + 1],
				Sfx.play_count(&"count_tick") == i + 1 and Sfx.play_count(&"go") == 0,
				"%d ticks, %d go" % [Sfx.play_count(&"count_tick"), Sfx.play_count(&"go")])
	await until(func() -> bool: return day.state == Day.State.RUNNING, 2.0)
	await wait_seconds(0.5)
	check("then one go and no more ticks", Sfx.play_count(&"go") == 1
			and Sfx.play_count(&"count_tick") == numbers,
			"%d go, %d ticks" % [Sfx.play_count(&"go"), Sfx.play_count(&"count_tick")])


## Ends a running day by hand, twice: day_won plays once.
func _ends_by_hand() -> void:
	_new_day()
	day.start_now()
	await wait_frames(5)
	check("silent while the day runs", Sfx.play_count(&"day_won") == 0)
	day.end_day()
	# Past the gap, so a second play would count.
	await wait_seconds(0.2)
	day.end_day()
	await wait_seconds(0.2)
	_check_sound("ended by hand", true)


## The clock runs out with the only customer unserved: the same sound, unless
## [param minimum] needs them.
func _ends_unserved(minimum: int) -> void:
	_new_day()
	day.min_served = minimum
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([60.0])
	spawner.wave_sizes = PackedInt32Array([1])
	day.add_child(spawner)
	day.spawner = spawner
	day.day_length = 1.0
	day.start_now()
	await until(func() -> bool: return day.state == Day.State.OVER, day.day_length + 0.5)
	check("the clock ran out with one unserved", day.state == Day.State.OVER and day.time_left() == 0.0
			and day.customers_left() == 1, "state %d, %d left" % [day.state, day.customers_left()])
	await wait_seconds(0.2)
	_check_sound("one unserved, %d needed" % minimum, minimum == 0)


func _check_sound(label: String, won: bool) -> void:
	check("%s: only %s, once" % [label, "day_won" if won else "day_lost"],
			Sfx.play_count(&"day_won") == (1 if won else 0)
			and Sfx.play_count(&"day_lost") == (0 if won else 1),
			"%d won, %d lost" % [Sfx.play_count(&"day_won"), Sfx.play_count(&"day_lost")])


func _new_day() -> void:
	if is_instance_valid(day):
		day.free()
	Sfx.reset()
	day = Day.new()
	root.add_child(day)
