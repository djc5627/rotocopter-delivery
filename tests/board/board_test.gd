extends GameTest
## The greybox board level (Wild): two elves and a PlayerJoin, three homes and a post
## office room, the day started (Day.start_now) and its first customers
## a step out from the door showing the item they want, open cottages
## (no yard or mailbox) whose lawns stay inside the board, three
## distinct address colours, packing and delivering (player 1 takes
## a waiting customer's item from its bin, puts it on the packing table, holds
## Use until it's sealed with one wood, takes the box off the counter and hands it over to that
## customer, with no new customer until the next wave), everything in view of the
## whole-board camera, the edge stopping an elf, the board as the main scene,
## and a thief spawner whose ways in are clear, with a thief that steals a box
## from the real counter and gets away without losing a customer. Characters
## placed straight in a layout must load without script errors (the runner
## fails on any).

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
## The headless window starts at 64 x 64; frame the board as on a TV.
const TV_SIZE := Vector2i(1920, 1080)
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## About half as wide as the raider's body, for its ways in (m).
const RAIDER_RADIUS := 0.35
const BLOCKING_MASK := 1 | (1 << 7)  # world and fences
## Open ground on Wild's village side, where player 1 starts the edge walk.
const OPEN_GROUND := Vector3(-2, 0, 1.6)


