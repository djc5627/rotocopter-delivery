extends GameTest
## The open box (Package.open): it fills to box_capacity of one kind and
## shows one model per item, its stamps only while it holds something, and is
## neither an item nor a package. No customer is due one (goes_to), the thief
## leaves it on the counter, a lost or drained one comes back with what's in
## it, no customer catches one and it's never graded, and it stays upright
## thrown or knocked. seal() makes a normal package of one holding one item.
## Builds its own packages and small worlds; no level.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"

var lamp := load("res://data/items/lamp.tres") as DeliveryItem
var jar := load("res://data/items/spore_jar.tres") as DeliveryItem
var bowl := load("res://data/items/fishbowl.tres") as DeliveryItem
var delivered: Array[String] = []


func run() -> void:
	# Nodes added before the first frame are not ready until it starts.
	await wait_frames(1)
	await _fills_and_empties()
	await _set_in_any_order()
	await _one_kind_at_a_time()
	await _seals()
	await _on_the_counter()
	await _lost_and_drained()
	await _not_caught()
	await _stays_upright()


func _fills_and_empties() -> void:
	var box := _box(null, 0)
	root.add_child(box)
	var changes := [0]
	box.contents_changed.connect(func() -> void: changes[0] += 1)
	check("an empty box shows no models and no stamps", _models(box) == 0 and _stamps(box) == 0,
			"%d models, %d stamps" % [_models(box), _stamps(box)])
	check("an empty box takes a lamp", box.take_in(lamp) and box.item == lamp and box.count == 1, _says(box))
	check("it shows one model and two stamps", _models(box) == 1 and _stamps(box) == 2,
			"%d models, %d stamps" % [_models(box), _stamps(box)])
	check("then refuses a spore jar", not box.can_take_in(jar) and not box.take_in(jar)
			and box.item == lamp and box.count == 1, _says(box))
	while box.count < box.box_capacity and box.take_in(lamp):
		pass
	check("takes lamps up to box_capacity", box.count == box.box_capacity, _says(box))
	check("and refuses one more", not box.can_take_in(lamp) and not box.take_in(lamp)
			and box.count == box.box_capacity, _says(box))
	check("it shows one model per lamp", _models(box) == box.count, "%d models" % _models(box))
	check("contents_changed came once per item taken in", changes[0] == box.box_capacity, "%d" % changes[0])

	var full := box.count
	for i in full:
		var out := box.take_out()
		check("take_out %d gives a lamp that lasts, and one fewer is left" % (i + 1), out != null and out.is_item()
				and out.item == lamp and out.lifetime == 0.0 and box.count == full - i - 1
				and _models(box) == box.count, _says(box))
		if out:
			out.free()
	check("then it's empty, with no kind", box.is_open_box() and box.item == null and box.count == 0
			and _stamps(box) == 0, _says(box))
	check("and there's nothing to take out", box.take_out() == null)
	check("and it takes a spore jar", box.take_in(jar) and box.item == jar, _says(box))
	box.take_in(jar)
	box.empty_out()
	check("empty_out() leaves an empty box", box.is_open_box() and box.item == null and box.count == 0
			and _models(box) == 0, _says(box))
	box.free()
	await wait_frames(1)


## item, count and open end up the same in whatever order they're set, before
## the tree or in it.
func _set_in_any_order() -> void:
	var orders := [["open", "item", "count"], ["open", "count", "item"], ["item", "open", "count"],
			["item", "count", "open"], ["count", "item", "open"], ["count", "open", "item"]]
	var values := {"open": true, "item": lamp, "count": 3}
	for in_tree: bool in [false, true]:
		for order: Array in orders:
			var box := _new()
			if in_tree:
				root.add_child(box)
			for key: String in order:
				box.set(key, values[key])
			if not in_tree:
				root.add_child(box)
			check("set as %s %s the tree: a box of 3 lamps" % [order, "in" if in_tree else "before"],
					box.is_open_box() and not box.packed and box.item == lamp and box.count == 3
					and _models(box) == 3, "%s, %d models" % [_says(box), _models(box)])
			box.free()
	await wait_frames(1)


