extends GameTest
## Handing over: carrying, within hand_over_range of a waiting customer and facing
## them, a press of Grab gives them the package at once (no flight, no hold) and
## emits package_handed_over once. Out of range it doesn't: Grab sets the package
## down and Use throws it. Builds its own scene: a floor, a Home facing +Z with a
## customer on its doorstep, and an elf (no camera).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"

var world: Node3D
var elf: Elf
var home: Home
var customer: Character
var thrown := 0
var handed: Array = []


func run() -> void:
	_build_scene()
	await wait_frames(3)
	# Throws here start beside the mailbox: no mailbox holds (see mailbox_hold_test).
	elf.mailbox_range = 0.0
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: thrown += 1)
	elf.package_handed_over.connect(func(p: Package, c: Character) -> void: handed.append([p, c]))
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	var package := elf.carried_package()

	# Just out of range Grab isn't for them, and just inside it is.
	_place(elf.hand_over_range + 0.1)
	await wait_frames(2)
	check("just out of range Grab isn't for the customer", not elf.hand_over().has_target())
	_place(elf.hand_over_range - 0.1)
	await wait_frames(2)
	check("just inside it is", elf.hand_over().has_target())

	# One press: theirs at once, turned to the elf, with no ring to fill.
	customer.rotation.y = 0.2
	await wait_frames(1)
	check("before, the customer faces away from the elf", _facing_error() > 90.0,
			"%.0f deg off" % _facing_error())
	Input.action_press("p1_grab")
	await until(func() -> bool: return elf.grab_presses > 0, 0.5)
	check("on the press it's theirs", not elf.is_carrying() and customer.has_package
			and customer.carried_package() == package, "carrying %s, has_package %s"
			% [elf.is_carrying(), customer.has_package])
	check("the customer faces the elf", _facing_error() < 20.0, "%.0f deg off" % _facing_error())
	check("no ring shows", not elf.get_hand_over_ring().visible)
	await wait_seconds(0.5)
	Input.action_release("p1_grab")
	check("package_handed_over is emitted once with the package and customer", handed.size() == 1
			and handed[0][0] == package and handed[0][1] == customer, "%d emitted" % handed.size())
	check("handing over doesn't throw", thrown == 0)

	# Out of range, Use at a new customer throws straight ahead.
	_new_customer()
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	_place(elf.hand_over_range + 0.5)
	await wait_frames(2)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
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
