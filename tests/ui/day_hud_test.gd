extends GameTest
## The day's words and marks on screen. DayBanner shows the countdown ("3",
## "2", ...), "Go!" for the day's go_time, then nothing; "Three strikes!" or
## "Day done!" when the day ends, until results_due. BoardScore with a day
## wired shows the strike marks ("---", "X--") instead of "Missed N", and a
## day bar whose fill is the share of the day's customers served or lost;
## without a day there's no bar and "Missed N" shows as before. Builds its
## own worlds: a floor, a row of GreyboxHomes, a CustomerSpawner (auto_start
## off), a BoardDeliveries, a BoardDay, a DayBanner and two BoardScores (one
## with the day, one without).
##
## With a BoardRun wired (a two-day plan made in code, added after the banner
## and scores so their _ready comes first), the banner shows the day's name
## above the count and "Go!" and hides it after, and the day-wired BoardScore
## shows "<name> · <n>/<count>" left of the day bar. With no BoardRun neither
## shows.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const SEED := 1357
const RESPAWN := 1.0
const PATIENCE := 300.0

var world: Node3D
var day: BoardDay
var spawner: CustomerSpawner
var deliveries: BoardDeliveries
var banner: DayBanner
## The BoardScore with the day wired.
var score: BoardScore
## A BoardScore with no day, wired to the same spawner and deliveries.
var plain_score: BoardScore
## The BoardRun, in worlds built with one (else null).
var board_run: BoardRun


func run() -> void:
	RunState.reset()
	await _test_countdown_and_strikes()
	await _test_bell()
	await _test_run_day_name()
	await _test_run_second_day()
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	RunState.reset()


func _test_countdown_and_strikes() -> void:
	await _build_world()
	await wait_frames(2)
	check("the banner reads 3 at the start", banner.banner_text() == "3", "\"%s\"" % banner.banner_text())
	check("no strikes at the start", score.strikes_text() == "---", "\"%s\"" % score.strikes_text())
	check("the bar is empty during the countdown", score.bar_fill() == 0.0, "%.3f" % score.bar_fill())
	check("no bar without a day", plain_score.bar_fill() == -1.0, "%.3f" % plain_score.bar_fill())
	check("no strike marks without a day", plain_score.strikes_text() == "", "\"%s\"" % plain_score.strikes_text())
	_check_no_day_shown("no run, counting down")

	await wait_seconds(1.0)
	check("the banner reads 2 after one second", banner.banner_text() == "2", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.countdown_time - 1.0 - 0.1)
	check("the banner reads 1 just before the end", banner.banner_text() == "1", "\"%s\"" % banner.banner_text())
	await wait_seconds(0.15)
	check("the day has started", day.state == BoardDay.State.RUNNING, "state %d" % day.state)
	check("the banner reads Go! right after the countdown", banner.banner_text() == "Go!",
			"\"%s\"" % banner.banner_text())
	_check_no_day_shown("no run, Go!")
	await wait_seconds(day.go_time + 0.1)
	check("the banner hides after go_time", banner.banner_text() == "", "\"%s\"" % banner.banner_text())

	# A serve, then a strike: the bar fills by one customer each.
	var total := spawner.day_customers()
	var customers := _wanting()
	check("customers are waiting", customers.size() >= 2, "%d waiting" % customers.size())
	if customers.size() < 2:
		return
	check("the bar is still empty at the start of the day", score.bar_fill() == 0.0, "%.3f" % score.bar_fill())
	_serve(customers[0])
	await wait_frames(2)
	check("the bar fills by one customer after a serve", is_equal_approx(score.bar_fill(), 1.0 / total),
			"%.3f, wanted %.3f" % [score.bar_fill(), 1.0 / total])
	spawner.lose_customer(_home_of(customers[1]))
	await wait_frames(2)
	check("one strike shows X--", score.strikes_text() == "X--", "\"%s\"" % score.strikes_text())
	check("the bar fills by another after a strike", is_equal_approx(score.bar_fill(), 2.0 / total),
			"%.3f, wanted %.3f" % [score.bar_fill(), 2.0 / total])
	check("no Missed with a day", score.missed_text() == "", "\"%s\"" % score.missed_text())
	check("Missed 1 still shows without a day", plain_score.missed_text() == "Missed 1",
			"\"%s\"" % plain_score.missed_text())
	check("the banner stays hidden while the day runs", banner.banner_text() == "", "\"%s\"" % banner.banner_text())

	day.end_day(true)
	await wait_frames(2)
	check("out of strikes: Three strikes!", banner.banner_text() == "Three strikes!", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.results_delay + 0.2)
	check("the banner hides at results_due", banner.banner_text() == "", "\"%s\"" % banner.banner_text())


