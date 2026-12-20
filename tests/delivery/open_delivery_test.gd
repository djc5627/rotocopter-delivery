extends GameTest
## Delivering at an open home (has_mailbox = false, has_yard = false,
## customer_distance 1.0): a CustomerSpawner puts its customer at
## customer_spot(); a press where the mailbox would have been starts no hold
## (and no error); with the aim assist on, the soft lock picks the customer,
## never a mailbox; a throw that hits the customer is lawn, worth the lawn
## points (60 by default); a box landing loose beside the customer is lawn;
## the hand-over hold still scores its points. Builds its own scene: a floor,
## one open home facing +Z, a CustomerSpawner, Deliveries and an elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## The lawn's points in the spec (open cottages, 2026-12-19).
const SPEC_LAWN_POINTS := 60

var world: Node3D
var elf: Elf
var home: Home
var spawner: CustomerSpawner
var deliveries: Deliveries
var results: Array[String] = []
var mailed := 0
var thrown := 0


func run() -> void:
	SoftLock.enabled = false
	_build_scene()
	await wait_frames(3)
	elf.package_mailed.connect(func(_p: Package, _c: Character) -> void: mailed += 1)
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: thrown += 1)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void:
		results.append(result))
	# A shorter hand-over, read back from the elf below, keeps the test quick.
	elf.hand_over_time = 0.5

	# The spawned customer stands at the customer spot, a step out from the door.
	var customer := await _customer()
	if customer == null:
		return
	var spot := home.customer_spot().origin
	var off := flat(customer.global_position - spot).length()
	check("the spawned customer stands at customer_spot()", off < 0.05,
			"%.3f m off (doorstep is %.3f m away)" % [off,
			flat(customer.global_position - home.get_doorstep().global_position).length()])

	# Where the mailbox would have been: no mailbox hold, and no error.
	_give_package()
	_place(home.to_global(home.mailbox_offset), Vector3(0, 0, 1))
	await wait_frames(2)
	check("where the mailbox would be, no mailbox customer is in reach",
			elf._mailbox_customer_in_reach() == null and not elf.is_at_mailbox())
	await _key(KEY_SPACE, true)
	var held_progress := 0.0
	for i in 20:
		await wait_frames(1)
		held_progress = maxf(held_progress, elf.hand_over_progress())
	await _key(KEY_SPACE, false)
	check("holding there starts no hold", held_progress == 0.0 and mailed == 0
			and elf.hand_over_target() == null, "progress %.2f, %d mailed" % [held_progress, mailed])
	await wait_seconds(1.5)

	# The aim assist locks the customer, never a mailbox.
	SoftLock.enabled = true
	_give_package()
	var lock := elf.get_node("SoftLock") as SoftLock
	var kinds: Array = []
	for from: Vector3 in [Vector3(0, 0, 5), Vector3(-1.6, 0, 4.0), Vector3(1.6, 0, 4.0)]:
		_place(home.to_global(from), home.global_position + Vector3(0, 0, 1.8) - home.to_global(from))
		await wait_frames(2)
		var target := lock.target()
		kinds.append(target.get("kind", -1))
		check("soft lock from %s locks the customer" % from, target.get("node") == customer
				and target.get("kind", -1) == SoftLock.Kind.DOORSTEP,
				"kind %s, node %s" % [target.get("kind", -1), target.get("node")])
		check("soft lock from %s offers no mailbox" % from, lock._candidates().all(
				func(c: Dictionary) -> bool: return c.kind != SoftLock.Kind.MAILBOX))

	# A throw that hits the customer (who doesn't catch): lawn, the lawn points.
	var fresh := Deliveries.new()
	var default_lawn := int(fresh.points.lawn)
	fresh.free()
	check("the lawn is worth %d (spec default)" % SPEC_LAWN_POINTS, default_lawn == SPEC_LAWN_POINTS,
			"%d" % default_lawn)
	results.clear()
	var score := deliveries.score
	elf.forced_roll = 0.0
	_place(home.to_global(Vector3(0, 0, 5)), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("out of hand-over range a tap throws at the customer", thrown == 2, "%d thrown" % thrown)
	await until(func() -> bool: return not results.is_empty(), 2.0)
	check("a throw hitting the customer is lawn", results == ["lawn"], str(results))
	check("it scores the lawn points", deliveries.score - score == int(deliveries.points.lawn),
			"+%d, lawn %d" % [deliveries.score - score, deliveries.points.lawn])
	elf.forced_roll = -1.0
	SoftLock.enabled = false

	# A box landing loose 2 m in front of the door, beside the customer: lawn.
	customer = await _next_customer(customer)
	if customer == null:
		return
	results.clear()
	_give_package()
	var landing := {}
	elf.carried_package().landed.connect(func(at: Vector3, collider: Object) -> void:
		landing.at = at
		landing.collider = collider)
	var aim := home.to_global(Vector3(1.0, 0, 2.0))
	_place(aim + home.global_basis.z * elf.free_throw_distance, -home.global_basis.z)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await until(func() -> bool: return not results.is_empty(), 2.0)
	check("the box lands on the ground near 2 m out", not landing.is_empty()
			and Character.from_collider(landing.collider) == null
			and flat(landing.at - aim).length() < 0.6, str(landing))
	check("a box landing loose beside the customer is lawn", results == ["lawn"], str(results))

	# The hand-over hold still scores its points.
	customer = await _next_customer(customer)
	if customer == null:
		return
	results.clear()
	score = deliveries.score
	_give_package()
	_place(customer.global_position + home.global_basis.z * 1.0, -home.global_basis.z)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_frames(3)
	check("the hand-over hold hands it over", customer.has_package and results == ["handed_over"],
			"has_package %s, %s" % [customer.has_package, results])
	check("the hand-over scores its points (100)", deliveries.score - score == int(deliveries.points.handed_over)
			and int(deliveries.points.handed_over) == 100,
			"+%d" % (deliveries.score - score))


## The customer waiting at the home, once the spawner has put one out.
func _customer() -> Character:
	await until(func() -> bool: return is_instance_valid(home.customer) and home.customer.wants_package(), 1.0)
	var customer := home.customer
	check("a customer is waiting", is_instance_valid(customer) and customer.wants_package())
	return customer if is_instance_valid(customer) and customer.wants_package() else null


## Frees the served [param served] customer (instead of waiting for their
## balloon) so the spawner puts the next one out, and returns it.
func _next_customer(served: Character) -> Character:
	if is_instance_valid(served):
		served.queue_free()
	await wait_frames(2)
	return await _customer()


func _give_package() -> void:
	if not elf.is_carrying():
		elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())


func _build_scene() -> void:
	world = make_world(Vector3(60, 1, 60))
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_mailbox = false
	home.has_yard = false
	home.yard_depth = 3.0
	home.customer_distance = 1.0
	world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.waiting_count = 1
	spawner.respawn_delay = 0.1
	spawner.spawn_seed = 7
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	world.add_child(elf)


func _place(at: Vector3, facing: Vector3) -> void:
	at.y = 0.0
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	var dir := flat(facing).normalized()
	elf.rotation.y = atan2(-dir.x, -dir.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
