extends GameTest
## The greybox board level: two elves and a PlayerJoin, five homes and a post
## office, the day started (BoardDay.start_now) and its first customers on doorsteps, yards inside the board, the
## package shelf by the post office door, five distinct address colours, a
## pick-up from the shelf and hand-over to that package's customer that brings
## the next customer out, everything in view of the whole-board camera, the
## edge stopping an elf, the board as the main scene, and a thief spawner
## whose ways in are clear, with a thief that steals from the real shelf and
## gets away, losing that customer. Characters standing outside a chunk must load without script errors
## (the runner fails on any).

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
## The headless window starts at 64 x 64; frame the board as on a TV.
const TV_SIZE := Vector2i(1920, 1080)


func run() -> void:
	# A run left over from another test would start the board on a later day.
	RunState.reset()
	# The yard, edge and thief checks are tuned to the Open layout, whichever
	# is the default.
	LayoutLoader.start_id = "open"
	var level := load_level(LEVEL)
	await wait_frames(1)
	root.size = TV_SIZE
	await wait_frames(5)

	# The day starts now, skipping the countdown (day_board_test covers it).
	var days := level.find_children("*", "BoardDay", true, false)
	check("has one BoardDay", days.size() == 1, "found %d" % days.size())
	if days.size() == 1:
		(days[0] as BoardDay).start_now()
	await wait_frames(3)

	# Thieves come only in the thief run at the end (starting the day turned
	# the spawner on).
	var thieves := level.find_children("*", "ThiefSpawner", true, false)
	check("has one ThiefSpawner", thieves.size() == 1, "found %d" % thieves.size())
	var thief_spawner: ThiefSpawner = thieves[0] if thieves.size() == 1 else null
	if thief_spawner:
		thief_spawner.enabled = false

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
	var post_office := level.get_tree().get_first_node_in_group(&"post_office") as GreyboxHome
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
	var spawner := level.find_children("*", "CustomerSpawner", true, false)
	check("has a CustomerSpawner", spawner.size() == 1, "found %d" % spawner.size())
	# The first phase of the day's waiting count (waiting_count with no phases).
	var waiting := 3
	if spawner.size() == 1:
		var first: CustomerSpawner = spawner[0]
		waiting = first.phase_waiting[0] if not first.phase_waiting.is_empty() else first.waiting_count
	check("the spawner brings out %d customers" % waiting, customers.size() == waiting,
			"found %d" % customers.size())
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
		check("%s shows no package icon (the patience ring says it)" % customer.name,
				customer.wants_package() and not customer.get_node("Wanted").visible)
		check("%s stands on a doorstep" % customer.name, best < 0.5,
				"%.2f m from %s's doorstep" % [best, nearest.name if nearest else "none"])
		if nearest:
			used_doorsteps[nearest] = true
	check("customers are on different doorsteps", used_doorsteps.size() == customers.size(),
			"%d doorsteps for %d customers" % [used_doorsteps.size(), customers.size()])
	check("no customer at the post office", not used_doorsteps.has(post_office))

	# Every yard stays inside the board, and the post office has none.
	var board_edge := level.get_node("BoardEdge") as BoardEdge
	var half := board_edge.size * 0.5
	for home in homes:
		if not home.has_yard:
			continue
		check("%s has a deep yard" % home.name, home.yard_depth >= 3.5, "%.2f m" % home.yard_depth)
		for corner_x: float in [-0.5, 0.5]:
			var back := home.to_global(Vector3(home.width * corner_x, 0, -home.depth))
			check("%s's back wall is on the board" % home.name,
					absf(back.x) < half.x and absf(back.z) < half.y, "corner %s" % back)
			var corner := home.to_global(Vector3(home.width * corner_x, 0, home.yard_depth))
			check("%s's yard is inside the board" % home.name,
					absf(corner.x) < half.x - 0.5 and absf(corner.z) < half.y - 0.5, "corner %s" % corner)
	if post_office:
		check("the post office has no yard", not post_office.has_yard)

	# The package shelf sits by the post office door, wired to the spawner,
	# with a package for each waiting customer.
	var shelves := level.find_children("*", "PackageShelf", true, false)
	check("has a package shelf", shelves.size() == 1, "found %d" % shelves.size())
	check("and no package pile", level.find_children("*", "PackagePile", true, false).is_empty())
	var shelf: PackageShelf = shelves[0] if shelves.size() == 1 else null
	if shelf and post_office:
		var door := post_office.get_doorstep().global_position
		check("the shelf is within 3 m of the post office door", shelf.global_position.distance_to(door) < 3.0,
				"%.2f m" % shelf.global_position.distance_to(door))
	if shelf:
		check("the shelf is wired to the spawner", shelf.spawner != null and spawner.size() == 1
				and shelf.spawner == spawner[0])
		var on_shelf := shelf.packages().filter(func(p: Package) -> bool: return p != null)
		check("a package on the shelf per waiting customer", on_shelf.size() == customers.size(),
				"%d for %d" % [on_shelf.size(), customers.size()])

	# Five bold, distinct address colours, none an elf's colour.
	var colors: Array[Color] = []
	for home in homes:
		if home != post_office:
			colors.append(home.address_color())
	var distinct := true
	for i in colors.size():
		for j in range(i + 1, colors.size()):
			if _color_distance(colors[i], colors[j]) < 0.3:
				distinct = false
		for elf in elves:
			if _color_distance(colors[i], elf.color) < 0.3:
				distinct = false
	check("five distinct address colours, none an elf's", colors.size() == 5 and distinct, str(colors))
	var deliveries := level.find_children("*", "BoardDeliveries", true, false)
	check("has a BoardDeliveries", deliveries.size() == 1, "found %d" % deliveries.size())
	var scores := level.find_children("*", "BoardScore", true, false)
	check("has a BoardScore", scores.size() == 1, "found %d" % scores.size())
	var score_display: BoardScore = scores[0] if scores.size() == 1 else null
	if score_display:
		check("the BoardScore is wired to deliveries and the spawner",
				score_display.deliveries != null and score_display.spawner != null,
				"%s, %s" % [score_display.deliveries, score_display.spawner])
		check("the score starts at 0", score_display.score_text() == "Score 0", score_display.score_text())

	# Player 1 takes a customer's package off the shelf, hands it over to that
	# customer, and the next customer comes out after the spawner's delay.
	if shelf and customers.size() > 0 and deliveries.size() == 1 and spawner.size() == 1:
		var results: Array = []
		deliveries[0].delivered.connect(func(result: String, _home: Node3D, _at: Vector3) -> void:
			results.append(result))
		var p1 := elves[0]
		var home_spot := p1.global_position
		var customer := customers[0]
		var their_home := SoftLock.home_of(customer)
		var theirs: Package = null
		for package in shelf.packages():
			if package and package.address == their_home:
				theirs = package
		check("the shelf holds the customer's package", theirs != null)
		if theirs:
			p1.global_position = Vector3(theirs.global_position.x, 0, shelf.global_position.z + 0.7)
		await wait_frames(2)
		_key(KEY_SPACE, true)
		await wait_frames(2)
		_key(KEY_SPACE, false)
		await wait_frames(2)
		check("player 1 takes the customer's package off the shelf",
				p1.is_carrying() and p1.carried_package() == theirs)
		# Out from the customer's home, so the elf stands in front of them.
		var out := customer.global_position - their_home.global_position
		out = Vector3(out.x, 0, out.z).normalized()
		p1.global_position = customer.global_position + out * 0.9
		p1.look_at(Vector3(customer.global_position.x, p1.global_position.y, customer.global_position.z))
		await wait_frames(2)
		_key(KEY_SPACE, true)
		await wait_seconds(p1.hand_over_time + 0.3)
		_key(KEY_SPACE, false)
		await wait_frames(2)
		check("holding at the doorstep hands it over", customer.has_package and not p1.is_carrying(),
				"has_package %s, carrying %s" % [customer.has_package, p1.is_carrying()])
		check("the hand-over is graded", results == ["handed_over"], str(results))
		if score_display:
			await wait_frames(2)
			var wanted := "Score %d" % deliveries[0].score
			check("the score display shows the hand-over's points", deliveries[0].score
					== deliveries[0].points.handed_over and score_display.score_text() == wanted,
					"\"%s\", score %d" % [score_display.score_text(), deliveries[0].score])
			check("missed is hidden while 0", score_display.missed_text() == "",
					score_display.missed_text())
		await wait_seconds(spawner[0].respawn_delay + 0.5)
		var now_waiting := 0
		for node in level.get_tree().get_nodes_in_group("characters"):
			var character := node as Character
			if character and character.wants_package():
				now_waiting += 1
		check("a new customer comes out after the delay", now_waiting == waiting,
				"%d waiting" % now_waiting)
		p1.global_position = home_spot
		p1.rotation = Vector3.ZERO
		await wait_frames(2)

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

	if thief_spawner and shelf and spawner.size() == 1:
		await _thief_run(level, thief_spawner, shelf, spawner[0], deliveries[0] if deliveries.size() == 1 else null)

	# The board is the game's main scene.
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	check("main scene is the board", main_scene == LEVEL or ResourceLoader.get_resource_uid(LEVEL) == ResourceUID.text_to_id(main_scene),
			"main scene %s" % main_scene)


