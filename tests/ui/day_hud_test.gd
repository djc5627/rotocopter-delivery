extends GameTest
## The day's words and marks on screen. DayBanner shows the countdown ("3",
## "2", ...), "Go!" for the day's go_time, then nothing; when the day ends, until
## results_due, "Day done!", customers unserved or not, or "Not enough!" in another
## colour if it's lost. Hud with a day
## wired shows a clock bar whose fill is day_progress(), the time left on it
## ("m:ss", rounded up: "5:00" in the countdown), and the customers left
## centred under it ("6 customers left", RING_TEXT at 0, "All done!" once it's over), with no strike
## marks, no "Bell" label and no "Missed N"; without a day there's no bar
## and "Missed N" shows as before. On a day with a minimum it reads "0 / 3" under the bar:
## served, and the minimum, then "2 left" once that's reached. Beside it is a star for each of
## the day's side jobs, one on the first day and two after, which pops as it's won. Builds its own worlds: a floor, a row of Homes, a
## CustomerSpawner (auto_start off), a Deliveries, a Day, a DayBanner and two
## Huds (one with the day, one without).
##
## With a Run wired (a two-day plan made in code, added after the banner
## and scores so their _ready comes first), the banner shows the day's name
## above the count and "Go!" and hides it after, and the day-wired Hud
## shows "<name> · <n>/<count>" left of the day bar. The day's favourite item shows
## under the count with it: its sticker and "Lots of lamps today!". With no Run none of
## them shows.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const RESPAWN := 1.0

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
	_test_clock_text()
	await _test_countdown_and_clock()
	await _test_clock_counts_down()
	await _test_customers_left()
	await _test_given_up()
	await _test_count()
	await _test_stars()
	await _test_day_done()
	await _test_day_lost()
	await _test_run_day_name()
	await _test_run_second_day()
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()


## Hud.clock_text: "m:ss", rounded up to the whole second.
func _test_clock_text() -> void:
	check("222 s reads 3:42", Hud.clock_text(222.0) == "3:42", "\"%s\"" % Hud.clock_text(222.0))
	check("59.5 s reads 1:00 (rounded up)", Hud.clock_text(59.5) == "1:00", "\"%s\"" % Hud.clock_text(59.5))
	check("300 s reads 5:00", Hud.clock_text(300.0) == "5:00", "\"%s\"" % Hud.clock_text(300.0))
	check("0 s reads 0:00", Hud.clock_text(0.0) == "0:00", "\"%s\"" % Hud.clock_text(0.0))


