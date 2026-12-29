extends GameTest
## A customer whose patience runs out goes home (Character.go_home, Home.let_in): they turn
## to the door and stomp in over go_home_time in three hops, only the visual moving, and
## are freed. The home is taken until then and free after. The door is open for them and
## shut at the end, and the slam squashes the house's look, not its collision. From the
## first stomp nothing hits, serves, blocks or nags for them; each of those is seen to work
## on a waiting customer first. One who's knocked down goes only once up. The door still
## open from coming out, the home freed, the day stopped or somebody waiting for the home
## break nothing. Builds its own scenes: mushroom homes turned 70 degrees, and a spawner.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEM := "res://data/items/fishbowl.tres"
const OTHER_ITEM := "res://data/items/lamp.tres"
const TURN := 70.0
## A go_home_time long enough to do things in.
const SLOW := 8.0
## Frames a timing may be off by.
const SLACK := 2

var world: Node3D
var home: Home
var spawner: CustomerSpawner
var customer: Character
var visual: Node3D
var results: Array[String] = []


func run() -> void:
	await _test_way_in()
	await _test_from_the_first_stomp()
	await _test_throw()
	await _test_grab()
	await _test_wrong()
	await _test_knocked_down()
	await _test_door_still_open()
	await _test_home_freed()
	await _test_home_freed_then_spawn()
	await _test_day_stops()
	await _test_next_customer()
	await _test_block_home()
	world.free()


func _test_way_in() -> void:
	await _start()
	# Not a whole number of frames, so it isn't back at rest by itself on the last one.
	home.slam_squash_time = 0.26
	var spot := customer.global_position
	var door := home.door_position()
	var walls := _part("Walls")
	var walls_rest := walls.transform
	var step_rest := _part("Step").transform
	var door_rest := MushroomHouse.door_transform(home, 0.0)
	var collision := home.get_wall_shape().global_transform
	Sfx.reset()
	check("setup: they leave", await _until_going())
	check("leaving calls out, once", Sfx.play_count(&"customer_nag") == 1, "%d" % Sfx.play_count(&"customer_nag"))
	var frames := 0
	var heights: Array[float] = []
	var fists: Array[float] = []
	var taken := true
	var body_moved := 0.0
	var widest := 0.0
	var turned_at := -1
	var moved_before_turning := 0.0
	var last_seen := INF
	var smallest := INF
	var door_early := 1.0
	while is_instance_valid(customer) and frames < 5 * FPS:
		taken = taken and home.customer == customer and spawner._free_homes().is_empty()
		body_moved = maxf(body_moved, customer.global_position.distance_to(spot))
		widest = maxf(widest, home.door_open_amount())
		var facing := (-customer.global_basis.z).angle_to(flat(door - spot))
		if turned_at < 0:
			if facing < 0.02:
				turned_at = frames
			else:
				moved_before_turning = maxf(moved_before_turning, _apart(visual.global_position, spot))
		if visual.visible:
			heights.append(visual.global_position.y - spot.y)
			fists.append((customer.get_node("Visual/Fist") as Node3D).position.y)
			last_seen = _apart(visual.global_position, door)
			smallest = visual.scale.y
			if frames > (customer.go_home_turn_time + home.door_open_time) * FPS:
				door_early = minf(door_early, home.door_open_amount())
		await physics_frame
		frames += 1
	check("in and freed after go_home_time", absi(frames - roundi(_go_home_time() * FPS)) <= SLACK, "%d frames" % frames)
	check("the home is taken until then", taken)
	check("and its door is shut", home.door_open_amount() == 0.0 and widest == 1.0,
			"%.2f, %.2f at most" % [home.door_open_amount(), widest])
	check("the door stays wide open while they can be seen", door_early == 1.0, "%.2f" % door_early)
	var least := home.squash_amount()
	await wait_frames(SLACK)
	check("then the home is free", spawner._free_homes() == [home] and home.customer == null)
	check("missed once, and the day is done", spawner.missed == 1 and spawner.customers_left() == 0)
	check("they turn to the door before they set off", turned_at > 0 and moved_before_turning < 0.02,
			"frame %d, %.2f m" % [turned_at, moved_before_turning])
	check("three hops", _peaks(heights) == 3, "%d" % _peaks(heights))
	check("fists up and down with each", _peaks(fists) == 3 and fists.max() - fists.min() > 0.3,
			"%d times, %.2f m" % [_peaks(fists), fists.max() - fists.min()])
	check("the visual gets to the door, small", last_seen < 0.1 and smallest < 0.45,
			"%.2f m from it, scale %.2f" % [last_seen, smallest])
	check("the body stays put", body_moved < 0.02, "%.3f m" % body_moved)

	var lowest := 1.0
	var still := true
	for i in ceili(home.slam_squash_time * FPS) + SLACK:
		least = minf(least, home.squash_amount())
		lowest = minf(lowest, walls.transform.basis.y.length() / walls_rest.basis.y.length())
		still = still and home.get_wall_shape().global_transform == collision \
				and _part("Step").transform == step_rest
		await physics_frame
	check("the slam squashes the house by slam_squash", absf(1.0 - lowest - home.slam_squash) < 0.01
			and is_equal_approx(least, lowest), "to %.2f" % lowest)
	check("not its collision or doorstep", still)
	check("and it comes back exactly", walls.transform == walls_rest and home.squash_amount() == 1.0
			and _part("Door").transform == door_rest and not home.is_physics_processing())


