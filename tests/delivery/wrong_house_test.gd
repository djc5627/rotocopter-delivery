extends GameTest
## Addressed packages at the right and wrong house, and giving up. Carrying a
## package addressed to home A, a hold beside B's customer or at B's mailbox
## starts nothing and B shouts "Not mine!" (once per cooldown) and keeps
## waiting; at A's customer it hands over. Lobbed onto B's lawn it's
## "wrong_house" (0 points, "Not mine!" popup, the package stays loose); onto
## A's lawn it's "lawn". An unaddressed package hands over to anyone. A
## carried package can't be walked out of an elf's arms by another elf. When a
## customer gives up, the package addressed to their home vanishes from the
## shelf, from an elf's arms and from the ground, and a queued order for it
## is dropped. Builds its own worlds (soft lock off, so a tap far from anyone
## is a free throw straight ahead).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
## Where the shelf stands in the give-up worlds, from the world's origin.
const SHELF_AT := Vector3(0, 0, 12)
const IN_FRONT := 0.7

var world: Node3D
var elf: Elf
var home_a: GreyboxHome
var home_b: GreyboxHome
var customer_a: Character
var customer_b: Character
var deliveries: BoardDeliveries
var results: Array[String] = []
var landed := {}


func run() -> void:
	SoftLock.enabled = false
	_build_houses()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _h: GreyboxHome, _at: Vector3) -> void:
		results.append(result))
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void:
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))

	await _carried_stays_carried()
	await _wrong_customer()
	await _wrong_mailbox()
	await _right_customer()
	await _wrong_lawn()
	await _right_lawn()
	await _unaddressed()
	world.queue_free()
	await wait_frames(2)

	await _give_up()
	await _give_up_queued()


## Another elf walking up to a carried package (one picked up by walking over
## it, so it has lain loose a while) doesn't take it out of the carrier's arms.
func _carried_stays_carried() -> void:
	var package := _package(null)
	world.add_child(package)
	package.global_position = Vector3(0, 0.15, 8)
	await wait_seconds(elf.walk_pickup_delay + 0.2)
	_place(Vector3(0, 0, 8.3), Vector3(0, 0, -1))
	await wait_frames(3)
	check("walking over a loose package picks it up", elf.carried_package() == package)
	check("the carried package had lain loose long enough to be walked over",
			package.loose_time() >= elf.walk_pickup_delay, "loose %.2f s" % package.loose_time())
	var other: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	other.player_index = 2
	world.add_child(other)
	var box := package.global_position
	var away := _flat(box - elf.global_position).normalized()
	other.global_position = Vector3(box.x, 0, box.z) + away * 0.6
	await wait_frames(10)
	var near := _flat(package.global_position - other.global_position).length()
	check("the other elf stands within walk_pickup_range of the carried package",
			near <= other.walk_pickup_range, "%.2f m" % near)
	check("the carrier keeps its package", elf.carried_package() == package and not other.is_carrying(),
			"carrier has %s, other carrying %s" % [elf.carried_package(), other.is_carrying()])
	other.queue_free()
	if elf.is_carrying():
		elf._let_go().queue_free()
	await wait_frames(2)


