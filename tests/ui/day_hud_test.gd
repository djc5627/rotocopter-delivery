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


func run() -> void:
	await _test_countdown_and_strikes()
	await _test_bell()


func _test_countdown_and_strikes() -> void:
	await _build_world()
	await wait_frames(2)
	check("the banner reads 3 at the start", banner.banner_text() == "3", "\"%s\"" % banner.banner_text())
	check("no strikes at the start", score.strikes_text() == "---", "\"%s\"" % score.strikes_text())
	check("the bar is empty during the countdown", score.bar_fill() == 0.0, "%.3f" % score.bar_fill())
	check("no bar without a day", plain_score.bar_fill() == -1.0, "%.3f" % plain_score.bar_fill())
	check("no strike marks without a day", plain_score.strikes_text() == "", "\"%s\"" % plain_score.strikes_text())

	await wait_seconds(1.0)
	check("the banner reads 2 after one second", banner.banner_text() == "2", "\"%s\"" % banner.banner_text())
	await wait_seconds(day.countdown_time - 1.0 - 0.1)
	check("the banner reads 1 just before the end", banner.banner_text() == "1", "\"%s\"" % banner.banner_text())
	await wait_seconds(0.15)
	check("the day has started", day.state == BoardDay.State.RUNNING, "state %d" % day.state)
	check("the banner reads Go! right after the countdown", banner.banner_text() == "Go!",
			"\"%s\"" % banner.banner_text())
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
## banner and the two score displays.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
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


## The spawner's waiting customers still wanting a package.
func _wanting() -> Array[Character]:
	var wanting: Array[Character] = []
	for customer in spawner.waiting_customers():
		if customer.wants_package():
			wanting.append(customer)
	return wanting
