extends GameTest
## Posting at the mailbox: carrying, within mailbox_range of a waiting
## customer's mailbox, a press starts a hold (no throw). Held for
## mailbox_hold_time (shorter than a hand-over), the package is posted:
## package_mailed, the customer is served with a fresh package, and
## BoardDeliveries grades it "mailbox". Letting go early cancels. A free throw
## into the mailbox isn't caught by it and counts as lawn. Builds its own
## scene: a floor, a GreyboxHome facing +Z with a 4 m yard, a customer on its
## doorstep, BoardDeliveries and an elf, with the soft lock off (the default).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"

var world: Node3D
var elf: Elf
var home: GreyboxHome
var customer: Character
var deliveries: BoardDeliveries
var results: Array[String] = []
var thrown := 0
var mailed: Array = []


func run() -> void:
	SoftLock.enabled = false
	_build_scene()
	await wait_frames(3)
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: thrown += 1)
	elf.package_mailed.connect(func(p: Package, c: Character) -> void: mailed.append([p, c]))
	deliveries.delivered.connect(func(result: String, _h: GreyboxHome, _at: Vector3) -> void:
		results.append(result))
	check("posting is quicker than handing over", elf.mailbox_hold_time < elf.hand_over_time,
			"%.2f vs %.2f s" % [elf.mailbox_hold_time, elf.hand_over_time])

	# On the street side of the mailbox, facing it.
	_give_package()
	var mailbox := home.get_mailbox()
	_place(mailbox.global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	check("by a waiting customer's mailbox, the hold is at the mailbox", elf.is_at_mailbox())

	# A tap posts nothing and throws nothing.
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await wait_frames(5)
	check("a tap at the mailbox doesn't throw or post", thrown == 0 and mailed.is_empty()
			and elf.is_carrying(), "%d thrown, %d mailed" % [thrown, mailed.size()])

	# Let go at half time: cancelled.
	var ring := elf.get_hand_over_ring()
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.mailbox_hold_time * 0.5)
	check("the ring fills over the mailbox", ring.visible
			and _flat(ring.global_position - mailbox.global_position).length() < 0.05,
			"visible %s at %s" % [ring.visible, ring.global_position])
	check("half a hold isn't a post", elf.is_carrying() and mailed.is_empty())
	await _key(KEY_SPACE, false)
	await wait_seconds(elf.mailbox_hold_time)
	check("letting go cancels", elf.is_carrying() and mailed.is_empty() and not ring.visible
			and customer.wants_package())

	# A full hold posts it.
	var package := elf.carried_package()
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_frames(5)
	check("holding for mailbox_hold_time posts it", not elf.is_carrying() and mailed.size() == 1
			and mailed[0][0] == package and mailed[0][1] == customer,
			"carrying %s, %d mailed" % [elf.is_carrying(), mailed.size()])
	check("the customer is served with a fresh package", customer.has_package
			and customer.carried_package() != null and customer.carried_package() != package)
	check("posting is graded mailbox", results == ["mailbox"], str(results))
	check("posting scores the mailbox points", deliveries.score == deliveries.points.mailbox,
			"%d" % deliveries.score)
	await wait_seconds(0.5)
	check("the posted package is gone", not is_instance_valid(package))

	# A free throw at the mailbox isn't caught by it: lawn.
	await wait_seconds(1.0)
	_new_customer()
	await wait_frames(3)
	results.clear()
	_give_package()
	var throw_from := mailbox.global_position + Vector3(0, 0, elf.free_throw_distance - 0.4)
	_place(throw_from, Vector3(0, 0, -1))
	await wait_frames(2)
	check("from throwing range, the hold isn't at the mailbox", not elf.is_at_mailbox())
	var thrown_package := elf.carried_package()
	var landing := {}
	thrown_package.landed.connect(func(at: Vector3, collider: Object) -> void:
		landing.at = at
		landing.collider = collider)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	for i in 180:
		if not landing.is_empty() and not results.is_empty():
			break
		await wait_frames(1)
	check("a throw at the mailbox isn't caught by it", not landing.is_empty()
			and landing.collider != home.get_mailbox_zone(), str(landing))
	check("a throw at the mailbox is never graded mailbox", not results.has("mailbox"), str(results))


func _give_package() -> void:
	if not elf.is_carrying():
		elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())


func _new_customer() -> void:
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.catches_throws = false
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer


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
	home.yard_depth = 4.0
	world.add_child(home)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	world.add_child(elf)
	_new_customer()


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
