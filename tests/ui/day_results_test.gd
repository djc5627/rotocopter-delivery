extends GameTest
## The results screen at the end of a day (DayResults): hidden during the day
## and until results_due, then the title ("Day done!", customers unserved or
## not) and
## the rows Money today ("$120"), Served ("served / total"), Thieves stopped
## and Best ("$120"), with no Strikes row. The best day's money is kept in a
## ConfigFile (a test-only file here, deleted at the start and end): money
## that beats it shows "New best!" and is saved; less, $0, or a lost day's isn't. Play again (an elf's action
## button) does nothing before arm_delay, then emits play_again once.
## The panel is scaled down to fit fit_margin of the visible rect after the
## pop-in and after a viewport resize, but never scaled up (a tiny panel, or
## a tall window, keeps scale 1), and the whole scaled panel lies inside the
## visible rect, centred on it. The headless window is a 100 px square
## that can't be resized, so a short screen is made by shrinking the root's
## content_scale_size (the stretch base): with aspect "expand" a 648 px
## square base shows a 648 x 648 visible rect, and changing it resizes the
## viewport like a window resize does.
## Builds its own worlds: a floor, an Elf (player 1), a CustomerSpawner with
## a day's waves but no homes (never started), a Deliveries, a Day
## and a DayResults with reload_on_play_again off.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BEST_PATH := "user://day_results_test_best.cfg"
const WAVE_SIZES := [3, 8, 3]
## The stretch base for a short screen (the UI's shorter side is 648 px).
const SHORT_BASE := Vector2i(648, 648)

var world: Node3D
var day: Day
var deliveries: Deliveries
var results: DayResults
var elf: Elf
var play_again_count := 0


func run() -> void:
	_delete_best()
	await _test_unserved_and_new_best()
	await _test_old_best()
	await _test_zero_score()
	await _test_lost()
	await _test_play_again()
	await _test_fit()
	await _test_resize()
	await _test_tiny_panel()
	await _test_centred()
	Input.action_release("p1_grab")
	_delete_best()


func _test_unserved_and_new_best() -> void:
	await _build_world()
	await wait_frames(3)
	check("hidden at the start of the day", not results.is_showing())
	deliveries.score = 120
	day.served = 11
	day.thieves_stopped = 2
	day.end_day()
	check("the day ended with customers unserved", day.customers_left() > 0, "%d left" % day.customers_left())
	await wait_frames(2)
	check("still hidden right after the day ends", not results.is_showing())
	await wait_seconds(day.results_delay + 0.1)
	check("shown after results_due", results.is_showing())
	check("customers unserved: Day done!", results.title_text() == "Day done!",
			"\"%s\"" % results.title_text())
	check("Money today row", results.stat_text("Money today") == "$120",
			"\"%s\"" % results.stat_text("Money today"))
	check("no Score row", results.stat_text("Score") == "", "\"%s\"" % results.stat_text("Score"))
	var served := "11 / %d" % day.day_customers()
	check("Served row reads served / total", day.day_customers() > 0 and results.stat_text("Served") == served,
			"\"%s\", wanted \"%s\"" % [results.stat_text("Served"), served])
	check("no Strikes row", results.stat_text("Strikes") == "", "\"%s\"" % results.stat_text("Strikes"))
	check("Thieves stopped row", results.stat_text("Thieves stopped") == "2",
			"\"%s\"" % results.stat_text("Thieves stopped"))
	check("no file: 120 is a new best", results.is_new_best())
	check("Best shows $120", results.stat_text("Best") == "$120", "\"%s\"" % results.stat_text("Best"))
	check("the file holds 120", _file_best() == 120, "%d" % _file_best())


func _test_old_best() -> void:
	await _build_world()
	await wait_frames(3)
	deliveries.score = 80
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("under the best: Day done!", results.title_text() == "Day done!", "\"%s\"" % results.title_text())
	check("80 under the best isn't a new best", not results.is_new_best())
	check("Best still shows $120", results.stat_text("Best") == "$120", "\"%s\"" % results.stat_text("Best"))
	check("the file still holds 120", _file_best() == 120, "%d" % _file_best())
	check("no run: the button reads Play again", results.button_text() == "Play again",
			"\"%s\"" % results.button_text())
	check("no run: no Run money or Days rows", results.stat_text("Run money") == ""
			and results.stat_text("Days") == "",
			"\"%s\" / \"%s\"" % [results.stat_text("Run money"), results.stat_text("Days")])


