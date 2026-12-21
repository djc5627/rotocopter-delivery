extends GameTest
## Orders. A CustomerSpawner with items gives each customer it puts out a
## wanted_item from the list, rolled with its own seeded RNG; over 30 customers
## each item comes up. The Wanted icon over their head holds a copy of that
## item's model (the package box hidden), and shows even with show_wanted_icon
## off; every mesh of that copy wears the icon's yellow outline (a
## material_overlay in the customer's wanted_outline_color). Only a packed box of their item serves them: handed over it's
## "handed_over"; another item's box at the hand-over starts no hold and they
## shout "Not mine!"; an unpacked item of the right kind is never handed over
## (the press sets it down). Another item's box lobbed onto their lawn is
## "wrong_item": 0 points, "Wrong item!" popup, the box stays loose; their own
## item's box there is "lawn". Posted in their mailbox, they get a fresh box of
## their item. A customer giving up leaves a box of their item lying loose
## where it is. A spawner with no items makes customers who take any package.
## Builds its own worlds (a tap away from anyone is a
## throw straight ahead). Customers in the delivery checks have their
## wanted_item set by hand to a small item (big boxes have their own rules).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const SPAWN_SEED := 4321

var lamp: DeliveryItem
var jar: DeliveryItem
var bowl: DeliveryItem
var items: Array[DeliveryItem] = []

var world: Node3D
var elf: Elf
var spawner: CustomerSpawner
var deliveries: Deliveries
var homes: Array[Home] = []
var results: Array[String] = []
var landed := {}


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	jar = load(SPORE_JAR) as DeliveryItem
	bowl = load(FISHBOWL) as DeliveryItem
	items = [lamp, jar, bowl]

	await _rolls()
	await _no_items()

	_build_world()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void:
		results.append(result))
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void:
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))

	await _icon()
	await _hand_over_match()
	await _hand_over_wrong()
	await _unpacked()
	await _wrong_lawn()
	await _right_lawn()
	await _mailbox()
	await _give_up()


## 30 customers from a seeded spawner with the three items: each wants one
## from the list, each item comes up, and each shows its item overhead.
func _rolls() -> void:
	var w := Node3D.new()
	w.position = Vector3(0, 0, 500)
	root.add_child(w)
	for i in 30:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3((i % 6) * 8.0, 0, (i / 6) * 10.0)
		w.add_child(home)
	var roll_spawner := CustomerSpawner.new()
	roll_spawner.spawn_seed = SPAWN_SEED
	roll_spawner.waiting_count = 30
	roll_spawner.items = items
	w.add_child(roll_spawner)
	await wait_frames(3)
	var customers := roll_spawner.waiting_customers()
	check("rolls: 30 customers came out", customers.size() == 30, "%d" % customers.size())
	var counts := {}
	var outside := 0
	var wrong_icon := 0
	for customer in customers:
		var wanted := customer.wanted_item
		if wanted == null or not items.has(wanted):
			outside += 1
			continue
		counts[wanted.id] = int(counts.get(wanted.id, 0)) + 1
		if not _shows(customer, wanted):
			wrong_icon += 1
	check("rolls: every customer wants an item from the list", outside == 0, "%d without" % outside)
	check("rolls: each of the three items comes up", counts.size() == 3
			and counts.values().all(func(n: int) -> bool: return n > 0), str(counts))
	check("rolls: each customer shows their item overhead", wrong_icon == 0, "%d wrong" % wrong_icon)
	w.queue_free()
	await wait_frames(2)


## A spawner with no items: customers want nothing in particular, show no
## icon (as before), and a plain package or any packed box goes to them.
func _no_items() -> void:
	var w := Node3D.new()
	w.position = Vector3(500, 0, 0)
	root.add_child(w)
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	w.add_child(home)
	var plain_spawner := CustomerSpawner.new()
	plain_spawner.spawn_seed = SPAWN_SEED
	plain_spawner.waiting_count = 1
	w.add_child(plain_spawner)
	await wait_frames(3)
	var customer := home.customer
	check("no items: a customer came out", is_instance_valid(customer) and customer.wants_package())
	if not is_instance_valid(customer):
		w.queue_free()
		return
	check("no items: they want no item in particular", customer.wanted_item == null)
	check("no items: no icon over them",
			not customer.get_node("Wanted").visible)
	var plain := _package(null, true)
	var boxed := _package(lamp, true)
	var unpacked := _package(lamp, false)
	check("no items: a plain package goes to them", DeliveryRules.goes_to(plain, home))
	check("no items: a lamp box goes to them", DeliveryRules.goes_to(boxed, home))
	check("no items: an unpacked lamp doesn't", not DeliveryRules.goes_to(unpacked, home))
	for package in [plain, boxed, unpacked]:
		package.free()
	w.queue_free()
	await wait_frames(2)


