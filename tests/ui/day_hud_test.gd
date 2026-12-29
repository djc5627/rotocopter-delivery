extends GameTest
## The day's words and marks on screen. DayBanner shows the countdown ("3",
## "2", ...), "Go!" for the day's go_time, then nothing; when the day ends, until
## results_due, "Day done!", customers unserved or not, or "Not enough!" in another
## colour if it's lost. Hud with a day
## wired shows a round clock that's full in the countdown, empties by day_progress() and is
## red for its last low_time, and the count ("6 customers left" after a customer's head,
## RING_TEXT at 0 with no head, "All done!" once it's over), with no strike marks, no "Bell"
## label and no "Missed N"; without a day there's no clock and "Missed N" shows as before. On a
## day with a minimum it reads "0 / 3": served, and the minimum, then "2 left" once that's
## reached. Under the strip is a head for each customer who can still be lost, in the countdown
## too: one is crossed out and pops for each who goes, and the row goes once the minimum is met.
## With no minimum there's none. Rush hour's nine are clear of everything on the board. Too many
## gone: "Too many went home!". Before the count is a star for each of the day's side jobs, one on the first day and two
## after, which pops as it's won. Builds its own worlds: a floor, a row of Homes, a
## CustomerSpawner (auto_start off), a Deliveries, a Day, a DayBanner and two
## Huds (one with the day, one without).
##
## With a Run wired (a two-day plan made in code, added after the banner
## and scores so their _ready comes first), the banner shows the day's name
## above the count and "Go!" and hides it after, and the day-wired Hud
## shows its first three letters on the clock. The day's favourite item shows
## under the count with it: its sticker and "Lots of lamps today!". With no Run none of
## them shows.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const RESPAWN := 1.0
const FRIDAY := 4
## Not 1152x648 first: a headless window takes no notice of being set to the size it began with.
const SHAPES := [Vector2i(1152, 864), Vector2i(1404, 648), Vector2i(1152, 648)]

var items: Array[DeliveryItem] = [load("res://data/items/lamp.tres"), load("res://data/items/spore_jar.tres"),
		load("res://data/items/fishbowl.tres")]
var world: Node3D
var day: Day
var spawner: CustomerSpawner
var deliveries: Deliveries
var banner: DayBanner
## The Hud with the day wired.
var score: Hud
## A Hud with no day, wired to the same spawner and deliveries.
var plain_score: Hud
## The Run, in worlds built with one (else null).
var board_run: Run
## The side jobs, in the same worlds.
var side_jobs: SideJobs


func run() -> void:
	RunState.reset()
	await _test_countdown_and_clock()
	await _test_clock_empties()
	await _test_customers_left()
	await _test_given_up()
	await _test_count()
	await _test_lose_row()
	await _test_too_many_gone()
	await _test_stars()
	await _test_day_done()
	await _test_day_lost()
	await _test_run_day_name()
	await _test_run_second_day()
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	await _test_rush_hour_row()
	RunState.reset()


