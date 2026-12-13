extends GameTest
## The greybox board level: two elves and a PlayerJoin, five homes and a post
## office with customers on three doorsteps, everything in view of the
## whole-board camera, the edge stopping an elf, and the board as the main
## scene. Characters standing outside a chunk must load without script errors
## (the runner fails on any).

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
## The headless window starts at 64 x 64; frame the board as on a TV.
const TV_SIZE := Vector2i(1920, 1080)


func run() -> void:
	var level := load_level(LEVEL)
	await wait_frames(1)
	root.size = TV_SIZE
	await wait_frames(5)

	# Two elves, players 1 and 2, and something to give them controllers.
	var elves: Array[Elf] = []
	for node in level.get_tree().get_nodes_in_group("players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("two elves in group players", elves.size() == 2, "found %d" % elves.size())
	if elves.size() == 2:
		check("elves are players 1 and 2", elves[0].player_index == 1 and elves[1].player_index == 2,
				"indices %d, %d" % [elves[0].player_index, elves[1].player_index])
	var joins := level.find_children("*", "PlayerJoin", true, false)
	check("has a PlayerJoin", joins.size() == 1, "found %d" % joins.size())

	# Five homes and a post office, and three customers on doorsteps.
	var homes: Array[GreyboxHome] = []
	for node in level.find_children("*", "GreyboxHome", true, false):
		homes.append(node)
	var post_office := level.get_node_or_null("PostOffice") as GreyboxHome
	check("has a post office", post_office != null)
	check("five homes and a post office", homes.size() == 6, "found %d" % homes.size())

	var customers: Array[Character] = []
	var bystanders := 0
	for node in level.get_tree().get_nodes_in_group("characters"):
		var character := node as Character
		if character == null:
			continue
		if character.is_customer:
			customers.append(character)
		else:
			bystanders += 1
	check("three customers", customers.size() == 3, "found %d" % customers.size())
	check("three bystanders", bystanders == 3, "found %d" % bystanders)
	var used_doorsteps := {}
	for customer in customers:
		var nearest: GreyboxHome = null
		var best := INF
		for home in homes:
			var d := customer.global_position.distance_to(home.get_doorstep().global_position)
			if d < best:
				best = d
				nearest = home
		check("%s stands on a doorstep" % customer.name, best < 0.5,
				"%.2f m from %s's doorstep" % [best, nearest.name if nearest else "none"])
		if nearest:
			used_doorsteps[nearest] = true
	check("customers are on three different doorsteps", used_doorsteps.size() == 3,
			"%d doorsteps" % used_doorsteps.size())

	# Whole board: both elves, the post office and every home are in view,
	# including the post office's roof ridge at the back.
	var rig := level.get_node("BoardCamera") as BoardCamera
	check("camera starts on the whole board", rig.mode == BoardCamera.Mode.WHOLE_BOARD)
	var camera := rig.camera
	for elf in elves:
		check("%s in view" % elf.name, camera.is_position_in_frustum(elf.global_position))
	for home in homes:
		check("%s in view" % home.name, camera.is_position_in_frustum(home.global_position))
	if post_office:
		var ridge := post_office.to_global(Vector3(0, post_office.wall_height + post_office.roof_height,
				-post_office.depth * 0.5))
		check("post office roof in view", camera.is_position_in_frustum(ridge), "ridge at %s" % ridge)

	# Holding A for 8 s takes player 1 to the left edge and no further.
	var edge := level.get_node("BoardEdge") as BoardEdge
	var elf1 := elves[0]
	var start := elf1.global_position
	_key(KEY_A, true)
	await wait_seconds(8.0)
	_key(KEY_A, false)
	var x := elf1.global_position.x
	check("player 1 reaches the left edge", x < -edge.size.x * 0.5 + 1.0,
			"x %.2f from %.2f (edge at %.1f)" % [x, start.x, -edge.size.x * 0.5])
	check("player 1 stays on the board", x > -edge.size.x * 0.5, "x %.2f" % x)

	# The board is the game's main scene.
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	check("main scene is the board", main_scene == LEVEL or ResourceLoader.get_resource_uid(LEVEL) == ResourceUID.text_to_id(main_scene),
			"main scene %s" % main_scene)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