func run() -> void:
	# A run left over from another test would start the board on a later day.
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(1)
	root.size = TV_SIZE
	await wait_frames(5)

	# The day starts now, skipping the countdown (day_board_test covers it).
	var days := level.find_children("*", "Day", true, false)
	check("has one Day", days.size() == 1, "found %d" % days.size())
	if days.size() == 1:
		(days[0] as Day).start_now()
	# The first wave comes some way into the day: bring it out now.
	for found in level.find_children("*", "CustomerSpawner", true, false):
		_pull_first_wave(found as CustomerSpawner)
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

	# Wild's three homes and a post office room, and three customers on doorsteps.
	var homes: Array[Home] = []
	for node in level.find_children("*", "Home", true, false):
		homes.append(node)
	var post_office := level.get_tree().get_first_node_in_group(&"post_office") as Node3D
	check("has a post office room", post_office != null and not (post_office is Home))
	check("three homes", homes.size() == 3, "found %d" % homes.size())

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
	# The first wave's size (waiting_count with no waves), capped by the homes.
	var waiting := 3
	var items: Array[DeliveryItem] = []
	if spawner.size() == 1:
		var first: CustomerSpawner = spawner[0]
		waiting = first.wave_sizes[0] if not first.wave_sizes.is_empty() else first.waiting_count
		waiting = mini(waiting, first.get_homes().size())
		items = first.items
	check("customers order items", not items.is_empty())
	check("the spawner brings out %d customers" % waiting, customers.size() == waiting,
			"found %d" % customers.size())
	check("no bystanders", bystanders == 0, "found %d" % bystanders)
	# Their bubbles show once they have hopped out of the door.
	await until(func() -> bool: return customers.all(func(c: Character) -> bool: return not c.is_coming_out()), 3.0)
	var used_doorsteps := {}
	for customer in customers:
		var nearest: Home = null
		var best := INF
		for home in homes:
			var d := customer.global_position.distance_to(home.customer_spot().origin)
			if d < best:
				best = d
				nearest = home
		check("%s shows the item it wants" % customer.name, customer.wants_package()
				and items.has(customer.wanted_item) and customer.shows_wanted_icon(),
				"wants %s" % [customer.wanted_item.id if customer.wanted_item else &"anything"])
		check("%s stands at a customer spot" % customer.name, best < 0.5,
				"%.2f m from %s's customer spot" % [best, nearest.name if nearest else "none"])
		if nearest:
			used_doorsteps[nearest] = true
	check("customers are at different homes", used_doorsteps.size() == customers.size(),
			"%d homes for %d customers" % [used_doorsteps.size(), customers.size()])

	# The cottages stand open: no fence or mailbox, an invisible lawn about
	# 3 m deep in front, and the lawn stays inside the board.
	var board_edge := level.get_node("BoardEdge") as BoardEdge
	var half := board_edge.size * 0.5
	for home in homes:
		check("%s is open (no yard, no mailbox)" % home.name,
				not home.has_yard and not home.has_mailbox and home.get_mailbox() == null,
				"has_yard %s, has_mailbox %s" % [home.has_yard, home.has_mailbox])
		check("%s has a lawn about 3 m deep" % home.name, home.yard_depth >= 3.0,
				"%.2f m" % home.yard_depth)
		for corner_x: float in [-0.5, 0.5]:
			var back := home.to_global(Vector3(home.width * corner_x, 0, -home.depth))
			check("%s's back wall is on the board" % home.name,
					absf(back.x) < half.x and absf(back.z) < half.y, "corner %s" % back)
			var corner := home.to_global(Vector3(home.width * corner_x, 0, home.yard_depth))
			check("%s's lawn is inside the board" % home.name,
					absf(corner.x) < half.x - 0.5 and absf(corner.z) < half.y - 0.5, "corner %s" % corner)

	# The post office room: a packing table and two empty counters.
	var counters := level.find_children("*", "PackageCounter", true, false)
	var tables := level.find_children("*", "PackingTable", true, false)
	check("two counters and a packing table", counters.size() == 2 and tables.size() == 1,
			"%d counters, %d tables" % [counters.size(), tables.size()])
	var counter: PackageCounter = counters[0] if counters.size() == 2 else null
	var table: PackingTable = tables[0] if tables.size() == 1 else null
	for each: PackageCounter in counters:
		var on_counter := each.packages().filter(func(p: Package) -> bool: return p != null)
		check("%s starts empty" % each.name, on_counter.is_empty(), "%d boxes" % on_counter.size())

	# Three bold, distinct address colours, none an elf's colour.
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
	check("three distinct address colours, none an elf's", colors.size() == 3 and distinct, str(colors))
	var deliveries := level.find_children("*", "Deliveries", true, false)
	check("has a Deliveries", deliveries.size() == 1, "found %d" % deliveries.size())
	var scores := level.find_children("*", "Hud", true, false)
	check("has a Hud", scores.size() == 1, "found %d" % scores.size())
	var score_display: Hud = scores[0] if scores.size() == 1 else null
	if score_display:
		check("the Hud is wired to deliveries and the spawner",
				score_display.deliveries != null and score_display.spawner != null,
				"%s, %s" % [score_display.deliveries, score_display.spawner])
		check("the money starts at $0", score_display.score_text() == "$0", score_display.score_text())

	# Player 1 seals what a customer wants at the table, takes the box off the counter, hands it over to
	# that customer, and the next customer comes out after the spawner's delay.
	if counter and table and customers.size() > 0 and deliveries.size() == 1 and spawner.size() == 1:
		var results: Array = []
		deliveries[0].delivered.connect(func(result: String, _home: Node3D, _at: Vector3) -> void:
			results.append(result))
		var p1 := elves[0]
		var home_spot := p1.global_position
		var customer := customers[0]
		var their_home := Home.of_customer(customer)
		var theirs := await _pack_order(level, p1, customer.wanted_item, table, counter)
		check("player 1 carries a packed box of the customer's item", theirs != null
				and p1.carried_package() == theirs and theirs.packed and theirs.item == customer.wanted_item)
		# Out from the customer's home, so the elf stands in front of them.
		var out := customer.global_position - their_home.global_position
		out = Vector3(out.x, 0, out.z).normalized()
		p1.global_position = customer.global_position + out * 0.9
		p1.look_at(Vector3(customer.global_position.x, p1.global_position.y, customer.global_position.z))
		await wait_frames(2)
		_key(KEY_SPACE, true)
		await wait_seconds(0.3)
		_key(KEY_SPACE, false)
		await wait_frames(2)
		check("holding at the doorstep hands it over", customer.has_package and not p1.is_carrying(),
				"has_package %s, carrying %s" % [customer.has_package, p1.is_carrying()])
		check("the hand-over is graded", results == ["handed_over"], str(results))
		if score_display:
			await wait_frames(2)
			var wanted := "$%d" % deliveries[0].score
			check("the money display shows the hand-over's pay", deliveries[0].score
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
		check("serving doesn't bring a new customer before the next wave", now_waiting == waiting - 1,
				"%d waiting, %d before; %.1f s in, next wave at %s" % [now_waiting, waiting,
				spawner[0]._elapsed, spawner[0].wave_times])
		p1.global_position = home_spot
		p1.rotation = Vector3.ZERO
		await wait_frames(2)

	# Zoomed in: both elves, the post office and every home are in view,
	# including the post office's back corners and its order board.
	var rig := level.get_node("CameraRig") as CameraRig
	check("camera starts in zoom to fit", rig.mode == CameraRig.Mode.ZOOM_TO_FIT)
	var camera := rig.camera
	for elf in elves:
		check("%s in view" % elf.name, camera.is_position_in_frustum(elf.global_position))
	for home in homes:
		check("%s in view" % home.name, camera.is_position_in_frustum(home.global_position))
	if post_office:
		for corner_x: float in [-3.5, 3.5]:
			var corner := post_office.to_global(Vector3(corner_x, 0.8, -2.0))
			check("post office back corner in view", camera.is_position_in_frustum(corner), "at %s" % corner)

	# Holding A for 8 s takes player 1 to the left edge and no further, from
	# open ground (through the town, clear of its cottages).
	var edge := level.get_node("BoardEdge") as BoardEdge
	var elf1 := elves[0]
	elf1.global_position = OPEN_GROUND
	elf1.rotation = Vector3.ZERO
	await wait_frames(2)
	var start := elf1.global_position
	_key(KEY_A, true)
	await wait_seconds(8.0)
	_key(KEY_A, false)
	var x := elf1.global_position.x
	check("player 1 reaches the left edge", x < -edge.size.x * 0.5 + 1.0,
			"x %.2f from %.2f (edge at %.1f)" % [x, start.x, -edge.size.x * 0.5])
	check("player 1 stays on the board", x > -edge.size.x * 0.5, "x %.2f" % x)

	if thief_spawner and counter and spawner.size() == 1:
		await _thief_run(level, thief_spawner, counter, spawner[0], deliveries[0] if deliveries.size() == 1 else null)

	# The board is the game's main scene.
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	check("main scene is the board", main_scene == LEVEL or ResourceLoader.get_resource_uid(LEVEL) == ResourceUID.text_to_id(main_scene),
			"main scene %s" % main_scene)


## Player 1 takes one [param item] from its bin (the test puts it there), puts it
## in the box on [param table], holds Use until it's sealed and takes
## the package off [param counter]. Returns the
## box in its arms (null if a step failed; each step is checked).
func _pack_order(level: Node, p1: Elf, item: DeliveryItem, table: PackingTable,
		counter: PackageCounter) -> Package:
	# Gathering is covered by box_loop_test: start with one in the bin.
	var bin := (table.get_parent().get_node(^"DepositZone") as DepositZone).bin_for(item)
	check("there's a bin for %s" % item.id, bin != null)
	if bin == null:
		return null
	bin.deposit(1)
	p1.global_position = bin.global_position + Vector3(0, 0, 0.75)
	p1.look_at(bin.global_position)
	await wait_frames(2)
	await _press()
	var held := p1.carried_package()
	check("player 1 takes it out of its bin", held != null and held.item == item and bin.stock() == 0,
			"carrying %s, %d in the bin" % [held, bin.stock()])
	var wood := table.get_parent().get_node(^"WoodBin") as ItemBin
	wood.deposit(1)
	var wood_before := wood.stock()

	# Beside the table (the gap in front of it is the elf's width).
	var table_shape := table.get_node("Body/Shape") as CollisionShape3D
	var half_width := (table_shape.shape as BoxShape3D).size.x * 0.5
	var at_table := table.to_global(Vector3(-(half_width + 0.45), 0, 0))
	check("the spot beside the table is clear", _spot_clear(level, p1, at_table), "%s" % at_table)
	p1.global_position = at_table
	p1.look_at(Vector3(table.global_position.x, at_table.y, table.global_position.z))
	await wait_frames(2)
	await _press()
	var box := table.current()
	check("player 1 puts it on the packing table", not p1.is_carrying() and box != null and box.is_pile()
			and box.contents() == ([item] as Array[DeliveryItem]), "carrying %s" % p1.is_carrying())
	if box == null:
		return null
	_key(KEY_F, true)
	await wait_seconds(table.seal_time + 0.2)
	_key(KEY_F, false)
	await wait_frames(2)
	check("holding Use boxes it up there, for no wood", box.is_sealed() and box.item == item and table.current() == box
			and wood.stock() == wood_before, "%d wood, was %d" % [wood.stock(), wood_before])

	await _press()
	check("player 1 takes the package off the table", p1.carried_package() == box and table.is_empty())
	p1.global_position = Vector3(counter.slot_position(0).x, 0, counter.global_position.z + 0.75)
	p1.look_at(Vector3(p1.global_position.x, 0, counter.global_position.z))
	await wait_frames(2)
	await _press()
	check("puts it on the counter", not p1.is_carrying() and counter.packages().has(box))
	await _press()
	check("player 1 takes the box off the counter", p1.carried_package() == box
			and not counter.packages().has(box))
	return p1.carried_package()


## A tap of player 1's action key.
func _press() -> void:
	_key(KEY_SPACE, true)
	await wait_frames(2)
	_key(KEY_SPACE, false)
	await wait_frames(2)
	await after_grab()


## True if [param elf]'s body fits at [param point] without touching the
## world or fences.
func _spot_clear(level: Node, elf: Elf, point: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = (elf.get_node("Shape").shape as CapsuleShape3D).radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.collision_mask = BLOCKING_MASK
	params.transform = Transform3D(Basis(), point + Vector3(0, 0.5, 0))
	return (level as Node3D).get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


## The spawner's ways in are clear of the world, and a thief started by hand
## from its first way in steals a box from the counter and gets away with it,
## losing no customer (a box has no address).
func _thief_run(level: Node, thieves: ThiefSpawner, counter: PackageCounter, customers: CustomerSpawner,
		deliveries: Deliveries) -> void:
	check("as many edges as gates", thieves.edges.size() == thieves.gates.size() and thieves.edges.size() > 0,
			"%d edges, %d gates" % [thieves.edges.size(), thieves.gates.size()])
	var thief_scene := thieves.thief_scene.instantiate() as Thief
	var stand_off := thief_scene.shelf_stand_off
	thief_scene.free()
	var stands: Array[Vector3] = []
	# It only raids the counters, so that's what the steal area must cover.
	var area := thieves.world_steal_area()
	var outside: Array[Vector3] = []
	for each: PackageCounter in get_nodes_in_group(&"package_counters"):
		for i in each.slot_count:
			var slot := each.slot_position(i)
			stands.append(slot + each.global_basis.z.normalized() * stand_off)
			if not area.has_point(Vector2(slot.x, slot.z)):
				outside.append(slot)
	check("every counter slot is in the steal area", stands.size() == 4 and outside.is_empty(), str(outside))
	var space := (level as Node3D).get_world_3d().direct_space_state
	var blocked: Array[String] = []
	for i in thieves.gates.size():
		var edge := thieves.to_global(thieves.edges[i])
		var gate := thieves.to_global(thieves.gates[i])
		if not _clear(space, edge, gate):
			blocked.append("edge %d to its gate" % i)
		for j in stands.size():
			if not _clear(space, gate, stands[j]):
				blocked.append("gate %d to slot %d" % [i, j])
		for j in thieves.gates.size():
			if j != i and not _clear(space, gate, thieves.to_global(thieves.gates[j])):
				blocked.append("gate %d to gate %d" % [i, j])
	check("every way in, to the counter and between gates is clear", blocked.is_empty(), str(blocked))

	# A packed box on the counter for it to steal.
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.item = customers.items[0] if not customers.items.is_empty() else null
	box.packed = true
	check("a packed box goes on the counter", counter.add_package(box))
	var missed_before := customers.missed
	var results: Array[String] = []
	if deliveries:
		deliveries.delivered.connect(func(result: String, _home: Node3D, _at: Vector3) -> void:
			results.append(result))
	var thief := thieves.thief_scene.instantiate() as Thief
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
	check("the thief takes the box from the counter", stolen != null and stolen == box
			and not counter.packages().has(box))
	for i in 30 * FPS:
		if gone[0]:
			break
		await wait_frames(1)
	await wait_frames(2)
	check("it gets away", gone[0] and not is_instance_valid(box))
	check("the getaway is graded", results.has("stolen"), str(results))
	check("no customer is lost for a box", customers.missed == missed_before,
			"missed %d, was %d" % [customers.missed, missed_before])


## True if something as wide as the raider gets straight from [param from] to [param to] without
## touching anything on the world layer, 1 m up.
func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RAIDER_RADIUS
	query.shape = ball
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP)
	query.motion = to - from
	return space.cast_motion(query)[0] >= 1.0


func _color_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## Moves [param spawner]'s waves earlier so the first is due now (the gaps
## between waves stay), instead of waiting out its delay. Returns how many
## seconds they moved.
func _pull_first_wave(spawner: CustomerSpawner) -> float:
	var times := spawner.wave_times.duplicate()
	if times.is_empty():
		return 0.0
	var shift := times[0]
	for i in times.size():
		times[i] -= shift
	spawner.wave_times = times
	return shift
