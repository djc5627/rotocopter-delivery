extends GameTest
## Side jobs and their stars. Which jobs a day has (RunState.todays_jobs()): one on the first
## and two after, the ones that take turns shuffled by the run's seed, never the same two days
## running, with no other roll moved. SideJobs: a job counts once, only on its day and only while the day runs; the places
## hear today's jobs; a star pops up. The guard (or the big moth) beaten wins one, and its
## corner's small ones stay; one that just leaves wins nothing. The raider wins one knocked over
## by a whack or a throw, with a package or empty hands, and has a gold sack until then. Then the real board: serving everyone earns none, each star pays star_bonus, and a lost
## day pays nothing.
##
## Tests that need a job ask for it with RunState.forced_jobs.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const MOTH_SCENE := "res://entities/hazards/moth/big_moth.tscn"
const SEED := 2468
const SEEDS := 50
const BEST_PATH := "user://side_jobs_test_best.cfg"

var world: Node3D
var day: Day
var pests: PestSpawner
var thieves: ThiefSpawner
var side_jobs: SideJobs
var stars: Array[StringName] = []


## Something on the board that sets itself up for the day's jobs.
class Place extends Node:
	var told: Array = []

	func _init() -> void:
		add_to_group(SideJob.PLACES)

	func set_todays_jobs(jobs: Array[StringName]) -> void:
		told.append(jobs)


func run() -> void:
	RunState.reset()
	# The root is in the tree from the first frame on.
	await wait_frames(1)
	_test_days()
	await _test_winning()
	await _test_guard("the guard", "")
	await _test_guard("the big moth", MOTH_SCENE)
	await _test_guard_leaves()
	await _test_raider()
	world.free()
	await _test_board()
	await _test_board_lost()
	RunState.forced_jobs = []
	RunState.reset()


func _test_days() -> void:
	check("no run going: no jobs", RunState.todays_jobs().is_empty())
	var plan := load("res://data/run/greybox_week.tres") as RunPlan
	var orders := {}
	var wrong := ""
	for each in SEEDS:
		RunState.start_new_run(each + 1)
		var order := RunState.job_order()
		orders[order] = true
		if RunState.job_order() != order or order.size() != SideJob.TAKE_TURNS.size() \
				or not SideJob.TAKE_TURNS.all(func(id: StringName) -> bool: return id in order):
			wrong = "seed %d: order %s" % [each + 1, order]
		var total := 0
		var before := &""
		for index in plan.days.size():
			RunState.day_index = index
			var jobs := RunState.todays_jobs()
			total += jobs.size()
			var wanted: Array[StringName] = [order[index % order.size()]]
			if index > 0:
				wanted.push_front(SideJob.GUARD)
			if jobs != wanted:
				wrong = "seed %d, day %d: %s, wanted %s" % [each + 1, index, jobs, wanted]
			if jobs[-1] == before:
				wrong = "seed %d, day %d: %s two days running" % [each + 1, index, before]
			before = jobs[-1]
		if total != RunState.week_jobs(plan) or total != 9:
			wrong = "seed %d: %d jobs, week_jobs %d" % [each + 1, total, RunState.week_jobs(plan)]
	check("%d seeds: one job on Monday, then the guard and the next in turn, 9 in all" % SEEDS, wrong == "", wrong)
	check("the order depends on the seed", orders.size() > 1, "%d orders" % orders.size())
	seed(7)
	var roll := randi()
	seed(7)
	RunState.todays_jobs()
	check("asking moves no other roll", randi() == roll)
	RunState.forced_jobs = [SideJob.BIG_FISH]
	check("forced_jobs are the day's, built or not", RunState.todays_jobs() == ([SideJob.BIG_FISH] as Array[StringName]))


func _test_winning() -> void:
	var place := Place.new()
	root.add_child(place)
	await _build([SideJob.GUARD, SideJob.OLD_TREE], "", false)
	check("a place hears today's jobs once", place.told == [[SideJob.GUARD, SideJob.OLD_TREE]], str(place.told))
	place.free()
	check("nothing is won before the day starts", not side_jobs.win(SideJob.OLD_TREE, Vector3.ZERO)
			and side_jobs.won().is_empty())
	day.start_now()
	check("nor a job of another day", not side_jobs.win(SideJob.RAIDER, Vector3.ZERO) and side_jobs.won().is_empty())
	call_group(SideJob.GROUP, &"win", SideJob.OLD_TREE, Vector3(3, 0, 2))
	check("today's is won", side_jobs.is_won(SideJob.OLD_TREE) and not side_jobs.is_won(SideJob.GUARD)
			and stars == [SideJob.OLD_TREE], str(stars))
	var star := side_jobs.get_child(0) as Node3D if side_jobs.get_child_count() == 1 else null
	check("a star pops up over it", star != null and star.global_position.y > 1.0
			and flat(star.global_position).is_equal_approx(Vector3(3, 0, 2)))
	check("only once", not side_jobs.win(SideJob.OLD_TREE, Vector3.ZERO) and side_jobs.won().size() == 1
			and stars.size() == 1)
	await wait_seconds(side_jobs.star_time + 0.1)
	check("and the star goes away", side_jobs.get_child_count() == 0)
	day.end_day()
	check("nothing is won after the day", not side_jobs.win(SideJob.GUARD, Vector3.ZERO)
			and side_jobs.won() == ([SideJob.OLD_TREE] as Array[StringName]))


