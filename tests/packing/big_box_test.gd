extends GameTest
## Big boxes. Carrying a packed fishbowl box (Package.is_big), the elf walks at
## big_carry_speed_scale of walk_speed (slower than with a small box), holds
## it so its back sits no closer to the body than a small box's, and lobs it
## only big_lob_distance ahead (soft lock on or off). The soft lock ignores
## targets past big_throw_range and never picks a mailbox. At a mailbox it gets
## no hold (a small box of the customer's item does), and posts nothing;
## handed over at the door it serves the customer. Thrown at a mailbox it
## falls through the zone and is graded "lawn", and BoardDeliveries grades a
## big box landing in a mailbox zone "lawn", never "mailbox".
## Builds its own world: three homes facing +Z with 4 m yards, a spawner with
## the three items, BoardDeliveries and an elf. Customers' wanted_item is set
## by hand.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const SPAWN_SEED := 4321
## Open ground in front of the homes, clear of every customer and mailbox.
const OPEN_SPOT := Vector3(0, 0, 28)

var lamp: DeliveryItem
var jar: DeliveryItem
var bowl: DeliveryItem

var world: Node3D
var elf: Elf
var soft_lock: SoftLock
var spawner: CustomerSpawner
var deliveries: BoardDeliveries
var homes: Array[GreyboxHome] = []
var results: Array[String] = []
var mailed := 0
var landed := {}


func run() -> void:
	SoftLock.enabled = false
	lamp = load(LAMP) as DeliveryItem
	jar = load(SPORE_JAR) as DeliveryItem
	bowl = load(FISHBOWL) as DeliveryItem

	_build_world()
	await wait_frames(3)
	soft_lock = elf.get_node("SoftLock") as SoftLock
	deliveries.delivered.connect(func(result: String, _h: GreyboxHome, _at: Vector3) -> void:
		results.append(result))
	elf.package_mailed.connect(func(_p: Package, _c: Character) -> void: mailed += 1)
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void:
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))

	await _speed()
	_carry_pose()
	await _range()
	await _lob(false)
	await _lob(true)
	await _mailbox()
	await _hand_over()
	await _thrown_at_mailbox()
	await _zone_landing()
	SoftLock.enabled = false


## Walking 1 s with a big box covers about walk_speed × big_carry_speed_scale,
## less than with a small box.
func _speed() -> void:
	var small := await _walk_with(_package(lamp, true))
	var big := await _walk_with(_package(bowl, true))
	var expected := elf.walk_speed * elf.big_carry_speed_scale
	check("speed: a big box walks about walk_speed × big_carry_speed_scale in 1 s",
			absf(big - expected) < expected * 0.1, "%.2f m, expected %.2f" % [big, expected])
	check("speed: slower than with a small box", big < small - 0.1, "big %.2f, small %.2f" % [big, small])


## The big box is held so its back face is no closer to the elf than a small
## box's (it doesn't sink into the body).
func _carry_pose() -> void:
	var small_box := _package(lamp, true)
	_give(small_box)
	var small_back := _back_z(small_box)
	var big_box := _package(bowl, true)
	_give(big_box)
	var big_back := _back_z(big_box)
	check("pose: the big box's back is no closer to the body than a small box's",
			big_back <= small_back + 0.01, "big %.3f, small %.3f (elf local z)" % [big_back, small_back])
	elf._let_go().queue_free()


## A waiting customer 6 m ahead is a target with a small box, not a big one;
## 3 m ahead the big box locks them.
func _range() -> void:
	SoftLock.enabled = true
	var customer := await _customer(homes[0], bowl)
	if customer == null:
		return
	var far := 6.0
	check("range: 6 m is past big_throw_range and within lock_range",
			far > soft_lock.big_throw_range and far < soft_lock.lock_range)
	_give(_package(lamp, true))
	_place(customer.global_position + Vector3(0, 0, far), Vector3(0, 0, -1))
	await wait_frames(2)
	var small_target := soft_lock.target()
	check("range: a small box has a target 6 m away", not small_target.is_empty(), str(small_target))
	_give(_package(bowl, true))
	await wait_frames(2)
	var big_target := soft_lock.target()
	check("range: a big box has none", big_target.is_empty(), str(big_target))
	_place(customer.global_position + Vector3(0, 0, 3.0), Vector3(0, 0, -1))
	await wait_frames(2)
	var near_target := soft_lock.target()
	check("range: 3 m away the big box locks the customer",
			near_target.get("node") == customer and near_target.get("kind") == SoftLock.Kind.DOORSTEP,
			str(near_target))
	elf._let_go().queue_free()
	SoftLock.enabled = false


