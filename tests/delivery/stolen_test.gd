extends GameTest
## What the board thief costs. On the board it steals packed boxes from the
## PackageCounter: getting away with one pops "Stolen!" (0 points, red) and
## loses nobody, since counter boxes have no address. An addressed package
## (the handcart's shelf) still costs its customer: getting away with home A's
## makes A's customer give up at once (CustomerSpawner.lose_customer): missed
## goes up by exactly 1, the others keep waiting, nothing addressed to A is
## left. The same with patience_enabled off. An unaddressed package loses
## nobody. A giving up while
## the thief runs empties its hands, counted once, and it leaves without
## escaped. Knocking a thief over scores once: "thief" for walking into it,
## "thief_bonk" (3x the points, "Nice shot!") for a throw, and a package
## bouncing off one on a waiting customer's lawn is never "lawn". Each part builds its own world, as in board_thief_test.gd: a floor,
## homes facing +Z, and a thief coming in from +X.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const ITEMS: Array[String] = ["res://data/items/lamp.tres", "res://data/items/spore_jar.tres",
		"res://data/items/fishbowl.tres"]
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const SEED := 1234
const SHELF_AT := Vector3(0, 0, 15)
const EDGE := Vector3(9, 0, 18)
const GATE := Vector3(6, 0, 18)
const AREA := Rect2(-8, 12, 16, 12)
## Seconds the thief rummages here, so the runs stay short.
const GRAB_TIME := 0.3

var world: Node3D
var shelf: PackageShelf
var spawner: CustomerSpawner
var deliveries: BoardDeliveries
var homes: Array[GreyboxHome] = []
var thief: BoardThief
var escapes := 0
var gones := 0
## spawner.missed when the thief's gone signal came.
var missed_at_gone := -1
## What a second lose_customer() returned, called as the thief went.
var lost_again := false
var gave_up: Array = []
var results: Array = []


func run() -> void:
	SoftLock.enabled = false
	await _counter_escape()
	await _escape(true)
	await _escape(false)
	await _unaddressed()
	await _gives_up_mid_flight()
	await _scores()


## Walks to the counter, takes a packed box (no address) and gets away with
## it: "stolen" once, and every customer keeps waiting.
func _counter_escape() -> void:
	await _build_world(false, true, true)
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = SHELF_AT
	world.add_child(counter)
	await wait_frames(3)
	for i in 3:
		var box: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
		box.item = load(ITEMS[i]) as DeliveryItem
		box.packed = true
		counter.add_package(box)
	await wait_seconds(0.5)
	var waiting := spawner.waiting_customers()
	check("counter: two customers are waiting, each for an item", waiting.size() == 2
			and waiting.all(func(c: Character) -> bool: return c.wanted_item != null), "%d" % waiting.size())
	var on_counter := counter.packages()
	_start_thief()
	var started_at := Engine.get_physics_frames()
	var near_counter := INF
	for i in ceili(15.0 * FPS):
		if thief.carried_package() != null:
			break
		near_counter = minf(near_counter, _flat(thief.global_position - SHELF_AT).length())
		await wait_frames(1)
	var stolen := thief.carried_package()
	check("counter: it walks to the counter and takes a box off it", stolen != null
			and on_counter.has(stolen) and not counter.packages().has(stolen) and near_counter < 2.5,
			"carrying %s, came within %.2f m" % [stolen, near_counter])
	if stolen == null:
		return
	check("counter: the box has no address", stolen.address == null and stolen.packed)
	var score := deliveries.score
	await _until(func() -> bool: return gones > 0, 20.0)
	var took := float(Engine.get_physics_frames() - started_at) / FPS
	check("counter: it got away", gones == 1 and escapes == 1, "%d gone, %d escaped" % [gones, escapes])
	check("counter: well before anyone's patience ran out", took < spawner.patience_time * 0.5,
			"%.1f s of %.1f" % [took, spawner.patience_time])
	check("counter: \"stolen\" pops up once, worth nothing", results == ["stolen"]
			and deliveries.score == score, "%s, score %d from %d" % [results, deliveries.score, score])
	var still := 0
	for customer in waiting:
		if is_instance_valid(customer) and customer.wants_package() and not customer.gave_up:
			still += 1
	check("counter: nobody gives up", spawner.missed == 0 and gave_up.is_empty()
			and still == waiting.size(), "%d missed, %d of %d waiting" % [spawner.missed, still, waiting.size()])