func _test_from_the_first_stomp() -> void:
	await _start()
	customer.go_home_time = SLOW
	var zone := customer.get_node("BonkZone") as Area3D
	check("waiting: they can be hit, and show a bubble", customer.collision_layer != 0 and zone.collision_layer != 0
			and customer.shows_wanted_icon())
	var layers := [-1, -1]
	spawner.customer_gave_up.connect(func(who: Character, _h: Home) -> void:
		layers[0] = who.collision_layer
		layers[1] = zone.collision_layer)
	await _until_going()
	check("the moment they go nothing can hit them", layers == [0, 0], "layers %s" % [layers])
	check("no bubble, no ticket, not waiting", not customer.shows_wanted_icon() and not customer.wants_package()
			and spawner.waiting_customers().is_empty())
	var nags := [0]
	customer.nag.nagged.connect(func() -> void: nags[0] += 1)
	customer.nag._left = 0.1
	await wait_seconds(1.0)
	check("no nag", nags[0] == 0 and not customer.nag.is_jumping())

	var bonks := [0]
	customer.bonked.connect(func(_p: Package, _at: Vector3, _v: Vector3) -> void: bonks[0] += 1)
	var knocked := customer.bonk(null, customer.global_position, Vector3.BACK * 8.0)
	customer.shake_head()
	var mail := _package(ITEM)
	customer.serve_by_mailbox(mail)
	mail.free()
	customer.go_home(Vector3.ZERO)
	check("a hit, a shake and a parcel by mail do nothing", not knocked and bonks[0] == 0
			and not customer.is_shaking_head() and not customer.has_package and customer.is_going_home()
			and customer.get_node_or_null("Ragdoll") == null, "state %d" % customer.state)
	check("nor can a thief lose them again", not spawner.lose_customer(home) and spawner.missed == 1)


## The same throw at someone waiting, and at someone on their way in.
func _test_throw() -> void:
	for going: bool in [false, true]:
		await _start(false, 1000.0 if not going else 0.5)
		customer.go_home_time = SLOW
		if going:
			await _until_going()
		var hit: Array[Object] = []
		var target := customer.global_position + Vector3.UP
		var package := launch_package_at(target, target + home.global_basis.z * 5.0, 30.0, world)
		package.landed.connect(func(_at: Vector3, what: Object) -> void: hit.append(what))
		await until(func() -> bool: return not hit.is_empty(), 4.0)
		var on_them := not hit.is_empty() and Character.from_collider(hit[0]) == customer
		if going:
			check("a throw at one going home flies through them", not hit.is_empty() and not on_them
					and customer.is_going_home(), "hit %s" % [hit])
		else:
			check("a throw at one waiting hits them", on_them, "hit %s" % [hit])