## The spawner's ways in are clear of the world, and a thief started by hand
## from its first way in steals from the shelf and gets away with it.
func _thief_run(level: Node, thieves: ThiefSpawner, shelf: PackageShelf, customers: CustomerSpawner,
		deliveries: BoardDeliveries) -> void:
	check("as many edges as gates", thieves.edges.size() == thieves.gates.size() and thieves.edges.size() > 0,
			"%d edges, %d gates" % [thieves.edges.size(), thieves.gates.size()])
	var thief_scene := thieves.thief_scene.instantiate() as BoardThief
	var stand_off := thief_scene.shelf_stand_off
	thief_scene.free()
	var stands: Array[Vector3] = []
	for i in shelf.slot_count:
		stands.append(shelf.slot_position(i) + shelf.global_basis.z.normalized() * stand_off)
	var area := thieves.world_steal_area()
	var space := (level as Node3D).get_world_3d().direct_space_state
	var blocked: Array[String] = []
	for i in thieves.gates.size():
		var edge := thieves.to_global(thieves.edges[i])
		var gate := thieves.to_global(thieves.gates[i])
		if not area.grow(0.01).has_point(Vector2(gate.x, gate.z)):
			blocked.append("gate %d outside the steal area" % i)
		if not _clear(space, edge, gate):
			blocked.append("edge %d to its gate" % i)
		for j in stands.size():
			if not _clear(space, gate, stands[j]):
				blocked.append("gate %d to slot %d" % [i, j])
		for j in thieves.gates.size():
			if j != i and not _clear(space, gate, thieves.to_global(thieves.gates[j])):
				blocked.append("gate %d to gate %d" % [i, j])
	check("every way in, to the shelf and between gates is clear", blocked.is_empty(), str(blocked))

	# Patience off, so only the thief can lose a customer.
	customers.patience_enabled = false
	var missed_before := customers.missed
	var results: Array[String] = []
	if deliveries:
		deliveries.delivered.connect(func(result: String, _home: Node3D, _at: Vector3) -> void:
			results.append(result))
	var thief := thieves.thief_scene.instantiate() as BoardThief
	thieves.add_child(thief)
	var gone := [false]
	thief.gone.connect(func() -> void: gone[0] = true)
	thief.start(thieves.to_global(thieves.edges[0]), thieves.to_global(thieves.gates[0]), area)
	var stolen: Package = null
	for i in 30 * FPS:
		stolen = thief.carried_package()
		if stolen:
			break
		await wait_frames(1)
	check("the thief takes a package from the shelf", stolen != null and stolen.address != null)
	var home: GreyboxHome = stolen.address if stolen else null
	var victim: Character = null
	for character in customers.waiting_customers():
		if SoftLock.home_of(character) == home:
			victim = character
	check("its customer is waiting", victim != null)
	for i in 30 * FPS:
		if gone[0]:
			break
		await wait_frames(1)
	await wait_frames(2)
	check("it gets away", gone[0] and not is_instance_valid(stolen))
	check("its customer gives up and is missed", customers.missed == missed_before + 1
			and is_instance_valid(victim) and not victim.wants_package(),
			"missed %d, was %d" % [customers.missed, missed_before])
	check("the getaway is graded", results.has("stolen"), str(results))


## True if nothing on the world layer is between [param from] and [param to], 1 m up.
func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP, to + Vector3.UP, 1)
	return space.intersect_ray(query).is_empty()


func _color_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