## Steals home A's package from the shelf and gets away with it.
func _escape(patience_on: bool) -> void:
	var tag := "patience on" if patience_on else "patience off"
	await _build_world(true, patience_on)
	var waiting := spawner.waiting_customers()
	check("%s: three customers waiting" % tag, waiting.size() == 3, "%d" % waiting.size())
	_start_thief()
	var started_at := Engine.get_physics_frames()
	await _until(func() -> bool: return thief.carried_package() != null, 15.0)
	var stolen := thief.carried_package()
	check("%s: it has a shelf package" % tag, stolen != null and stolen.address != null)
	if stolen == null:
		return
	var home_a := stolen.address
	var customer_a := home_a.customer
	# The same frame A gives up, before the spawner clears A's slot.
	thief.gone.connect(func() -> void: lost_again = spawner.lose_customer(home_a))
	check("%s: A's customer is waiting" % tag, is_instance_valid(customer_a) and customer_a.wants_package())
	var score := deliveries.score
	await _until(func() -> bool: return gones > 0, 20.0)
	var took := float(Engine.get_physics_frames() - started_at) / FPS
	check("%s: it got away" % tag, gones == 1 and escapes == 1, "%d gone, %d escaped" % [gones, escapes])
	if patience_on:
		check("well before A's patience ran out", took < spawner.patience_time * 0.5,
				"%.1f s of %.1f" % [took, spawner.patience_time])
	check("%s: A's customer gives up the moment it gets away" % tag, missed_at_gone == 1
			and customer_a.gave_up, "missed %d at gone" % missed_at_gone)
	check("%s: only A's, once" % tag, gave_up == [home_a] and spawner.missed == 1,
			"%d gave up, %d missed" % [gave_up.size(), spawner.missed])
	var others_waiting := 0
	for customer in waiting:
		if customer != customer_a and is_instance_valid(customer) and customer.wants_package():
			others_waiting += 1
	check("%s: the other customers keep waiting" % tag, others_waiting == 2, "%d" % others_waiting)
	check("%s: \"stolen\" pops up once" % tag, results == ["stolen"], str(results))
	check("%s: worth nothing" % tag, deliveries.score == score and int(deliveries.points.stolen) == 0,
			"%d from %d" % [deliveries.score, score])
	var popup := _last_popup()
	var red: Color = deliveries.popup_colors.stolen
	check("%s: the popup says \"Stolen!\", in red, with no number" % tag, popup != null
			and BoardDeliveries.shown_popup_text(popup) == deliveries.popup_texts.stolen
			and deliveries.popup_texts.stolen == "Stolen!" and popup.modulate == red and red.r > red.g * 2.0,
			BoardDeliveries.shown_popup_text(popup) if popup else "no popup")
	# A's customer lingers and goes inside; nothing for A turns up meanwhile.
	await wait_seconds(spawner.give_up_linger + spawner.give_up_shrink_time + 0.5)
	check("%s: A's customer is gone" % tag, not is_instance_valid(customer_a))
	check("%s: nothing addressed to A is left" % tag, _addressed_to(home_a) == 0 and not shelf._has_order(home_a),
			"%d packages" % _addressed_to(home_a))
	check("%s: still missed once" % tag, spawner.missed == 1, "%d" % spawner.missed)
	check("%s: losing A again as it goes does nothing" % tag, not lost_again and gave_up.size() == 1)
	check("%s: losing A later does nothing" % tag, not spawner.lose_customer(home_a) and spawner.missed == 1)
	var free_home := _home_without_customer()
	check("%s: losing a home with no one waiting does nothing" % tag, free_home != null
			and not spawner.lose_customer(free_home) and spawner.missed == 1)


## Gets away with a loose package no one is waiting for.
func _unaddressed() -> void:
	await _build_world(false, false)
	_add_loose(Vector3(2, 0.3, 18))
	await wait_seconds(1.5)
	var waiting := spawner.waiting_customers()
	_start_thief()
	await _until(func() -> bool: return gones > 0, 20.0)
	check("unaddressed: it got away with it", escapes == 1, "%d escaped" % escapes)
	var still := 0
	for customer in waiting:
		if is_instance_valid(customer) and customer.wants_package():
			still += 1
	check("unaddressed: nobody gives up", spawner.missed == 0 and gave_up.is_empty()
			and still == waiting.size() and still > 0, "%d missed, %d of %d waiting"
			% [spawner.missed, still, waiting.size()])