func _test_guard(label: String, scene: String) -> void:
	await _build([SideJob.GUARD], scene)
	var small := _small()
	check("%s: setup: small ones are out with it" % label, small.size() == pests.max_for_day() and pests.guard() != null)
	# First that they do come back.
	var came := [0]
	pests.pest_came.connect(func(_pest: Pest) -> void: came[0] += 1)
	small[0].knock_down(Vector3.RIGHT)
	await until(func() -> bool: return came[0] > 0, pests.spawn_interval + 1.0)
	check("%s: while it's out a beaten one is replaced, and wins nothing" % label, came[0] == 1 and stars.is_empty(),
			"%d came" % came[0])
	came[0] = 0
	var guard := pests.guard()
	var hits := guard.max_health
	for i in hits - 1:
		guard.take_hit(Vector3.RIGHT)
	check("%s: hit but not beaten wins nothing" % label, stars.is_empty() and guard.is_active())
	guard.take_hit(Vector3.RIGHT)
	check("%s: beaten, it's won" % label, stars == [SideJob.GUARD], str(stars))
	await wait_seconds(5.0)
	small = _small()
	check("%s: the small ones stay" % label, small.size() == pests.max_for_day()
			and small.all(func(pest: Pest) -> bool: return pest.is_active()), "%d out" % small.size())
	small[0].knock_down(Vector3.RIGHT)
	await until(func() -> bool: return came[0] > 0, pests.spawn_interval + 1.0)
	check("%s: and a beaten one is still replaced" % label, came[0] == 1 and _small().size() == pests.max_for_day()
			and pests.guard() == null and day.state == Day.State.RUNNING, "%d came" % came[0])
	check("%s: one star only" % label, stars.size() == 1)
	pests.clear()
	pests.start_day()
	small = _small().filter(func(pest: Pest) -> bool: return pest.state() != Pest.State.LEAVING)
	check("%s: the next day has as many, and a new one of it" % label, small.size() == pests.max_for_day()
			and pests.guard() != null, "%d out" % small.size())


func _test_guard_leaves() -> void:
	await _build([SideJob.GUARD], "")
	var gone := [false]
	pests.guard().gone.connect(func() -> void: gone[0] = true)
	pests.guard().leave()
	await until(func() -> bool: return gone[0], 20.0)
	check("a guard that only leaves wins nothing", gone[0] and stars.is_empty() and day.state == Day.State.RUNNING)


func _test_raider() -> void:
	for by_throw: bool in [false, true]:
		for with_package: bool in [false, true]:
			var label := "%s, %s" % ["a throw" if by_throw else "a whack",
					"with a package" if with_package else "with empty hands"]
			await _build([SideJob.RAIDER], "")
			await _raider(by_throw, true, with_package)
			check("%s: one star" % label, stars == [SideJob.RAIDER], str(stars))
			await _raider(by_throw, false, with_package)
			check("%s: the next raider wins no more" % label, stars.size() == 1, str(stars))
	for other: StringName in [SideJob.GUARD, SideJob.BIG_FISH, SideJob.OLD_TREE]:
		for by_throw: bool in [false, true]:
			await _build([other], "")
			for with_package: bool in [false, true]:
				await _raider(by_throw, false, with_package)
			check("on the day of %s: no star, %s" % [other, "thrown at" if by_throw else "whacked"],
					stars.is_empty() and side_jobs.won().is_empty(), str(stars))


## Sends a raider, puts a package in his hands [param with_package], and has the elf whack him
## or throws a package at him. [param gold]: the sack he should have until then.
func _raider(by_throw: bool, gold: bool, with_package: bool) -> void:
	var thief := add_scene(THIEF_SCENE, Vector3.ZERO, world) as Thief
	thief.start(Vector3(-6, 0, 0), Vector3.ZERO, Rect2(-1, -1, 2, 2))
	thieves.thief_came.emit(thief)
	var body := thief.get_node(^"Visual/Body") as RaiderModel
	check("his sack is %s as he comes" % ("gold" if gold else "plain"), body.gold_sack == gold)
	thief.set_physics_process(false)
	thief._sunk = 0.0
	thief.global_position = Vector3.ZERO
	var package: Package = null
	if with_package:
		package = add_scene(PACKAGE_SCENE, Vector3(0, 0.3, 0.5), world) as Package
		thief._take(package)
		check("setup: he has a package", thief.carried_package() == package)
	var elf: Elf = null
	if by_throw:
		launch_package_at(Vector3(0, 0.6, 0), Vector3(0, 0.8, 3), 5.0, world)
	else:
		elf = add_scene(ELF_SCENE, Vector3(0, 0, 1.2), world) as Elf
		await wait_frames(3)
		Input.action_press(&"p1_use")
		await wait_frames(2)
		Input.action_release(&"p1_use")
	var down := await until(func() -> bool: return thief.state() == Thief.State.DOWN, 1.5)
	check("setup: he's knocked over", down)
	check("his sack is plain once he's down", not body.gold_sack)
	if with_package:
		check("he drops his package", thief.carried_package() == null and package.get_parent() == world
				and package.is_in_group(&"packages"))
	await wait_frames(2)
	thief.free()
	if elf:
		elf.free()
	for each in get_nodes_in_group(&"packages"):
		each.free()


