extends GameTest
## Addressed packages at the right and wrong house, and giving up. Carrying a
## package addressed to home A, a press beside B's customer or at B's mailbox
## hands nothing over: B shakes their head and keeps waiting, with no words; at
## A's customer it hands over. Lobbed onto B's lawn it's "wrong_house" (0
## points, no popup, a head shake, the package stays loose); onto A's lawn it's "lawn". An unaddressed package hands over to anyone. A
## carried package can't be taken out of an elf's arms by another elf.
## Builds its own world (a tap far from anyone is a
## throw straight ahead).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"

var world: Node3D
var elf: Elf
var home_a: Home
var home_b: Home
var customer_a: Character
var customer_b: Character
var deliveries: Deliveries
var results: Array[String] = []
var landed := {}


func run() -> void:
	_build_houses()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void:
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


## Another elf pressing Grab at a carried package (one picked up off the ground,
## so it has lain loose a while) doesn't take it out of the carrier's arms.
func _carried_stays_carried() -> void:
	var package := _package(null)
	world.add_child(package)
	package.global_position = Vector3(0, 0.15, 8)
	await wait_seconds(0.5)
	_place(Vector3(0, 0, 8.3), Vector3(0, 0, -1))
	await wait_frames(3)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("Grab picks up a loose package", elf.carried_package() == package)
	check("the carried package still counts as having lain loose", package.loose_time() > 0.0,
			"loose %.2f s" % package.loose_time())
	var other: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	other.player_index = 2
	world.add_child(other)
	var box := package.global_position
	var away := _flat(box - elf.global_position).normalized()
	other.global_position = Vector3(box.x, 0, box.z) + away * 0.6
	other.look_at(Vector3(box.x, 0, box.z))
	await wait_frames(10)
	var near := _flat(package.global_position - other.global_position).length()
	check("the other elf faces the carried package, within pickup_range",
			near <= other.pickup_range and other.faces(package.global_position), "%.2f m" % near)
	other.touch_grab = true
	await wait_frames(2)
	other.touch_grab = false
	await wait_frames(2)
	check("the carrier keeps its package", other.grab_presses == 1
			and elf.carried_package() == package and not other.is_carrying(),
			"carrier has %s, other carrying %s" % [elf.carried_package(), other.is_carrying()])
	other.queue_free()
	if elf.is_carrying():
		elf._let_go().queue_free()
	await wait_frames(2)


## A press beside B's customer with A's package: no hand-over, B shakes their head.
func _wrong_customer() -> void:
	_give(_package(home_a))
	_place(customer_b.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	check("wrong customer: still before the press", not customer_b.is_shaking_head())
	await _key(KEY_SPACE, true)
	check("wrong customer: B shakes their head, without a word", customer_b.is_shaking_head()
			and _words(customer_b) == 0, "%d words" % _words(customer_b))
	check("wrong customer: they turn side to side", await _turns(customer_b))
	await _key(KEY_SPACE, false)
	await wait_seconds(0.3)
	check("wrong customer: no hand-over after a full hold", elf.hand_over_target() == null
			and elf.is_carrying() and results.is_empty(),
			"target %s, carrying %s, %s" % [elf.hand_over_target(), elf.is_carrying(), results])
	check("wrong customer: B still waits", customer_b.wants_package() and home_b.customer == customer_b)
	await _key(KEY_SPACE, false)
	await wait_seconds(customer_b.head_shake_time + 0.2)


## The same at B's mailbox.
func _wrong_mailbox() -> void:
	var mailbox := home_b.get_mailbox()
	_place(mailbox.global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	var reach := _flat(mailbox.global_position - elf.global_position).length()
	check("wrong mailbox: the elf is within mailbox_range of B's mailbox", reach <= elf.mailbox_range,
			"%.2f m" % reach)
	check("wrong mailbox: they stopped shaking", not customer_b.is_shaking_head())
	await _key(KEY_SPACE, true)
	check("wrong mailbox: B shakes their head", customer_b.is_shaking_head())
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	check("wrong mailbox: no post after a full hold", elf.hand_over_target() == null
			and elf.is_carrying() and results.is_empty(),
			"target %s, carrying %s, %s" % [elf.hand_over_target(), elf.is_carrying(), results])
	check("wrong mailbox: B still waits", customer_b.wants_package())
	await _key(KEY_SPACE, false)
	await wait_seconds(customer_b.head_shake_time + 0.2)


## At A's customer the same package hands over.
func _right_customer() -> void:
	_place(customer_a.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(0.3)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.5)
	check("right customer: handed over", results == ["handed_over"] and customer_a.has_package
			and not elf.is_carrying(), str(results))
	check("right customer: A says nothing", _words(customer_a) == 0)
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
	check("wrong lawn: nothing pops up", deliveries.popup_text("wrong_house").is_empty())
	check("wrong lawn: the package stays loose", is_instance_valid(package)
			and package.is_in_group(&"packages") and not package.is_spent() and package.loose_time() >= 0.0)
	check("wrong lawn: B still waits", customer_b.wants_package() and home_b.customer == customer_b)
	check("wrong lawn: B shakes their head, without a word", customer_b.is_shaking_head()
			and _words(customer_b) == 0)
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
	await wait_seconds(0.3)
	await _key(KEY_SPACE, false)
	await wait_seconds(0.5)
	check("unaddressed: hands over to B", results == ["handed_over"] and customer_b.has_package,
			str(results))


## Lobs [param package] so it comes down at [param at]: the elf stands
## free_throw_distance out along +Z, facing -Z. False if it didn't land.
func _lob_onto(package: Package, at: Vector3) -> bool:
	_give(package)
	landed = {}
	_place(at + Vector3(0, 0, elf.free_throw_distance), Vector3(0, 0, -1))
	await wait_frames(2)
	check("lob: no customer or mailbox in hold reach", elf._wrong_customer_in_reach() == null
			and elf.hand_over_target() == null and not elf.is_at_mailbox())
	await _key(KEY_F, true)
	await _key(KEY_F, false)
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
	return home.global_position + Vector3(-side * 1.3, 0, 1.4)


## How many lines of text float over [param character].
func _words(character: Character) -> int:
	return character.get_children().filter(func(node: Node) -> bool:
		return node is Label3D and not node.is_queued_for_deletion()).size()


## Whether [param character]'s visual turns clearly both ways during a head shake.
func _turns(character: Character) -> bool:
	var visual := character.get_node("Visual") as Node3D
	var least := 0.0
	var most := 0.0
	while character.is_shaking_head():
		least = minf(least, visual.rotation.y)
		most = maxf(most, visual.rotation.y)
		await wait_frames(1)
	return least < -0.2 and most > 0.2


func _package(address: Home) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.address = address
	return package


func _give(package: Package) -> void:
	if elf.is_carrying():
		elf._let_go().queue_free()
	elf._pick_up(package)


func _new_customer(home: Home) -> Character:
	var customer: Character = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.catches_throws = false
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	return customer


## A floor, homes A and B side by side facing +Z (4 m yards) with a customer
## each, Deliveries and an elf.
func _build_houses() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(_floor())
	home_a = _home(Vector3(-8, 0, 0), "HomeA")
	home_b = _home(Vector3(8, 0, 0), "HomeB")
	world.add_child(home_a)
	world.add_child(home_b)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(0, 0, 14)
	world.add_child(elf)
	customer_a = _new_customer(home_a)
	customer_b = _new_customer(home_b)


func _home(at: Vector3, home_name: String) -> Home:
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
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
