extends GameTest
## Throwing: carrying a package, a tap out of hold reach throws it straight
## ahead, landing free_throw_distance ahead on flat ground, standing still or
## walking at full speed (no carried velocity), with package_thrown sending
## just {aim}. Thrown straight at a waiting customer who catches throws
## (across the yard fence on the diagonals) it's caught; at a bystander it
## knocks them down. A big box goes only big_lob_distance. Also checks
## Character.serve_by_mailbox(). Builds its own scene: a floor, a Home facing
## +Z with a yard, a customer on its doorstep, a bystander and an elf (no
## camera, so W walks toward -Z).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const FISHBOWL := "res://data/items/fishbowl.tres"
const BYSTANDER_AT := Vector3(8, 0, 6)
## Open ground, clear of the home, the customer and the bystander.
const OPEN_SPOT := Vector3(-10, 0, 20)

var world: Node3D
var elf: Elf
var home: Home
var customer: Character
var bystander: Character
var thrown: Array = []
var landed := {}


func run() -> void:
	_build_scene()
	await wait_frames(3)
	elf.package_thrown.connect(func(package: Package, target: Dictionary) -> void:
		thrown.append([package, target, elf.global_position, _flat(-elf.global_basis.z).normalized()])
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))
	check("the home has a yard fence", home.get_fence() != null)

	for moving: bool in [false, true]:
		var how := "walking" if moving else "standing"
		await _open_ground(moving, how)
		for approach: Array in _customer_approaches():
			await _at_customer(moving, "%s %s" % [how, approach[0]], approach)
		await _at_bystander(moving, how)
	await _big_box()
	await _serve_by_mailbox()


## Ways up to the customer: [label, out, walking keys, fence between]. The
## diagonals cross the yard's side fences; straight on comes up the path
## through the gate.
func _customer_approaches() -> Array:
	return [
		["from the right", Vector3(1, 0, 1), [KEY_W, KEY_A], true],
		["from the left", Vector3(-1, 0, 1), [KEY_W, KEY_D], true],
		["straight on", Vector3(0, 0, 1), [KEY_W], false],
	]


## In the open, the throw lands free_throw_distance ahead of where the elf
## let go, and package_thrown names that point as its aim, with no kind.
func _open_ground(moving: bool, how: String) -> void:
	var result := await _throw(moving, OPEN_SPOT, Vector3(0, 0, 1), [KEY_W])
	if result.is_empty():
		return
	var target: Dictionary = result.target
	check("%s: package_thrown sends just an aim" % how, target.size() == 1 and target.has("aim"), str(target))
	var offset := _flat((result.position as Vector3) - (result.from as Vector3))
	var ahead := offset.dot(result.forward)
	var aside := (offset - (result.forward as Vector3) * ahead).length()
	check("%s: it lands about free_throw_distance ahead" % how,
			absf(ahead - elf.free_throw_distance) < 0.3 and aside < 0.05,
			"%.2f m ahead (want %.2f), %.2f aside" % [ahead, elf.free_throw_distance, aside])
	check("%s: it lands where package_thrown aimed" % how,
			_flat((result.position as Vector3) - (target.get("aim", Vector3.INF) as Vector3)).length() < 0.3,
			"landed %s, aim %s" % [result.position, target.get("aim")])
	await wait_frames(10)
	var package: Variant = result.package
	check("%s: it lies loose" % how, is_instance_valid(package) and not (package as Package).is_spent()
			and not (package as Package).is_held() and (package as Package).loose_time() >= 0.0)
	if is_instance_valid(package):
		(package as Package).queue_free()


func _at_customer(moving: bool, how: String, approach: Array) -> void:
	_new_customer()
	await wait_frames(2)
	var result := await _throw(moving, customer.global_position, approach[1], approach[2], approach[3])
	if result.is_empty():
		return
	await wait_frames(5)
	check("%s: a straight throw at the customer is caught" % how, customer.has_package
			and customer.carried_package() == result.package, "landed on %s, has_package %s"
			% [_name(result.collider), customer.has_package])


func _at_bystander(moving: bool, how: String) -> void:
	_new_bystander()
	await wait_frames(2)
	var result := await _throw(moving, bystander.global_position, Vector3(1, 0, 0), [KEY_A])
	if result.is_empty():
		return
	await wait_frames(2)
	check("%s: a straight throw at a bystander knocks them down" % how,
			bystander.state == Character.State.DOWN,
			"state %d, hit %s" % [bystander.state, _name(result.collider)])


## A big box goes only big_lob_distance ahead.
func _big_box() -> void:
	var box: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	box.item = load(FISHBOWL) as DeliveryItem
	box.packed = true
	check("big box: a fishbowl box is big", box.is_big())
	if elf.is_carrying():
		elf._let_go().queue_free()
	elf._pick_up(box)
	var result := await _throw(false, OPEN_SPOT, Vector3(0, 0, 1), [KEY_W])
	if result.is_empty():
		return
	var ahead := _flat((result.position as Vector3) - (result.from as Vector3)).dot(result.forward)
	check("big box: it lands about big_lob_distance ahead", absf(ahead - elf.big_lob_distance) < 0.3,
			"%.2f m ahead (want %.2f)" % [ahead, elf.big_lob_distance])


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


## Gives the elf a package (if it has none) and throws it at [param toward]
## from free_throw_distance out along [param out]. Standing still, it's
## placed there facing in; moving, it walks in holding [param keys] from
## further out and presses on the way. Returns {package, target, from,
## forward, position, collider} (from and forward: the elf's position and
## facing as it threw), or {} if nothing happened.
func _throw(moving: bool, toward: Vector3, out: Vector3, keys: Array,
		fence_between: bool = false) -> Dictionary:
	_give_package()
	thrown.clear()
	landed = {}
	var distance := elf.free_throw_distance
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
	elf.velocity = Vector3.ZERO
	if landed.is_empty():
		return {}
	return {package = package, target = target, from = thrown[0][2], forward = thrown[0][3],
			position = landed.position, collider = landed.collider}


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
	world = make_world(Vector3(80, 1, 80))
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


func _key_now(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_key_now(code, pressed)
	await wait_frames(2)