func _test_grab() -> void:
	for going: bool in [false, true]:
		await _start(true, 1000.0 if not going else 0.5)
		customer.go_home_time = SLOW
		if going:
			spawner.door_hold_max = 0.0
		var elf := _add_elf(ITEM)
		var ahead := -elf.global_basis.z * 2.0
		if going:
			await _until_going()
		await wait_frames(2)
		var blocked := elf.move_and_collide(ahead, true)
		var in_the_way := blocked != null and blocked.get_collider() == customer
		var target := elf.hand_over().customer_in_reach()
		await _press_grab()
		if going:
			check("an elf walks through one going home", not in_the_way)
			check("and Grab doesn't serve them", target == null and not customer.has_package
					and customer.is_going_home() and not elf.is_carrying(), "%s" % [results])
			await wait_seconds(0.5)
			check("nor the package put down beside them", not customer.has_package and results.is_empty(),
					"%s" % [results])
		else:
			check("one waiting blocks an elf", in_the_way)
			check("and Grab serves them", target == customer and customer.has_package
					and results == ["handed_over"], "%s" % [results])


func _test_wrong() -> void:
	for going: bool in [false, true]:
		await _start(true, 1000.0 if not going else 0.5)
		customer.go_home_time = SLOW
		var elf := _add_elf(OTHER_ITEM)
		if going:
			await _until_going()
		await _press_grab()
		if going:
			check("one going home doesn't", not customer.is_shaking_head() and customer.is_going_home())
		else:
			check("one waiting shakes their head at the wrong package", customer.is_shaking_head()
					and elf.is_carrying())


func _test_knocked_down() -> void:
	await _start()
	customer.bonk(null, customer.global_position, home.global_basis.z * 6.0)
	await wait_seconds(spawner.patience + 0.1)
	check("knocked down as their time runs out: not yet", customer.state == Character.State.DOWN
			and customer.patience_share == 0.0 and spawner.missed == 0, "state %d" % customer.state)
	customer.go_home(home.door_position())
	check("not even when told to", not customer.is_going_home() and customer.wants_package())
	var up := false
	for i in 20 * FPS:
		if customer.is_going_home():
			break
		up = customer.state in [Character.State.WALKING, Character.State.RETURNING]
		await physics_frame
	check("they go once they're up", customer.is_going_home() and up)
	check("in at the same door", await _until_in() and home.door_open_amount() == 0.0 and spawner.missed == 1)


## Their time is up as they land, with the door still held open from coming out.
func _test_door_still_open() -> void:
	await _start(false, 0.02)
	await _until_going()
	check("setup: the door is still open from coming out", home.door_open_amount() == 1.0)
	var least := 1.0
	while is_instance_valid(customer):
		if visual.visible:
			least = minf(least, home.door_open_amount())
		await physics_frame
	var after := home.door_open_amount()
	await wait_frames(3)
	check("it stays open for them, then slams", least == 1.0 and after == 0.0 and home.door_open_amount() == 0.0
			and home.squash_amount() < 1.0, "%.2f, then %.2f" % [least, after])

	home.let_in(0.5)
	await wait_seconds(0.3)
	home.open_door()
	await wait_seconds(0.3)
	check("open_door() takes over from a slam to come", home.door_open_amount() == 1.0 and home.squash_amount() == 1.0,
			"%.2f open" % home.door_open_amount())


## Two homes and three customers, so somebody is waiting for the home that goes.
func _test_home_freed() -> void:
	await _start(false, 0.5, 3, 2)
	await _until_going()
	var its_home := home
	await wait_seconds(_go_home_time() * 0.5)
	its_home.free()
	check("the home goes half way: they carry on", customer.is_going_home())
	check("and are freed", await _until_in())
	await wait_seconds(0.2)
	check("the third comes out at the other", spawner.spawned_count == 3 and spawner.held_over() == 0,
			"%d out" % spawner.spawned_count)


## Their home is gone, and somebody comes out at the other while they're still on their way.
func _test_home_freed_then_spawn() -> void:
	await _start(false, 0.5, 1, 2)
	customer.go_home_time = SLOW
	await _until_going()
	await wait_frames(2)
	home.free()
	var next := spawner._spawn()
	check("with the home gone, the next still comes out at the other", next != null
			and is_instance_valid(Home.of_customer(next)) and customer.is_going_home())


func _test_day_stops() -> void:
	await _start()
	await _until_going()
	await wait_seconds(_go_home_time() * 0.5)
	spawner.stop()
	check("setup: the day stops half way in", spawner.is_stopped() and customer.is_going_home())
	check("they still go in", await _until_in())
	await wait_seconds(home.slam_squash_time + 0.1)
	check("and the home settles, empty", home.customer == null and home.door_open_amount() == 0.0
			and home.squash_amount() == 1.0 and spawner.missed == 1)