func _one_kind_at_a_time() -> void:
	var loose := _new(lamp)
	loose.packed = false
	var things := {
		"an item": [loose, "item"],
		"an empty box": [_box(null, 0), "open"],
		"a filled box": [_box(lamp, 2), "open"],
		"a package": [_new(lamp), "sealed"],
		"a plain package": [_new(), "sealed"],
	}
	var home := Home.new()
	for label: String in things:
		var package: Package = things[label][0]
		var kind: String = things[label][1]
		check("%s is only that" % label, _kinds(package) == [kind], str(_kinds(package)))
		# No customer: whoever takes any package. An addressed one is for home.
		check("%s %s to a customer who takes any package" % [label, "goes" if kind == "sealed" else "never goes"],
				DeliveryRules.goes_to(package, null) == (kind == "sealed"))
		package.address = home
		check("and addressed, to its home", DeliveryRules.goes_to(package, home) == (kind == "sealed"))
		package.address = null

	# Turned from one into another, it's still only one.
	loose.item = null
	check("an item with its item cleared is a plain package", _kinds(loose) == ["sealed"], str(_kinds(loose)))
	loose.item = lamp
	loose.packed = true
	loose.open = true
	check("a package opened is a box holding its item", _kinds(loose) == ["open"] and loose.count == 1
			and not loose.packed, _says(loose))
	loose.packed = true
	check("packed again, it's a package", _kinds(loose) == ["sealed"] and not loose.open and loose.count == 0,
			_says(loose))
	for label: String in things:
		(things[label][0] as Package).free()
	home.free()
	await wait_frames(1)


func _seals() -> void:
	var box := _box(null, 0)
	root.add_child(box)
	var small := box.box_size()
	check("an empty box can't be sealed", not box.seal() and box.is_open_box())
	box.take_in(bowl)
	check("a box of one fishbowl keeps the small box's size", box.box_size().is_equal_approx(small)
			and _shape_size(box).is_equal_approx(small) and not box.is_big(),
			"%s, shape %s" % [box.box_size(), _shape_size(box)])
	box.take_in(bowl)
	check("a box of two can't be sealed", not box.seal() and box.is_open_box() and box.count == 2, _says(box))
	box.take_out().free()
	check("a box of one can", box.seal())
	check("it's a big package of the fishbowl", _kinds(box) == ["sealed"] and box.item == bowl and box.is_big()
			and box.box_size().is_equal_approx(small * box.big_box_scale)
			and _shape_size(box).is_equal_approx(small * box.big_box_scale), "size %s" % box.box_size())
	check("it looks and tumbles like a package", not (box.get_node("Mesh/OpenBox") as Node3D).visible
			and (box.get_node("Mesh/Band") as Node3D).visible and _models(box) == 0 and not box.lock_rotation)
	box.free()
	await wait_frames(1)


## The thief leaves open boxes; they rest on the counter, not in it; and the
## table takes one with one item in it, but not with two.
func _on_the_counter() -> void:
	var world := make_world()
	var counter := add_scene(COUNTER_SCENE, Vector3.ZERO, world) as PackageCounter
	var table := add_scene(TABLE_SCENE, Vector3(6, 0, 0), world) as PackingTable
	var filled := _box(lamp, 2)
	var empty := _box(null, 0)
	var package := _new(lamp)
	for thing: Package in [filled, empty, package]:
		counter.add_package(thing)
	await wait_frames(2)
	var area := Rect2(-10, -10, 20, 20)
	var found := Thief.stealable(self, area)
	check("the thief would only take the package", found.size() == 1 and found[0] == package, str(found))
	var bottom := filled.global_position.y - filled.box_size().y * 0.5
	check("an open box rests on the counter", absf(bottom - counter.counter_height) < 0.01,
			"bottom at %.2f m, top at %.2f m" % [bottom, counter.counter_height])
	var two := _box(lamp, 2)
	var one := _box(lamp, 1)
	world.add_child(two)
	world.add_child(one)
	check("the table refuses an open box of 2", not table.place(two) and table.is_empty() and two.get_parent() == world)
	check("it takes an open box of 1", table.place(one) and table.current() == one and one.count == 1)
	world.free()
	await wait_frames(1)