func _test_zero_score() -> void:
	_delete_best()
	await _build_world()
	await wait_frames(3)
	deliveries.score = 0
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("shown with a score of 0", results.is_showing())
	check("a score of 0 is never a new best", not results.is_new_best())
	check("Best shows $0", results.stat_text("Best") == "$0", "\"%s\"" % results.stat_text("Best"))
	check("no file saved for 0", not FileAccess.file_exists(BEST_PATH))


func _test_lost() -> void:
	_delete_best()
	await _build_world()
	await wait_frames(3)
	day.min_served = 5
	day.served = 4
	deliveries.score = 80
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("lost by one with no run: So close!, 4 / 5", results.title_text() == "So close!"
			and results.stat_text("Served") == "4 / 5",
			"\"%s\", \"%s\"" % [results.title_text(), results.stat_text("Served")])
	check("lost with no run: $80 is no best", not results.is_new_best() and results.stat_text("Best") == "$0"
			and not FileAccess.file_exists(BEST_PATH), results.stat_text("Best"))


func _test_play_again() -> void:
	await _build_world()
	await wait_frames(3)
	check("the elf is player 1", elf.player_index == 1, "player %d" % elf.player_index)
	deliveries.score = 10
	day.end_day()
	await wait_seconds(day.results_delay + 0.1)
	check("shown before the presses", results.is_showing())
	# A press before arm_delay: nothing, even once armed while it's held.
	Input.action_press("p1_grab")
	await wait_frames(3)
	check("the elf's press registered", elf.grab_presses >= 1, "%d presses" % elf.grab_presses)
	check("a press before arm_delay does nothing", play_again_count == 0, "%d" % play_again_count)
	await wait_seconds(results.arm_delay + 0.1)
	check("holding it past arm_delay does nothing", play_again_count == 0, "%d" % play_again_count)
	Input.action_release("p1_grab")
	await wait_frames(3)
	# A fresh press once armed: Play again, once.
	Input.action_press("p1_grab")
	await wait_frames(3)
	check("an elf's press after arm_delay plays again", play_again_count == 1, "%d" % play_again_count)
	Input.action_release("p1_grab")
	await wait_frames(3)
	Input.action_press("p1_grab")
	await wait_frames(3)
	check("play_again fires only once", play_again_count == 1, "%d" % play_again_count)
	Input.action_release("p1_grab")
	await wait_frames(2)


func _test_fit() -> void:
	var old_base := root.content_scale_size
	root.content_scale_size = SHORT_BASE
	await _build_world()
	await wait_frames(3)
	day.end_day()
	await wait_seconds(day.results_delay + results.pop_time + 0.2)
	var panel := results.panel()
	var visible_size := results.get_viewport().get_visible_rect().size
	var limit := visible_size.y * results.fit_margin
	check("the panel's scaled height fits the screen", panel.size.y * panel.scale.y <= limit + 0.5,
			"%.0f x %.3f = %.0f, limit %.0f" % [panel.size.y, panel.scale.y, panel.size.y * panel.scale.y, limit])
	check("the scaled width fits too", panel.size.x * panel.scale.x <= visible_size.x * results.fit_margin + 0.5,
			"%.0f, limit %.0f" % [panel.size.x * panel.scale.x, visible_size.x * results.fit_margin])
	check("the panel is scaled down at this window size", panel.scale.y < 1.0,
			"scale %.3f, panel %.0f tall, visible %.0f" % [panel.scale.y, panel.size.y, visible_size.y])
	check("the pop-in ends at the fit scale", absf(panel.scale.y - results.fit_scale()) < 0.001,
			"scale %.3f, fit %.3f" % [panel.scale.y, results.fit_scale()])
	root.content_scale_size = old_base
	await wait_frames(2)


