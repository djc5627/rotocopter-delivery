extends GameTest
## A customer the spawner puts out hops from its home's door to its spot
## (Character.come_out). Its body is at the spot from the first frame; only its
## visual travels, in two hops, growing, and the bubble waits for it to land.
## Handing over or throwing to it mid-hop still counts, and a knock-down mid-hop
## cancels it for good. Builds its own scenes: a mushroom home turned 70 degrees
## with a spawner, and where needed an elf and Deliveries.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEM := "res://data/items/fishbowl.tres"
const TURN := 70.0
## A come_out_time long enough to do things in, for the mid-hop checks.
const SLOW := 8.0

var world: Node3D
var home: Home
var customer: Character
var visual: Node3D
var elf: Elf
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	await _test_first_frame()
	await _test_way_out()
	await _test_hand_over()
	await _test_throw()
	await _test_catch()
	await _test_knock_down()


func _test_first_frame() -> void:
	await _start()
	var spot := home.customer_spot().origin
	var door := home.door_position()
	check("the door and the spot are apart", _apart(door, spot) > 1.0, "%.2f m" % _apart(door, spot))
	check("first frame: the body is at its spot", customer.global_position.distance_to(spot) < 0.001,
			"%s, spot %s" % [customer.global_position, spot])
	check("first frame: the visual is at the door", visual.global_position.distance_to(door) < 0.001,
			"%s, door %s" % [visual.global_position, door])
	check("first frame: the visual is small", is_equal_approx(visual.scale.y, customer.come_out_scale),
			"%s" % visual.scale)
	check("the home's door is opening", home.is_physics_processing() and home.door_open_amount() < 1.0)
	await physics_frame
	await physics_frame
	check("the next frame: the visual is still by the door", _apart(visual.global_position, door) < 0.2,
			"%.2f m from it" % _apart(visual.global_position, door))
	check("the door opens while it comes out", await until(func() -> bool: return home.door_open_amount() >= 1.0,
			customer.come_out_time) and customer.is_coming_out())
	await _end()


func _test_way_out() -> void:
	await _start()
	var spot := customer.global_position
	var door := home.door_position()
	var way := flat(spot - door)
	var heights: Array[float] = []
	var body_moved := 0.0
	var off_line := 0.0
	var backwards := 0.0
	var along := 0.0
	var bubble_early := false
	var grown_at := INF
	var frames := 0
	while customer.is_coming_out():
		# Turning on the way, as a greeting does, mustn't bend it.
		customer.rotation.y += 0.02
		await physics_frame
		frames += 1
		if not customer.is_coming_out():
			break
		body_moved = maxf(body_moved, customer.global_position.distance_to(spot))
		var out := flat(visual.global_position - door)
		var share := out.dot(way) / way.length_squared()
		off_line = maxf(off_line, (out - way * share).length())
		backwards = maxf(backwards, along - share)
		along = share
		heights.append(visual.global_position.y - spot.y)
		bubble_early = bubble_early or customer.shows_wanted_icon()
		if visual.scale.y > 0.999:
			grown_at = minf(grown_at, frames / float(FPS))
	var peaks := 0
	for i in range(1, heights.size() - 1):
		if heights[i] > heights[i - 1] and heights[i] >= heights[i + 1]:
			peaks += 1
	check("it takes come_out_time", absf(frames / float(FPS) - customer.come_out_time) < 0.05,
			"%.2f s" % (frames / float(FPS)))
	check("two hops", peaks == 2, "%d" % peaks)
	check("each come_out_hop high", absf(heights.max() - customer.come_out_hop) < 0.05, "%.2f m" % heights.max())
	# It's turned a little between the pose and this reading, so not exactly.
	check("straight out from the door to the spot", off_line < 0.08 and backwards < 0.02 and along > 0.9,
			"%.3f m off, %.3f back, got to %.2f" % [off_line, backwards, along])
	check("the body stays at its spot", body_moved < 0.02, "%.3f m" % body_moved)
	check("full size after come_out_grow_time", absf(grown_at - customer.come_out_grow_time) < 0.05, "%.2f s" % grown_at)
	check("no bubble on the way", not bubble_early)
	check("the bubble shows on landing", customer.shows_wanted_icon())
	var lowest := visual.scale.y
	for i in ceili(customer.come_out_squash_time * FPS) + 3:
		await physics_frame
		lowest = minf(lowest, visual.scale.y)
	check("it squashes as it lands", absf(1.0 - lowest - customer.come_out_squash) < 0.04, "to %.2f" % lowest)
	check("the visual ends exactly on the body", visual.transform.is_equal_approx(Transform3D.IDENTITY),
			"%s" % visual.transform)
	await _end()


## A whole hold while it's still on its way.
func _test_hand_over() -> void:
	await _start(true)
	elf._pick_up(_package())
	_place_elf(1.0)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time * 0.8)
	check("hand-over: the elf is holding, mid-hop", customer.is_coming_out() and elf.hand_over_target() == customer
			and customer.wants_package() and _apart(visual.global_position, customer.global_position) > 0.5,
			"visual %.2f m away" % _apart(visual.global_position, customer.global_position))
	check("hand-over: goes through", await until(func() -> bool: return customer.has_package, elf.hand_over_time * 0.4))
	await _key(KEY_SPACE, false)
	check("hand-over: it counts", results == ["handed_over"] and not elf.is_carrying(), "%s" % [results])
	_check_in_arms("hand-over")
	await _end()


