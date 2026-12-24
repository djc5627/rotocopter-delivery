extends GameTest
## LayoutLoader on a board built in code (the loader first, a floor, an empty
## Layout node, a CustomerSpawner, LostPackages, a ThiefSpawner, a Run,
## DayResults and two elves) with two test layouts. It loads the first: the
## spawner's homes are that layout's (not its post office), the run plays its
## plan, the thief spawner steals in its area, the elves stand on its markers,
## LostPackages finds the layout's counter with its export empty, the best key and the corner stamp follow the layout. Switching
## starts a new run on Monday with 0 and puts the second layout on; holding
## next_layout for less than switch_hold doesn't switch, holding it longer
## does. With use_saved_choice off a saved choice is ignored (and with it on,
## it's used).

const LAYOUT_A := "res://tests/layouts/test_layout_a.tscn"
const LAYOUT_B := "res://tests/layouts/test_layout_b.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const STAMP_SCENE := "res://ui/build_stamp/build_stamp.tscn"
const SAVE_PATH := "user://test_board_layout.cfg"

var board: Node3D
var loader: LayoutLoader
var spawner: CustomerSpawner
var lost: LostPackages
var thief_spawner: ThiefSpawner
var run_node: Run
var results: DayResults
var elves: Array[Elf] = []


func run() -> void:
	# Its own test layouts: the list's first, not GameTest's Wild.
	LayoutLoader.start_id = ""
	RunState.reset()
	_delete_save()
	var stamp := root.get_node_or_null(^"BuildStamp")
	print("BuildStamp autoload present: %s" % (stamp != null))
	if stamp == null:
		stamp = (load(STAMP_SCENE) as PackedScene).instantiate()
		stamp.name = "BuildStamp"
		root.add_child(stamp)

	_build_board()
	await wait_frames(5)

	var a := loader.current()
	check("the first layout is loaded", a != null and a.scene_file_path == LAYOUT_A,
			a.scene_file_path if a else "none")
	if a == null:
		_delete_save()
		return
	_check_layout(a, stamp)

	var counter := a.get_node("PackageCounter") as PackageCounter
	check("LostPackages found the counter with the export empty", lost.counter == counter,
			str(lost.counter))

	# Best keys: each layout keeps its own, after its id.
	check("best keys on the first layout end in its id",
			results.best_copter_key() == DayResults.BEST_COPTER_KEY + "_" + a.id
			and results.best_copter_stars_key() == DayResults.BEST_COPTER_STARS_KEY + "_" + a.id
			and results.best_copter_money_key() == DayResults.BEST_COPTER_MONEY_KEY + "_" + a.id,
			"%s / %s / %s" % [results.best_copter_key(), results.best_copter_stars_key(), results.best_copter_money_key()])

	# Swapping in place under a spawner with customers out would leave it
	# holding freed homes, so switch on a board whose spawner hasn't started.
	_free_board()
	await wait_frames(2)
	_build_board(false)
	await wait_frames(3)

	# Switching resets the run and puts the second layout on.
	RunState.finish_day(RunState.make_record("A-day", 12, 1, 2, 0))
	RunState.advance()
	check("run advanced before switching", RunState.day_index == 1 and RunState.run_total == 12,
			"day %d, total %d" % [RunState.day_index, RunState.run_total])
	loader.next_layout()
	await wait_frames(3)
	check("switching: back on day 1", RunState.day_index == 0, "day index %d" % RunState.day_index)
	check("switching: run total 0", RunState.run_total == 0, "total %d" % RunState.run_total)
	check("switching: no records", RunState.records.is_empty(), "%d" % RunState.records.size())
	var b := loader.current()
	check("next_layout puts the second layout on", b != null and b.scene_file_path == LAYOUT_B,
			b.scene_file_path if b else "none")
	if b:
		# The spawner found its homes on the first layout; look again.
		spawner._find_homes()
		_check_layout(b, stamp)
		check("best keys on another layout are best_copter_<id>, best_copter_stars_<id> and best_copter_money_<id>",
				results.best_copter_key() == "best_copter_" + b.id
				and results.best_copter_stars_key() == "best_copter_stars_" + b.id
				and results.best_copter_money_key() == "best_copter_money_" + b.id,
				"%s / %s / %s" % [results.best_copter_key(), results.best_copter_stars_key(), results.best_copter_money_key()])
		check("lost packages finds the new counter once the old one is gone",
				_counter_after_lost(b.get_node("PackageCounter") as PackageCounter))

	# Holding next_layout: shorter than switch_hold doesn't switch, longer does.
	var added := not InputMap.has_action(LayoutLoader.ACTION)
	if added:
		InputMap.add_action(LayoutLoader.ACTION)
	Input.action_press(LayoutLoader.ACTION)
	await wait_seconds(loader.switch_hold * 0.6)
	check("a short hold doesn't switch", loader.current_index() == 1, "index %d" % loader.current_index())
	await wait_seconds(loader.switch_hold * 0.6)
	check("a full hold switches", loader.current_index() == 0, "index %d" % loader.current_index())
	await wait_seconds(loader.switch_hold * 1.2)
	check("holding on doesn't switch again", loader.current_index() == 0, "index %d" % loader.current_index())
	Input.action_release(LayoutLoader.ACTION)
	if added:
		InputMap.erase_action(LayoutLoader.ACTION)

	# previous_layout wraps from the first layout to the last, and its hold
	# works like next_layout's. A third entry (A again) tells previous (to 2)
	# from next (to 1).
	loader.layouts.append(load(LAYOUT_A) as PackedScene)
	loader.previous_layout()
	await wait_frames(3)
	check("previous_layout wraps to the last layout", loader.current_index() == 2
			and loader.current() != null and loader.current().scene_file_path == LAYOUT_A,
			"index %d" % loader.current_index())
	var added_previous := not InputMap.has_action(LayoutLoader.PREVIOUS_ACTION)
	if added_previous:
		InputMap.add_action(LayoutLoader.PREVIOUS_ACTION)
	Input.action_press(LayoutLoader.PREVIOUS_ACTION)
	await wait_seconds(loader.switch_hold * 0.6)
	check("a short previous hold doesn't switch", loader.current_index() == 2, "index %d" % loader.current_index())
	await wait_seconds(loader.switch_hold * 0.6)
	check("a full previous hold goes back one", loader.current_index() == 1, "index %d" % loader.current_index())
	await wait_seconds(loader.switch_hold * 1.2)
	check("holding previous on doesn't switch again", loader.current_index() == 1,
			"index %d" % loader.current_index())
	Input.action_release(LayoutLoader.PREVIOUS_ACTION)
	if added_previous:
		InputMap.erase_action(LayoutLoader.PREVIOUS_ACTION)

	# The saved choice (layout B, from the switches above) is ignored in tests.
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	print("saved choice: %s" % config.get_value(LayoutLoader.SAVE_SECTION, LayoutLoader.SAVE_ID_KEY, ""))
	_save_b()
	_free_board()
	await wait_frames(2)
	check("use_saved_choice is off in tests", not LayoutLoader.use_saved_choice)
	_build_board()
	await wait_frames(3)
	check("with use_saved_choice off, a saved B is ignored",
			loader.current() != null and loader.current().scene_file_path == LAYOUT_A,
			loader.current().scene_file_path if loader.current() else "none")
	# The same save is used with it on (so the check above can fail).
	_free_board()
	await wait_frames(2)
	LayoutLoader.use_saved_choice = true
	_build_board()
	LayoutLoader.use_saved_choice = false
	await wait_frames(3)
	check("with use_saved_choice on, the saved B is loaded",
			loader.current() != null and loader.current().scene_file_path == LAYOUT_B,
			loader.current().scene_file_path if loader.current() else "none")

	# With the elves export empty, the loader finds the board's elves itself.
	_free_board()
	await wait_frames(2)
	_build_board(false, false)
	await wait_frames(3)
	var spawns := loader.current().elf_spawns()
	for elf in elves:
		var at := spawns[elf.player_index - 1].global_position
		var off := Vector2(elf.global_position.x - at.x, elf.global_position.z - at.z).length()
		check("elves export empty: elf %d stands on its marker" % elf.player_index, off < 0.1,
				"%.2f m off" % off)

	_free_board()
	_delete_save()
	RunState.reset()
	await wait_frames(2)


