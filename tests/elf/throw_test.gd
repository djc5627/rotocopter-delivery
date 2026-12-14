extends GameTest
## Throwing at a soft-lock target: the roll (forced_roll here) decides hit or
## miss, and the flight only shows it. A hit at a doorstep customer is caught,
## at a mailbox it's caught by the mailbox zone, at a bystander it knocks them
## down. A miss at a customer ends at a window of their home, at a mailbox on
## the lawn miss_scatter in from it, at a bystander on the ground miss_scatter
## beside them. Each is thrown standing still and walking at full speed (no
## carried velocity), and the doorstep throws cross the yard fence. Also
## checks package_thrown and Character.serve_by_mailbox(). Builds its own
## scene: a floor, a GreyboxHome facing +Z with a yard, a customer on its
## doorstep, a bystander and an elf (no camera, so W walks toward -Z).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BYSTANDER_AT := Vector3(8, 0, 6)
const HIT := 0.0
const MISS := 0.99

var world: Node3D
var elf: Elf
var home: GreyboxHome
var customer: Character
var bystander: Character
var thrown: Array = []
var landed := {}


func run() -> void:
	# Written for aim assist on (it defaults to off).
	SoftLock.enabled = true
	_build_scene()
	await wait_frames(3)
	elf.package_thrown.connect(func(package: Package, target: Dictionary) -> void:
		thrown.append([package, target])
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))
	check("the home has a yard fence", home.get_fence() != null)

	for moving: bool in [false, true]:
		var how := "walking" if moving else "standing"
		for approach: Array in _doorstep_approaches():
			await _doorstep_hit(moving, "%s %s" % [how, approach[0]], approach)
			await _doorstep_miss(moving, "%s %s" % [how, approach[0]], approach)
		await _mailbox_hit(moving, how)
		await _mailbox_miss(moving, how)
		await _bystander_hit(moving, how)
		await _bystander_miss(moving, how)
	await _serve_by_mailbox()


## Ways up to the customer: [label, out, distance, walking keys, fence between].
## The diagonals cross the yard's side fences; straight on comes up the path
## through the gate, the nearest just outside hand_over_range.
func _doorstep_approaches() -> Array:
	return [
		["from the right", Vector3(1, 0, 1), 4.2, [KEY_W, KEY_A], true],
		["from the left", Vector3(-1, 0, 1), 4.2, [KEY_W, KEY_D], true],
		["straight on at 2 m", Vector3(0, 0, 1), 2.0, [KEY_W], false],
		["straight on, just out of hand-over range", Vector3(0, 0, 1), elf.hand_over_range + 0.3, [KEY_W], false],
	]


func _doorstep_hit(moving: bool, how: String, approach: Array) -> void:
	_new_customer()
	await wait_frames(2)
	var result := await _throw(HIT, moving, customer.global_position, approach[1], approach[2],
			approach[3], approach[4])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	check("%s: the doorstep throw targets the customer" % how,
			target.get("kind") == SoftLock.Kind.DOORSTEP and target.get("node") == customer, _describe(target))
	check("%s: package_thrown says it's a hit, aimed at the chest" % how, target.get("hit") == true
			and (target.get("aim", Vector3.INF) as Vector3).is_equal_approx(target.get("point", Vector3.ZERO)),
			"hit %s, aim %s" % [target.get("hit"), target.get("aim")])
	await wait_frames(5)
	check("%s: a doorstep hit is caught" % how, customer.has_package
			and customer.carried_package() == result.package, "landed on %s, has_package %s"
			% [_name(result.collider), customer.has_package])


func _doorstep_miss(moving: bool, how: String, approach: Array) -> void:
	_new_customer()
	await wait_frames(2)
	var result := await _throw(MISS, moving, customer.global_position, approach[1], approach[2],
			approach[3], approach[4])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	check("%s: package_thrown says it's a doorstep miss" % how, target.get("kind") == SoftLock.Kind.DOORSTEP
			and target.get("hit") == false and target.has("window"), _describe(target))
	var points := home.get_window_points()
	var window: int = target.get("window", -1)
	var at: Vector3 = result.position
	var to_window := at.distance_to(points[window]) if window >= 0 and window < points.size() else INF
	check("%s: a doorstep miss ends at the window it names" % how, to_window < 0.4
			and Character.from_collider(result.collider) == null and not result.collider is DeliveryZone,
			"%.2f m from window %d, hit %s" % [to_window, window, _name(result.collider)])
	await wait_seconds(0.5)
	check("%s: after a doorstep miss the customer still waits" % how, customer.wants_package())


