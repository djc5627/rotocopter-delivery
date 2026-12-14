extends GameTest
## Handing over: carrying, within hand_over_range of a waiting customer, the
## button only starts a hold. Held for hand_over_time, the customer catches
## the package (no flight) and package_handed_over is emitted; a progress
## ring fills over the customer meanwhile. Letting go, or walking out of
## range, cancels, and the elf keeps the package. Out of range, the same tap
## throws. Builds its own scene: a floor, a GreyboxHome facing +Z with a
## customer on its doorstep, and an elf (no camera).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"

var world: Node3D
var elf: Elf
var home: GreyboxHome
var customer: Character
var thrown := 0
var handed: Array = []


func run() -> void:
	# Written for aim assist on (it defaults to off).
	SoftLock.enabled = true
	_build_scene()
	await wait_frames(3)
	# Throws here start beside the mailbox: no mailbox holds (see mailbox_hold_test).
	elf.mailbox_range = 0.0
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: thrown += 1)
	elf.package_handed_over.connect(func(p: Package, c: Character) -> void: handed.append([p, c]))
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	var package := elf.carried_package()
	var ring := elf.get_hand_over_ring()
	var lock := elf.get_node("SoftLock") as SoftLock

	# 1 m out in front of the customer, facing them.
	_place(1.0)
	await wait_frames(2)
	check("in hand-over range the customer is the soft-lock target",
			lock.target().get("node") == customer)

	# A tap in range never throws.
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await wait_frames(5)
	check("in hand-over range a tap doesn't throw", thrown == 0 and elf.carried_package() == package,
			"%d thrown, carrying %s" % [thrown, elf.is_carrying()])
	check("a tap doesn't hand over", customer.wants_package() and handed.is_empty())

	# Released at half time: cancelled, still carrying. The customer starts
	# facing away from the elf (forward is -Z, the elf is out at +Z).
	var visual := customer.get_node("Visual") as Node3D
	customer.rotation.y = 0.2
	await wait_frames(1)
	check("before the hold the customer faces away from the elf", _facing_error() > 90.0,
			"%.0f deg off" % _facing_error())
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time * 0.5)
	check("mid-hold the customer turns to face the elf", _facing_error() < 20.0,
			"%.0f deg off" % _facing_error())
	var low := INF
	var high := -INF
	for i in 12:
		await wait_frames(1)
		low = minf(low, visual.basis.get_scale().y)
		high = maxf(high, visual.basis.get_scale().y)
	check("mid-hold the customer bobs (its visual's scale changes)", high - low > customer.greet_bob * 0.5,
			"scale y %.3f to %.3f" % [low, high])
	var half := elf.hand_over_progress()
	check("holding fills the progress", half > 0.35 and half < 0.65, "%.2f" % half)
	check("the ring shows over the customer while holding", ring.visible
			and _flat(ring.global_position - customer.global_position).length() < 0.05
			and ring.global_position.y > customer.global_position.y + 1.5
			and ring.lit_segments() > 0,
			"visible %s, at %s, %d lit" % [ring.visible, ring.global_position, ring.lit_segments()])
	await _key(KEY_SPACE, false)
	await wait_frames(3)
	check("after letting go the customer settles back to its own scale",
			visual.basis.get_scale().is_equal_approx(Vector3.ONE) and not customer.is_greeting(),
			"scale %s, greeting %s" % [visual.basis.get_scale(), customer.is_greeting()])
	await wait_seconds(elf.hand_over_time)
	check("releasing at half time cancels", elf.hand_over_progress() == 0.0 and not ring.visible,
			"%.2f" % elf.hand_over_progress())
	check("after a cancelled hold the elf still carries it", elf.carried_package() == package
			and customer.wants_package() and thrown == 0)

	# Walking out of range while holding cancels.
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time * 0.5)
	check("a second hold fills the progress", elf.hand_over_progress() > 0.3)
	_place(elf.hand_over_range + 0.5)
	await wait_seconds(elf.hand_over_time)
	check("walking out of range cancels the hold", elf.hand_over_progress() == 0.0 and not ring.visible
			and elf.carried_package() == package and customer.wants_package(),
			"%.2f, carrying %s" % [elf.hand_over_progress(), elf.is_carrying()])
	# Walking back in still holding doesn't pick it up again: it needs a new press.
	_place(1.0)
	await wait_seconds(elf.hand_over_time * 1.2)
	check("walking back in, still holding, doesn't hand over", elf.carried_package() == package
			and customer.wants_package())
	await _key(KEY_SPACE, false)

	# A full hold hands it over.
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time * 0.8)
	check("not handed over before hand_over_time", elf.carried_package() == package
			and customer.wants_package(), "progress %.2f" % elf.hand_over_progress())
	await wait_seconds(elf.hand_over_time * 0.3)
	check("holding for hand_over_time hands it over", not elf.is_carrying() and customer.has_package
			and customer.carried_package() == package, "carrying %s, has_package %s"
			% [elf.is_carrying(), customer.has_package])
	check("package_handed_over is emitted with the package and customer", handed.size() == 1
			and handed[0][0] == package and handed[0][1] == customer, "%d emitted" % handed.size())
	check("handing over doesn't throw", thrown == 0)
	check("the ring hides after handing over", not ring.visible)
	await _key(KEY_SPACE, false)

	# Out of range, a tap at a new customer throws (a forced miss, so it stays).
	_new_customer()
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	elf.forced_roll = 0.99
	_place(elf.hand_over_range + 0.5)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("just out of hand-over range a tap throws", thrown == 1 and not elf.is_carrying(),
			"%d thrown" % thrown)


## Puts the elf [param distance] (flat) out in front of the customer, facing them.
func _place(distance: float) -> void:
	var at := customer.global_position + Vector3(0, 0, distance)
	at.y = 0.0
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0


## Degrees between the customer's forward (-Z) and the flat way to the elf.
func _facing_error() -> float:
	var forward := _flat(-customer.global_basis.z).normalized()
	var to_elf := _flat(elf.global_position - customer.global_position).normalized()
	return rad_to_deg(forward.angle_to(to_elf))


func _new_customer() -> void:
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	# Not global_transform: the tree isn't running yet while the test builds.
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer


func _build_scene() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	world.add_child(home)
	_new_customer()
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(0, 0, 6)
	world.add_child(elf)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