## A big box's tap in the open lands about big_lob_distance ahead.
func _lob(lock: bool) -> void:
	SoftLock.enabled = lock
	var label := "lob (soft lock %s)" % ("on" if lock else "off")
	var box := _package(bowl, true)
	_give(box)
	_place(OPEN_SPOT, Vector3(0, 0, -1))
	await wait_frames(2)
	check("%s: no target in the open" % label, soft_lock.target().is_empty())
	var from := elf.global_position
	landed = {}
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await _wait_landed()
	check("%s: the box lands" % label, not landed.is_empty())
	if not landed.is_empty():
		var offset := _flat((landed.position as Vector3) - from)
		var ahead := -offset.z
		check("%s: it lands about big_lob_distance ahead" % label,
				absf(ahead - elf.big_lob_distance) < 0.3 and absf(offset.x) < 0.05,
				"%.2f m ahead, %.2f aside (big_lob_distance %.2f)" % [ahead, offset.x, elf.big_lob_distance])
	if is_instance_valid(box):
		box.queue_free()
	SoftLock.enabled = false
	await wait_frames(2)


## At a fishbowl customer's mailbox, a big box gets no mailbox target and no
## hold, and holding the button posts nothing. A lamp box at a lamp
## customer's mailbox does get both (the same spot).
func _mailbox() -> void:
	var customer := await _customer(homes[1], lamp)
	if customer == null:
		return
	var mailbox := homes[1].get_mailbox()
	SoftLock.enabled = true
	_give(_package(lamp, true))
	_place(mailbox.global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	check("mailbox: a lamp box at a lamp customer's mailbox has a hold", elf.is_at_mailbox())
	check("mailbox: and the mailbox as its target",
			soft_lock.target().get("kind", -1) == SoftLock.Kind.MAILBOX, str(soft_lock.target()))
	customer.wanted_item = bowl
	var box := _package(bowl, true)
	_give(box)
	await wait_frames(2)
	check("mailbox: a big box at a fishbowl customer's mailbox has no hold",
			not elf.is_at_mailbox() and elf._mailbox_customer_in_reach() == null
			and elf._mailbox_customer_in_reach(true) == null)
	check("mailbox: and no mailbox target",
			soft_lock.target().get("kind", -1) != SoftLock.Kind.MAILBOX, str(soft_lock.target()))
	SoftLock.enabled = false
	results.clear()
	landed = {}
	await _key(KEY_SPACE, true)
	await wait_frames(3)
	check("mailbox: pressing starts no hold", elf.hand_over_target() == null)
	await wait_seconds(elf.mailbox_hold_time + 0.3)
	await _key(KEY_SPACE, false)
	await _wait_landed()
	await wait_seconds(0.3)
	check("mailbox: nothing is posted", mailed == 0 and not results.has("mailbox"),
			"mailed %d, %s" % [mailed, results])
	results.clear()
	if is_instance_valid(box) and customer.carried_package() != box:
		box.queue_free()
	await wait_frames(2)


## Held beside a fishbowl customer, a big box is handed over.
func _hand_over() -> void:
	var customer := await _customer(homes[0], bowl)
	if customer == null:
		return
	results.clear()
	_give(_package(bowl, true))
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.3)
	check("hand-over: a big box is handed over at the door", results == ["handed_over"]
			and customer.has_package and not elf.is_carrying(), str(results))
	results.clear()


