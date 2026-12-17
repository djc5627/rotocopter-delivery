extends GameTest
## The board thief and the handcart: a parked cart's packages are stealable
## (a pushed cart's aren't), the thief stands shelf_stand_off out from the
## cart on the slot's side and leaves with the package, grabbing the cart
## while it walks there makes it pick again (lurking by the shelf, or another
## package), and a customer giving up clears their package from a cart.
## Each part builds its own world as in tests/hazards/board_thief_test.gd: a
## floor, homes facing +Z, a spawner (waiting_count 3, patience off), a shelf
## out in front, a thief coming in from +X, plus a Handcart in the steal area.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const CART_SCENE := "res://entities/handcart/handcart.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const SEED := 1234
const SHELF_AT := Vector3(0, 0, 15)
const CART_AT := Vector3(-3, 0, 20)
const EDGE := Vector3(9, 0, 18)
const GATE := Vector3(6, 0, 18)
const AREA := Rect2(-8, 12, 16, 12)

var world: Node3D
var shelf: PackageShelf
var spawner: CustomerSpawner
var cart: Handcart
var homes: Array = []
var thief: BoardThief
var escapes := 0
var gones := 0


func run() -> void:
	await _what_is_stealable()
	await _steals_from_the_cart()
	await _cart_grabbed_while_walking_there()
	await _cart_grabbed_picks_another()
	await _giving_up_clears_the_cart()


func _what_is_stealable() -> void:
	await _build_world()
	var outside: Handcart = _add_cart(Vector3(AREA.end.x + 3.0, 0, 18))
	await wait_frames(2)
	var in_cart := _shelf_packages_into_cart([0, 3], outside)
	var far: Package = outside.packages()[0]
	await wait_frames(2)
	var listed := _stealable()
	check("a parked cart's packages in the steal area are stealable", in_cart.size() == 2
			and in_cart.all(func(p: Package) -> bool: return listed.has(p)), "%d listed" % listed.size())
	check("a cart outside the steal area isn't", far != null and not listed.has(far))
	var body := _add_body(cart.grip_position() + Vector3(0, 0, 0.5))
	check("the cart is grabbed", cart.grab(body) and not cart.is_parked())
	listed = _stealable()
	check("after grab() its packages aren't stealable",
			in_cart.all(func(p: Package) -> bool: return cart.packages().has(p) and not listed.has(p)),
			"%d of the cart's listed" % in_cart.filter(func(p: Package) -> bool: return listed.has(p)).size())
	cart.park()
	listed = _stealable()
	check("parked again, they are", in_cart.all(func(p: Package) -> bool: return listed.has(p)))


func _steals_from_the_cart() -> void:
	await _build_world()
	# Slot 1 is front-right (+X, -Z in the cart's space).
	var package: Package = _shelf_packages_into_cart([1])[0]
	await wait_frames(2)
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.TAKING, 15.0)
	check("goes for the cart package and starts rummaging", thief.state() == BoardThief.State.TAKING,
			"state %d" % thief.state())
	var outward := _flat(package.global_position - cart.bed_center()).normalized()
	var stand := package.global_position + outward * thief.shelf_stand_off
	var off := _flat(stand - thief.global_position).length()
	check("stands shelf_stand_off out from the slot, on its side", off <= thief.grab_range,
			"%.2f m off" % off)
	var from_bed := _flat(thief.global_position - cart.bed_center()).length()
	var slot_from_bed := _flat(package.global_position - cart.bed_center()).length()
	check("outside the slot, not over the bed", from_bed > slot_from_bed + thief.shelf_stand_off * 0.5,
			"%.2f m from the bed centre, slot %.2f m" % [from_bed, slot_from_bed])
	await _until(func() -> bool: return thief.carried_package() != null, 5.0)
	check("takes the cart package", thief.carried_package() == package, "carrying %s" % thief.carried_package())
	check("its slot is free", cart.packages()[1] == null and cart.has_room())
	check("it's out of group packages and touches nothing", is_instance_valid(package)
			and not package.is_in_group(&"packages") and package.collision_layer == 0)
	await _until(func() -> bool: return gones > 0, 20.0)
	await wait_frames(3)
	check("leaves with it", escapes == 1 and gones == 1 and not is_instance_valid(package),
			"%d escaped, %d gone" % [escapes, gones])