## The way the game's customers take a throw: at their feet, then they pick it up.
func _test_throw() -> void:
	await _start(true)
	elf._pick_up(_package())
	_place_elf(elf.free_throw_distance)
	await wait_frames(2)
	await _key(KEY_F, true)
	check("throw: thrown mid-hop", customer.is_coming_out() and not elf.is_carrying())
	await _key(KEY_F, false)
	check("throw: the customer takes it", await until(func() -> bool: return customer.has_package, 4.0))
	check("throw: it counts", results == ["lawn"], "%s" % [results])
	check("throw: the hop is over", not customer.is_coming_out()
			and _apart(visual.global_position, customer.global_position) < 0.01)
	check("throw: they pick it up", await until(func() -> bool: return customer.carried_package() != null, 4.0))
	_check_in_arms("throw")
	await _end()


## A customer who catches throws.
func _test_catch() -> void:
	await _start(true)
	customer.catches_throws = true
	var target := customer.global_position + Vector3.UP
	launch_package_at(target, target + home.global_basis.z * 5.0, 30.0, world)
	await wait_frames(5)
	var balloon_off := [INF]
	customer.caught.connect(func(_p: Package, _at: Vector3) -> void:
		balloon_off[0] = _apart(customer.balloon.global_position, customer.carried_package().global_position))
	check("catch: the package is in the air, mid-hop", customer.is_coming_out() and customer.wants_package())
	check("catch: caught", await until(func() -> bool: return customer.has_package, 3.0))
	check("catch: the balloon starts over the package in their arms", balloon_off[0] < 0.3, "%.2f m away" % balloon_off[0])
	_check_in_arms("catch")
	await _end()


func _test_knock_down() -> void:
	await _start()
	customer.come_out_time = SLOW
	await wait_seconds(0.5)
	check("knock-down: mid-hop, well away from the body", customer.is_coming_out()
			and _apart(visual.global_position, customer.global_position) > 1.0)
	customer.bonk(null, customer.global_position + Vector3.UP, home.global_basis.x * 8.0)
	var body := customer.get_node_or_null("Ragdoll/Torso") as Node3D
	check("knock-down: the ragdoll starts on the body", body != null
			and _apart(body.global_position, customer.global_position) < 0.3,
			"%s" % (_apart(body.global_position, customer.global_position) if body else -1.0))
	check("knock-down: the hop is over", not customer.is_coming_out() and customer.shows_wanted_icon())
	check("knock-down: they get back to waiting", await until(func() -> bool:
			return customer.state == Character.State.WALKING, 20.0))
	# Long enough for a hop that was only paused to show.
	var furthest := 0.0
	for i in 30:
		await physics_frame
		furthest = maxf(furthest, visual.position.length())
	check("knock-down: it doesn't start again", furthest < 0.2 and visual.scale.is_equal_approx(Vector3.ONE),
			"%.2f m from the body, scale %s" % [furthest, visual.scale])
	await _end()


## The package is hugged by a full-size customer standing on its body.
func _check_in_arms(label: String) -> void:
	var held := customer.carried_package()
	check("%s: the package is in their arms" % label, held != null and not customer.is_coming_out()
			and _apart(held.global_position, customer.global_position) < 1.0
			and held.global_basis.get_scale().y > 0.6,
			"%s from the body, scale %s" % ([_apart(held.global_position, customer.global_position),
			held.global_basis.get_scale()] if held else ["none", "-"]))


## A fresh world with one customer just out, checked in the frame they come out.
## With [param with_elf] there's an elf and Deliveries too, and the hop is slow.
func _start(with_elf := false) -> void:
	world = make_world()
	home = (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.style = Home.Style.MUSHROOM
	home.width = 1.6
	home.depth = 1.5
	home.wall_height = 1.32
	home.roof_height = 1.4
	home.has_mailbox = false
	home.has_yard = false
	home.yard_depth = 3.0
	home.customer_distance = 1.0
	home.position = Vector3(-3, 0, 2)
	home.rotation.y = deg_to_rad(TURN)
	world.add_child(home)
	results.clear()
	if with_elf:
		deliveries = Deliveries.new()
		world.add_child(deliveries)
		deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
		elf = add_scene(ELF_SCENE, Vector3(10, 0, 10), world) as Elf
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.waiting_count = 1
	spawner.items = [load(ITEM) as DeliveryItem]
	world.add_child(spawner)
	await wait_frames(3)
	spawner.start()
	customer = spawner.waiting_customers()[0]
	visual = customer.get_node("Visual") as Node3D
	if with_elf:
		customer.come_out_time = SLOW


func _end() -> void:
	world.queue_free()
	await wait_frames(2)


## A sealed package of what the customer wants.
func _package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = customer.wanted_item
	return package


## Puts the elf [param distance] in front of the customer, facing them.
func _place_elf(distance: float) -> void:
	elf.global_position = customer.global_position + home.global_basis.z * distance
	elf.velocity = Vector3.ZERO
	elf.rotation.y = home.rotation.y


func _apart(a: Vector3, b: Vector3) -> float:
	return flat(a - b).length()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