func _lost_and_drained() -> void:
	var world := make_world()
	var counter := add_scene(COUNTER_SCENE, Vector3(0, 0, 4), world) as PackageCounter
	var lost := LostPackages.new()
	world.add_child(lost)
	var filled := _loose(_box(lamp, 2), Vector3(lost.board_area.end.x + 2.0, 0.3, 0), world)
	var empty := _loose(_box(null, 0), Vector3(lost.board_area.end.x + 4.0, 0.3, 0), world)
	var item := _new(lamp)
	item.packed = false
	_loose(item, Vector3(lost.board_area.end.x + 6.0, 0.3, 0), world)
	# In an array: a lambda or a later check can't hold one that gets freed.
	var items := [item]
	await wait_seconds(lost.return_delay + 0.5)
	check("a filled box off the board is back on the counter with its lamps", counter.packages().has(filled)
			and filled.is_open_box() and filled.item == lamp and filled.count == 2, _says(filled))
	check("so is an empty one", counter.packages().has(empty) and _kinds(empty) == ["open"], _says(empty))
	check("an item off the board vanishes", not _live(items[0])
			and counter.packages().count(null) == counter.slot_count - 2)

	var drained := _loose(_box(jar, 3), Vector3(0, 0.3, 0), world)
	Creek.drain_package(drained)
	check("a drained box is back on the counter with its jars", counter.packages().has(drained)
			and drained.item == jar and drained.count == 3, _says(drained))
	world.free()
	await wait_frames(1)


## Thrown by an elf at a waiting customer in front: a package is caught and
## delivered; an open box isn't, and drops at their feet.
func _not_caught() -> void:
	var empty := await _throw_at_customer(_box(null, 0))
	check("setup: the empty box hit the customer", empty.hit)
	check("an empty box thrown at a waiting customer isn't caught", not empty.caught)
	check("and nothing is delivered", delivered.is_empty(), str(delivered))
	check("it lies loose near them, still an empty box", empty.loose)
	var filled := await _throw_at_customer(_box(lamp, 1))
	check("nor is a filled one caught or delivered", filled.hit and not filled.caught and delivered.is_empty()
			and filled.loose, "%s, %s" % [filled, delivered])
	var package := await _throw_at_customer(_new(lamp))
	check("a package thrown the same way is caught and delivered", package.hit and package.caught
			and delivered == (["doorstep"] as Array[String]), "%s, %s" % [package, delivered])


func _throw_at_customer(package: Package) -> Dictionary:
	delivered.clear()
	var world := make_world()
	var deliveries := Deliveries.new()
	deliveries.delivered.connect(func(result: String, _home: Home, _at: Vector3) -> void: delivered.append(result))
	world.add_child(deliveries)
	var elf := add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.position = Vector3(0, 0, -elf.free_throw_distance)
	world.add_child(customer)
	await wait_frames(5)
	package.lifetime = 0.0
	world.add_child(package)
	elf._pick_up(package)
	var hit := [false]
	package.landed.connect(func(_at: Vector3, collider: Object) -> void:
		hit[0] = Character.from_collider(collider) == customer)
	(elf.get_node("Throw") as ElfThrow).lob()
	await until(func() -> bool: return not package.is_flying(), 3.0)
	await wait_seconds(0.5)
	var result := {hit = hit[0], caught = customer.has_package,
			loose = package.loose_time() > 0.0 and package.is_open_box()
			and flat(package.global_position - customer.global_position).length() < 1.5}
	world.free()
	await wait_frames(1)
	return result