## A's patience runs out while the thief runs with A's package.
func _gives_up_mid_flight() -> void:
	await _build_world(true, true)
	_start_thief()
	await _until(func() -> bool: return thief.carried_package() != null, 15.0)
	var stolen := thief.carried_package()
	if stolen == null:
		check("mid-flight: it has a package", false)
		return
	var home_a := stolen.address
	await wait_frames(10)
	spawner._patience[home_a] = 0.001
	await wait_frames(2)
	check("mid-flight: A gives up", gave_up == [home_a] and spawner.missed == 1,
			"%d gave up, %d missed" % [gave_up.size(), spawner.missed])
	check("mid-flight: the thief's hands are empty", thief.carried_package() == null
			and not (thief.get_node("Visual/HeldPackage") as Node3D).visible)
	check("mid-flight: the package vanishes, out of the thief's hands", not is_instance_valid(stolen)
			or (stolen.is_spent() and not stolen.is_in_group(&"packages") and stolen.get_parent() == world),
			"under %s" % stolen.get_parent().name if is_instance_valid(stolen) else "freed")
	check("mid-flight: it runs on", thief.state() == BoardThief.State.FLEEING, "state %d" % thief.state())
	await _until(func() -> bool: return gones > 0, 20.0)
	check("mid-flight: it leaves without escaped", gones == 1 and escapes == 0,
			"%d gone, %d escaped" % [gones, escapes])
	check("mid-flight: missed once, not twice", spawner.missed == 1 and gave_up.size() == 1,
			"%d missed" % spawner.missed)
	check("mid-flight: no \"stolen\"", not results.has("stolen"), str(results))
	await wait_frames(2)
	check("mid-flight: nothing addressed to A is left", _addressed_to(home_a) == 0,
			"%d" % _addressed_to(home_a))


## Walking into it (an elf facing it 0.8 m away, no button) scores "thief"
## once and a throw "thief_bonk" once; the throw
## bounces off a thief standing on a waiting customer's lawn, with a package
## for that home.
func _scores() -> void:
	await _build_world(false, false)
	var home := homes[0]
	var customer: Character = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	var thief_points: int = deliveries.points.thief
	check("knocking a thief over scores", thief_points > 0 and deliveries.popup_texts.thief == "Gotcha!",
			"%d" % thief_points)
	var bonk_points: int = deliveries.points.thief_bonk
	check("a throw at a thief is worth 3x a shove", bonk_points == thief_points * 3
			and deliveries.popup_texts.thief_bonk == "Nice shot!"
			and deliveries.popup_colors.thief_bonk == deliveries.popup_colors.thief,
			"%d vs %d" % [bonk_points, thief_points])

	# Walking into it, out on the road: the new elf faces -Z, at the thief.
	_start_thief()
	thief.set_physics_process(false)
	thief.global_position = Vector3(8, 0, 10)
	var elf := _add_elf(thief.global_position + Vector3(0, 0, 0.8))
	await wait_frames(2)
	await wait_seconds(1.0)
	check("walking into it knocks it over", not thief.is_active())
	check("walking into it scores \"thief\" once", results == ["thief"] and deliveries.score == thief_points,
			"%s, score %d" % [results, deliveries.score])
	check("the popup says \"Gotcha! +%d\"" % thief_points, deliveries.last_popup_text
			== "Gotcha! +%d" % thief_points, deliveries.last_popup_text)

	# A throw, at a thief on the lawn.
	results.clear()
	_start_thief()
	thief.set_physics_process(false)
	var lawn := home.get_lawn_zone().global_position
	thief.global_position = Vector3(lawn.x + 1.5, 0, lawn.z)
	elf.global_position = thief.global_position + Vector3(0, 0, 1.6)
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	package.address = home
	elf._pick_up(package)
	var hits := []
	await wait_frames(2)
	package.landed.connect(func(at: Vector3, collider: Object) -> void: hits.append([at, collider]))
	await _press()
	await _until(func() -> bool: return not hits.is_empty(), 2.0)
	check("the throw hits the thief", hits.size() == 1 and BoardThief.from_collider(hits[0][1]) == thief
			and not thief.is_active(), str(hits))
	if hits.is_empty():
		return
	var grade := Delivery.grade(world.get_world_3d().direct_space_state, hits[0][0], null)
	check("where it hit is A's lawn", grade.home == home and grade.tier == Delivery.Tier.SLOPPY,
			"tier %s" % Delivery.tier_name(grade.tier))
	# Out of the way, or it walks over the package bouncing back and has it again.
	elf.global_position += Vector3(6, 0, 0)
	await wait_seconds(1.5)
	check("a throw scores \"thief_bonk\" once, not \"thief\" or \"lawn\"", results == ["thief_bonk"]
			and deliveries.score == thief_points + bonk_points, "%s, score %d" % [results, deliveries.score])
	check("the popup says \"Nice shot! +%d\"" % bonk_points, deliveries.last_popup_text
			== "Nice shot! +%d" % bonk_points, deliveries.last_popup_text)
	check("the customer still waits, the package lies loose", customer.wants_package()
			and is_instance_valid(package) and not package.is_spent() and package.loose_time() > 0.5,
			"elf carrying %s, wants %s, package %s" % [elf.is_carrying(), customer.wants_package(), ("loose %.2f s, spent %s" % [package.loose_time(),
			package.is_spent()]) if is_instance_valid(package) else "freed"])


