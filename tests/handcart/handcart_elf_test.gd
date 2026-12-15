extends GameTest
## Elves and the handcart: empty-handed at the grip a press grabs it; pushing,
## the elf walks at push_speed_scale of walk_speed and turns at
## push_turn_speed, and the cart (its shape on the elf) is stopped by a wall as
## the elf is; a press parks it and the elf walks away without it. Carrying,
## a press beside a parked cart loads the free slot nearest the elf (at the
## grip too: carrying never grabs); empty-handed at a corner, a press takes
## that corner's package; at the grip, grabbing wins over taking. A free throw
## at the bed lands in a slot, one 0.8 m to the side is pulled in by
## cart_throw_assist, one 2 m to the side lands on the ground. A cart being
## pushed can't be grabbed or taken from by another elf. The shelf still gives
## packages.
## Builds its own world: a floor, a wall, a row of GreyboxHomes far off with a
## CustomerSpawner and a PackageShelf, two handcarts and two elves (no camera,
## so W walks toward -Z).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CART_SCENE := "res://entities/handcart/handcart.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
## The wall's near face (z), in front of the first cart.
const WALL_FACE := -4.0
## How far out from a slot, diagonally past its corner, an elf stands to reach it, in m.
const BESIDE := 0.8

var world: Node3D
var elf: Elf
var elf2: Elf
## The cart pushed into the wall.
var cart: Handcart
## The cart loaded, taken from and thrown into.
var depot: Handcart
var shelf: PackageShelf


func run() -> void:
	_build_world()
	await wait_frames(3)
	await _push_and_park()
	await _load_and_take()
	await _take_from_shelf()
	await _throws()
	await _second_elf()


## Grab, push (speed, turning), into the wall, park and walk away.
func _push_and_park() -> void:
	_place(elf, cart.grip_position() + cart.global_basis.z * 0.4, Vector3.FORWARD)
	await wait_frames(2)
	check("not pushing before the press", not elf.is_pushing() and cart.is_parked())
	await _press()
	check("empty-handed at the grip, a press grabs", elf.is_pushing() and elf.pushed_cart() == cart
			and cart.pusher() == elf)
	check("top speed is walk_speed x push_speed_scale",
			is_equal_approx(elf.top_speed(), elf.walk_speed * elf.push_speed_scale)
			and not is_equal_approx(elf.top_speed(), elf.walk_speed),
			"%.2f, expected %.2f" % [elf.top_speed(), elf.walk_speed * elf.push_speed_scale])

	# Turning right: measured over 6 frames, before reaching the new heading.
	await _key(KEY_D, true)
	var from := elf.rotation.y
	await wait_frames(6)
	var turned := absf(angle_difference(from, elf.rotation.y))
	var expected := elf.push_turn_speed * 6.0 / FPS
	await _key(KEY_D, false)
	check("it turns at push_turn_speed", absf(turned - expected) < 0.12,
			"%.2f rad in 6 frames, expected %.2f" % [turned, expected])

	# Straight at the wall (-Z).
	await _key(KEY_W, true)
	await wait_seconds(0.6)
	var was := elf.global_position
	await wait_seconds(0.25)
	var speed := Vector2(elf.global_position.x - was.x, elf.global_position.z - was.z).length() / 0.25
	check("pushing, it walks at its top speed", absf(speed - elf.top_speed()) < 0.15,
			"%.2f m/s, top %.2f" % [speed, elf.top_speed()])
	check("the cart's front is still short of the wall", _front_z(cart) > WALL_FACE + 0.3,
			"front z %.2f" % _front_z(cart))
	await wait_seconds(3.0)
	await _key(KEY_W, false)
	check("walking into the wall, the cart stops at it", _front_z(cart) > WALL_FACE - 0.05
			and _front_z(cart) < WALL_FACE + 0.3, "front z %.2f, wall %.2f" % [_front_z(cart), WALL_FACE])
	check("and the elf stays on the near side", elf.global_position.z > WALL_FACE + 0.5,
			"elf z %.2f" % elf.global_position.z)
	check("still pushing", elf.is_pushing())

	await _press()
	check("a press while pushing parks it", cart.is_parked() and not elf.is_pushing()
			and cart.collision_layer != 0 and not elf.is_carrying())
	var parked_at := cart.global_position
	await _key(KEY_S, true)
	await wait_seconds(1.0)
	await _key(KEY_S, false)
	check("the elf walks away and the cart stays", cart.global_position.distance_to(parked_at) < 0.01
			and _flat_distance(elf.global_position, cart.global_position) > 1.8,
			"cart moved %.2f, elf %.2f m off" % [cart.global_position.distance_to(parked_at),
				_flat_distance(elf.global_position, cart.global_position)])