func _test_countdown_and_clock() -> void:
	await _build_world()
	await wait_frames(2)
	check("the banner reads 3 at the start", banner.banner_text() == "3", "\"%s\"" % banner.banner_text())
	check("the clock is full during the countdown", score.dial_left() == 1.0 and not score.is_low(),
			"%.3f" % score.dial_left())
	var total := spawner.day_customers()
	var wanted_left := "%d customers left" % total
	check("every customer is left during the countdown", score.customers_text() == wanted_left,
			"\"%s\", wanted \"%s\"" % [score.customers_text(), wanted_left])
	var strike_nodes := score.find_children("*trike*", "", true, false)
	check("no strike marks", strike_nodes.is_empty(), "%s" % [strike_nodes])
	var bell_labels := score.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.name == "Bell" or label.text.contains("Bell"))
	check("no Bell label by the clock", bell_labels.is_empty(), "%s" % [bell_labels])
	check("a customer's head before the count", score.has_head())
	check("no clock or customers left without a day", plain_score.dial_left() == -1.0
			and plain_score.customers_text() == "" and not plain_score.has_head(), plain_score.customers_text())
	_check_no_day_shown("no run, counting down")

	await wait_seconds(1.0)
	check("the banner reads 2 after one second", banner.banner_text() == "2", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.countdown_time - 1.0 - 0.1)
	check("the banner reads 1 just before the end", banner.banner_text() == "1", "\"%s\"" % banner.banner_text())
	await wait_seconds(0.15)
	check("the day has started", day.state == Day.State.RUNNING, "state %d" % day.state)
	check("the banner reads Go! right after the countdown", banner.banner_text() == "Go!",
			"\"%s\"" % banner.banner_text())
	_check_no_day_shown("no run, Go!")
	await wait_seconds(day.go_time + 0.1)
	check("the banner hides after go_time", banner.banner_text() == "", "\"%s\"" % banner.banner_text())

	# The clock follows the day's (day_progress()), not serves.
	var customers := _wanting()
	check("customers are waiting", customers.size() >= 2, "%d waiting" % customers.size())
	if customers.size() < 2:
		return
	var left_before := day.customers_left()
	_serve(customers[0])
	await wait_frames(2)
	check("the clock empties by the day's progress", score.dial_left() < 1.0
			and absf(1.0 - score.dial_left() - day.day_progress()) <= 2.0 / FPS / day.day_length,
			"%.6f, day_progress %.6f (%d customers)" % [score.dial_left(), day.day_progress(), total])
	wanted_left = "%d customers left" % (left_before - 1)
	check("serving one counts the customers left down", day.customers_left() == left_before - 1
			and score.customers_text() == wanted_left,
			"\"%s\", wanted \"%s\"" % [score.customers_text(), wanted_left])
	spawner.lose_customer(_home_of(customers[1]))
	await wait_frames(2)
	check("no Missed with a day", score.missed_text() == "", "\"%s\"" % score.missed_text())
	check("Missed 1 still shows without a day", plain_score.missed_text() == "Missed 1",
			"\"%s\"" % plain_score.missed_text())
	check("the banner stays hidden while the day runs", banner.banner_text() == "", "\"%s\"" % banner.banner_text())

	# The clock runs out with customers unserved: the same words and colour.
	day.day_length = day.day_length - day.time_left() + 0.1
	await until(func() -> bool: return day.state == Day.State.OVER, 1.0)
	check("the clock ran out with customers unserved", day.time_left() == 0.0 and day.customers_left() > 0,
			"%.2f s and %d customers left" % [day.time_left(), day.customers_left()])
	await wait_frames(2)
	check("customers unserved: Day done!", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	var word_color := (banner.get_node("Banner") as Label).get_theme_color("font_color")
	check("customers unserved: in the done colour", word_color == banner.done_color, "%s" % word_color)
	await wait_seconds(day.results_delay + 0.2)
	check("the banner hides at results_due", banner.banner_text() == "", "\"%s\"" % banner.banner_text())


func _test_day_done() -> void:
	await _build_world()
	day.start_now()
	await wait_frames(2)
	check("start_now: the banner reads Go!", banner.banner_text() == "Go!", "\"%s\"" % banner.banner_text())
	day.end_day()
	await wait_frames(2)
	check("the day's end: Day done!", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.go_time + 0.1)
	check("Day done! stays up until results_due", day.results_delay <= day.go_time + 0.1
			or banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())


func _test_day_lost() -> void:
	await _build_world()
	day.min_served = 2
	day.start_now()
	await wait_frames(2)
	day.served = 1
	day.end_day()
	await wait_frames(2)
	check("a lost day: Not enough!", banner.banner_text() == "Not enough!", "\"%s\"" % banner.banner_text())
	var color := (banner.get_node("Banner") as Label).get_theme_color("font_color")
	check("a lost day: in its own colour", color == banner.lost_color and color != banner.done_color, str(color))
	await wait_seconds(day.results_delay + 0.2)
	check("a lost day: it hides at results_due", banner.banner_text() == "", "\"%s\"" % banner.banner_text())


## With a Run on day 0: the name shows above the count and "Go!", hides
## once the day runs and at the end; the HUD's clock shows it
## all day.
func _test_run_day_name() -> void:
	RunState.reset()
	await _build_world(true)
	board_run.spawner = spawner
	spawner.items = items
	await wait_frames(2)
	var favourite := DayDemand.favourite(0)
	check("counting down: the day's favourite, by name", favourite != null
			and banner.favourite_text() == "Lots of %s today!" % favourite.plural()
			and banner.favourite_picture() == ItemPicture.sticker_for(favourite.model),
			"\"%s\"" % banner.favourite_text())
	var named: Array[DeliveryItem] = items + ([load("res://data/items/firewood.tres")] as Array[DeliveryItem])
	check("more than one, in words", named.map(func(item: DeliveryItem) -> String: return item.plural())
			== ["lamps", "spore jars", "fishbowls", "firewood"])
	var count_rect := (banner.get_node("Banner") as Label).get_global_rect()
	var name_rect := (banner.get_node("DayName") as Label).get_global_rect()
	var row_rect := (banner.get_node("Favourite") as Control).get_global_rect()
	check("the name ends above the count's middle, the favourite starts under it",
			name_rect.end.y < count_rect.get_center().y and row_rect.position.y > count_rect.get_center().y,
			"name to %.0f, count at %.0f, favourite from %.0f"
			% [name_rect.end.y, count_rect.get_center().y, row_rect.position.y])
	var day_name := board_run.day_name()
	check("the run is on its first day", day_name == "Firstday", "\"%s\"" % day_name)
	check("counting down: the banner reads 3", banner.banner_text() == "3", "\"%s\"" % banner.banner_text())
	check("counting down: the day's name shows above the count", banner.day_name_text() == day_name,
			"\"%s\"" % banner.day_name_text())
	check("the clock reads the day's first three letters, with no number", score.day_text() == "Fir",
			"\"%s\"" % score.day_text())
	var dial := score.dial_rect()
	var strip := score.strip_rect()
	check("the clock is in the middle of the screen, and of the strip",
			dial.size.x > 0.0 and absf(dial.get_center().x - root.get_visible_rect().get_center().x) < 1.0
			and dial.get_center().distance_to(strip.get_center()) < 1.0, "%s, strip %s" % [dial, strip])
	_check_strip("the first day")
	check("no day without a clock", plain_score.day_text() == "", "\"%s\"" % plain_score.day_text())

	day.start_now()
	await wait_frames(2)
	check("Go!: the banner reads Go!", banner.banner_text() == "Go!", "\"%s\"" % banner.banner_text())
	check("Go!: the day's name still shows", banner.day_name_text() == day_name,
			"\"%s\"" % banner.day_name_text())
	await wait_seconds(day.go_time + 0.1)
	check("running: the day's name hides after Go!", banner.day_name_text() == "",
			"\"%s\"" % banner.day_name_text())
	check("running: so does the favourite", banner.favourite_text() == "" and banner.favourite_picture() == null)
	check("running: the HUD still shows the day", score.day_text() == "Fir", "\"%s\"" % score.day_text())
	day.end_day()
	await wait_frames(2)
	check("the day's end: Day done! shows", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	check("the day's end: no day's name", banner.day_name_text() == "", "\"%s\"" % banner.day_name_text())


## A run on its second day: the clock reads "Sec".
func _test_run_second_day() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	await _build_world(true)
	await wait_frames(2)
	check("day 2: the day's name shows", banner.day_name_text() == "Secondday",
			"\"%s\"" % banner.day_name_text())
	check("day 2: the clock reads Sec", score.day_text() == "Sec",
			"\"%s\"" % score.day_text())


## The clock is half empty at half time, and red for its last low_time, but not before.
func _test_clock_empties() -> void:
	await _build_world()
	day.day_length = 100.0
	day.start_now()
	day._elapsed = 50.0
	await wait_frames(2)
	check("half time: the clock is half full", absf(score.dial_left() - 0.5) < 0.002 and not score.is_low(),
			"%.4f" % score.dial_left())
	day._elapsed = 100.0 - score.low_time - 1.0
	await wait_frames(2)
	check("a second before low_time it isn't red", not score.is_low(), "%.2f s left" % day.time_left())
	day._elapsed = 100.0 - score.low_time
	await wait_frames(2)
	check("at low_time it's red, and still shows what's left", score.is_low() and score.low_time == 30.0
			and score.dial_left() > 0.29, "%.2f s left" % day.time_left())
	day.end_day()
	await wait_frames(2)
	check("the day over: it's empty", score.dial_left() == 0.0, "%.3f" % score.dial_left())


## One wave of 3: "3 customers left", then 2, 1 ("1 customer left"), and
## that it's time for the bell once the last is served, until the day is over: "All done!".
func _test_customers_left() -> void:
	await _build_world(false, PackedInt32Array([3]))
	day.start_now()
	await wait_frames(3)
	var customers := _wanting()
	check("one wave of 3 is out", customers.size() == 3, "%d waiting" % customers.size())
	check("3 customers left", score.customers_text() == "3 customers left" and score.has_head(), "\"%s\"" % score.customers_text())
	if customers.size() != 3:
		return
	_serve(customers[0])
	await wait_frames(2)
	check("serving one of 3: 2 customers left", score.customers_text() == "2 customers left",
			"\"%s\"" % score.customers_text())
	_serve(customers[1])
	await wait_frames(2)
	check("serving two of 3: 1 customer left", score.customers_text() == "1 customer left",
			"\"%s\"" % score.customers_text())
	_serve(customers[2])
	await wait_frames(2)
	check("serving all 3: ring the bell", score.customers_text() == "Ring the bell!" and not score.has_head()
			and day.customers_left() == 0, "\"%s\", %d left" % [score.customers_text(), day.customers_left()])
	day.end_day()
	await wait_frames(2)
	check("and once the day is over: All done!", score.customers_text() == "All done!",
			"\"%s\"" % score.customers_text())


## The only customer gives up unserved: the bell too.
func _test_given_up() -> void:
	await _build_world(false, PackedInt32Array([1]))
	day.start_now()
	await wait_frames(3)
	check("given up: 1 customer left while they wait", score.customers_text() == "1 customer left",
			"\"%s\"" % score.customers_text())
	spawner.lose_customer(_home_of(_wanting()[0]))
	await wait_frames(2)
	check("given up unserved: ring the bell", score.customers_text() == Hud.RING_TEXT and day.served == 0,
			"\"%s\", %d served" % [score.customers_text(), day.served])


## 6 customers, 2 needed.
func _test_count() -> void:
	await _build_world()
	check("no side jobs: no stars", score.stars_shown() == -1, "%d" % score.stars_shown())
	day.min_served = 2
	day.start_now()
	await wait_frames(3)
	check("nobody served: 0 / 2", score.customers_text() == "0 / 2", "\"%s\"" % score.customers_text())
	_serve(_wanting()[0])
	await wait_frames(2)
	check("one short of the minimum: 1 / 2", score.customers_text() == "1 / 2", "\"%s\"" % score.customers_text())
	_serve(_wanting()[0])
	await wait_frames(2)
	check("at the minimum: how many are left", day.passed() and score.customers_text() == "4 left",
			"\"%s\"" % score.customers_text())
	_serve(_wanting()[0])
	await wait_frames(2)
	check("above it: one fewer", score.customers_text() == "3 left", "\"%s\"" % score.customers_text())

	# One wave of 2, one needed, one of them lost: nobody's left.
	await _build_world(false, PackedInt32Array([2]))
	day.min_served = 1
	day.start_now()
	await wait_frames(3)
	check("two waiting: 0 / 1", score.customers_text() == "0 / 1", "\"%s\"" % score.customers_text())
	spawner.lose_customer(_home_of(_wanting()[0]))
	_serve(_wanting()[0])
	await wait_frames(3)
	check("nobody left to serve: ring the bell", day.customers_left() == 0 and score.customers_text() == Hud.RING_TEXT,
			"\"%s\"" % score.customers_text())


## 6 customers, 3 needed: 3 can be lost.
func _test_lose_row() -> void:
	await _build_world()
	check("no minimum: no heads under the strip", score.lose_heads() == 0 and day.can_lose() == 6,
			"%d" % score.lose_heads())
	day.min_served = 3
	await wait_frames(2)
	check("counting down: a head for each who can be lost, none crossed out", day.state == Day.State.COUNTDOWN
			and score.lose_heads() == 3 and score.gone_heads() == 0,
			"%d, %d crossed out" % [score.lose_heads(), score.gone_heads()])
	check("none without a day", plain_score.lose_heads() == 0)
	day.start_now()
	await wait_frames(3)
	spawner.lose_customer(_home_of(_wanting()[0]))
	await wait_frames(3)
	check("one gone: the last head is crossed out, and pops", score.lose_heads() == 3 and score.gone_heads() == 1
			and score.lose_head_scale(2) > 1.05 and score.lose_head_scale(1) == 1.0,
			"%d crossed out, %.2f" % [score.gone_heads(), score.lose_head_scale(2)])
	await wait_seconds(score.gone_pop_time + 0.1)
	check("and settles", is_equal_approx(score.lose_head_scale(2), 1.0), "%.2f" % score.lose_head_scale(2))
	spawner.lose_customer(_home_of(_wanting()[0]))
	await wait_frames(3)
	check("two gone: the next one too, and only that pops", score.gone_heads() == 2
			and score.lose_head_scale(1) > 1.05 and is_equal_approx(score.lose_head_scale(2), 1.0),
			"%d crossed out" % score.gone_heads())
	_serve(_wanting()[0])
	day.served = 2
	await wait_frames(2)
	check("one short of the minimum: the row's still there", score.lose_heads() == 3 and score.gone_heads() == 2)
	day.served = 3
	await wait_frames(2)
	check("the minimum met: it's gone", day.passed() and score.lose_heads() == 0
			and score.lose_row_rect() == Rect2(), "%d" % score.lose_heads())


## 3 customers, 2 needed: the second to go loses the day.
func _test_too_many_gone() -> void:
	await _build_world(false, PackedInt32Array([3]))
	day.min_served = 2
	day.start_now()
	await wait_frames(3)
	spawner.lose_customer(_home_of(_wanting()[0]))
	await wait_frames(2)
	check("as many gone as can be: no words for the end", not banner.banner_text().begins_with("Too many"),
			"\"%s\"" % banner.banner_text())
	spawner.lose_customer(_home_of(_wanting()[0]))
	await wait_frames(2)
	check("one more: Too many went home!", banner.banner_text() == "Too many went home!",
			"\"%s\"" % banner.banner_text())
	var label := banner.get_node("Banner") as Label
	check("in the lost colour", label.get_theme_color("font_color") == banner.lost_color)
	var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size("font_size")).x + banner.outline_size
	check("it fits across the screen", wide < root.get_visible_rect().size.x,
			"%.0f of %.0f" % [wide, root.get_visible_rect().size.x])
	check("every head is crossed out", score.lose_heads() == 1 and score.gone_heads() == 1,
			"%d of %d" % [score.gone_heads(), score.lose_heads()])
	await wait_seconds(day.results_delay + 0.2)
	check("it hides at results_due", banner.banner_text() == "", "\"%s\"" % banner.banner_text())


## Friday's rush hour on the board, with every ticket slot filled by a recipe: the row's
## nine heads are on screen and clear of the rest, while counting down.
func _test_rush_hour_row() -> void:
	RunState.start_new_run(SEED)
	RunState.cards.assign([&"beetle_rocks", &"three_part", &"surprise", &"rush_hour"])
	RunState.day_index = FRIDAY
	var level := load_level()
	disable_pests()
	await wait_frames(3)
	var board_day := level.get_node(^"Day") as Day
	var hud := level.get_node(^"Hud") as Hud
	var row := level.get_node(^"OrderTickets") as OrderTickets
	# Long enough to look at every screen before anybody comes out.
	board_day.countdown_time = 60.0
	# Only the next wave's size changes, not the day's: the second gives what it takes.
	var tank := load("res://data/items/glowing_tank.tres") as DeliveryItem
	var sizes := board_day.spawner.wave_sizes
	sizes[1] -= row.max_tickets - sizes[0]
	sizes[0] = row.max_tickets
	board_day.spawner.wave_sizes = sizes
	await wait_frames(3)
	board_day.spawner._upcoming.fill(tank)
	hud.deliveries.score = 9999
	hud.deliveries.score_changed.emit(9999)
	await wait_frames(3)
	check("rush hour: nine heads, counting down", hud.lose_heads() == 9 and board_day.can_lose() == 9
			and board_day.state == Day.State.COUNTDOWN, "%d heads, %d can go" % [hud.lose_heads(), board_day.can_lose()])
	check("setup: every ticket slot is filled, with a recipe", row.next_tickets().size() == row.max_tickets
			and row.next_tickets().all(func(ticket: Control) -> bool: return not row.ticket_ingredients(ticket).is_empty()),
			"%d" % row.next_tickets().size())
	var camera := root.get_camera_3d()
	var size_before := root.size
	for shape: Vector2i in SHAPES:
		root.size = shape
		# The camera eases to its new place.
		await wait_seconds(2.0)
		var heads := hud.lose_row_rect()
		var screen := root.get_visible_rect()
		check("%s: setup: the screen is that shape" % shape, screen.size == Vector2(shape), str(screen))
		check("%s: the row is on screen" % shape, heads.has_area() and screen.encloses(heads), "%s in %s" % [heads, screen])
		var under := heads.position.y - hud.strip_rect().end.y
		check("%s: just under the strip, right of the clock" % shape, under >= 0.0 and under < 10.0
				and heads.position.x > hud.dial_rect().end.x, "%s, strip %s" % [heads, hud.strip_rect()])
		for ticket in row.next_tickets():
			check("%s: clear of the tickets" % shape, not heads.intersects(row.ticket_rect(ticket)),
					"%s, ticket %s" % [heads, row.ticket_rect(ticket)])
		for bin_sign: BinSign in level.find_children("*", "BinSign", true, false):
			var place := Rect2()
			for mesh: MeshInstance3D in bin_sign.find_children("*", "MeshInstance3D", true, false):
				if mesh.is_visible_in_tree() and mesh.mesh:
					for i in 8:
						var point := camera.unproject_position(mesh.global_transform * mesh.get_aabb().get_endpoint(i))
						place = place.expand(point) if place != Rect2() else Rect2(point, Vector2.ZERO)
			check("%s: clear of %s's sign" % [shape, bin_sign.get_parent().name], place.has_area()
					and not heads.intersects(place), "%s, sign %s" % [heads, place])
	root.size = size_before
	level.free()


## A run's first day, whose one star is won, and its second, with two.
func _test_stars() -> void:
	for index: int in [0, 1]:
		RunState.reset()
		RunState.start_new_run(SEED)
		RunState.day_index = index
		await _build_world(true)
		await wait_frames(2)
		var label := "day %d" % (index + 1)
		check("%s: %d star(s), none lit" % [label, index + 1], score.stars_in_all() == index + 1
				and score.stars_shown() == 0, "%d of %d" % [score.stars_shown(), score.stars_in_all()])
		check("%s: no stars without a day" % label, plain_score.stars_shown() == -1)
		day.start_now()
		var row := score.find_children("*", "StarRow", true, false).front() as StarRow
		side_jobs.win(side_jobs.jobs()[0], Vector3.ZERO)
		await wait_frames(4)
		check("%s: a job won lights one, which pops" % label, score.stars_shown() == 1 and row.star_scale(0) > 1.05
				and (index == 0 or row.star_scale(1) == 1.0), "%d, %.2f" % [score.stars_shown(), row.star_scale(0)])
		await wait_seconds(row.pop_time + 0.1)
		check("%s: and settles" % label, is_equal_approx(row.star_scale(0), 1.0), "%.2f" % row.star_scale(0))
		_check_strip(label)
		deliveries.score = 9999
		deliveries.score_changed.emit(9999)
		await wait_frames(2)
		_check_strip("%s, $9999" % label)
	RunState.reset()


## The money is on the strip left of the clock, and the stars and count right of it.
func _check_strip(label: String) -> void:
	var strip := score.strip_rect()
	var dial := score.dial_rect()
	var money := score.score_label_rect()
	var count := score.customers_rect()
	check("%s: the money is on the strip, left of the clock" % label, money.size.x > 0.0
			and money.position.x > strip.position.x and money.end.x < dial.position.x, "%s, %s, %s" % [money, dial, strip])
	check("%s: the count is on the strip, right of the clock" % label, count.size.x > 0.0
			and count.position.x > dial.end.x and count.end.x < strip.end.x, "%s, %s, %s" % [count, dial, strip])


## Neither the banner nor either score shows a day (no Run).
func _check_no_day_shown(label: String) -> void:
	check("%s: no favourite on the banner" % label, banner.favourite_text() == "")
	check("%s: no day's name on the banner" % label, banner.day_name_text() == "",
			"\"%s\"" % banner.day_name_text())
	check("%s: no day on the HUD" % label, score.day_text() == "" and plain_score.day_text() == "",
			"\"%s\" / \"%s\"" % [score.day_text(), plain_score.day_text()])


func _make_plan() -> RunPlan:
	var result := RunPlan.new()
	result.days.append(_make_day("Firstday"))
	result.days.append(_make_day("Secondday"))
	return result


func _make_day(day_name: String) -> DayPlan:
	var result := DayPlan.new()
	result.day_name = day_name
	result.wave_times = PackedFloat32Array([0.0, 60.0])
	result.wave_sizes = PackedInt32Array([3, 3])
	return result


## Serves [param customer] by mailbox and reports it through Deliveries,
## as an elf's posting would.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries.delivered.emit("mailbox", home, customer.global_position)


func _home_of(customer: Character) -> Home:
	for node in world.get_children():
		var home := node as Home
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner of 6 customers (two waves of 3, or one wave per entry of
## [param sizes], 60 s apart), deliveries, the day, the banner and the two
## score displays; [param with_run] adds a Run last, wired to the banner and
## the day-wired score.
func _build_world(with_run := false, sizes := PackedInt32Array([3, 3])) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	board_run = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in HOME_COUNT:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.respawn_delay = RESPAWN
	var times := PackedFloat32Array()
	for i in sizes.size():
		times.append(i * 60.0)
	spawner.wave_times = times
	spawner.wave_sizes = sizes
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	banner = DayBanner.new()
	banner.day = day
	world.add_child(banner)
	score = Hud.new()
	score.deliveries = deliveries
	score.spawner = spawner
	score.day = day
	world.add_child(score)
	plain_score = Hud.new()
	plain_score.deliveries = deliveries
	plain_score.spawner = spawner
	world.add_child(plain_score)
	if with_run:
		side_jobs = SideJobs.new()
		side_jobs.day = day
		world.add_child(side_jobs)
		board_run = Run.new()
		board_run.plan = _make_plan()
		board_run.day = day
		board_run.deliveries = deliveries
		board_run.new_run_seed = SEED
		banner.run = board_run
		score.run = board_run
		plain_score.run = board_run
		world.add_child(board_run)


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
