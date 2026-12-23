extends GameTest
## The open box (Package.open): it fills to box_capacity with any
## mix and shows one model per item, its stamps only while they're all one kind, and is
## neither an item nor a package. No customer is due one (goes_to), the counter's
## add_package refuses it, a lost or drained one comes back to the ground in
## front of the counter with what's in it, no customer catches one and it's never graded, and it stays upright
## thrown or knocked. seal() makes a package of a loose item or of a box of one,
## never of an empty box (recipes_test has the rest).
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
	await _mixes()
	await _set_in_any_order()
	await _one_kind_at_a_time()
	await _seals()
	await _on_the_furniture()
	await _lost_and_drained()
	await _not_caught()
	await _stays_upright()


func _fills_and_empties() -> void:
	var box := _box(null, 0)
	root.add_child(box)
	check("an empty box shows no models and no stamps", _models(box) == 0 and _stamps(box) == 0,
			"%d models, %d stamps" % [_models(box), _stamps(box)])
	check("an empty box takes a lamp", box.take_in(lamp) and box.item == lamp and box.count == 1, _says(box))
	check("it shows one model and two stamps", _models(box) == 1 and _stamps(box) == 2,
			"%d models, %d stamps" % [_models(box), _stamps(box)])
	while box.count < box.box_capacity and box.take_in(lamp):
		pass
	check("takes lamps up to box_capacity", box.count == box.box_capacity, _says(box))
	check("and refuses one more of anything", not box.can_take_in(lamp) and not box.can_take_in(jar) and not box.take_in(lamp)
			and box.count == box.box_capacity, _says(box))
	check("it shows one model per lamp", _models(box) == box.count, "%d models" % _models(box))

	while box.count > 0:
		box.count -= 1
		check("with %d left it shows as many" % box.count, _models(box) == box.count, "%d models" % _models(box))
	check("then it's empty, with no kind", box.is_open_box() and box.item == null and box.count == 0
			and _stamps(box) == 0, _says(box))
	check("and it takes a spore jar", box.take_in(jar) and box.item == jar, _says(box))
	box.take_in(jar)
	box.empty_out()
	check("empty_out() leaves an empty box", box.is_open_box() and box.item == null and box.count == 0
			and _models(box) == 0, _says(box))
	box.free()
	await wait_frames(1)


## A lamp, a jar and a lamp: listed in order, each with its own model, and no
## stamps until what's left is one kind.
func _mixes() -> void:
	var box := _box(lamp, 1)
	root.add_child(box)
	check("a box of a lamp takes a spore jar", box.can_take_in(jar) and box.take_in(jar) and box.count == 2, _says(box))
	check("and shows both, with no stamps", _models(box) == 2 and _stamps(box) == 0,
			"%d models, %d stamps" % [_models(box), _stamps(box)])
	box.take_in(lamp)
	check("it lists them in order", box.contents() == ([lamp, jar, lamp] as Array[DeliveryItem]), str(box.contents()))
	var shown: Array = box.get_node("Mesh/OpenBox/Items").get_children().map(
			func(model: Node) -> String: return model.scene_file_path)
	check("each as its own model", shown == [lamp.model.resource_path, jar.model.resource_path,
			lamp.model.resource_path], str(shown))
	check("full, it refuses more", not box.take_in(bowl) and box.count == 3)
	box.count = 1
	check("with only the lamp left it's stamped again", box.contents() == ([lamp] as Array[DeliveryItem])
			and _models(box) == 1 and _stamps(box) == 2, str(box.contents()))
	box.take_in(jar)
	box.empty_out()
	check("emptied, nothing is left", box.contents().is_empty() and _models(box) == 0 and _stamps(box) == 0)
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
	check("one of one fishbowl keeps the small box's size", box.box_size().is_equal_approx(small)
			and _shape_size(box).is_equal_approx(small) and not box.is_big(),
			"%s, shape %s" % [box.box_size(), _shape_size(box)])
	check("and seals into a package of the fishbowl", box.seal() and _kinds(box) == ["sealed"]
			and box.item == bowl and box.count == 0, _says(box))
	check("the size of any other", box.box_size().is_equal_approx(small)
			and _shape_size(box).is_equal_approx(small) and not box.is_big(),
			"%s, shape %s" % [box.box_size(), _shape_size(box)])
	box.free()
	var loose := _new(bowl)
	loose.packed = false
	root.add_child(loose)
	check("a loose fishbowl can", loose.seal())
	check("it's a package of the fishbowl, the size of any other", _kinds(loose) == ["sealed"] and loose.item == bowl and not loose.is_big()
			and loose.box_size().is_equal_approx(small)
			and _shape_size(loose).is_equal_approx(small), "size %s" % loose.box_size())
	check("it looks and tumbles like a package", not (loose.get_node("Mesh/OpenBox") as Node3D).visible
			and (loose.get_node("Mesh/Look") as PackageLook).flap_color == bowl.color
			and (loose.get_node("Mesh/Look") as Node3D).visible and _models(loose) == 0 and not loose.lock_rotation)
	check("a package can't be sealed again", not loose.seal())
	loose.free()
	await wait_frames(1)


## The counter takes no open box as a package, whatever is in it. The table takes
## one as it is.
func _on_the_furniture() -> void:
	var world := make_world()
	var counter := add_scene(COUNTER_SCENE, Vector3.ZERO, world) as PackageCounter
	var table := add_scene(TABLE_SCENE, Vector3(6, 0, 0), world) as PackingTable
	for count: int in [0, 1, 2]:
		var box := _box(lamp if count else null, count)
		world.add_child(box)
		check("the counter's add_package refuses a box of %d" % count, not counter.add_package(box)
				and box.get_parent() == world and box.count == count
				and counter.free_slots().size() == counter.slot_count)
		check("the table takes a box of %d" % count, table.place(box) and table.current() == box
				and box.is_open_box() and box.count == count)
		box.free()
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
	var front := counter.drop_position()
	check("a filled box off the board is back in front of the counter with its lamps", _near(filled, front)
			and filled.is_open_box() and filled.item == lamp and filled.count == 2, "%s at %s" % [_says(filled), filled.global_position])
	check("so is an empty one, beside it", _near(empty, front) and _kinds(empty) == ["open"]
			and flat(empty.global_position - filled.global_position).length() > counter.drop_spacing - 0.1,
			"%s at %s" % [_says(empty), empty.global_position])
	check("an item off the board vanishes, and nothing is on the counter", not _live(items[0])
			and counter.packages().count(null) == counter.slot_count)

	var drained := _loose(_box(jar, 3), Vector3(0, 0.3, 0), world)
	Creek.drain_package(drained)
	check("so is a drained box, with its jars", _near(drained, front) and drained.item == jar and drained.count == 3,
			"%s at %s" % [_says(drained), drained.global_position])
	var package := _loose(_new(lamp), Vector3(0, 0.3, 0), world)
	Creek.drain_package(package)
	check("a drained package goes on the counter", counter.packages().has(package))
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


## Lying loose within two boxes of [param at], on the ground.
func _near(package: Package, at: Vector3) -> bool:
	return _live(package) and package.loose_time() >= 0.0 and not package.freeze and package.global_position.y < 0.6 \
			and flat(package.global_position - at).length() < 1.5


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