## Loading by pressing (at the grip too), grabbing over taking, taking from each corner.
func _load_and_take() -> void:
	var back := depot.global_basis.z
	var package := _carry(elf)
	_place(elf, depot.grip_position() + back * 0.3, -back)
	await wait_frames(2)
	await _press()
	var slot := depot.packages().find(package)
	check("carrying, a press at the grip doesn't grab", not elf.is_pushing() and depot.is_parked())
	check("it loads a back slot instead", not elf.is_carrying() and (slot == 2 or slot == 3),
			"slot %d" % slot)
	if slot >= 0:
		depot.take(package).queue_free()

	var by_slot: Array[Package] = [null, null, null, null]
	for i: int in [3, 0, 2, 1]:
		var carried := _carry(elf)
		_place(elf, _beside(depot, i), depot.bed_center() - _beside(depot, i))
		await wait_frames(2)
		await _press()
		check("carrying beside slot %d, a press loads it into slot %d" % [i, i],
				not elf.is_carrying() and depot.packages()[i] == carried, _slot_names(depot))
		by_slot[i] = carried

	_place(elf, depot.grip_position() + back * 0.3, -back)
	await wait_frames(2)
	await _press()
	check("empty-handed at the grip of a loaded cart, grabbing wins over taking",
			elf.is_pushing() and not elf.is_carrying(), "carrying %s" % elf.is_carrying())
	await _press()
	check("and a press parks it again", depot.is_parked() and not elf.is_pushing())

	for i: int in [1, 2, 0, 3]:
		_place(elf, _beside(depot, i), depot.bed_center() - _beside(depot, i))
		await wait_frames(2)
		await _press()
		check("empty-handed at corner %d, a press takes that corner's package" % i,
				elf.carried_package() == by_slot[i] and depot.packages()[i] == null,
				"carrying %s, slots %s" % [elf.carried_package(), _slot_names(depot)])
		var taken := elf.drop_carried_silently()
		if taken:
			taken.queue_free()
	check("the cart is empty again", depot.packages().count(null) == 4, _slot_names(depot))


func _take_from_shelf() -> void:
	var on_shelf := shelf.packages().filter(func(p: Package) -> bool: return p != null)
	check("the shelf has packages", not on_shelf.is_empty())
	_place(elf, shelf.global_position + Vector3(0, 0, 0.7), Vector3.FORWARD)
	await wait_frames(2)
	await _press()
	check("empty-handed at the shelf, a press still takes a shelf package",
			elf.is_carrying() and on_shelf.has(elf.carried_package()))
	var taken := elf.drop_carried_silently()
	if taken:
		taken.queue_free()


## Free throws (soft lock off) at the bed, 0.8 m and 2 m to the side of it.
func _throws() -> void:
	SoftLock.enabled = false
	var side := depot.global_basis.x
	var ahead := -depot.global_basis.z
	var centre := depot.bed_center()
	var start := Vector3(centre.x, 0.0, centre.z) + side * elf.free_throw_distance
	var cases := [[0.0, true], [0.8, true], [2.0, false]]
	for case: Array in cases:
		var offset: float = case[0]
		var lands_in: bool = case[1]
		var package := _carry(elf)
		_place(elf, start + ahead * offset, -side)
		await wait_frames(2)
		await _press()
		check("the press throws (%.1f m to the side)" % offset, not elf.is_carrying())
		await wait_seconds(2.0)
		var in_cart := depot.packages().has(package)
		if lands_in:
			check("a free throw %.1f m to the side of the bed lands in a slot" % offset,
					in_cart, _slot_names(depot))
		else:
			check("a free throw %.1f m to the side of the bed lands on the ground" % offset,
					not in_cart and is_instance_valid(package) and not package.is_flying()
					and package.global_position.y < 0.4,
					"slots %s, at %s" % [_slot_names(depot), package.global_position if is_instance_valid(package) else "gone"])
	# Without the assist, a free throw that comes down through the catch zone
	# still goes in (the zone is on its own layer, which lobs keep).
	var assist := elf.cart_throw_assist
	elf.cart_throw_assist = 0.0
	var unassisted := _carry(elf)
	var reach := elf.free_throw_distance
	_place(elf, start, -side)
	await wait_frames(2)
	await _press()
	await wait_seconds(2.0)
	elf.cart_throw_assist = assist
	check("with no assist, a free throw onto the bed (%.1f m) lands in a slot" % reach,
			depot.packages().has(unassisted),
			"slots %s, at %s" % [_slot_names(depot), unassisted.global_position if is_instance_valid(unassisted) else "gone"])
	SoftLock.enabled = true
	for package in depot.packages():
		if package:
			depot.take(package).queue_free()


