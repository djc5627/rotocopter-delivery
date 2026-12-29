extends GameTest
## Carrying on foot: an empty-handed elf taps act within pickup_range of a
## PackageCounter's box to pick up one box, which sits in its arms and follows
## it. While carrying it walks at walk_speed × carry_speed_scale, and a tap throws
## the package about free_throw_distance ahead, where it lands loose. Builds its own
## small scene: a floor, an elf and a counter of boxes facing +X (no camera, so
## D walks toward +X).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const COUNTER_AT := Vector3(0, 0, 0)
## Seconds a box taken off the counter lasts once it lands (the counter's default
## keeps it forever, which would make the "doesn't age away" check meaningless).
const BOX_LIFETIME := 4.0

var world: Node3D
var elf: Elf
var counter: PackageCounter
var boxes := 0
var landed_at := Vector3.INF


func run() -> void:
	_build_scene()
	await wait_frames(3)
	# Filled once its _ready has sized its slots.
	while counter.has_room():
		counter.add_package((load(PACKAGE_SCENE) as PackedScene).instantiate())
		boxes += 1

	# Out of pickup_range: act does nothing.
	elf.global_position = COUNTER_AT + Vector3(elf.pickup_range + 0.5, 0, 0)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("act registered out of range", elf.grab_presses == 1, "%d presses" % elf.grab_presses)
	check("act out of pickup_range picks nothing up", not elf.is_carrying() and _taken() == 0,
			"carrying %s, taken %d" % [elf.is_carrying(), _taken()])

	# In range: holding act picks up exactly one, not one per frame.
	elf.global_position = COUNTER_AT + Vector3(elf.pickup_range - 0.3, 0, 0)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_frames(30)
	check("act in range picks up a package", elf.is_carrying() and elf.carried_package() != null,
			"carrying %s" % elf.is_carrying())
	check("holding act at the counter picks up once", _taken() == 1 and _package_count() == boxes,
			"taken %d, packages %d" % [_taken(), _package_count()])
	await _key(KEY_SPACE, false)
	var package := elf.carried_package()
	check("the carried package doesn't collide", package.collision_layer == 0 and package.collision_mask == 0,
			"layer %d, mask %d" % [package.collision_layer, package.collision_mask])

	# It follows the elf, in its arms, and walks slower.
	_key_now(KEY_D, true)
	await wait_seconds(0.8)
	var flat := Vector3(elf.velocity.x, 0, elf.velocity.z).length()
	var expected := elf.walk_speed * elf.carry_speed_scale
	check("carrying, top speed is walk_speed × carry_speed_scale", absf(flat - expected) < 0.05,
			"%.2f m/s, expected %.2f" % [flat, expected])
	_key_now(KEY_D, false)
	await wait_seconds(0.5)
	var moved := elf.global_position.x - (COUNTER_AT.x + elf.pickup_range - 0.3)
	var hands := elf.get_node("CarryPoint") as Node3D
	check("the elf walked off", moved > 1.0, "moved %.2f m" % moved)
	check("the carried package follows the elf", is_instance_valid(package)
			and package.global_position.distance_to(hands.to_global(Vector3.FORWARD
					* (package.box_size().z - Package.ITEM_SIZE.z) * 0.5)) < 0.05
			and package.global_position.distance_to(elf.global_position) < 1.2,
			"package %s, hands %s" % [package.global_position if is_instance_valid(package) else Vector3.INF,
				hands.global_position])
	# Carried longer than a loose package's lifetime, it's still there.
	await wait_seconds(package.lifetime + 0.5)
	check("the carried package doesn't age away", is_instance_valid(package) and elf.carried_package() == package
			and package.get_node("Mesh").scale.is_equal_approx(Vector3.ONE),
			"valid %s" % is_instance_valid(package))

	# A tap with no hold in reach throws it free_throw_distance ahead, where it lands loose.
	var from := elf.global_position
	var forward := -elf.global_basis.z
	package.landed.connect(func(at: Vector3, _collider: Object) -> void: landed_at = at, CONNECT_ONE_SHOT)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
	check("the lob lets go", not elf.is_carrying() and package.get_parent() != hands,
			"carrying %s" % elf.is_carrying())
	for i in 180:
		if landed_at != Vector3.INF:
			break
		await wait_frames(1)
	var offset := landed_at - from
	var ahead := Vector3(offset.x, 0, offset.z).dot(forward)
	var aside := Vector3(offset.x, 0, offset.z).length_squared() - ahead * ahead
	check("the throw lands about free_throw_distance ahead", absf(ahead - elf.free_throw_distance) < 0.3
			and aside < 0.05, "landed %.2f m ahead (want %.2f), at %s" % [ahead, elf.free_throw_distance, landed_at])
	await wait_frames(10)
	check("the lobbed package lies loose", is_instance_valid(package) and not package.is_flying()
			and not package.is_held() and not package.is_spent() and package.loose_time() >= 0.0,
			"valid %s" % is_instance_valid(package))
	# It settles on the ground (its collision is back), not through it.
	await wait_seconds(1.0)
	check("the lobbed package rests on the ground", is_instance_valid(package)
			and package.global_position.y > 0.0 and package.global_position.y < 0.5,
			"at %s" % (package.global_position if is_instance_valid(package) else Vector3.INF))
	check("empty-handed again, top speed is walk_speed", is_equal_approx(elf.top_speed(), elf.walk_speed),
			"%.2f m/s" % elf.top_speed())

	# Back at the counter: a tap picks up, and a second tap doesn't take another.
	elf.global_position = COUNTER_AT + Vector3(1.0, 0, 0)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("a tap at the counter picks up again", elf.is_carrying() and _taken() == 2, "taken %d" % _taken())
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("a second tap at the counter doesn't take another", _taken() == 2, "taken %d" % _taken())


func _package_count() -> int:
	return root.find_children("*", "Package", true, false).size()


## How many boxes have been taken off the counter.
func _taken() -> int:
	return boxes - counter.packages().filter(func(p: Package) -> bool: return p != null).size()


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
	counter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.package_lifetime = BOX_LIFETIME
	counter.position = COUNTER_AT
	# Its front (+Z) faces +X, so its slots run along Z.
	counter.rotation.y = PI / 2
	world.add_child(counter)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	world.add_child(elf)
	# Face +X, away from the counter.
	elf.rotation.y = -PI / 2


func _key_now(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_key_now(code, pressed)
	await wait_frames(2)