func _press() -> void:
	Input.action_press("p1_act")
	await wait_frames(2)
	Input.action_release("p1_act")
	await wait_frames(2)


## How many packages addressed to [param home] are still about (not vanishing).
func _addressed_to(home: GreyboxHome) -> int:
	var count := 0
	for node in root.find_children("*", "Package", true, false):
		var package := node as Package
		if package and package.address == home and not package.is_queued_for_deletion() \
				and not package.is_spent():
			count += 1
	return count


func _home_without_customer() -> GreyboxHome:
	for home in homes:
		if not is_instance_valid(home.customer):
			return home
	return null


func _last_popup() -> Label3D:
	var found: Label3D = null
	for child in deliveries.get_children():
		if child is Label3D:
			found = child
	return found


## Clears the last world and builds a new one: a floor, homes, a spawner (no
## respawns) and BoardDeliveries; with [param with_shelf], four homes and a
## shelf kept filled by the spawner (three waiting), else two homes and one
## waiting. With [param with_items], customers order the three items and both
## homes' customers wait.
func _build_world(with_shelf: bool, patience_on: bool, with_items := false) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	escapes = 0
	gones = 0
	missed_at_gone = -1
	lost_again = false
	gave_up = []
	results = []
	homes = []
	shelf = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in 4 if with_shelf else 2:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 3 if with_shelf else (2 if with_items else 1)
	if with_items:
		spawner.items.assign(ITEMS.map(func(path: String) -> DeliveryItem: return load(path)))
	spawner.patience_enabled = patience_on
	spawner.respawn_delay = 1000.0
	spawner.customer_gave_up.connect(func(_c: Character, home: GreyboxHome) -> void: gave_up.append(home))
	world.add_child(spawner)
	if with_shelf:
		shelf = (load(SHELF_SCENE) as PackedScene).instantiate()
		shelf.spawner = spawner
		shelf.position = SHELF_AT
		world.add_child(shelf)
	deliveries = BoardDeliveries.new()
	deliveries.delivered.connect(func(result: String, _h: GreyboxHome, _at: Vector3) -> void:
		results.append(result))
	world.add_child(deliveries)
	await wait_frames(3)


func _start_thief() -> void:
	thief = (load(THIEF_SCENE) as PackedScene).instantiate()
	thief.takes_loose = true  # Steals loose boxes as before the raider.
	world.add_child(thief)
	thief.grab_time = GRAB_TIME
	thief.escaped.connect(func(_at: Vector3) -> void: escapes += 1)
	thief.gone.connect(func() -> void:
		gones += 1
		missed_at_gone = spawner.missed)
	thief.start(EDGE, GATE, AREA)


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	package.global_position = at
	package.release()
	return package


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(at.x, 0, at.z)
	world.add_child(elf)
	return elf


## Waits until [param done] is true, or [param seconds] have passed.
func _until(done: Callable, seconds: float) -> void:
	for i in ceili(seconds * FPS):
		if done.call():
			return
		await wait_frames(1)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