## Somebody held over comes out of the door that has only just slammed.
func _test_next_customer() -> void:
	await _start(false, 0.5, 2)
	await _until_going()
	await wait_seconds(_go_home_time() * 0.5)
	check("setup: half way, the next is held over", spawner.held_over() == 1 and spawner.spawned_count == 1)
	await _until_in()
	check("the next comes out at once", await until(func() -> bool: return spawner.spawned_count == 2, 0.1))
	var next := spawner.waiting_customers()[0]
	check("it's their home now", home.customer == next)
	check("the door opens again", await until(func() -> bool: return home.door_open_amount() == 1.0,
			home.door_open_time + 0.05))
	await wait_seconds(home.slam_squash_time)
	check("and the house isn't left squashed", home.squash_amount() == 1.0
			and _part("Walls").scale.is_equal_approx(Vector3.ONE) and home.customer == next)


func _test_block_home() -> void:
	await _start(false, 0.5, 1, 1, Home.Style.BLOCK)
	var walls := _part("Walls")
	await _until_going()
	check("a block home: in just the same", await _until_in())
	await wait_seconds(home.slam_squash_time * 0.5)
	check("and it squashes too", walls.scale.y < 1.0, "%.2f" % walls.scale.y)
	await wait_seconds(home.slam_squash_time)
	check("then rests", walls.scale == Vector3.ONE and not home.is_physics_processing())


## A fresh world with [param homes] homes and a wave of [param count], the first just landed.
## [param with_deliveries] notes each delivery in results.
func _start(with_deliveries := false, patience := 0.5, count := 1, homes := 1,
		style := Home.Style.MUSHROOM) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	for i in homes:
		var made := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		made.style = style
		made.width = 1.6
		made.depth = 1.5
		made.wall_height = 1.32
		made.roof_height = 1.4
		made.has_mailbox = false
		made.has_yard = false
		made.customer_distance = 1.0
		made.position = Vector3(-3 - i * 10, 0, 2)
		made.rotation.y = deg_to_rad(TURN)
		world.add_child(made)
	results.clear()
	if with_deliveries:
		var deliveries := Deliveries.new()
		world.add_child(deliveries)
		deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.patience = patience
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([count])
	spawner.items = [load(ITEM) as DeliveryItem]
	world.add_child(spawner)
	await wait_frames(3)
	spawner.start()
	customer = spawner.waiting_customers()[0]
	visual = customer.get_node("Visual") as Node3D
	home = Home.of_customer(customer)
	await until(func() -> bool: return not customer.is_coming_out(), 5.0)


func _until_going() -> bool:
	return await until(func() -> bool: return customer.is_going_home(), 10.0)


## Waits until they're in and freed.
func _until_in() -> bool:
	return await until(func() -> bool: return not is_instance_valid(customer), 5.0)


func _go_home_time() -> float:
	return customer.go_home_time if is_instance_valid(customer) else _default_go_home_time()


func _default_go_home_time() -> float:
	var plain := spawner.character_scene.instantiate() as Character
	var seconds := plain.go_home_time
	plain.free()
	return seconds


## An elf in reach of the customer and facing them, holding the item at [param path] sealed.
func _add_elf(path: String) -> Elf:
	var elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf.position = customer.global_position + home.global_basis.z * 1.0
	elf.rotation.y = home.rotation.y
	world.add_child(elf)
	elf._pick_up(_package(path))
	return elf


func _package(path: String) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = load(path) as DeliveryItem
	package.packed = true
	return package


func _press_grab() -> void:
	Input.action_press("p1_grab")
	await wait_frames(3)
	Input.action_release("p1_grab")
	await wait_frames(2)


## One of the house's own parts: they're internal children.
func _part(part: String) -> MeshInstance3D:
	for child: Node in home.get_child(0, true).get_children():
		if child.name == part:
			return child as MeshInstance3D
	return null


## How many times [param values] go up and come down again.
func _peaks(values: Array[float]) -> int:
	var count := 0
	var rising := false
	for i in range(1, values.size()):
		if values[i] > values[i - 1] + 0.001:
			rising = true
		elif values[i] < values[i - 1] - 0.001 and rising:
			rising = false
			count += 1
	return count


func _apart(a: Vector3, b: Vector3) -> float:
	return flat(a - b).length()