## A hold beside B's customer with A's package: no hand-over, B shouts.
func _wrong_customer() -> void:
	_give(_package(home_a))
	_place(customer_b.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	check("wrong customer: no shouts before the press", _shouts(customer_b) == 0)
	await _key(KEY_SPACE, true)
	check("wrong customer: B shouts \"Not mine!\"", _shouts(customer_b) == 1, "%d" % _shouts(customer_b))
	await _key(KEY_SPACE, false)
	# A second press within the cooldown (the first shout still showing): no second shout.
	await _key(KEY_SPACE, true)
	check("wrong customer: no second shout within wrong_shout_cooldown", _shouts(customer_b) == 1,
			"%d" % _shouts(customer_b))
	await wait_seconds(elf.hand_over_time + 0.2)
	check("wrong customer: no hand-over after a full hold", elf.hand_over_target() == null
			and elf.is_carrying() and results.is_empty(),
			"target %s, carrying %s, %s" % [elf.hand_over_target(), elf.is_carrying(), results])
	check("wrong customer: B still waits", customer_b.wants_package() and home_b.customer == customer_b)
	await _key(KEY_SPACE, false)
	await wait_seconds(elf.wrong_shout_cooldown + 0.2)


## The same at B's mailbox.
func _wrong_mailbox() -> void:
	var mailbox := home_b.get_mailbox()
	_place(mailbox.global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	var reach := _flat(mailbox.global_position - elf.global_position).length()
	check("wrong mailbox: the elf is within mailbox_range of B's mailbox", reach <= elf.mailbox_range,
			"%.2f m" % reach)
	check("wrong mailbox: no shouts left from before", _shouts(customer_b) == 0)
	await _key(KEY_SPACE, true)
	check("wrong mailbox: B shouts \"Not mine!\"", _shouts(customer_b) == 1, "%d" % _shouts(customer_b))
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	check("wrong mailbox: no post after a full hold", elf.hand_over_target() == null
			and elf.is_carrying() and results.is_empty(),
			"target %s, carrying %s, %s" % [elf.hand_over_target(), elf.is_carrying(), results])
	check("wrong mailbox: B still waits", customer_b.wants_package())
	await _key(KEY_SPACE, false)
	await wait_seconds(elf.wrong_shout_cooldown + 0.2)


## At A's customer the same package hands over.
func _right_customer() -> void:
	_place(customer_a.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.5)
	check("right customer: handed over", results == ["handed_over"] and customer_a.has_package
			and not elf.is_carrying(), str(results))
	check("right customer: A doesn't shout", _shouts(customer_a) == 0)
	results.clear()
	customer_a = _new_customer(home_a)
	await wait_frames(2)


## A's package lobbed onto B's lawn: wrong_house, nothing scored, it stays loose.
func _wrong_lawn() -> void:
	var package := _package(home_a)
	var score := deliveries.score
	if not await _lob_onto(package, _lawn_point(home_b)):
		return
	await wait_seconds(0.3)
	check("wrong lawn: graded wrong_house", results == ["wrong_house"], str(results))
	check("wrong lawn: worth 0 points", deliveries.score == score and int(deliveries.points.wrong_house) == 0,
			"score %d, was %d" % [deliveries.score, score])
	check("wrong lawn: the popup says \"Not mine!\"", deliveries.last_popup_text == "Not mine!",
			deliveries.last_popup_text)
	check("wrong lawn: the package stays loose", is_instance_valid(package)
			and package.is_in_group(&"packages") and not package.is_spent() and package.loose_time() >= 0.0)
	check("wrong lawn: B still waits", customer_b.wants_package() and home_b.customer == customer_b)
	check("wrong lawn: B shouts \"Not mine!\"", _shouts(customer_b) == 1, "%d" % _shouts(customer_b))
	results.clear()


## The same lobbed onto A's lawn: lawn.
func _right_lawn() -> void:
	var package := _package(home_a)
	if not await _lob_onto(package, _lawn_point(home_a)):
		return
	await wait_seconds(0.3)
	check("right lawn: graded lawn", results == ["lawn"], str(results))
	check("right lawn: A takes it", customer_a.has_package)
	results.clear()


## An unaddressed package still hands over to anyone.
func _unaddressed() -> void:
	_give(_package(null))
	_place(customer_b.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.5)
	check("unaddressed: hands over to B", results == ["handed_over"] and customer_b.has_package,
			str(results))


## A customer giving up vanishes their package from the shelf, from an elf's
## arms and from the ground. One home, so each new customer is at it.
func _give_up() -> void:
	var w := _build_shelf_world(Vector3(300, 0, 0), 1, 1, 3.0, -1)
	var spawner: CustomerSpawner = w.spawner
	var shelf: PackageShelf = w.shelf
	var shelf_elf: Elf = w.elf
	var home: GreyboxHome = w.homes[0]
	var gave_up := [0]
	spawner.customer_gave_up.connect(func(_c: Character, _h: GreyboxHome) -> void: gave_up[0] += 1)
	await wait_frames(3)

	# On the shelf.
	var shelved := shelf.packages()[0]
	check("give up, shelf: the customer's package is on the shelf", shelved != null
			and shelved.address == home)
	if shelved == null:
		return
	var shrink := shelved.shrink_time
	await _wait_gave_up(spawner, gave_up, 1)
	await wait_seconds(shrink + 0.1)
	check("give up, shelf: the package is gone", not is_instance_valid(shelved))
	check("give up, shelf: the slot is free", shelf.packages()[0] == null and shelf.queued_count() == 0)

	# In an elf's arms.
	var carried := await _take_next(shelf, shelf_elf, home)
	check("give up, carried: the elf carries the next customer's package", carried != null
			and shelf_elf.carried_package() == carried)
	await _wait_gave_up(spawner, gave_up, 2)
	await wait_frames(1)
	check("give up, carried: the elf isn't carrying", not shelf_elf.is_carrying()
			and not shelf_elf.get_hand_over_ring().visible)
	check("give up, carried: the package is out of group packages at once", carried == null
			or not is_instance_valid(carried) or not carried.is_in_group(&"packages"))
	await wait_seconds(shrink + 0.1)
	check("give up, carried: the package is gone", not is_instance_valid(carried))
	check("give up, carried: the elf's arms are empty",
			shelf_elf.get_node("CarryPoint").get_child_count() == 0)

	# Loose on the ground.
	var loose := await _take_next(shelf, shelf_elf, home)
	if loose:
		shelf_elf.rotation.y = PI
		await _key(KEY_SPACE, true)
		await _key(KEY_SPACE, false)
		for i in 180:
			if loose.loose_time() >= 0.0:
				break
			await wait_frames(1)
	check("give up, loose: the package lies loose", loose != null and not shelf_elf.is_carrying()
			and loose.loose_time() >= 0.0 and loose.is_in_group(&"packages"))
	await _wait_gave_up(spawner, gave_up, 3)
	await wait_frames(1)
	check("give up, loose: out of group packages at once", is_instance_valid(loose)
			and not loose.is_in_group(&"packages"))
	await wait_seconds(shrink + 0.1)
	check("give up, loose: the package is gone", not is_instance_valid(loose))
	check("give up, loose: the shelf is empty", shelf.packages().all(func(p: Package) -> bool: return p == null))
	(w.world as Node).queue_free()
	await wait_frames(2)


## A customer whose order is still queued gives up: the order is dropped. The
## spawner's signal is sent by hand, since both customers' patience would run
## out on the same frame.
func _give_up_queued() -> void:
	var w := _build_shelf_world(Vector3(600, 0, 0), 2, 2, 300.0, 1)
	var spawner: CustomerSpawner = w.spawner
	var shelf: PackageShelf = w.shelf
	await wait_frames(3)
	var shelved := shelf.packages()[0]
	var queued_home: GreyboxHome = null
	for home: GreyboxHome in w.homes:
		if shelved and home != shelved.address:
			queued_home = home
	check("give up, queued: one on the shelf, one queued", shelved != null and shelf.queued_count() == 1
			and queued_home != null and is_instance_valid(queued_home.customer))
	if queued_home == null:
		return
	spawner.customer_gave_up.emit(queued_home.customer, queued_home)
	check("give up, queued: the order is dropped", shelf.queued_count() == 0, "%d" % shelf.queued_count())
	check("give up, queued: the other customer's package stays", is_instance_valid(shelved)
			and shelf.packages()[0] == shelved)
	shelf.take(shelved).queue_free()
	check("give up, queued: nothing fills the freed slot", shelf.packages()[0] == null)
	(w.world as Node).queue_free()
	await wait_frames(2)


## Waits for the next customer's package on slot 0, then the elf takes it.
func _take_next(shelf: PackageShelf, taker: Elf, home: GreyboxHome) -> Package:
	for i in 600:
		if shelf.packages()[0] != null:
			break
		await wait_frames(1)
	var package := shelf.packages()[0]
	check("a new customer's package comes on the shelf", package != null and package.address == home)
	if package == null:
		return null
	var slot := shelf.slot_position(0)
	taker.global_position = Vector3(slot.x, SHELF_AT.y, slot.z + IN_FRONT)
	taker.velocity = Vector3.ZERO
	taker.rotation.y = 0.0
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	return package if taker.carried_package() == package else null


func _wait_gave_up(spawner: CustomerSpawner, gave_up: Array, count: int) -> void:
	for i in int((spawner.patience_time + 2.0) * 60):
		if gave_up[0] >= count:
			break
		await wait_frames(1)
	check("the customer gives up (%d)" % count, gave_up[0] >= count, "%d" % gave_up[0])


## Lobs [param package] so it comes down at [param at]: the elf stands
## free_throw_distance out along +Z, facing -Z. False if it didn't land.
func _lob_onto(package: Package, at: Vector3) -> bool:
	_give(package)
	landed = {}
	_place(at + Vector3(0, 0, elf.free_throw_distance), Vector3(0, 0, -1))
	await wait_frames(2)
	check("lob: no customer or mailbox in hold reach", elf._wrong_customer_in_reach() == null
			and elf.hand_over_target() == null and not elf.is_at_mailbox())
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	for i in 240:
		if not landed.is_empty():
			break
		await wait_frames(1)
	check("lob: the package lands", not landed.is_empty())
	return not landed.is_empty()


## A spot on [param home]'s lawn, on the side away from its mailbox.
func _lawn_point(home: GreyboxHome) -> Vector3:
	var side := signf(home.get_mailbox().global_position.x - home.global_position.x)
	if side == 0.0:
		side = 1.0
	return home.global_position + Vector3(-side * 1.5, 0, 2.0)


## Shout labels over [param character] saying one of the elf's wrong_shouts.
func _shouts(character: Character) -> int:
	var count := 0
	for child in character.get_children():
		if child is Label3D and not child.is_queued_for_deletion() \
				and elf.wrong_shouts.has((child as Label3D).text):
			count += 1
	return count


func _package(address: GreyboxHome) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.address = address
	return package


func _give(package: Package) -> void:
	if elf.is_carrying():
		elf._let_go().queue_free()
	elf._pick_up(package)


func _new_customer(home: GreyboxHome) -> Character:
	var customer: Character = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.catches_throws = false
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	return customer


## A floor, homes A and B side by side facing +Z (4 m yards) with a customer
## each, BoardDeliveries and an elf.
func _build_houses() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(_floor())
	home_a = _home(Vector3(-8, 0, 0), "HomeA")
	home_b = _home(Vector3(8, 0, 0), "HomeB")
	world.add_child(home_a)
	world.add_child(home_b)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(0, 0, 14)
	world.add_child(elf)
	customer_a = _new_customer(home_a)
	customer_b = _new_customer(home_b)


## A world at [param offset]: a floor, [param home_count] homes, a spawner
## ([param waiting] customers with [param patience] s of patience), a shelf
## at SHELF_AT wired to it ([param slots] slots, or its default) and an elf.
func _build_shelf_world(offset: Vector3, home_count: int, waiting: int, patience: float,
		slots: int) -> Dictionary:
	var w := Node3D.new()
	w.position = offset
	root.add_child(w)
	w.add_child(_floor())
	var homes: Array = []
	for i in home_count:
		var home := _home(Vector3(i * 10.0 - 5.0, 0, 0), "Home%d" % i)
		w.add_child(home)
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 1234
	spawner.waiting_count = waiting
	spawner.patience_time = patience
	spawner.respawn_delay = 0.5
	w.add_child(spawner)
	var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	if slots > 0:
		shelf.slot_count = slots
	shelf.spawner = spawner
	shelf.position = SHELF_AT
	w.add_child(shelf)
	var shelf_elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	shelf_elf.position = SHELF_AT + Vector3(0, 0, 4)
	w.add_child(shelf_elf)
	return {world = w, homes = homes, spawner = spawner, shelf = shelf, elf = shelf_elf}


func _home(at: Vector3, home_name: String) -> GreyboxHome:
	var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
	home.name = home_name
	home.has_yard = true
	home.yard_depth = 4.0
	home.position = at
	return home


func _floor() -> StaticBody3D:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	return floor


func _place(at: Vector3, facing: Vector3) -> void:
	at.y = 0.0
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	var dir := _flat(facing).normalized()
	elf.rotation.y = atan2(-dir.x, -dir.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