## The Wanted icon holds the wanted item's model, and switches with it.
func _icon() -> void:
	var customer := await _customer(homes[0], lamp)
	if customer == null:
		return
	check("icon: shown over a waiting customer, with show_wanted_icon off",
			customer.get_node("Wanted").visible and not customer.show_wanted_icon)
	check("icon: holds the lamp's model, and not the package box", _shows(customer, lamp)
			and not (customer.get_node("Wanted/Box") as Node3D).visible, _icon_text(customer))
	check("icon: every mesh of the lamp's model has the yellow outline", _outline_text(customer) == "",
			_outline_text(customer))
	customer.wanted_item = jar
	check("icon: switches to the spore jar's model", _shows(customer, jar) and not _shows(customer, lamp),
			_icon_text(customer))
	check("icon: every mesh of the spore jar's model has the yellow outline", _outline_text(customer) == "",
			_outline_text(customer))
	customer.wanted_item = lamp


## A packed box of their item handed over serves them.
func _hand_over_match() -> void:
	var customer := await _customer(homes[0], lamp)
	if customer == null:
		return
	_give(_package(lamp, true))
	await _hold_beside(customer, elf.hand_over_time + 0.2)
	await wait_seconds(0.3)
	check("matching box: handed over", results == ["handed_over"] and customer.has_package
			and not elf.is_carrying(), "%s, has %s" % [results, customer.has_package])
	results.clear()


## Another item's box at the hand-over: "Not mine!", no hold, still waiting.
func _hand_over_wrong() -> void:
	var customer := await _customer(homes[1], lamp)
	if customer == null:
		return
	var box := _package(jar, true)
	_give(box)
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	check("wrong box: no shouts before the press", _shouts(customer) == 0)
	await _key(KEY_SPACE, true)
	check("wrong box: they shout \"Not mine!\"", _shouts(customer) == 1, "%d" % _shouts(customer))
	await wait_seconds(elf.hand_over_time + 0.2)
	check("wrong box: no hold and no hand-over", elf.hand_over_target() == null
			and elf.carried_package() == box and results.is_empty(),
			"target %s, carrying %s, %s" % [elf.hand_over_target(), elf.carried_package(), results])
	check("wrong box: still waiting", customer.wants_package())
	await _key(KEY_SPACE, false)
	if elf.is_carrying():
		elf._let_go().queue_free()
	await wait_seconds(elf.wrong_shout_cooldown + 0.2)


## An unpacked lamp at a lamp customer is never handed over.
func _unpacked() -> void:
	var customer := await _customer(homes[1], lamp)
	if customer == null:
		return
	var item := _package(lamp, false)
	_give(item)
	check("unpacked: an unpacked lamp doesn't go to a lamp customer",
			not DeliveryRules.goes_to(item, homes[1], customer))
	await _hold_beside(customer, elf.hand_over_time + 0.2)
	await wait_seconds(0.3)
	check("unpacked: no hand-over, still waiting", results.is_empty() and customer.wants_package()
			and not customer.has_package, "%s" % [results])
	check("unpacked: the customer doesn't take it", is_instance_valid(item)
			and customer.carried_package() != item)
	if is_instance_valid(item):
		item.queue_free()
	await wait_frames(2)


## A spore jar box lobbed onto a lamp customer's lawn: wrong_item, 0 points,
## the box stays loose, they shout and keep waiting.
func _wrong_lawn() -> void:
	var customer := await _customer(homes[2], lamp)
	if customer == null:
		return
	var box := _package(jar, true)
	var score := deliveries.score
	if not await _lob_onto(box, _lawn_point(homes[2])):
		return
	await wait_seconds(0.3)
	check("wrong lawn: graded wrong_item", results == ["wrong_item"], str(results))
	check("wrong lawn: worth 0 points", deliveries.score == score
			and int(deliveries.points.get("wrong_item", -1)) == 0,
			"score %d, was %d" % [deliveries.score, score])
	check("wrong lawn: the popup says \"Wrong item!\"", deliveries.last_popup_text == "Wrong item!",
			deliveries.last_popup_text)
	check("wrong lawn: the box stays loose", is_instance_valid(box) and box.is_in_group(&"packages")
			and not box.is_spent() and box.loose_time() >= 0.0)
	check("wrong lawn: still waiting", customer.wants_package() and homes[2].customer == customer)
	check("wrong lawn: they shout \"Not mine!\"", _shouts(customer) == 1, "%d" % _shouts(customer))
	results.clear()
	if is_instance_valid(box):
		box.queue_free()
	await wait_seconds(elf.wrong_shout_cooldown + 0.2)