## Thrown (a forced hit) straight at a fishbowl customer's mailbox zone, a big
## box falls through it, lands, and is graded lawn: the box isn't swallowed.
func _thrown_at_mailbox() -> void:
	var customer := await _customer(homes[2], bowl)
	if customer == null:
		return
	results.clear()
	var home := homes[2]
	var zone := home.get_mailbox_zone()
	var box := _package(bowl, true)
	_give(box)
	_place(home.get_mailbox().global_position + Vector3(0, 0, 3.0), Vector3(0, 0, -1))
	await wait_frames(2)
	elf.forced_roll = 0.0
	landed = {}
	elf._throw_at({kind = SoftLock.Kind.MAILBOX, node = home, point = zone.global_position, odds = 1.0})
	elf.forced_roll = -1.0
	await _wait_landed()
	await wait_seconds(0.4)
	check("thrown at mailbox: the box isn't caught by the zone",
			not landed.is_empty() and landed.collider != zone, "landed on %s" % landed.get("collider"))
	check("thrown at mailbox: graded lawn", results == ["lawn"], str(results))
	check("thrown at mailbox: the customer claims that same box", is_instance_valid(box)
			and box.is_held() and customer.has_package)
	results.clear()


## BoardDeliveries grades a big box landing in a mailbox zone as lawn: the
## customer claims it, and it's never "mailbox".
func _zone_landing() -> void:
	var customer := await _customer(homes[1], bowl)
	if customer == null:
		return
	results.clear()
	var zone := homes[1].get_mailbox_zone()
	var box := _package(bowl, true)
	world.add_child(box)
	box.global_position = zone.global_position
	box.release()
	await wait_frames(2)
	deliveries._on_landed(zone.global_position, zone, box, {})
	await wait_frames(2)
	check("zone landing: a big box in the mailbox zone is graded lawn", results == ["lawn"], str(results))
	check("zone landing: the customer claims it", customer.has_package)
	results.clear()


## Walks the elf (holding [param package]) 1 s straight ahead from the open
## spot with the up key; returns the flat distance covered.
func _walk_with(package: Package) -> float:
	_give(package)
	_place(OPEN_SPOT, Vector3(0, 0, -1))
	await wait_frames(2)
	var from := elf.global_position
	_press(KEY_W, true)
	await wait_seconds(1.0)
	var walked := _flat(elf.global_position - from).length()
	_press(KEY_W, false)
	await wait_frames(30)
	elf._let_go().queue_free()
	await wait_frames(2)
	return walked


## The carried box's back face (towards the elf), in the elf's local z.
func _back_z(package: Package) -> float:
	var local := elf.global_transform.affine_inverse() * package.global_position
	return local.z + package.box_size().z * 0.5


## Waits for [param home]'s waiting customer and sets what they want.
func _customer(home: GreyboxHome, item: DeliveryItem) -> Character:
	for i in int((spawner.respawn_delay + 3.0) * 60):
		if is_instance_valid(home.customer) and home.customer.wants_package():
			break
		await wait_frames(1)
	var customer := home.customer
	check("a customer waits at %s" % home.name, is_instance_valid(customer) and customer.wants_package())
	if not is_instance_valid(customer):
		return null
	customer.wanted_item = item
	return customer


func _wait_landed() -> void:
	for i in 240:
		if not landed.is_empty():
			return
		await wait_frames(1)


func _package(item: DeliveryItem, packed: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = packed
	return package


func _give(package: Package) -> void:
	if elf.is_carrying():
		elf._let_go().queue_free()
	elf._pick_up(package)


## A floor, three homes in a row facing +Z (4 m yards), a spawner with the
## three items keeping all three waiting, BoardDeliveries and an elf.
func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(_floor())
	for i in 3:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.has_yard = true
		home.yard_depth = 4.0
		home.position = Vector3((i - 1) * 12.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SPAWN_SEED
	spawner.waiting_count = 3
	spawner.patience_time = 300.0
	spawner.respawn_delay = 0.5
	spawner.items = [lamp, jar, bowl] as Array[DeliveryItem]
	world.add_child(spawner)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = OPEN_SPOT
	world.add_child(elf)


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


func _press(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_press(code, pressed)
	await wait_frames(2)