## Tuesday: both jobs won and everybody served, with the board's own wiring.
func _test_board() -> void:
	await _load_board()
	check("the board has today's jobs", side_jobs.jobs() == RunState.forced_jobs, str(side_jobs.jobs()))
	day.start_now()
	await wait_frames(2)
	day.served = day.day_customers()
	await wait_frames(2)
	var hud := side_jobs.get_parent().find_children("*", "Hud", true, false).front() as Hud
	check("serving everyone earns no star", side_jobs.won().is_empty() and hud.stars_shown() == 0
			and hud.stars_in_all() == 2, "%d of %d" % [hud.stars_shown(), hud.stars_in_all()])
	day.pest_spawner.guard().knock_down(Vector3.RIGHT)
	await wait_frames(2)
	check("beating the board's guard does", side_jobs.is_won(SideJob.GUARD) and hud.stars_shown() == 1)
	day.thief_spawner._send_thief(0)
	var thief := day.thief_spawner.current_thief()
	check("setup: its raider has a gold sack and empty hands", thief.carried_package() == null
			and (thief.get_node(^"Visual/Body") as RaiderModel).gold_sack)
	thief.knock_down(Vector3.RIGHT)
	await wait_frames(2)
	check("and so does knocking its raider over", side_jobs.won().size() == 2 and hud.stars_shown() == 2)
	day.end_day()
	var run_node := get_first_node_in_group(&"runs") as Run
	var bonus := 2 * run_node.star_bonus
	check("each pays star_bonus, once", run_node.star_bonus > 0 and RunState.stars == ([2] as Array[int])
			and RunState.run_total == bonus and RunState.records[-1].get("star_bonus") == bonus,
			"$%d, %s" % [RunState.run_total, RunState.records])
	side_jobs.get_parent().free()


func _test_board_lost() -> void:
	await _load_board()
	day.start_now()
	await wait_frames(2)
	day.pest_spawner.guard().knock_down(Vector3.RIGHT)
	check("setup: a star, and too few served", side_jobs.won().size() == 1 and not day.passed())
	day.end_day()
	check("a lost day pays nothing", RunState.stars.is_empty() and RunState.run_total == 0
			and RunState.records.size() == 1 and RunState.records[0].get("stars") == 0
			and RunState.records[0].get("star_bonus") == 0, "$%d, %s" % [RunState.run_total, RunState.records])
	side_jobs.get_parent().free()


func _load_board() -> void:
	RunState.start_new_run(SEED)
	RunState.advance()
	RunState.forced_jobs = [SideJob.GUARD, SideJob.RAIDER]
	var level := load_level()
	for results: DayResults in level.find_children("*", "DayResults", true, false):
		results.best_path = BEST_PATH
	await wait_frames(3)
	side_jobs = SideJobs.find(self)
	day = level.get_node(^"Day") as Day


## The small enemies about.
func _small() -> Array[Pest]:
	return pests.pests().filter(func(pest: Pest) -> bool: return pest != pests.guard())


## A bare world whose day has [param jobs], with two beetles and a guard (of
## [param guard_scene], if there's one), and raiders only when the test sends them. Its day
## has started, unless [param started] is off.
func _build(jobs: Array[StringName], guard_scene: String, started := true) -> void:
	if is_instance_valid(world):
		world.free()
	stars.clear()
	world = make_world()
	pests = PestSpawner.new()
	pests.max_by_day = PackedInt32Array([2])
	pests.spawn_interval = 2.0
	pests.spawn_seed = SEED
	if guard_scene != "":
		pests.guard_scene = load(guard_scene)
	world.add_child(pests)
	pests.routes = [PackedVector3Array([Vector3(-20, 0, -10), Vector3(-16, 0, -10)])]
	pests.edges = PackedVector3Array([Vector3(-22, 0, -12)])
	pests.guard_route = PackedVector3Array([Vector3(-18, 0, -16), Vector3(-17, 0, -16)])
	thieves = ThiefSpawner.new()
	thieves.edges.clear()
	world.add_child(thieves)
	day = Day.new()
	day.pest_spawner = pests
	day.thief_spawner = thieves
	world.add_child(day)
	side_jobs = SideJobs.new()
	side_jobs.day = day
	side_jobs.pest_spawner = pests
	side_jobs.thief_spawner = thieves
	side_jobs.star_won.connect(func(id: StringName, _at: Vector3) -> void: stars.append(id))
	world.add_child(side_jobs)
	side_jobs.set_jobs(jobs)
	if started:
		day.start_now()
	await wait_frames(3)