## The loaded layout's homes, plan, steal area, spawns and stamp.
func _check_layout(layout: BoardLayout, stamp: Node) -> void:
	var name := layout.display_name
	var homes := spawner.get_homes()
	var post_office := layout.get_node("PostOffice") as Home
	var expected := layout.get_node("Homes").get_children()
	var all_in := homes.size() == expected.size()
	for home in homes:
		all_in = all_in and home.get_parent() == layout.get_node("Homes")
	check("%s: the spawner's homes are the layout's" % name, all_in,
			"%d homes, %d in the layout" % [homes.size(), expected.size()])
	check("%s: the post office isn't a home" % name, not homes.has(post_office))
	check("%s: run.plan is the layout's" % name, run_node.plan == layout.plan and layout.plan != null)
	check("%s: the thief spawner's steal area is the layout's" % name,
			thief_spawner.steal_area == layout.steal_area, str(thief_spawner.steal_area))
	check("%s: the thief spawner's ways in are the layout's" % name,
			thief_spawner.edges == layout.thief_edges and thief_spawner.gates == layout.thief_gates)
	var spawns := layout.elf_spawns()
	check("%s: two spawn markers" % name, spawns.size() == 2, "%d" % spawns.size())
	for elf in elves:
		if elf.player_index > spawns.size():
			continue
		var at := spawns[elf.player_index - 1].global_position
		var off := Vector2(elf.global_position.x - at.x, elf.global_position.z - at.z).length()
		check("%s: elf %d stands on its marker" % [name, elf.player_index], off < 0.1,
				"%.2f m off" % off)
	var text := (stamp.get_node("Label") as Label).text
	check("%s: the stamp ends with the display name" % name, text.ends_with(" · " + name), text)