## A second elf can't grab a cart the first is pushing, nor take from it.
func _second_elf() -> void:
	var back := depot.global_basis.z
	_place(elf2, depot.grip_position() + back * 0.3, -back)
	await wait_frames(2)
	await _touch_press(elf2)
	check("the second elf can grab a parked cart", elf2.is_pushing() and depot.pusher() == elf2)
	await _touch_press(elf2)
	check("and park it", depot.is_parked() and not elf2.is_pushing())
	_place(elf2, depot.global_position + Vector3(6, 0, 6), Vector3.FORWARD)

	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	world.add_child(package)
	depot.load_package(package, 0)
	_place(elf, depot.grip_position() + back * 0.3, -back)
	await wait_frames(2)
	await _press()
	check("the first elf grabs it", elf.is_pushing() and depot.pusher() == elf)
	_place(elf2, depot.grip_position() + depot.global_basis.x * 0.5, -back)
	await wait_frames(1)
	await _touch_press(elf2)
	check("another elf can't grab a cart that's being pushed", depot.pusher() == elf
			and elf.is_pushing() and not elf2.is_pushing())
	_place(elf2, _beside(depot, 0), depot.bed_center() - _beside(depot, 0))
	await wait_frames(1)
	await _touch_press(elf2)
	check("nor take a package from it", not elf2.is_carrying() and depot.packages()[0] == package,
			_slot_names(depot))


func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(_box(Vector3(100, 1, 100), Vector3.DOWN * 0.5))
	world.add_child(_box(Vector3(8, 2, 1), Vector3(0, 1, WALL_FACE - 0.5)))
	for i in 4:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.position = Vector3(i * 10.0 - 15.0, 0, -35)
		world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 1234
	spawner.waiting_count = 3
	world.add_child(spawner)
	shelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	shelf.spawner = spawner
	shelf.position = Vector3(-14, 0, 10)
	world.add_child(shelf)
	cart = (load(CART_SCENE) as PackedScene).instantiate()
	world.add_child(cart)
	depot = (load(CART_SCENE) as PackedScene).instantiate()
	depot.position = Vector3(12, 0, 4)
	depot.rotation.y = 0.4
	world.add_child(depot)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(4, 0, 6)
	world.add_child(elf)
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate()
	elf2.player_index = 2
	elf2.position = Vector3(-4, 0, 6)
	world.add_child(elf2)


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


## A new package in [param who]'s arms.
func _carry(who: Elf) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	who._pick_up(package)
	return package


## Where (ground level) an elf stands to reach slot [param slot]: BESIDE out
## past its corner, diagonally.
func _beside(on: Handcart, slot: int) -> Vector3:
	var local := (on.get_node("Slot%d" % slot) as Node3D).position
	var outward := Vector3(signf(local.x), 0.0, signf(local.z)).normalized()
	var point := on.to_global(Vector3(local.x, 0.0, local.z) + outward * BESIDE)
	return Vector3(point.x, on.global_position.y, point.z)


## The z of the middle of the cart's front edge.
func _front_z(on: Handcart) -> float:
	return on.to_global(Vector3(0, 0, -on.bed_size.y * 0.5)).z


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _place(who: Elf, at: Vector3, facing: Vector3) -> void:
	who.global_position = Vector3(at.x, 0.0, at.z)
	who.velocity = Vector3.ZERO
	var dir := Vector3(facing.x, 0, facing.z).normalized()
	who.rotation.y = atan2(-dir.x, -dir.z)


func _press() -> void:
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)


func _touch_press(who: Elf) -> void:
	who.touch_act = true
	await wait_frames(2)
	who.touch_act = false
	await wait_frames(2)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)


func _slot_names(on: Handcart) -> String:
	return str(on.packages().map(func(p: Package) -> String: return p.name if p else "-"))
