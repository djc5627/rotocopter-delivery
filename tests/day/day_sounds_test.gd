extends GameTest
## The day's sounds (Sfx): a tick for each number the countdown shows, the first
## one too, then "go" once. A passed day plays only day_won and one out of time
## only day_lost, once each. A Day alone, with nothing wired to it.

var day: Day


func run() -> void:
	await wait_frames(2)
	await _countdown()
	await _ends(false, &"day_won", &"day_lost")
	await _ends(true, &"day_lost", &"day_won")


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


## Ends a running day and checks it plays [param plays] once, not [param other].
func _ends(out_of_time: bool, plays: StringName, other: StringName) -> void:
	_new_day()
	day.start_now()
	await wait_frames(5)
	check("%s: silent while the day runs" % plays, Sfx.play_count(plays) == 0)
	day.end_day(out_of_time)
	# Past the gap, so a second play would count.
	await wait_seconds(0.2)
	day.end_day(out_of_time)
	await wait_seconds(0.2)
	check("out of time %s: only %s, once" % [out_of_time, plays], Sfx.play_count(plays) == 1
			and Sfx.play_count(other) == 0, "%d, and %d %s" % [Sfx.play_count(plays), Sfx.play_count(other), other])


func _new_day() -> void:
	if is_instance_valid(day):
		day.free()
	Sfx.reset()
	day = Day.new()
	root.add_child(day)