## Marks the old counter gone for LostPackages and checks it finds
## [param counter].
func _counter_after_lost(counter: PackageCounter) -> bool:
	lost.counter = null
	lost._find_counter()
	return lost.counter == counter


## [param customers]: whether the spawner brings customers out.
## [param list_elves]: whether the elves are set on the loader's export.
func _build_board(customers := true, list_elves := true) -> void:
	board = Node3D.new()
	board.name = "TestBoard"
	loader = LayoutLoader.new()
	loader.name = "LayoutLoader"
	loader.layouts = [load(LAYOUT_A) as PackedScene, load(LAYOUT_B) as PackedScene]
	loader.save_path = SAVE_PATH
	loader.reload_on_switch = false
	board.add_child(loader)

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 24)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	board.add_child(floor_body)

	var layout_parent := Node3D.new()
	layout_parent.name = "Layout"
	board.add_child(layout_parent)
	loader.layout_parent = layout_parent

	spawner = CustomerSpawner.new()
	spawner.spawn_seed = TEST_SEED
	spawner.auto_start = customers
	board.add_child(spawner)
	lost = LostPackages.new()
	board.add_child(lost)
	thief_spawner = ThiefSpawner.new()
	thief_spawner.enabled = false
	board.add_child(thief_spawner)
	loader.thief_spawner = thief_spawner
	run_node = Run.new()
	run_node.new_run_seed = TEST_SEED
	run_node.spawner = spawner
	run_node.thief_spawner = thief_spawner
	board.add_child(run_node)
	loader.run = run_node
	results = DayResults.new()
	results.run = run_node
	results.reload_on_play_again = false
	board.add_child(results)

	elves.clear()
	for i in 2:
		var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
		elf.player_index = i + 1
		elf.position = Vector3(8 - i, 0, 8)
		board.add_child(elf)
		elves.append(elf)
		if list_elves:
			loader.elves.append(elf)
	root.add_child(board)


func _free_board() -> void:
	if is_instance_valid(board):
		root.remove_child(board)
		board.queue_free()
	board = null


func _save_b() -> void:
	var config := ConfigFile.new()
	config.set_value(LayoutLoader.SAVE_SECTION, LayoutLoader.SAVE_PATH_KEY, LAYOUT_B)
	config.set_value(LayoutLoader.SAVE_SECTION, LayoutLoader.SAVE_ID_KEY, "test_b")
	config.save(SAVE_PATH)


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
