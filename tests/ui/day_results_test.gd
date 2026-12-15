extends GameTest
## The results screen at the end of a day (DayResults): hidden during the day
## and until results_due, then the title ("Three strikes!" or "Day done!") and
## the rows Score, Served ("served / total"), Strikes ("n / max"), Thieves
## stopped and Best. The best score is kept in a ConfigFile (a test-only file
## here, deleted at the start and end): a score that beats it shows "New
## best!" and is saved; a lower one or 0 isn't. Play again (an elf's action
## button) does nothing before arm_delay, then emits play_again once.
## Builds its own worlds: a floor, an Elf (player 1), a CustomerSpawner with
## a day's phases but no homes (never started), a BoardDeliveries, a BoardDay
## and a DayResults with reload_on_play_again off.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BEST_PATH := "user://day_results_test_best.cfg"
const PHASES := [3, 8, 3]

var world: Node3D
var day: BoardDay
var deliveries: BoardDeliveries
var results: DayResults
var elf: Elf
var play_again_count := 0


func run() -> void:
	_delete_best()
	await _test_strikes_and_new_best()
	await _test_bell_and_old_best()
	await _test_zero_score()
	await _test_play_again()
	Input.action_release("p1_act")
	_delete_best()


func _test_strikes_and_new_best() -> void:
	await _build_world()
	await wait_frames(3)
	check("hidden at the start of the day", not results.is_showing())
	deliveries.score = 120
	day.served = 11
	day.strikes = day.max_strikes
	day.thieves_stopped = 2
	day.end_day(true)
	await wait_frames(2)
	check("still hidden right after the day ends", not results.is_showing())
	await wait_seconds(day.results_delay + 0.1)
	check("shown after results_due", results.is_showing())
	check("out of strikes: Three strikes!", results.title_text() == "Three strikes!",
			"\"%s\"" % results.title_text())
	check("Score row", results.stat_text("Score") == "120", "\"%s\"" % results.stat_text("Score"))
	var served := "11 / %d" % day.day_customers()
	check("Served row reads served / total", day.day_customers() > 0 and results.stat_text("Served") == served,
			"\"%s\", wanted \"%s\"" % [results.stat_text("Served"), served])
	var strikes := "%d / %d" % [day.max_strikes, day.max_strikes]
	check("Strikes row reads n / max", results.stat_text("Strikes") == strikes,
			"\"%s\", wanted \"%s\"" % [results.stat_text("Strikes"), strikes])
	check("Thieves stopped row", results.stat_text("Thieves stopped") == "2",
			"\"%s\"" % results.stat_text("Thieves stopped"))
	check("no file: 120 is a new best", results.is_new_best())
	check("Best shows 120", results.stat_text("Best") == "120", "\"%s\"" % results.stat_text("Best"))
	check("the file holds 120", _file_best() == 120, "%d" % _file_best())


func _test_bell_and_old_best() -> void:
	await _build_world()
	await wait_frames(3)
	deliveries.score = 80
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("the bell: Day done!", results.title_text() == "Day done!", "\"%s\"" % results.title_text())
	check("Strikes row with none", results.stat_text("Strikes") == "0 / %d" % day.max_strikes,
			"\"%s\"" % results.stat_text("Strikes"))
	check("80 under the best isn't a new best", not results.is_new_best())
	check("Best still shows 120", results.stat_text("Best") == "120", "\"%s\"" % results.stat_text("Best"))
	check("the file still holds 120", _file_best() == 120, "%d" % _file_best())


func _test_zero_score() -> void:
	_delete_best()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 0
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("shown with a score of 0", results.is_showing())
	check("a score of 0 is never a new best", not results.is_new_best())
	check("Best shows 0", results.stat_text("Best") == "0", "\"%s\"" % results.stat_text("Best"))
	check("no file saved for 0", not FileAccess.file_exists(BEST_PATH))


func _test_play_again() -> void:
	await _build_world()
	await wait_frames(3)
	check("the elf is player 1", elf.player_index == 1, "player %d" % elf.player_index)
	deliveries.score = 10
	day.end_day(false)
	await wait_seconds(day.results_delay + 0.1)
	check("shown before the presses", results.is_showing())
	# A press before arm_delay: nothing, even once armed while it's held.
	Input.action_press("p1_act")
	await wait_frames(3)
	check("the elf's press registered", elf.act_presses >= 1, "%d presses" % elf.act_presses)
	check("a press before arm_delay does nothing", play_again_count == 0, "%d" % play_again_count)
	await wait_seconds(results.arm_delay + 0.1)
	check("holding it past arm_delay does nothing", play_again_count == 0, "%d" % play_again_count)
	Input.action_release("p1_act")
	await wait_frames(3)
	# A fresh press once armed: Play again, once.
	Input.action_press("p1_act")
	await wait_frames(3)
	check("an elf's press after arm_delay plays again", play_again_count == 1, "%d" % play_again_count)
	Input.action_release("p1_act")
	await wait_frames(3)
	Input.action_press("p1_act")
	await wait_frames(3)
	check("play_again fires only once", play_again_count == 1, "%d" % play_again_count)
	Input.action_release("p1_act")
	await wait_frames(2)


func _on_play_again() -> void:
	play_again_count += 1


## Clears the last world and builds a new one: a floor, an elf, a spawner
## with the day's phases (no homes, never started), deliveries, the day and
## the results screen.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	play_again_count = 0
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	world.add_child(elf)
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	spawner.phase_customers = PackedInt32Array(PHASES)
	spawner.phase_waiting = PackedInt32Array([1, 3, 2])
	world.add_child(spawner)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	results = DayResults.new()
	results.day = day
	results.deliveries = deliveries
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	results.play_again.connect(_on_play_again)
	world.add_child(results)


## The best score in the test's file (-1 with no file).
func _file_best() -> int:
	var config := ConfigFile.new()
	if config.load(BEST_PATH) != OK:
		return -1
	return int(config.get_value("board", "best", -1))


func _delete_best() -> void:
	if FileAccess.file_exists(BEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