func _test_countdown_and_clock() -> void:
	await _build_world()
	await wait_frames(2)
	check("the banner reads 3 at the start", banner.banner_text() == "3", "\"%s\"" % banner.banner_text())
	var full := _clock(day.day_length)
	check("the bar reads the full day during the countdown", score.time_text() == full,
			"\"%s\", wanted \"%s\" (day_length %.1f)" % [score.time_text(), full, day.day_length])
	var total := spawner.day_customers()
	var wanted_left := "%d customers left" % total
	check("every customer is left during the countdown", score.customers_text() == wanted_left,
			"\"%s\", wanted \"%s\"" % [score.customers_text(), wanted_left])
	var strike_nodes := score.find_children("*trike*", "", true, false)
	check("no strike marks", strike_nodes.is_empty(), "%s" % [strike_nodes])
	var bell_labels := score.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.name == "Bell" or label.text.contains("Bell"))
	check("no Bell label by the bar", bell_labels.is_empty(), "%s" % [bell_labels])
	check("the bar is empty during the countdown", score.bar_fill() == 0.0, "%.3f" % score.bar_fill())
	check("no bar without a day", plain_score.bar_fill() == -1.0, "%.3f" % plain_score.bar_fill())
	check("no clock or customers left without a day",
			plain_score.time_text() == "" and plain_score.customers_text() == "",
			"\"%s\" / \"%s\"" % [plain_score.time_text(), plain_score.customers_text()])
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

	# The bar follows the day's clock (day_progress()), not serves.
	var customers := _wanting()
	check("customers are waiting", customers.size() >= 2, "%d waiting" % customers.size())
	if customers.size() < 2:
		return
	var left_before := day.customers_left()
	_serve(customers[0])
	await wait_frames(2)
	check("the bar's fill is the day's progress", score.bar_fill() > 0.0
			and absf(score.bar_fill() - day.day_progress()) <= 2.0 / FPS / day.day_length,
			"%.6f, day_progress %.6f (%d customers)" % [score.bar_fill(), day.day_progress(), total])
	# Between two whole seconds, so a label stuck at the full day can't pass;
	# the label may still be a frame behind the physics clock.
	await wait_seconds(0.5)
	check("the time left is down from the full day", day.time_left() < day.day_length - 0.5
			and score.time_text() != _clock(day.day_length)
			and score.time_text() in [_clock(day.time_left()), _clock(day.time_left() + 1.0 / FPS)],
			"\"%s\", %.2f s left" % [score.time_text(), day.time_left()])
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
## once the day runs and at the end; the HUD shows the day left of the bar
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
	var wanted := "%s · %d/%d" % [day_name, board_run.day_number(), board_run.day_count()]
	check("the HUD reads the day while counting down", score.day_text() == wanted,
			"\"%s\", wanted \"%s\"" % [score.day_text(), wanted])
	check("the HUD's day is Firstday · 1/2", score.day_text() == "Firstday · 1/2", "\"%s\"" % score.day_text())
	var label := score.day_label_rect()
	var bar := score.bar_rect()
	check("the day sits left of the bar", label.size.x > 0.0 and label.end.x < bar.position.x,
			"label %s, bar %s" % [label, bar])
	check("the day sits level with the bar", absf(label.get_center().y - bar.get_center().y) < 2.0,
			"label %s, bar %s" % [label, bar])
	# The middle stays clear: the score is off to the left under the day, the
	# customers left right under the bar's middle.
	var score_rect := score.score_label_rect()
	check("the score sits left of the bar, under the day",
			score_rect.size.x > 0.0 and score_rect.end.x < bar.position.x
			and score_rect.position.y >= label.get_center().y,
			"score %s, day %s, bar %s" % [score_rect, label, bar])
	var left_rect := score.customers_rect()
	check("the customers left sit centred right under the bar",
			left_rect.size.x > 0.0 and absf(left_rect.get_center().x - bar.get_center().x) < 2.0
			and left_rect.position.y >= bar.end.y - 6.0 and left_rect.position.y < bar.end.y + 20.0,
			"customers left %s, bar %s" % [left_rect, bar])
	var clock_rect := score.time_rect()
	check("the time sits centred on the bar",
			clock_rect.size.x > 0.0 and clock_rect.get_center().distance_to(bar.get_center()) < 2.0,
			"time %s, bar %s" % [clock_rect, bar])
	check("no day without a day bar", plain_score.day_text() == "", "\"%s\"" % plain_score.day_text())

	day.start_now()
	await wait_frames(2)
	check("Go!: the banner reads Go!", banner.banner_text() == "Go!", "\"%s\"" % banner.banner_text())
	check("Go!: the day's name still shows", banner.day_name_text() == day_name,
			"\"%s\"" % banner.day_name_text())
	await wait_seconds(day.go_time + 0.1)
	check("running: the day's name hides after Go!", banner.day_name_text() == "",
			"\"%s\"" % banner.day_name_text())
	check("running: so does the favourite", banner.favourite_text() == "" and banner.favourite_picture() == null)
	check("running: the HUD still shows the day", score.day_text() == wanted, "\"%s\"" % score.day_text())
	day.end_day()
	await wait_frames(2)
	check("the day's end: Day done! shows", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	check("the day's end: no day's name", banner.day_name_text() == "", "\"%s\"" % banner.day_name_text())


## A run on its second day: the HUD reads "Secondday · 2/2".
func _test_run_second_day() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	RunState.advance()
	await _build_world(true)
	await wait_frames(2)
	check("day 2: the day's name shows", banner.day_name_text() == "Secondday",
			"\"%s\"" % banner.day_name_text())
	check("day 2: the HUD reads Secondday · 2/2", score.day_text() == "Secondday · 2/2",
			"\"%s\"" % score.day_text())


## A 222 s day reads 3:42 on the bar while counting down and for its first
## second (rounded up), then 3:41.
func _test_clock_counts_down() -> void:
	await _build_world()
	day.day_length = 222.0
	await wait_frames(2)
	check("222 s: counting down reads 3:42", score.time_text() == "3:42", "\"%s\"" % score.time_text())
	day.start_now()
	await wait_seconds(0.5)
	check("222 s: half a second in still reads 3:42", score.time_text() == "3:42",
			"\"%s\", %.2f s left" % [score.time_text(), day.time_left()])
	await wait_seconds(1.0)
	check("222 s: a second and a half in reads 3:41", score.time_text() == "3:41",
			"\"%s\", %.2f s left" % [score.time_text(), day.time_left()])


## One wave of 3: "3 customers left", then 2, 1 ("1 customer left"), and
## that it's time for the bell once the last is served, until the day is over: "All done!".
func _test_customers_left() -> void:
	await _build_world(false, PackedInt32Array([3]))
	day.start_now()
	await wait_frames(3)
	var customers := _wanting()
	check("one wave of 3 is out", customers.size() == 3, "%d waiting" % customers.size())
	check("3 customers left", score.customers_text() == "3 customers left", "\"%s\"" % score.customers_text())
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
	check("serving all 3: ring the bell", score.customers_text() == "Ring the bell when you're done!"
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

	# One wave of 2, both needed, one of them lost: nobody's left.
	await _build_world(false, PackedInt32Array([2]))
	day.min_served = 2
	day.start_now()
	await wait_frames(3)
	check("two waiting: 0 / 2", score.customers_text() == "0 / 2", "\"%s\"" % score.customers_text())
	spawner.lose_customer(_home_of(_wanting()[0]))
	_serve(_wanting()[0])
	await wait_frames(3)
	check("nobody left to serve: ring the bell", day.customers_left() == 0 and score.customers_text() == Hud.RING_TEXT,
			"\"%s\"" % score.customers_text())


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
		var bar := score.bar_rect()
		var rect := score.customers_rect()
		check("%s: the stars and the count are centred right under the bar" % label,
				absf(rect.get_center().x - bar.get_center().x) < 2.0
				and rect.position.y >= bar.end.y - 6.0 and rect.position.y < bar.end.y + 20.0, "%s, bar %s" % [rect, bar])
	RunState.reset()


## [param seconds] as "m:ss", rounded up, worked out here rather than by Hud.
func _clock(seconds: float) -> String:
	var whole := int(ceil(seconds))
	return "%d:%02d" % [whole / 60, whole % 60]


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