func _stays_upright() -> void:
	var world := make_world()
	var elf := add_scene(ELF_SCENE, Vector3(-10, 0, 0), world) as Elf
	await wait_frames(3)
	var boxes := {"an open box": _box(lamp, 3), "a package": _new(lamp)}
	for label: String in boxes:
		var package: Package = boxes[label]
		package.lifetime = 0.0
		world.add_child(package)
		elf._pick_up(package)
		elf.knock_carried_loose(Vector3.RIGHT, 2.0)
		var knocked := await _most_tilt(package)
		package.freeze = true
		var velocity := ThrowArc.launch_velocity(Vector3.RIGHT, 5.0, 45.0, Vector3.ZERO,
				ThrowArc.default_gravity(), 1.0)
		package.launch(Vector3(0, 1, 5), velocity)
		var thrown := await _most_tilt(package)
		var detail := "tilted up to %.0f degrees knocked, %.0f thrown" % [knocked, thrown]
		# A shove that rolls a package over.
		package.apply_torque_impulse(Vector3.RIGHT * 1.0)
		var shoved := await _most_tilt(package)
		if package.is_open_box():
			check("nor does a shove tip it", shoved < 1.0, "%.0f degrees" % shoved)
			check("%s stays upright knocked loose and thrown" % label, knocked < 1.0 and thrown < 1.0, detail)
			check("it still holds its lamps, on the ground", package.count == 3
					and absf(package.global_position.y - package.box_size().y * 0.5) < 0.05,
					"%s at %.2f m" % [_says(package), package.global_position.y])
		else:
			check("%s tumbles" % label, knocked > 10.0 and thrown > 10.0 and shoved > 10.0,
					"%s, %.0f shoved" % [detail, shoved])

	# Let go of (or opened) lying on its side, it's put upright.
	var tipped := _box(jar, 1)
	world.add_child(tipped)
	tipped.global_transform = Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(5, 1, -5))
	tipped.release()
	check("a tipped open box is put upright when it's let go", _tilt(tipped) < 1.0, "%.0f degrees" % _tilt(tipped))
	world.free()
	await wait_frames(1)


## The furthest [param package]'s mesh leans over the next 1.5 s, in degrees.
func _most_tilt(package: Package) -> float:
	var most := 0.0
	for i in ceili(1.5 * FPS):
		await physics_frame
		most = maxf(most, _tilt(package))
	return most


func _tilt(package: Package) -> float:
	return rad_to_deg((package.get_node("Mesh") as Node3D).global_basis.y.angle_to(Vector3.UP))


func _new(item: DeliveryItem = null) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	return package


func _box(item: DeliveryItem, count: int) -> Package:
	var box := _new()
	box.open = true
	box.item = item
	box.count = count
	return box


func _loose(package: Package, at: Vector3, world: Node3D) -> Package:
	package.position = at
	world.add_child(package)
	package.release()
	return package


func _live(package: Variant) -> bool:
	return is_instance_valid(package) and (package as Package).is_in_group(&"packages")


func _kinds(package: Package) -> Array:
	var kinds := []
	if package.is_item():
		kinds.append("item")
	if package.is_open_box():
		kinds.append("open")
	if package.is_sealed():
		kinds.append("sealed")
	return kinds


func _models(package: Package) -> int:
	return package.get_node("Mesh/OpenBox/Items").get_child_count()


func _stamps(package: Package) -> int:
	var showing := 0
	for flap: String in ["FlapFront", "FlapBack"]:
		if (package.get_node("Mesh/OpenBox/%s/Stamp" % flap) as Node3D).visible:
			showing += 1
	return showing


func _shape_size(package: Package) -> Vector3:
	return ((package.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size


func _says(package: Package) -> String:
	return "%d of %s, %s" % [package.count, package.item.id if package.item else &"nothing", _kinds(package)]