func _mailbox_hit(moving: bool, how: String) -> void:
	_new_customer()
	await wait_frames(2)
	var mailbox := home.get_mailbox().global_position
	var result := await _throw(HIT, moving, mailbox, Vector3(0, 0, 1), 3.5, [KEY_W])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	check("%s: the throw targets the mailbox" % how, target.get("kind") == SoftLock.Kind.MAILBOX
			and target.get("node") == home and target.get("hit") == true, _describe(target))
	check("%s: a mailbox hit is caught by the mailbox zone" % how,
			result.collider == home.get_mailbox_zone() and (result.package as Package).is_spent(),
			"hit %s" % _name(result.collider))


func _mailbox_miss(moving: bool, how: String) -> void:
	# The customer from the mailbox hit is still waiting (nothing served them).
	if not customer.wants_package():
		_new_customer()
	await wait_frames(2)
	var mailbox := home.get_mailbox().global_position
	var result := await _throw(MISS, moving, mailbox, Vector3(0, 0, 1), 3.5, [KEY_W])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	var expected := mailbox - home.global_basis.z.normalized() * elf.miss_scatter
	check("%s: package_thrown says it's a mailbox miss aimed at the lawn" % how,
			target.get("kind") == SoftLock.Kind.MAILBOX and target.get("hit") == false
			and (target.get("aim", Vector3.INF) as Vector3).distance_to(expected) < 0.01,
			"aim %s, expected %s" % [target.get("aim"), expected])
	var at: Vector3 = result.position
	check("%s: a mailbox miss lands within 0.5 m of the lawn point" % how,
			at.distance_to(expected) < 0.5 and not result.collider is DeliveryZone
			and Character.from_collider(result.collider) == null,
			"landed %s, expected %s, on %s" % [at, expected, _name(result.collider)])
	check("the lawn point is on the lawn", _in_zone(home.get_lawn_zone(), expected))
	await wait_frames(10)
	var package: Variant = result.package
	check("%s: a mailbox miss lies loose" % how, is_instance_valid(package) and not (package as Package).is_spent()
			and not (package as Package).is_held() and (package as Package).loose_time() >= 0.0)


func _bystander_hit(moving: bool, how: String) -> void:
	_new_bystander()
	await wait_frames(2)
	var result := await _throw(HIT, moving, bystander.global_position, Vector3(1, 0, 0), 3.0, [KEY_A])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	check("%s: the throw targets the bystander" % how, target.get("kind") == SoftLock.Kind.BYSTANDER
			and target.get("node") == bystander and target.get("hit") == true, _describe(target))
	await wait_frames(2)
	check("%s: a bystander hit knocks them down" % how, bystander.state == Character.State.DOWN,
			"state %d, hit %s" % [bystander.state, _name(result.collider)])


func _bystander_miss(moving: bool, how: String) -> void:
	_new_bystander()
	await wait_frames(2)
	var result := await _throw(MISS, moving, bystander.global_position, Vector3(1, 0, 0), 3.0, [KEY_A])
	if result.is_empty():
		return
	var at: Vector3 = result.position
	var aside := _flat(at - bystander.global_position).length()
	check("%s: a bystander miss lands about miss_scatter beside them" % how,
			absf(aside - elf.miss_scatter) < 0.5 and Character.from_collider(result.collider) == null,
			"%.2f m away (want %.2f), on %s" % [aside, elf.miss_scatter, _name(result.collider)])
	await wait_frames(5)
	check("%s: after a miss the bystander is still standing" % how, bystander.state != Character.State.DOWN,
			"state %d" % bystander.state)


func _serve_by_mailbox() -> void:
	_new_customer()
	await wait_frames(2)
	check("before serve_by_mailbox the customer waits", customer.wants_package())
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	customer.serve_by_mailbox(package)
	await wait_frames(2)
	check("serve_by_mailbox: the customer has the package", customer.has_package
			and not customer.wants_package() and customer.carried_package() == package)
	check("serve_by_mailbox: the balloon comes out", is_instance_valid(customer.balloon)
			and customer.state == Character.State.INFLATING, "state %d" % customer.state)
	await wait_seconds(customer.balloon.inflate_time + customer.lift_delay + 0.3)
	check("serve_by_mailbox: they float off", is_instance_valid(customer)
			and customer.state == Character.State.LIFTING, "state %d" % (customer.state if is_instance_valid(customer) else -1))


