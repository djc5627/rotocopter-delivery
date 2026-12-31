extends GameTest
## The copter's parts on screen. On the board the CopterStrip shows the run's four
## parts, all scrap to start with. One won changes only once it's on the copter, there the
## next time the game is paused. With no copter about it changes as it's won, and a new run
## makes them all scrap again. A good one has its title under it, its version's if it has
## one, and scrap has nothing. It can't catch the mouse, and only shows while paused.
##
## Monday opens with what the run is about, "Fix up the copter by Friday!" over the four
## parts, silently, then counts 3, 2, 1 with the day's favourite. Tuesday only counts.

var parts: Array[CopterPart] = []
var ids: Array[StringName] = []


func run() -> void:
	parts = CopterBook.book().parts
	for part in parts:
		ids.append(part.id)
	await _test_board()
	await _test_tuesday()
	await _test_no_copter()
	RunState.reset()


func _test_board() -> void:
	RunState.start_new_run(5)
	RunState.win_part(parts[0].id)
	var level := load_level()
	disable_pests()
	var strip := level.find_children("*", "CopterStrip", true, false).front() as CopterStrip
	var banner := level.find_children("*", "DayBanner", true, false).front() as DayBanner
	var day := level.find_children("*", "Day", true, false).front() as Day
	check("the board has the strip", strip != null)
	if strip == null:
		return
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	await wait_frames(3)
	check("all four are lit", strip.lit_parts() == ids and not strip.visible, str(strip.lit_parts()))
	check("each with its own picture, scrap or fine", strip.part_picture(parts[0].id) == ItemPicture.sticker_for(parts[0].model)
			and strip.part_picture(parts[3].id) == ItemPicture.sticker_for(parts[3].scrap_model))
	check("a good part with no version has its own name", strip.part_title(parts[0].id) == parts[0].display_name,
			strip.part_title(parts[0].id))
	check("scrap has nothing under it", ids.slice(1).all(
			func(id: StringName) -> bool: return strip.part_title(id) == ""))
	check("it can't catch the mouse", strip.find_children("*", "Control", true, false).all(
			func(each: Control) -> bool: return each.mouse_filter == Control.MOUSE_FILTER_IGNORE))

	check("Monday opens with what the run is about", banner.banner_text() == "Fix up the copter by Friday!"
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
	var engine := parts[1]
	var version := engine.versions[0]
	RunState.win_part(engine.id, version.id)
	await wait_frames(2)
	menu.set_paused(true)
	check("won, not on the copter yet: still scrap", strip.visible
			and strip.part_picture(engine.id) == ItemPicture.sticker_for(engine.scrap_model)
			and strip.part_title(engine.id) == "", strip.part_title(engine.id))
	menu.set_paused(false)
	copter.slam_on(engine, version)
	await wait_frames(2)
	menu.set_paused(true)
	check("on the copter: its version's picture, when next paused", strip.visible
			and strip.part_picture(engine.id) == ItemPicture.sticker_for(version.model))
	check("and its title", strip.part_title(engine.id) == version.title, strip.part_title(engine.id))
	menu.set_paused(false)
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
	var horn := parts[3]
	check("a new run: all scrap", strip.lit_parts() == ids
			and strip.part_picture(horn.id) == ItemPicture.sticker_for(horn.scrap_model))
	RunState.win_part(horn.id)
	await wait_frames(2)
	check("no copter: good as it's won", strip.part_picture(horn.id) == ItemPicture.sticker_for(horn.model))
	await _check_long_titles(strip)
	RunState.start_new_run(6)
	await wait_frames(2)
	check("the next run starts with scrap", strip.part_picture(horn.id) == ItemPicture.sticker_for(horn.scrap_model)
			and strip.part_title(horn.id) == "")
	strip.free()


## All four good, with titles as long as any: they stay on the card, and the card on the
## screen, clear of the menu's rows.
func _check_long_titles(strip: CopterStrip) -> void:
	var long := PartVersion.new()
	long.id = &"long"
	long.title = "Everything's ready"
	var had: Array = parts.map(func(part: CopterPart) -> Array: return part.versions)
	for part in parts:
		part.versions = [long]
	# The horn is already good: its title is read as it changes.
	RunState.start_new_run(7)
	await wait_frames(2)
	for part in parts:
		RunState.win_part(part.id, long.id)
	strip.visible = true
	await wait_frames(4)
	var card := strip.strip_rect()
	for label: Label in strip.find_children("Title", "Label", true, false):
		var place := label.get_global_rect()
		check("%s's long title is on the card" % label.get_parent().name, label.text == long.title and label.visible
				and place.size.y > 0.0 and card.encloses(place), "%s in %s" % [place, card])
	var screen := root.get_visible_rect().size
	var rows := PauseMenu.new()
	check("four long titles: the card is on the screen, clear of the menu's rows", card.position.x >= 0.0
			and card.position.y >= 0.0 and card.end.x <= (screen.x - rows.row_size.x) * 0.5
			and card.end.y <= screen.y * 0.5, "%s of %s" % [card, screen])
	rows.free()
	strip.visible = false
	for i in parts.size():
		parts[i].versions = had[i]