func _test_bell() -> void:
	await _build_world()
	day.start_now()
	await wait_frames(2)
	check("start_now: the banner reads Go!", banner.banner_text() == "Go!", "\"%s\"" % banner.banner_text())
	day.end_day(false)
	await wait_frames(2)
	check("the bell: Day done!", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.go_time + 0.1)
	check("Day done! stays up until results_due", day.results_delay <= day.go_time + 0.1
			or banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())


## With a BoardRun on day 0: the name shows above the count and "Go!", hides
## once the day runs and at the end; the HUD shows the day left of the bar
## all day.
func _test_run_day_name() -> void:
	RunState.reset()
	await _build_world(true)
	await wait_frames(2)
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
	# strikes right under the bar's middle.
	var score_rect := score.score_label_rect()
	check("the score sits left of the bar, under the day",
			score_rect.size.x > 0.0 and score_rect.end.x < bar.position.x
			and score_rect.position.y >= label.get_center().y,
			"score %s, day %s, bar %s" % [score_rect, label, bar])
	var strikes := score.strikes_rect()
	check("the strikes sit centred right under the bar",
			strikes.size.x > 0.0 and absf(strikes.get_center().x - bar.get_center().x) < 2.0
			and strikes.position.y >= bar.end.y - 6.0 and strikes.position.y < bar.end.y + 20.0,
			"strikes %s, bar %s" % [strikes, bar])
	check("no day without a day bar", plain_score.day_text() == "", "\"%s\"" % plain_score.day_text())

	day.start_now()
	await wait_frames(2)
	check("Go!: the banner reads Go!", banner.banner_text() == "Go!", "\"%s\"" % banner.banner_text())
	check("Go!: the day's name still shows", banner.day_name_text() == day_name,
			"\"%s\"" % banner.day_name_text())
	await wait_seconds(day.go_time + 0.1)
	check("running: the day's name hides after Go!", banner.day_name_text() == "",
			"\"%s\"" % banner.day_name_text())
	check("running: the HUD still shows the day", score.day_text() == wanted, "\"%s\"" % score.day_text())
	day.end_day(false)
	await wait_frames(2)
	check("the bell: Day done! shows", banner.banner_text() == "Day done!", "\"%s\"" % banner.banner_text())
	check("the bell: no day's name", banner.day_name_text() == "", "\"%s\"" % banner.day_name_text())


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


## Neither the banner nor either score shows a day (no BoardRun).
func _check_no_day_shown(label: String) -> void:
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
	result.phase_customers = PackedInt32Array([6])
	result.phase_waiting = PackedInt32Array([3])
	result.patience_time = PATIENCE
	return result


## Serves [param customer] by mailbox and reports it through BoardDeliveries,
## as an elf's posting would.
func _serve(customer: Character) -> void:
	var home := _home_of(customer)
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries.delivered.emit("mailbox", home, customer.global_position)


func _home_of(customer: Character) -> GreyboxHome:
	for node in world.get_children():
		var home := node as GreyboxHome
		if home and home.customer == customer:
			return home
	return null


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner of 6 customers (3 waiting at once), deliveries, the day, the
## banner and the two score displays; [param with_run] adds a BoardRun last,
## wired to the banner and the day-wired score.
func _build_world(with_run := false) -> void:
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
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.respawn_delay = RESPAWN
	spawner.patience_time = PATIENCE
	spawner.phase_customers = PackedInt32Array([6])
	spawner.phase_waiting = PackedInt32Array([3])
	world.add_child(spawner)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	banner = DayBanner.new()
	banner.day = day
	world.add_child(banner)
	score = BoardScore.new()
	score.deliveries = deliveries
	score.spawner = spawner
	score.day = day
	world.add_child(score)
	plain_score = BoardScore.new()
	plain_score.deliveries = deliveries
	plain_score.spawner = spawner
	world.add_child(plain_score)
	if with_run:
		board_run = BoardRun.new()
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