## Gives the elf a package and throws it at whatever it's locked on (with
## [param roll] forced), from [param distance] (flat) out from [param toward]
## along [param out]. Standing still, it's placed there facing in; moving, it
## walks in holding [param keys] from further out and presses on the way.
## Returns {package, target, position, collider}, or {} if nothing happened.
func _throw(roll: float, moving: bool, toward: Vector3, out: Vector3, distance: float,
		keys: Array, fence_between: bool = false) -> Dictionary:
	_give_package()
	elf.forced_roll = roll
	thrown.clear()
	landed = {}
	var dir := _flat(out).normalized()
	var press_at := toward + dir * distance
	press_at.y = 0.0
	if moving:
		_place(press_at + dir * 3.0, -dir)
		await wait_frames(1)
		for key: Key in keys:
			_key_now(key, true)
		for i in 120:
			await wait_frames(1)
			if _flat(elf.global_position - toward).length() <= distance:
				break
		var speed := _flat(elf.velocity).length()
		check("walking at full speed when throwing", speed > elf.top_speed() * 0.95,
				"%.2f m/s, top %.2f" % [speed, elf.top_speed()])
	else:
		_place(press_at, -dir)
		await wait_frames(2)
	if fence_between:
		var query := PhysicsRayQueryParameters3D.create(elf.global_position + Vector3.UP * 0.2,
				customer.global_position + Vector3.UP * 0.2, Elf.FENCES_LAYER)
		var fence := elf.get_world_3d().direct_space_state.intersect_ray(query)
		check("a fence stands between the elf and the customer", not fence.is_empty())
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	for key: Key in keys:
		_key_now(key, false)
	if thrown.is_empty():
		check("the tap throws", false, "carrying %s" % elf.is_carrying())
		return {}
	var package: Package = thrown[0][0]
	var target: Dictionary = thrown[0][1]
	for i in 240:
		if not landed.is_empty():
			break
		await wait_frames(1)
	check("the throw lands", not landed.is_empty())
	if landed.is_empty():
		return {}
	elf.velocity = Vector3.ZERO
	return {package = package, target = target, position = landed.position, collider = landed.collider}


func _give_package() -> void:
	if not elf.is_carrying():
		elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())


## A fresh customer on the doorstep (one still waiting there is removed).
func _new_customer() -> void:
	if is_instance_valid(customer) and customer.wants_package():
		customer.queue_free()
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	# Not global_transform: the tree isn't running yet while the test builds.
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer


func _new_bystander() -> void:
	if is_instance_valid(bystander):
		bystander.queue_free()
	bystander = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	bystander.routine = Character.Routine.STAND
	bystander.position = BYSTANDER_AT
	world.add_child(bystander)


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
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	# Throws here start beside the mailbox: no mailbox holds (mailbox_hold_test has those).
	elf.mailbox_range = 0.0
	world.add_child(elf)
	_new_customer()
	_new_bystander()


func _in_zone(zone: DeliveryZone, point: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point + Vector3.UP * 0.1
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = zone.collision_layer
	for hit in elf.get_world_3d().direct_space_state.intersect_point(query):
		if hit.collider == zone:
			return true
	return false


## Puts the elf at [param at], facing [param facing] (flat), standing still.
func _place(at: Vector3, facing: Vector3) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	var dir := _flat(facing).normalized()
	elf.rotation.y = atan2(-dir.x, -dir.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _name(collider: Object) -> String:
	if collider == null:
		return "nothing"
	var character := Character.from_collider(collider)
	if character:
		return "character %s" % character.name
	return (collider as Node).name if collider is Node else str(collider)


func _describe(t: Dictionary) -> String:
	if not t.has("kind"):
		return "no target"
	return "%s %s, odds %.2f, hit %s" % [SoftLock.Kind.keys()[t.kind], (t.node as Node).name, t.odds, t.get("hit")]


func _key_now(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_key_now(code, pressed)
	await wait_frames(2)