## Their own item's box lobbed onto the same lawn: lawn.
func _right_lawn() -> void:
	var customer := await _customer(homes[2], lamp)
	if customer == null:
		return
	if not await _lob_onto(_package(lamp, true), _lawn_point(homes[2])):
		return
	await wait_seconds(0.3)
	check("right lawn: graded lawn", results == ["lawn"], str(results))
	check("right lawn: they take it", customer.has_package)
	results.clear()


## Posting a spore jar box in a spore jar customer's mailbox: they get a fresh
## packed spore jar box.
func _mailbox() -> void:
	var customer := await _customer(homes[1], jar)
	if customer == null:
		return
	var box := _package(jar, true)
	_give(box)
	var mailbox := homes[1].get_mailbox()
	_place(mailbox.global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	check("mailbox: the elf is at the mailbox", elf.is_at_mailbox(), "%.2f m" %
			_flat(mailbox.global_position - elf.global_position).length())
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.3)
	check("mailbox: graded mailbox", results == ["mailbox"], str(results))
	var fresh := customer.carried_package()
	check("mailbox: they get a fresh packed spore jar box", fresh != null and fresh != box
			and fresh.item == jar and fresh.packed and fresh.shows_box(),
			"carrying %s, item %s" % [fresh, fresh.item if fresh else null])
	results.clear()


## A customer giving up leaves a box of their item lying where it is.
func _give_up() -> void:
	var customer := await _customer(homes[0], lamp)
	if customer == null:
		return
	var box := _package(lamp, true)
	world.add_child(box)
	box.global_position = homes[0].global_position + Vector3(3.0, 0.15, 8.0)
	box.release()
	await wait_seconds(0.5)
	check("give up: the lamp box lies loose", is_instance_valid(box) and box.loose_time() >= 0.0
			and box.is_in_group(&"packages"))
	check("give up: the customer gives up", spawner.lose_customer(homes[0]) and customer.gave_up)
	await wait_seconds(spawner.give_up_linger + spawner.give_up_shrink_time + 0.5)
	check("give up: the box is still there", is_instance_valid(box) and box.is_in_group(&"packages")
			and not box.is_spent())


## Waits for [param home]'s waiting customer and sets what they want.
func _customer(home: Home, item: DeliveryItem) -> Character:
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


## True if [param customer]'s Wanted icon holds [param item]'s model.
func _shows(customer: Character, item: DeliveryItem) -> bool:
	for child in customer.get_node("Wanted").get_children():
		if child.scene_file_path == item.model.resource_path and not child.is_queued_for_deletion():
			return true
	return false


## "" if the visible meshes in [param customer]'s Wanted icon (3 or more)
## all wear an outline overlay in its wanted_outline_color (the yellow
## default); else what's wrong.
func _outline_text(customer: Character) -> String:
	if not customer.wanted_outline_color.is_equal_approx(Color(1.0, 0.85, 0.2)):
		return "outline colour %s, not yellow" % customer.wanted_outline_color
	var meshes := customer.get_node("Wanted").find_children("*", "MeshInstance3D", true, false).filter(
			func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and not m.is_queued_for_deletion())
	if meshes.size() < 3:
		return "only %d visible meshes" % meshes.size()
	var bare := []
	for m: MeshInstance3D in meshes:
		var overlay := m.material_overlay as ShaderMaterial
		var color: Variant = overlay.get_shader_parameter(&"outline_color") if overlay else null
		if not (color is Color and (color as Color).is_equal_approx(customer.wanted_outline_color)):
			bare.append("%s %s" % [m.name, m.material_overlay])
	return "" if bare.is_empty() else "without the outline: %s" % [bare]


func _icon_text(customer: Character) -> String:
	return str(customer.get_node("Wanted").get_children().map(
			func(n: Node) -> String: return "%s %s" % [n.name, n.scene_file_path]))


## Stands the elf beside [param customer] facing them and holds the button
## for [param seconds].
func _hold_beside(customer: Character, seconds: float) -> void:
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(seconds)
	await _key(KEY_SPACE, false)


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
func _lawn_point(home: Home) -> Vector3:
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
## three items keeping all three waiting, Deliveries and an elf.
func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(_floor())
	for i in 3:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.has_yard = true
		home.yard_depth = 4.0
		home.position = Vector3((i - 1) * 12.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SPAWN_SEED
	spawner.waiting_count = 3
	spawner.respawn_delay = 0.5
	spawner.items = items
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(0, 0, 14)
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


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
