extends GameTest
## A tap throws straight ahead, free_throw_distance, with no target kind,
## even with a waiting customer right in front. Deliveries
## grades it where it lands: on the yard's lawn or porch the customer walks out
## and picks it up ("lawn"); at a customer with catches_throws they catch it
## ("doorstep"); at a board customer (catches_throws off) it drops at their
## feet, unbonked, graded "lawn", and they float off with their cap on
## (balloon_keeps_hat). Walking over a loose package doesn't pick
## it up; Grab beside it does. A thrown log or an empty box is never graded or
## caught: it lies on the lawn past its lifetime, and the customer keeps
## waiting, where a package is a delivery.
## Builds its own scene: a floor, a Home facing +Z with a yard, a
## customer on its doorstep, an elf and Deliveries.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LOG := preload("res://data/items/log.tres")
const LAMP := preload("res://data/items/lamp.tres")

var world: Node3D
var elf: Elf
var home: Home
var customer: Character
var deliveries: Deliveries
var results: Array[String] = []
var thrown: Array = []


func run() -> void:
	_build_scene()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _home: Home, _at: Vector3) -> void:
		results.append(result))
	elf.package_thrown.connect(func(package: Package, target: Dictionary) -> void:
		thrown.append([package, target]))

	# Onto the yard beside the customer.
	var aim := customer.global_position + Vector3(1.3, 0, 0.9)
	check("the yard aim point is on the lawn or porch", _in_zone(home.get_lawn_zone(), aim)
			or _in_zone(home.get_porch_zone(), aim), "%s" % aim)
	await _throw_to(aim)
	if not thrown.is_empty():
		var target: Dictionary = thrown[0][1]
		check("a free throw has no target kind", not target.has("kind"), "%s" % target)
		check("it's aimed free_throw_distance ahead", (target.get("aim", Vector3.INF) as Vector3)
				.distance_to(aim) < 0.05, "aim %s, expected %s" % [target.get("aim"), aim])
	await wait_seconds(2.0)
	check("landing in the yard is graded lawn", results == ["lawn"], "%s" % [results])
	check("the customer goes to pick it up", customer.state == Character.State.COLLECTING
			or customer.has_package, "state %d" % customer.state)

	await _not_a_package(aim)

	# Straight at a fresh customer who catches throws (the old route's way).
	_new_customer()
	results.clear()
	thrown.clear()
	await wait_frames(3)
	await _throw_to(customer.global_position)
	await wait_seconds(2.0)
	check("a customer who catches throws catches it", customer.has_package, "results %s" % [results])
	check("and it's graded doorstep", results == ["doorstep"], "%s" % [results])

	# Straight at a board customer: drops at their feet, lawn, and they keep their cap.
	_new_customer()
	customer.catches_throws = false
	customer.balloon_keeps_hat = true
	results.clear()
	thrown.clear()
	await wait_frames(3)
	await _throw_to(customer.global_position)
	for i in 120:
		if not results.is_empty():
			break
		await wait_frames(1)
	await wait_frames(2)
	check("a board customer doesn't catch a throw", customer.carried_package() == null
			or not thrown.is_empty() and customer.carried_package() != thrown[0][0])
	check("a throw at a board customer is graded lawn", results == ["lawn"], "%s" % [results])
	check("it doesn't knock them down", customer.state != Character.State.DOWN, "state %d" % customer.state)
	for i in 600:
		if customer.state == Character.State.LIFTING:
			break
		await wait_frames(1)
	check("they pick it up and float off", customer.state == Character.State.LIFTING, "state %d" % customer.state)
	check("they keep their cap on the balloon", customer._ragdoll != null and customer._ragdoll.hat == null
			and _has_cap(customer))

	# Walking over a loose package doesn't pick it up, and Grab does.
	var loose: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	# It stays until picked up.
	loose.lifetime = 0.0
	world.add_child(loose)
	loose.global_position = Vector3(12, 0.3, 12)
	loose.release()
	_place(Vector3(14, 0, 12), Vector3.LEFT)
	await wait_seconds(1.0)
	check("a package away from the elf isn't picked up", not elf.is_carrying())
	Input.action_press("p1_left")
	var over := await until(func() -> bool:
		return flat(loose.global_position - elf.global_position).length() < 0.2, 2.0)
	Input.action_release("p1_left")
	await wait_frames(5)
	check("walking over a loose package doesn't pick it up", over and not elf.is_carrying(),
			"over it %s, carrying %s" % [over, elf.carried_package()])
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("Grab there picks it up", elf.carried_package() == loose)


## At one waiting customer who ordered a lamp: a log and an empty box, each on
## the lawn and right at them, deliver nothing; then a lamp package in the same
## spot does.
func _not_a_package(lawn: Vector3) -> void:
	_new_customer()
	customer.wanted_item = LAMP
	await wait_frames(3)
	for at_customer: bool in [false, true]:
		for boxed: bool in [false, true]:
			var label := "%s thrown %s" % ["an empty box" if boxed else "a log",
					"at a waiting customer" if at_customer else "on their lawn"]
			var load_ := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
			if boxed:
				load_.open = true
			else:
				load_.item = LOG
				load_.packed = false
			load_.lifetime = 0.5
			results.clear()
			thrown.clear()
			await _throw_to(customer.global_position if at_customer else lawn, load_)
			check("%s is reported as thrown" % label, thrown.size() == 1 and thrown[0][0] == load_)
			await wait_seconds(2.5)
			check("%s isn't graded" % label, results.is_empty(), "%s" % [results])
			check("%s leaves them waiting" % label, customer.wants_package() and not customer.has_package
					and customer.state != Character.State.DOWN, "state %d" % customer.state)
			check("%s lies there past its lifetime" % label, is_instance_valid(load_) and load_.loose_time() > 0.6)
			if is_instance_valid(load_):
				load_.free()
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = LAMP
	results.clear()
	thrown.clear()
	await _throw_to(lawn, package)
	await wait_seconds(2.0)
	check("a package of what they ordered, on the same spot, is graded", results == ["lawn"], "%s" % [results])


## Puts [param load_] (a new package when null) in the elf's arms, stands it free_throw_distance short of
## [param aim] facing it (from +Z), and taps the button.
func _throw_to(aim: Vector3, load_: Package = null) -> void:
	elf._pick_up(load_ if load_ else (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
	_place(aim + Vector3(0, 0, elf.free_throw_distance), Vector3.FORWARD)
	await wait_frames(2)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
	check("the tap throws", not elf.is_carrying() and not thrown.is_empty())


func _build_scene() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_yard = true
	world.add_child(home)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	world.add_child(elf)
	_new_customer()


func _new_customer() -> void:
	if is_instance_valid(customer):
		customer.queue_free()
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer


## True if [param character]'s cap mesh rides on their ragdoll's torso.
func _has_cap(character: Character) -> bool:
	for node in character.find_children("Cap", "Node3D", true, false):
		if node.get_parent() == character._ragdoll.torso:
			return true
	return false


func _in_zone(zone: DeliveryZone, point: Vector3) -> bool:
	if zone == null:
		return false
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point + Vector3.UP * 0.1
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = zone.collision_layer
	for hit in elf.get_world_3d().direct_space_state.intersect_point(query):
		if hit.collider == zone:
			return true
	return false


func _place(at: Vector3, facing: Vector3) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	var dir := Vector3(facing.x, 0, facing.z).normalized()
	elf.rotation.y = atan2(-dir.x, -dir.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