## The only package is in the cart: grabbed, it has nothing left, so it lurks
## by the (empty) shelf, and the cart keeps the package.
func _cart_grabbed_while_walking_there() -> void:
	await _build_world()
	var package: Package = _shelf_packages_into_cart([2])[0]
	await wait_frames(2)
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.SEEKING, 10.0)
	await wait_seconds(0.5)
	check("walking to the cart", thief.state() == BoardThief.State.SEEKING and thief._target == package,
			"state %d" % thief.state())
	var body := _add_body(cart.grip_position() + Vector3(0, 0, 0.5))
	cart.grab(body)
	await wait_frames(2)
	check("the cart grabbed, it picks again at once (lurks)", thief.state() == BoardThief.State.LURKING
			and thief._target == null, "state %d" % thief.state())
	await wait_seconds(4.0)
	check("the cart keeps the package", cart.packages()[2] == package and thief.carried_package() == null,
			"carrying %s, cart %s" % [thief.carried_package(), cart.packages()])


## A loose package farther away than the cart's: grabbed, it goes for that one.
func _cart_grabbed_picks_another() -> void:
	await _build_world()
	var package: Package = _shelf_packages_into_cart([3])[0]
	var loose := _add_loose(Vector3(-7, 0.3, 13))
	await wait_frames(2)
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.SEEKING, 10.0)
	await wait_seconds(0.5)
	check("walking to the nearer cart package", thief._target == package, "target %s" % thief._target)
	var body := _add_body(cart.grip_position() + Vector3(0, 0, 0.5))
	cart.grab(body)
	await wait_frames(2)
	check("the cart grabbed, it goes for the loose one at once",
			thief.state() == BoardThief.State.SEEKING and thief._target == loose, "state %d" % thief.state())
	await _until(func() -> bool: return thief.carried_package() != null, 15.0)
	check("and steals it; the cart keeps its package", thief.carried_package() == loose
			and cart.packages()[3] == package, "carrying %s" % thief.carried_package())


func _giving_up_clears_the_cart() -> void:
	await _build_world()
	var loaded := _shelf_packages_into_cart([0, 2])
	var gone_one: Package = loaded[0]
	var kept: Package = loaded[1]
	check("two packages for two homes in the cart", gone_one.address != null and kept.address != null
			and gone_one.address != kept.address and cart.packages()[0] == gone_one and cart.packages()[2] == kept)
	check("that customer gives up", spawner.lose_customer(gone_one.address))
	await wait_frames(2)
	check("their package in the cart vanishes", not is_instance_valid(gone_one) or gone_one.is_spent())
	check("and its slot is free", cart.packages()[0] == null and cart.has_room(), str(cart.packages()))
	check("another home's package stays", cart.packages()[2] == kept and is_instance_valid(kept)
			and not kept.is_spent())


## Takes shelf packages off the shelf and loads them into the cart, one into
## each of [param slots]; the shelf's other packages are freed, so the cart's
## are the only ones about.
## With [param elsewhere], the next one goes into slot 0 of that cart instead
## of being freed.
func _shelf_packages_into_cart(slots: Array, elsewhere: Handcart = null) -> Array[Package]:
	var result: Array[Package] = []
	for package in shelf.packages():
		if package == null:
			continue
		shelf.take(package)
		if result.size() < slots.size():
			cart.load_package(package, slots[result.size()])
			result.append(package)
		elif elsewhere and elsewhere.packages().count(null) == Handcart.SLOT_COUNT:
			elsewhere.load_package(package, 0)
		else:
			package.free()
	return result


## Clears the last world and builds a new one: floor, homes, spawner, shelf
## and a parked cart.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	escapes = 0
	gones = 0
	homes = []
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := _box_shape(Vector3(100, 1, 60))
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in 4:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 3
	spawner.patience_enabled = false
	world.add_child(spawner)
	shelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	shelf.spawner = spawner
	shelf.position = SHELF_AT
	world.add_child(shelf)
	cart = _add_cart(CART_AT)
	await wait_frames(3)


func _add_cart(at: Vector3) -> Handcart:
	var added: Handcart = (load(CART_SCENE) as PackedScene).instantiate()
	added.position = at
	world.add_child(added)
	return added


func _start_thief() -> void:
	thief = (load(THIEF_SCENE) as PackedScene).instantiate()
	thief.takes_loose = true  # Steals loose boxes as before the raider.
	world.add_child(thief)
	thief.escaped.connect(func(_at: Vector3) -> void: escapes += 1)
	thief.gone.connect(func() -> void: gones += 1)
	thief.start(EDGE, GATE, AREA)


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	package.global_position = at
	package.release()
	return package


## A plain CharacterBody3D standing in for an elf, to grab the cart.
func _add_body(at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.6
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3.UP * 0.8
	body.add_child(shape)
	world.add_child(body)
	body.global_position = Vector3(at.x, 0.0, at.z)
	return body


func _box_shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _stealable() -> Array[Package]:
	return BoardThief.stealable(self, AREA, 1.0)


## Waits until [param done] is true, or [param seconds] have passed.
func _until(done: Callable, seconds: float) -> void:
	for i in ceili(seconds * FPS):
		if done.call():
			return
		await wait_frames(1)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
