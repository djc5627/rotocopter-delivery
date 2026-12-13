extends GameTest
## Aim assist off (SoftLock.enabled false): the aim_assist action on the board
## camera switches it and the label says so. With it off, a waiting customer
## right in front is no soft-lock target and no ring shows; a tap throws
## straight ahead, free_throw_distance, with no target kind. BoardDeliveries
## grades it where it lands: on the yard's lawn or porch the customer walks out
## and picks it up ("lawn"), at the customer they catch it ("doorstep").
## Builds its own scene: a floor, a GreyboxHome facing +Z with a yard, a
## customer on its doorstep, an elf and BoardDeliveries.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CAMERA_SCENE := "res://camera/board_camera.tscn"

var world: Node3D
var elf: Elf
var home: GreyboxHome
var customer: Character
var deliveries: BoardDeliveries
var results: Array[String] = []
var thrown: Array = []


func run() -> void:
	SoftLock.enabled = true
	await _camera_toggle()
	SoftLock.enabled = false
	_build_scene()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, _home: GreyboxHome, _at: Vector3) -> void:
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

	# Straight at a fresh customer.
	_new_customer()
	results.clear()
	thrown.clear()
	await wait_frames(3)
	await _throw_to(customer.global_position)
	await wait_seconds(2.0)
	check("a free throw at the customer is caught", customer.has_package, "results %s" % [results])
	check("and graded doorstep", results == ["doorstep"], "%s" % [results])

	SoftLock.enabled = true
	_new_customer()
	await wait_frames(3)
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	_place(customer.global_position + Vector3(0, 0, elf.free_throw_distance), Vector3.FORWARD)
	await wait_frames(2)
	check("with aim assist back on, the same spot locks the customer",
			(elf.get_node("SoftLock") as SoftLock).target().get("node") == customer)


## The camera's aim_assist action flips SoftLock.enabled and the label shows it.
func _camera_toggle() -> void:
	var camera := (load(CAMERA_SCENE) as PackedScene).instantiate() as BoardCamera
	root.add_child(camera)
	await wait_frames(1)
	var press := InputEventAction.new()
	press.action = &"aim_assist"
	press.pressed = true
	camera._unhandled_input(press)
	check("aim_assist switches the soft lock off", not SoftLock.enabled)
	check("the camera label says aim assist is off", camera.label.text.contains("Aim assist: off"),
			camera.label.text)
	camera._unhandled_input(press)
	check("aim_assist switches it back on", SoftLock.enabled)
	camera.queue_free()
	await wait_frames(1)


## Puts a package in the elf's arms, stands it free_throw_distance short of
## [param aim] facing it (from +Z), and taps the button.
func _throw_to(aim: Vector3) -> void:
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	_place(aim + Vector3(0, 0, elf.free_throw_distance), Vector3.FORWARD)
	await wait_frames(2)
	var soft_lock := elf.get_node("SoftLock") as SoftLock
	check("no soft-lock target with aim assist off", soft_lock.target().is_empty())
	var ring := soft_lock.get_node("Ring") as MeshInstance3D
	check("no ring with aim assist off", not ring.visible)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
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
	deliveries = BoardDeliveries.new()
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
