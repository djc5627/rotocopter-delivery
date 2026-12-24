extends GameTest
## The copter's parts on screen. On the board the CopterStrip lights the parts the run
## has, with no pop as the board loads. A part won lights and pops only once it lands on
## the copter, and a scrap one keeps its scrap picture until then. With no copter about it lights as it's won, and a new run clears it. It
## can't catch the mouse. (part_ticket_test checks it covers nothing.)
##
## Monday opens with what the run is about, "Build the copter by Friday!" over the four
## parts, silently, then counts 3, 2, 1 with the day's favourite. Tuesday only counts.

var parts: Array[CopterPart] = []


func run() -> void:
	parts = CopterBook.book().parts
	await _test_board()
	await _test_tuesday()
	await _test_no_copter()
	RunState.reset()


func _test_board() -> void:
	RunState.start_new_run(5)
	RunState.win_part(parts[0].id)
	RunState.earn_scrap(parts[3])
	var level := load_level()
	disable_pests()
	var strip := level.find_children("*", "CopterStrip", true, false).front() as CopterStrip
	var banner := level.find_children("*", "DayBanner", true, false).front() as DayBanner
	var day := level.find_children("*", "Day", true, false).front() as Day
	check("the board has the strip", strip != null)
	if strip == null:
		return
	var biggest := 0.0
	for i in 10:
		await wait_frames(1)
		biggest = maxf(biggest, strip.part_scale(parts[0].id))
	check("the parts the run has are lit, with no pop", strip.lit_parts() == [parts[0].id, parts[3].id] and biggest == 1.0,
			"%s, up to %.2f" % [strip.lit_parts(), biggest])
	check("each with its own picture, scrap or fine", strip.part_picture(parts[0].id) == ItemPicture.sticker_for(parts[0].model)
			and strip.part_picture(parts[3].id) == ItemPicture.sticker_for(parts[3].scrap_model))
	check("it can't catch the mouse", strip.find_children("*", "Control", true, false).all(
			func(each: Control) -> bool: return each.mouse_filter == Control.MOUSE_FILTER_IGNORE))

	check("Monday opens with what the run is about", banner.banner_text() == "Build the copter by Friday!"
			and banner.is_goal_showing() and banner.day_name_text() == "Monday" and banner.favourite_text() == "",
			"\"%s\"" % banner.banner_text())
	check("setup: that's longer than the count", day.countdown_time > Day.COUNT_FROM + 1.0)
	await until(func() -> bool: return day.countdown_left() < Day.COUNT_FROM + 0.1, day.countdown_time)
	check("silent until the count", Sfx.play_count(&"count_tick") == 0 and banner.is_goal_showing())
	await until(func() -> bool: return day.countdown_left() < Day.COUNT_FROM - 0.1, 1.0)
	check("then it counts, with the favourite", banner.banner_text() == str(Day.COUNT_FROM)
			and not banner.is_goal_showing() and banner.favourite_text() != ""
			and Sfx.play_count(&"count_tick") == 1,
			"\"%s\", %d ticks" % [banner.banner_text(), Sfx.play_count(&"count_tick")])
	await until(func() -> bool: return day.state == Day.State.RUNNING, 5.0)
	check("a tick for each number", Sfx.play_count(&"count_tick") == Day.COUNT_FROM,
			"%d" % Sfx.play_count(&"count_tick"))

	var copter := get_first_node_in_group(Copter.GROUP) as Copter
	RunState.win_part(parts[1].id)
	copter.fly_in(parts[1], Vector3(5, 0, 5))
	await wait_seconds((copter.fly_delay + copter.fly_time) * 0.8)
	check("not lit while it flies", RunState.part_level(parts[1].id) != RunState.PART_NONE
			and strip.lit_parts() == [parts[0].id, parts[3].id], str(strip.lit_parts()))
	await until(func() -> bool: return copter.has_part(parts[1].id), 3.0)
	biggest = await _biggest(strip, parts[1].id)
	check("lit as it lands", strip.lit_parts() == [parts[0].id, parts[1].id, parts[3].id], str(strip.lit_parts()))
	check("with a pop that settles", biggest > 1.2 and is_equal_approx(strip.part_scale(parts[1].id), 1.0),
			"up to %.2f" % biggest)

	RunState.win_part(parts[3].id)
	copter.fly_in(parts[3], Vector3(5, 0, 5))
	await wait_seconds((copter.fly_delay + copter.fly_time) * 0.8)
	check("a scrap one keeps its picture while the fine one flies",
			strip.part_picture(parts[3].id) == ItemPicture.sticker_for(parts[3].scrap_model))
	await until(func() -> bool: return copter.shown_level(parts[3].id) == RunState.PART_FINE, 3.0)
	biggest = await _biggest(strip, parts[3].id)
	check("then it's the fine one's, with a pop", biggest > 1.2
			and strip.part_picture(parts[3].id) == ItemPicture.sticker_for(parts[3].model), "up to %.2f" % biggest)
	level.free()


func _test_tuesday() -> void:
	RunState.start_new_run(5)
	RunState.day_index = 1
	var level := load_level()
	await wait_frames(3)
	var banner := level.find_children("*", "DayBanner", true, false).front() as DayBanner
	check("Tuesday only counts", banner.banner_text() == str(Day.COUNT_FROM) and not banner.is_goal_showing()
			and banner.day_name_text() == "Tuesday" and banner.favourite_text() != "", "\"%s\"" % banner.banner_text())
	level.free()


func _test_no_copter() -> void:
	RunState.start_new_run(5)
	var strip := CopterStrip.new()
	root.add_child(strip)
	await wait_frames(2)
	check("a new run: none lit", strip.lit_parts().is_empty())
	RunState.win_part(parts[2].id)
	var biggest := await _biggest(strip, parts[2].id)
	check("no copter: lit as it's won, with a pop", strip.lit_parts() == [parts[2].id] and biggest > 1.2,
			"%s, up to %.2f" % [strip.lit_parts(), biggest])
	RunState.start_new_run(6)
	await wait_frames(2)
	check("the next run starts with none", strip.lit_parts().is_empty())
	strip.free()


## The biggest the part [param id] gets over a pop.
func _biggest(strip: CopterStrip, id: StringName) -> float:
	var biggest := 0.0
	for i in ceili((strip.pop_time + 0.2) * FPS):
		await wait_frames(1)
		biggest = maxf(biggest, strip.part_scale(id))
	return biggest