## Shown on a short screen, then the viewport grows well past the panel:
## it goes back to scale 1, but no further; shrunk again, it scales down
## again.
func _test_resize() -> void:
	var old_base := root.content_scale_size
	root.content_scale_size = SHORT_BASE
	await _build_world()
	await wait_frames(3)
	day.end_day()
	await wait_seconds(day.results_delay + results.pop_time + 0.2)
	var panel := results.panel()
	var before := panel.scale.y
	root.content_scale_size = SHORT_BASE * 3
	await wait_frames(3)
	var visible_size := results.get_viewport().get_visible_rect().size
	check("the viewport grew past the panel", visible_size.y * results.fit_margin > panel.size.y * 1.5
			and visible_size.x * results.fit_margin > panel.size.x * 1.5,
			"visible %s, panel %s" % [visible_size, panel.size])
	check("scaled down before the resize", before < 1.0, "scale %.3f" % before)
	check("after growing the panel is back to scale 1, not more", is_equal_approx(panel.scale.y, 1.0),
			"scale %.3f" % panel.scale.y)
	root.content_scale_size = SHORT_BASE
	await wait_frames(3)
	check("shrunk again it's scaled down again", panel.scale.y < 1.0 and absf(panel.scale.y - before) < 0.001,
			"scale %.3f, first %.3f" % [panel.scale.y, before])
	root.content_scale_size = old_base
	await wait_frames(2)


## A tiny panel (small fonts) already fits: it stays at scale 1.
func _test_tiny_panel() -> void:
	await _build_world(true)
	await wait_frames(3)
	day.end_day()
	await wait_seconds(day.results_delay + results.pop_time + 0.2)
	var panel := results.panel()
	var visible_size := results.get_viewport().get_visible_rect().size
	check("the tiny panel is well inside the screen", panel.size.y < visible_size.y * results.fit_margin * 0.8,
			"panel %.0f, visible %.0f" % [panel.size.y, visible_size.y])
	check("a tiny panel isn't scaled up", is_equal_approx(panel.scale.y, 1.0), "scale %.3f" % panel.scale.y)


## On a short screen the whole scaled panel (its on-screen rect, from its
## global transform) lies inside the visible rect, centred on it: after the
## pop-in, and again after growing and shrinking the screen.
func _test_centred() -> void:
	var old_base := root.content_scale_size
	root.content_scale_size = SHORT_BASE
	await _build_world()
	await wait_frames(3)
	day.end_day()
	await wait_seconds(day.results_delay + results.pop_time + 0.2)
	_check_on_screen("after the pop-in")
	root.content_scale_size = SHORT_BASE * 3
	await wait_frames(3)
	_check_on_screen("on a big screen")
	root.content_scale_size = SHORT_BASE
	await wait_frames(3)
	_check_on_screen("after a resize back to a short screen")
	root.content_scale_size = old_base
	await wait_frames(2)


## Checks the panel's scaled on-screen rect is inside the visible rect, top
## and bottom, and its centre is within a few px of the screen's centre.
func _check_on_screen(when: String) -> void:
	var panel := results.panel()
	var xf := panel.get_global_transform()
	var top_left := xf * Vector2.ZERO
	var bottom_right := xf * panel.size
	var screen := results.get_viewport().get_visible_rect()
	var detail := "panel %s to %s, screen %s to %s" % [top_left, bottom_right, screen.position, screen.end]
	check("the panel's top is on screen (%s)" % when, top_left.y >= screen.position.y - 0.5, detail)
	check("the panel's bottom (Play again) is on screen (%s)" % when, bottom_right.y <= screen.end.y + 0.5, detail)
	check("the panel's sides are on screen (%s)" % when,
			top_left.x >= screen.position.x - 0.5 and bottom_right.x <= screen.end.x + 0.5, detail)
	var centre := (top_left + bottom_right) * 0.5
	check("the panel is centred on the screen (%s)" % when, centre.distance_to(screen.get_center()) < 3.0,
			"centre %s, screen centre %s" % [centre, screen.get_center()])


func _on_play_again() -> void:
	play_again_count += 1


## Clears the last world and builds a new one: a floor, an elf, a spawner
## with the day's waves (no homes, never started), deliveries, the day and
## the results screen (with small fonts and margins if [param tiny]).
func _build_world(tiny := false) -> void:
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
	spawner.wave_times = PackedFloat32Array([0.0, 75.0, 150.0])
	spawner.wave_sizes = PackedInt32Array(WAVE_SIZES)
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	results = DayResults.new()
	results.day = day
	results.deliveries = deliveries
	results.best_path = BEST_PATH
	results.reload_on_play_again = false
	results.play_again.connect(_on_play_again)
	if tiny:
		results.title_font_size = 8
		results.stat_font_size = 8
		results.new_best_font_size = 8
		results.button_font_size = 8
		results.outline_size = 0
		results.column_gap = 4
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
